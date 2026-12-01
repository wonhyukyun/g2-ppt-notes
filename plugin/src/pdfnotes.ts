// PDF 메모(주석)를 슬라이드 노트로 쓴다.
// PDF에는 .pptx 같은 "발표자 노트" 칸이 없어서, 각 페이지에 단 메모(스티커 메모·댓글)를 그 페이지의 노트로 읽는다.
// 메모는 페이지 그림에는 나오지 않으므로 모니터에는 슬라이드만 보인다.

/** pdf.js getAnnotations() 결과 중 필요한 부분 */
export type PdfAnnot = {
  subtype?: string;
  contents?: string;
  contentsObj?: { str?: string };
  rect?: number[];
  inReplyTo?: string | null;
};

// 링크·양식 칸·팝업(부모 메모와 같은 내용)은 노트가 아니다
const SKIP = new Set(['Link', 'Widget', 'Popup']);

/** 한 페이지의 메모들을 위에서 아래 순서로 이어 붙인다 (같은 내용은 한 번만) */
export function notesFromAnnotations(annots: PdfAnnot[]): string {
  const items = annots
    .filter((a) => !SKIP.has(a.subtype ?? ''))
    .map((a) => ({ text: (a.contentsObj?.str ?? a.contents ?? '').replace(/\r\n?/g, '\n').trim(), top: a.rect?.[3] ?? 0 }))
    .filter((a) => a.text);
  items.sort((x, y) => y.top - x.top); // PDF 좌표는 아래가 0 → 위쪽 메모 먼저
  const seen = new Set<string>();
  return items.filter((a) => (seen.has(a.text) ? false : (seen.add(a.text), true))).map((a) => a.text).join('\n\n');
}
