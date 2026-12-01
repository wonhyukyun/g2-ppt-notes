// 외장 모니터 발표: 같은 폰의 EvenPptBridge 앱(127.0.0.1:8792)과 WebSocket으로 연결한다.
// 모니터에는 Bridge가 PDF를 전체화면으로 띄우고, 폰의 Bridge 화면에는 넘기기 버튼만 둔다.
// 위치의 기준은 이 플러그인: Bridge 버튼은 명령(cmd)으로 오고, 이 플러그인이 넘긴 결과(show)를 보낸다.
export const MONITOR_URL = 'ws://127.0.0.1:8792';

export type MonState = { pdf?: { name: string; size: number }; page: number; localMoved: boolean };
export type MonShow = { page: number; slide: string; title: string; notes: string; noteInfo: string; canUp: boolean; canDown: boolean };
export type MonCmd = 'next' | 'prev' | 'noteUp' | 'noteDown' | 'goto';

export class MonitorLink {
  private ws: WebSocket | null = null;
  private last = '';
  private timer: ReturnType<typeof setTimeout> | undefined;
  connected = false;

  constructor(
    private url: string,
    private h: { onOpen(): void; onClose(): void; onState(s: MonState): void; onCmd(a: MonCmd, n?: number): void },
  ) {}

  start() { this.open(); }

  private open() {
    clearTimeout(this.timer);
    let ws: WebSocket;
    try { ws = new WebSocket(this.url); } catch { this.retry(); return; }
    ws.binaryType = 'arraybuffer';
    ws.onopen = () => { this.ws = ws; this.connected = true; this.last = ''; this.h.onOpen(); };
    ws.onmessage = (e) => {
      if (typeof e.data !== 'string') return;
      let m: any;
      try { m = JSON.parse(e.data); } catch { return; }
      if (m.type === 'state') this.h.onState(m);
      else if (m.type === 'cmd') this.h.onCmd(m.action, typeof m.slide === 'number' ? m.slide : undefined);
    };
    ws.onerror = () => {};
    ws.onclose = () => {
      if (this.ws === ws) { this.ws = null; this.connected = false; this.h.onClose(); }
      this.retry();
    };
  }

  // Bridge가 없을 때는 조용히 몇 초마다 다시 시도
  private retry() { clearTimeout(this.timer); this.timer = setTimeout(() => this.open(), 4000); }

  private raw(s: string | ArrayBuffer) { if (this.ws?.readyState === WebSocket.OPEN) this.ws.send(s); }

  /** 아직 보내지 못하고 쌓여 있는 바이트 (PDF 전송이 끝났는지 볼 때) */
  get pending() { return this.ws?.bufferedAmount ?? 0; }

  hello() { this.raw(JSON.stringify({ type: 'hello' })); }

  /** 바뀐 것이 있을 때만 보낸다 */
  show(o: MonShow) {
    const s = JSON.stringify({ type: 'show', ...o });
    if (s === this.last) return;
    this.last = s;
    this.raw(s);
  }

  sendPdf(name: string, data: ArrayBuffer) {
    this.raw(JSON.stringify({ type: 'pdf', name, size: data.byteLength }));
    this.raw(data);
    this.last = ''; // 받은 뒤 위치를 다시 맞추도록
  }
}
