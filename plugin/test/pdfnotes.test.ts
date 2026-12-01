import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import * as pdfjs from 'pdfjs-dist/legacy/build/pdf.mjs';
import { notesFromAnnotations, type PdfAnnot } from '../src/pdfnotes.ts';

const fixture = new URL('./fixtures/notes.pdf', import.meta.url);

test('PDF 페이지 메모를 위에서 아래 순서로 노트로 읽는다 (팝업 중복·링크 제외)', async () => {
  const doc = await pdfjs.getDocument({ data: new Uint8Array(fs.readFileSync(fixture)), isEvalSupported: false }).promise;
  const notes: string[] = [];
  for (let i = 1; i <= doc.numPages; i++) {
    const page = await doc.getPage(i);
    notes.push(notesFromAnnotations((await page.getAnnotations()) as PdfAnnot[]));
  }
  assert.deepEqual(notes, [
    '첫 번째 메모: 인사하기\n둘째 줄\n\n두 번째 메모 (아래쪽)',
    '',
    '마지막 슬라이드 & 질문 받기',
  ]);
  await doc.destroy();
});
