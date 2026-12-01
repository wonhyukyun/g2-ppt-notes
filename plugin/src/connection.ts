// PC 서버와의 WebSocket 연결 (자동 재연결 + 하트비트)
export type DeckState = {
  type: 'state';
  source: string;
  status: 'ok' | 'no-app' | 'no-presentation' | 'no-slide' | 'error' | 'starting';
  slide?: number;
  total?: number;
  inShow?: boolean;
  title?: string;
  notes?: string;
  error?: string;
  seq: number;
};
export type ConnStatus = 'connecting' | 'online' | 'offline' | 'unauthorized';

export class Connection {
  private ws: WebSocket | null = null;
  private retry = 0;
  private timer: ReturnType<typeof setTimeout> | null = null;
  private hb: ReturnType<typeof setInterval> | null = null;
  private lastPong = 0;
  private cmdId = 0;
  status: ConnStatus = 'connecting';
  /** 후보 주소 중 지금 쓰는 것 (연결 실패 시 다음 후보로 넘어감) */
  private idx = 0;
  get url() { return this.urls[this.idx]; }

  constructor(
    private urls: string[],
    private onState: (s: DeckState) => void,
    private onStatus: (s: ConnStatus) => void,
  ) {}

  start() {
    this.open();
    // 폰이 네트워크를 바꾸거나 앱이 다시 보이면 바로 재연결 시도
    window.addEventListener('online', () => this.kick());
    document.addEventListener('visibilitychange', () => document.visibilityState === 'visible' && this.kick());
  }

  /** 끊겨 있으면 즉시 재연결 */
  kick() {
    if (this.ws && this.ws.readyState <= 1) return;
    this.retry = 0;
    this.open();
  }

  private setStatus(s: ConnStatus) {
    if (s === this.status) return;
    this.status = s;
    this.onStatus(s);
  }

  private open() {
    if (this.timer) { clearTimeout(this.timer); this.timer = null; }
    try { this.ws?.close(); } catch {}
    this.setStatus('connecting');
    let opened = false;
    const ws = new WebSocket(this.url);
    this.ws = ws;
    ws.onopen = () => {
      opened = true;
      this.retry = 0;
      this.lastPong = Date.now();
      this.setStatus('online');
      this.startHeartbeat();
    };
    ws.onmessage = (e) => {
      let msg: any;
      try { msg = JSON.parse(e.data); } catch { return; }
      this.lastPong = Date.now();
      if (msg.type === 'state') this.onState(msg as DeckState);
    };
    ws.onclose = () => {
      if (this.ws !== ws) return;
      this.stopHeartbeat();
      const delay = Math.min(10000, 500 * 2 ** this.retry++);
      const reopen = () => { this.timer = setTimeout(() => this.open(), delay); };
      if (opened) { this.setStatus('offline'); reopen(); return; }
      // 한 번도 못 열었을 때: 서버는 살아 있는데 WebSocket만 거절됐으면 토큰 문제(401).
      // 확인이 끝난 뒤에 다시 연결해야 주소 전환이 재연결과 엇갈리지 않는다.
      this.probe(this.url).then((alive) => {
        if (this.ws !== ws || this.timer) return; // 그사이 kick() 등으로 새 연결이 시작됨
        if (alive) {
          this.setStatus('unauthorized');
        } else {
          this.setStatus('offline');
          // 서버가 응답하지 않으면 다음 후보 주소로 (예: Tailscale → USB 보조 앱)
          if (this.urls.length > 1) this.idx = (this.idx + 1) % this.urls.length;
        }
        reopen();
      });
    };
    ws.onerror = () => {};
  }

  /** ws://host/ws?token=… → http://host/api/health 로 서버 생존 확인 */
  private async probe(wsUrl: string): Promise<boolean> {
    const health = wsUrl.replace(/^ws/, 'http').replace(/\/ws\?.*$/, '/api/health');
    const ctl = new AbortController();
    const t = setTimeout(() => ctl.abort(), 2500);
    try {
      const r = await fetch(health, { cache: 'no-store', signal: ctl.signal });
      return r.ok;
    } catch {
      return false;
    } finally {
      clearTimeout(t);
    }
  }

  private startHeartbeat() {
    this.stopHeartbeat();
    this.hb = setInterval(() => {
      if (Date.now() - this.lastPong > 12000) { this.ws?.close(); return; }
      this.raw({ type: 'ping', t: Date.now() });
    }, 4000);
  }
  private stopHeartbeat() {
    if (this.hb) clearInterval(this.hb);
    this.hb = null;
  }

  private raw(obj: unknown) {
    if (this.ws?.readyState === WebSocket.OPEN) { this.ws.send(JSON.stringify(obj)); return true; }
    return false;
  }

  command(action: 'next' | 'prev' | 'goto', via: string, slide?: number) {
    return this.raw({ type: 'cmd', id: ++this.cmdId, action, slide, via });
  }
}
