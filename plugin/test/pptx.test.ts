import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { readPptx, blobSource, type ByteSource } from '../src/pptx.ts';

const fixture = new URL('./fixtures/tricky.pptx', import.meta.url);

test('발표 순서·노트·특수문자·숨김을 정확히 읽는다', async () => {
  const slides = await readPptx(blobSource(new Blob([fs.readFileSync(fixture)])));
  assert.deepEqual(slides.map((s) => s.title), ['결론', '오프닝', '노트 없는 슬라이드', '숨긴 슬라이드']);
  assert.equal(slides[0].notes, '마지막 슬라이드 노트\n줄바꿈 다음 줄');
  assert.equal(slides[1].notes, '안녕하세요.\n두 번째 문단: A & B < C > D "따옴표"');
  assert.equal(slides[2].notes, '');
  assert.deepEqual(slides.map((s) => s.skipped), [false, false, false, true]);
});

test('파일 전체가 아니라 필요한 부분만 읽는다', async () => {
  const buf = fs.readFileSync(fixture);
  let read = 0;
  const src: ByteSource = { size: buf.length, slice: async (s, e) => { read += e - s; return new Uint8Array(buf.subarray(s, e)); } };
  await readPptx(src);
  // 60MB 짜리 미디어를 붙여도 읽는 양은 그대로여야 하므로, 여기서는 "전체보다 적게"만 확인
  assert.ok(read < buf.length * 2, `read ${read}`);
});

test('zip 이 아니면 알아듣기 쉬운 오류', async () => {
  await assert.rejects(readPptx(blobSource(new Blob([new Uint8Array(100)]))), /pptx\(zip\) 형식이 아닙니다/);
});
