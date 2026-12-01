// Google Slides 연동 (사용자 계정에 배포한 Apps Script 웹 앱 경유)
// Even 앱 WebView에서는 구글 로그인이 막혀 있어서, 로그인은 Apps Script가 "나로 실행"으로 대신한다.
export type GSlide = { index: number; id: string; title: string; notes: string; skipped: boolean };
export type GDeck = { name: string; slides: GSlide[] };
export type DriveFile = { id: string; name: string; format: 'slides' | 'pptx'; modified: string; size: number };

export class GoogleError extends Error {
  constructor(message: string, readonly unauthorized = false) { super(message); }
}

export class GoogleSlides {
  private thumbs = new Map<string, Promise<string>>();

  constructor(readonly scriptUrl: string, readonly key: string, readonly presentation: string) {}

  get configured() { return !!(this.scriptUrl && this.key && this.presentation); }

  private async call(params: Record<string, string>, timeoutMs: number): Promise<any> {
    const qs = new URLSearchParams({ key: this.key, id: this.presentation, ...params });
    const ctl = new AbortController();
    const t = setTimeout(() => ctl.abort(), timeoutMs);
    let res: Response;
    try {
      res = await fetch(`${this.scriptUrl}?${qs}`, { cache: 'no-store', signal: ctl.signal, redirect: 'follow' });
    } catch (e) {
      throw new GoogleError(ctl.signal.aborted ? '응답 시간 초과' : '네트워크 오류 (인터넷 연결과 웹 앱 주소를 확인하세요)');
    } finally {
      clearTimeout(t);
    }
    if (!res.ok) throw new GoogleError(`웹 앱 응답 오류 ${res.status}`);
    let j: any;
    try { j = await res.json(); } catch { throw new GoogleError('웹 앱 응답이 JSON이 아닙니다 (배포 액세스 권한을 "모든 사용자"로 했는지 확인)'); }
    if (!j.ok) throw new GoogleError(j.error === 'unauthorized' ? 'KEY가 맞지 않습니다' : String(j.error), j.error === 'unauthorized');
    return j;
  }

  async loadNotes(): Promise<GDeck> {
    // 큰 .pptx는 웹 앱이 파일을 부분적으로 읽느라 첫 응답이 오래 걸릴 수 있어 넉넉히 기다린다
    const j = await this.call({ action: 'notes' }, 90000);
    this.thumbs.clear();
    return { name: j.name ?? '', slides: Array.isArray(j.slides) ? j.slides : [] };
  }

  /** 내 Drive의 프레젠테이션 목록 (최근 순). 웹 앱이 list 를 모르는 옛 버전이면 안내 */
  async listFiles(q = ''): Promise<DriveFile[]> {
    if (!this.scriptUrl || !this.key) throw new GoogleError('웹 앱 URL과 KEY를 먼저 입력하세요');
    try {
      const j = await this.call({ action: 'list', q }, 30000);
      if (!Array.isArray(j.files)) throw new GoogleError('웹 앱이 옛 버전입니다. Code.gs를 새로 붙여 넣고 새 버전으로 다시 배포하세요');
      return j.files;
    } catch (e) {
      if (e instanceof GoogleError && /링크 또는 ID가 필요/.test(e.message)) throw new GoogleError('웹 앱이 옛 버전입니다. Code.gs를 새로 붙여 넣고 새 버전으로 다시 배포하세요');
      throw e;
    }
  }

  /** 슬라이드 이미지(data URL). 같은 슬라이드는 한 번만 받는다 */
  thumb(pageId: string): Promise<string> {
    let p = this.thumbs.get(pageId);
    if (!p) {
      p = this.call({ action: 'thumb', page: pageId }, 30000).then((j) => `data:${j.mime || 'image/png'};base64,${j.data}`);
      p.catch(() => this.thumbs.delete(pageId));
      this.thumbs.set(pageId, p);
    }
    return p;
  }
}
