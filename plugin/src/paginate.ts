// G2 화면용 줄바꿈/페이지 나누기.
// G2 폰트는 비례폭이라 정확한 폭은 알 수 없다. 영문/숫자=1칸, 한글·한자·전각=2칸으로 근사한다.
// 한 줄 칸 수(cpl)와 페이지당 줄 수(lines)는 실제 안경에서 보고 조정할 수 있게 설정값으로 둔다.

export function charUnits(ch: string): number {
  const c = ch.codePointAt(0) ?? 0;
  if (
    (c >= 0x1100 && c <= 0x115f) || // 한글 자모
    (c >= 0x2e80 && c <= 0xa4cf) || // CJK, 가나 등
    (c >= 0xac00 && c <= 0xd7a3) || // 한글 음절
    (c >= 0xf900 && c <= 0xfaff) ||
    (c >= 0xfe30 && c <= 0xfe4f) ||
    (c >= 0xff00 && c <= 0xff60) || // 전각
    (c >= 0xffe0 && c <= 0xffe6) ||
    (c >= 0x1f300 && c <= 0x1faff) // 이모지
  ) return 2;
  return 1;
}

export function textUnits(s: string): number {
  let n = 0;
  for (const ch of s) n += charUnits(ch);
  return n;
}

/** 한 문단을 maxUnits 폭으로 줄바꿈. 공백 기준으로 단어를 유지하고, 너무 긴 단어는 강제로 자른다. */
function wrapParagraph(para: string, maxUnits: number): string[] {
  if (para.trim() === '') return [''];
  const tokens = para.match(/\S+|\s+/g) ?? [];
  const lines: string[] = [];
  let cur = '';
  let curU = 0;
  const flush = () => {
    lines.push(cur.trimEnd());
    cur = '';
    curU = 0;
  };
  for (const tok of tokens) {
    if (/^\s+$/.test(tok)) {
      if (curU > 0 && curU + 1 <= maxUnits) { cur += ' '; curU += 1; }
      continue;
    }
    const u = textUnits(tok);
    if (curU + u <= maxUnits) { cur += tok; curU += u; continue; }
    if (u <= maxUnits && curU > 0) { flush(); cur = tok; curU = u; continue; }
    // 단어가 한 줄보다 길거나(한글 문장은 띄어쓰기가 적음) 줄 끝에 걸린 경우: 글자 단위로 자름
    for (const ch of tok) {
      const cu = charUnits(ch);
      if (curU + cu > maxUnits) flush();
      cur += ch;
      curU += cu;
    }
  }
  if (cur.length || lines.length === 0) flush();
  return lines;
}

export function wrapText(text: string, maxUnits: number): string[] {
  return text.replace(/\r\n?/g, '\n').split('\n').flatMap((p) => wrapParagraph(p, maxUnits));
}

/** 텍스트를 페이지 배열로. 빈 줄로 페이지가 시작되지 않게 앞쪽 빈 줄은 없앤다. */
export function paginate(text: string, maxUnits: number, linesPerPage: number): string[] {
  const lines = wrapText(text.trim(), Math.max(4, maxUnits));
  const per = Math.max(1, linesPerPage);
  const pages: string[] = [];
  let buf: string[] = [];
  for (const line of lines) {
    if (buf.length === 0 && line === '') continue;
    buf.push(line);
    if (buf.length === per) { pages.push(buf.join('\n').trimEnd()); buf = []; }
  }
  if (buf.length) pages.push(buf.join('\n').trimEnd());
  return pages.length ? pages : [''];
}
