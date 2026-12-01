// 폰에서 고른 .pptx 파일을 앱 안에서 바로 읽는다 (인터넷·서버 불필요)
// 큰 파일(이미지·동영상이 많은 수십 MB)도 zip 목차를 먼저 읽고 노트에 필요한 XML 조각만 꺼내므로 메모리를 적게 쓴다.
import { inflateSync, strFromU8 } from 'fflate';

export type DeckSlide = { index: number; id: string; title: string; notes: string; skipped: boolean };

/** 노트에 필요한 XML만 (이미지·동영상 등은 읽지 않음) */
export const PPTX_WANTED = /^(ppt\/presentation\.xml|ppt\/_rels\/presentation\.xml\.rels|ppt\/slides\/(_rels\/)?slide\d+\.xml(\.rels)?|ppt\/notesSlides\/notesSlide\d+\.xml)$/;

/** Blob(File)에서 필요한 부분만 읽는 최소 기능 */
export interface ByteSource { size: number; slice(start: number, end: number): Promise<Uint8Array> }
export const blobSource = (b: Blob): ByteSource => ({
  size: b.size,
  slice: async (s, e) => new Uint8Array(await b.slice(s, e).arrayBuffer()),
});

const u16 = (b: Uint8Array, i: number) => b[i] | (b[i + 1] << 8);
const u32 = (b: Uint8Array, i: number) => (b[i] | (b[i + 1] << 8) | (b[i + 2] << 16)) + b[i + 3] * 16777216;
const u64 = (b: Uint8Array, i: number) => u32(b, i) + u32(b, i + 4) * 4294967296;

/** zip 파일에서 이름이 wanted 에 맞는 항목만 꺼내 UTF-8 문자열로 */
export async function readZipEntries(src: ByteSource, wanted: RegExp): Promise<Record<string, string>> {
  const size = src.size;
  const tailStart = Math.max(0, size - (65536 + 22));
  const tail = await src.slice(tailStart, size);
  let eocd = -1;
  for (let i = tail.length - 22; i >= 0; i--) {
    if (u32(tail, i) === 0x06054b50) { eocd = i; break; }
  }
  if (eocd < 0) throw new Error('pptx(zip) 형식이 아닙니다');
  let cdSize = u32(tail, eocd + 12), cdOffset = u32(tail, eocd + 16);
  if (cdOffset === 0xffffffff || cdSize === 0xffffffff) {
    const loc = eocd - 20;
    if (loc < 0 || u32(tail, loc) !== 0x07064b50) throw new Error('zip64 정보를 찾지 못했습니다');
    const z64 = await src.slice(u64(tail, loc + 8), u64(tail, loc + 8) + 56);
    cdSize = u64(z64, 40); cdOffset = u64(z64, 48);
  }
  const cd = cdOffset >= tailStart ? tail.subarray(cdOffset - tailStart, cdOffset - tailStart + cdSize) : await src.slice(cdOffset, cdOffset + cdSize);
  const entries: { name: string; method: number; csize: number; offset: number }[] = [];
  const dec = new TextDecoder();
  for (let p = 0; p + 46 <= cd.length && u32(cd, p) === 0x02014b50;) {
    const nameLen = u16(cd, p + 28), extraLen = u16(cd, p + 30), commentLen = u16(cd, p + 32);
    const name = dec.decode(cd.subarray(p + 46, p + 46 + nameLen));
    if (wanted.test(name)) entries.push({ name, method: u16(cd, p + 10), csize: u32(cd, p + 20), offset: u32(cd, p + 42) });
    p += 46 + nameLen + extraLen + commentLen;
  }
  const files: Record<string, string> = {};
  for (const e of entries) {
    const b = await src.slice(e.offset, Math.min(size, e.offset + 30 + e.name.length + 1024 + e.csize));
    if (u32(b, 0) !== 0x04034b50) throw new Error('zip 항목을 읽지 못했습니다: ' + e.name);
    const start = 30 + u16(b, 26) + u16(b, 28);
    const raw = b.subarray(start, start + e.csize);
    if (e.method === 0) files[e.name] = strFromU8(raw);
    else if (e.method === 8) files[e.name] = strFromU8(inflateSync(raw));
    else throw new Error(`지원하지 않는 압축 방식(${e.method}): ${e.name}`);
  }
  return files;
}

// ---------- pptx XML 해석 ----------

const attr = (s: string, name: string) => s.match(new RegExp('\\b' + name + '="([^"]*)"'))?.[1] ?? '';

function relMap(xml: string, byType: boolean): Record<string, string> {
  const out: Record<string, string> = {};
  for (const m of xml.matchAll(/<Relationship\b([^>]*)\/?>/g)) {
    const target = attr(m[1], 'Target');
    const k = byType ? attr(m[1], 'Type').replace(/^.*\//, '') : attr(m[1], 'Id');
    if (k && target && !(k in out)) out[k] = target;
  }
  return out;
}

/** 상대 경로("../notesSlides/notesSlide1.xml")를 zip 안 경로로 */
function resolve(base: string, target: string): string {
  if (target.startsWith('/')) return target.slice(1);
  const out: string[] = [];
  for (const part of (base + target).split('/')) {
    if (part === '..') out.pop();
    else if (part !== '.' && part !== '') out.push(part);
  }
  return out.join('/');
}

const shapes = (xml: string) => xml.match(/<p:sp\b[\s\S]*?<\/p:sp>/g) ?? [];

function placeholderType(sp: string): string | null {
  const m = sp.match(/<p:ph\b([^>]*)\/?>/);
  if (!m) return null;
  return attr(m[1], 'type') || 'body'; // type 생략 = body(내용) 자리
}

function unescapeXml(s: string): string {
  return s
    .replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'")
    .replace(/&#x([0-9a-fA-F]+);/g, (_, h) => String.fromCodePoint(parseInt(h, 16)))
    .replace(/&#(\d+);/g, (_, d) => String.fromCodePoint(parseInt(d, 10)))
    .replace(/&amp;/g, '&');
}

/** <a:p> 문단 단위로 텍스트 추출 (<a:br/>는 줄바꿈) */
function shapeText(sp: string): string {
  const paras = sp.match(/<a:p\b[\s\S]*?<\/a:p>|<a:p\s*\/>/g) ?? [];
  return paras.map((p) => {
    let t = '';
    for (const m of p.matchAll(/<a:t>([\s\S]*?)<\/a:t>|<a:t\/>|<a:br\b[^>]*\/>/g)) t += m[0].startsWith('<a:br') ? '\n' : m[1] ?? '';
    return unescapeXml(t);
  }).join('\n');
}

function slideTitle(xml: string): string {
  const sps = shapes(xml);
  for (const sp of sps) {
    const t = placeholderType(sp);
    if (t === 'title' || t === 'ctrTitle') {
      const s = shapeText(sp).trim();
      if (s) return s.split('\n')[0];
    }
  }
  for (const sp of sps) {
    const s = shapeText(sp).trim();
    if (s) return s.split('\n')[0];
  }
  return '';
}

function notesText(xml: string): string {
  for (const sp of shapes(xml)) if (placeholderType(sp) === 'body') return shapeText(sp).replace(/\s+$/, '');
  return '';
}

/** pptx 안의 XML 문자열들(경로 → 내용)로 발표 순서대로 슬라이드 목록을 만든다 */
export function parsePptx(files: Record<string, string>): DeckSlide[] {
  const pres = files['ppt/presentation.xml'] ?? '';
  const presRels = relMap(files['ppt/_rels/presentation.xml.rels'] ?? '', false);
  const order: string[] = [];
  for (const m of pres.matchAll(/<p:sldId\b[^>]*\br:id="([^"]+)"/g)) {
    const target = presRels[m[1]];
    if (target) order.push(resolve('ppt/', target));
  }
  return order.map((slidePath, i) => {
    const xml = files[slidePath] ?? '';
    const rels = relMap(files[slidePath.replace(/slides\/(slide\d+\.xml)$/, 'slides/_rels/$1.rels')] ?? '', true);
    const notesPath = rels.notesSlide ? resolve(slidePath.replace(/[^/]+$/, ''), rels.notesSlide) : '';
    return {
      index: i + 1,
      id: 'pptx-' + (i + 1),
      title: slideTitle(xml),
      notes: notesText(files[notesPath] ?? ''),
      skipped: /<p:sld\b[^>]*\bshow="(0|false)"/.test(xml),
    };
  });
}

export async function readPptx(src: ByteSource): Promise<DeckSlide[]> {
  const slides = parsePptx(await readZipEntries(src, PPTX_WANTED));
  if (!slides.length) throw new Error('슬라이드를 찾지 못했습니다');
  return slides;
}
