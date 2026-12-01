// PDF 슬라이드를 앱 안에서 그려서 발표 화면에 띄운다 (pdf.js, 오프라인 동작)
import * as pdfjs from 'pdfjs-dist/legacy/build/pdf.mjs';
import workerUrl from 'pdfjs-dist/legacy/build/pdf.worker.min.mjs?url';
import { notesFromAnnotations, type PdfAnnot } from './pdfnotes';

pdfjs.GlobalWorkerOptions.workerSrc = workerUrl;

type PdfDoc = Awaited<ReturnType<typeof pdfjs.getDocument>['promise']>;

export class PdfSlides {
  private images = new Map<number, Promise<string>>(); // 페이지(1부터) → 이미지 object URL

  private constructor(private doc: PdfDoc) {}

  static async open(data: ArrayBuffer | Uint8Array): Promise<PdfSlides> {
    const doc = await pdfjs.getDocument({ data: data instanceof Uint8Array ? data : new Uint8Array(data), isEvalSupported: false }).promise;
    return new PdfSlides(doc);
  }

  get pageCount() { return this.doc.numPages; }

  /** 페이지마다 단 메모(주석)를 노트로 읽는다. 메모가 하나도 없으면 null */
  async notes(): Promise<string[] | null> {
    const out: string[] = [];
    for (let i = 1; i <= this.pageCount; i++) {
      try {
        const page = await this.doc.getPage(i);
        out.push(notesFromAnnotations((await page.getAnnotations()) as PdfAnnot[]));
      } catch {
        out.push('');
      }
    }
    return out.some(Boolean) ? out : null;
  }

  /** 화면 크기에 맞춰 그린 페이지 이미지. 같은 페이지는 한 번만 그리고, 멀리 떨어진 페이지는 메모리에서 지운다 */
  image(page: number): Promise<string> {
    page = Math.max(1, Math.min(this.pageCount, page));
    let p = this.images.get(page);
    if (!p) {
      p = this.draw(page);
      p.catch(() => this.images.delete(page));
      this.images.set(page, p);
      this.evict(page);
    }
    return p;
  }

  private async draw(pageNo: number): Promise<string> {
    const page = await this.doc.getPage(pageNo);
    const base = page.getViewport({ scale: 1 });
    const dpr = Math.min(window.devicePixelRatio || 1, 3);
    const w = Math.max(window.innerWidth, window.innerHeight) * dpr; // 회전해도 선명하게
    const scale = Math.min(3, w / base.width);
    const vp = page.getViewport({ scale });
    const canvas = document.createElement('canvas');
    canvas.width = Math.ceil(vp.width);
    canvas.height = Math.ceil(vp.height);
    const ctx = canvas.getContext('2d')!;
    await page.render({ canvasContext: ctx, viewport: vp }).promise;
    page.cleanup();
    const blob = await new Promise<Blob>((res, rej) => canvas.toBlob((b) => (b ? res(b) : rej(new Error('이미지 변환 실패'))), 'image/jpeg', 0.9));
    canvas.width = canvas.height = 0; // 메모리 반환
    return URL.createObjectURL(blob);
  }

  private evict(current: number) {
    for (const [pg, p] of this.images) {
      if (Math.abs(pg - current) > 4) {
        this.images.delete(pg);
        p.then((u) => URL.revokeObjectURL(u)).catch(() => {});
      }
    }
  }

  destroy() {
    for (const p of this.images.values()) p.then((u) => URL.revokeObjectURL(u)).catch(() => {});
    this.images.clear();
    void this.doc.destroy();
  }
}
