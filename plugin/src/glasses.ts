// G2 안경 화면/입력 래퍼 (Even Hub SDK)
import {
  waitForEvenAppBridge,
  CreateStartUpPageContainer,
  RebuildPageContainer,
  TextContainerProperty,
  TextContainerUpgrade,
  OsEventTypeList,
  EventSourceType,
  type EvenAppBridge,
  type EvenHubEvent,
} from '@evenrealities/even_hub_sdk';

export type GlassAction =
  | 'tap' | 'doubletap' | 'longpress' | 'scrollUp' | 'scrollDown'
  | 'foreground' | 'background' | 'exit';
export type InputSource = 'ring' | 'glasses-L' | 'glasses-R' | 'unknown';

// 화면 배치: 576x288. 위쪽 한 줄은 상태 표시, 나머지는 노트 본문(입력 캡처 담당).
export const LAYOUT = {
  header: { id: 1, name: 'hdr', x: 0, y: 0, w: 576, h: 34 },
  body: { id: 2, name: 'body', x: 0, y: 34, w: 576, h: 254 },
};

function makePage(header: string, body: string) {
  const { header: h, body: b } = LAYOUT;
  return {
    containerTotalNum: 2,
    textObject: [
      new TextContainerProperty({
        xPosition: h.x, yPosition: h.y, width: h.w, height: h.h,
        borderWidth: 0, paddingLength: 4, containerID: h.id, containerName: h.name,
        isEventCapture: 0, textColor: 2, content: header.slice(0, 900),
      }),
      new TextContainerProperty({
        xPosition: b.x, yPosition: b.y, width: b.w, height: b.h,
        borderWidth: 0, paddingLength: 6, containerID: b.id, containerName: b.name,
        // 본문이 화면을 넘치지 않게 페이지를 나눠 보내므로, 스와이프마다 SCROLL 경계 이벤트가 온다
        isEventCapture: 1, content: body.slice(0, 900),
      }),
    ],
  };
}

const sourceName = (s?: EventSourceType): InputSource =>
  s === EventSourceType.TOUCH_EVENT_FROM_RING ? 'ring'
  : s === EventSourceType.TOUCH_EVENT_FROM_GLASSES_L ? 'glasses-L'
  : s === EventSourceType.TOUCH_EVENT_FROM_GLASSES_R ? 'glasses-R'
  : 'unknown';

/** CLICK_EVENT(0)는 protobuf에서 빠져서 eventType이 undefined로 온다. 봉투(envelope)가 있을 때만 CLICK으로 본다. */
function typeOf(env?: { eventType?: unknown } | null): OsEventTypeList | null {
  if (!env) return null;
  if (env.eventType === undefined || env.eventType === null) return OsEventTypeList.CLICK_EVENT;
  return OsEventTypeList.fromJson(env.eventType) ?? null;
}

export function inEvenApp(): boolean {
  return typeof window !== 'undefined' && !!(window as any).flutter_inappwebview;
}

export class Glasses {
  private created = false;
  private shown = { header: '', body: '' };
  private want = { header: '', body: '' };
  private flushing = false;
  private lastAt = new Map<string, number>();

  private constructor(readonly bridge: EvenAppBridge) {}

  /** Even 앱 WebView 안이 아니면 null (브라우저 미리보기 모드) */
  static async connect(timeoutMs = 4000): Promise<Glasses | null> {
    if (!inEvenApp()) return null;
    const bridge = await Promise.race([
      waitForEvenAppBridge(),
      new Promise<null>((r) => setTimeout(() => r(null), timeoutMs)),
    ]);
    return bridge ? new Glasses(bridge) : null;
  }

  async start(header: string, body: string) {
    this.want = { header, body };
    try {
      const r = await this.bridge.createStartUpPageContainer(new CreateStartUpPageContainer(makePage(header, body)));
      console.log('[glasses] startup page', r);
    } catch (e) {
      console.warn('[glasses] startup failed', e);
    }
    // 성공 여부와 관계없이 한 번만 호출 가능 → 이후는 rebuild/upgrade
    this.created = true;
    this.shown = { header, body };
  }

  /** 앱이 다시 앞으로 왔을 때 등: 전체 페이지를 다시 그린다 */
  async rebuild() {
    if (!this.created) return;
    const { header, body } = this.want;
    try {
      await this.bridge.rebuildPageContainer(new RebuildPageContainer(makePage(header, body)));
      this.shown = { header, body };
    } catch (e) {
      console.warn('[glasses] rebuild failed', e);
    }
  }

  /** 바뀐 컨테이너만 제자리 갱신. 호출이 겹치면 마지막 값으로 합친다. */
  show(header: string, body: string) {
    this.want = { header, body };
    if (this.created) void this.flush();
  }

  private async flush() {
    if (this.flushing) return;
    this.flushing = true;
    try {
      while (this.want.header !== this.shown.header || this.want.body !== this.shown.body) {
        const { header, body } = this.want;
        const jobs: Promise<boolean>[] = [];
        if (body !== this.shown.body) jobs.push(this.upgrade(LAYOUT.body, body));
        if (header !== this.shown.header) jobs.push(this.upgrade(LAYOUT.header, header));
        await Promise.all(jobs);
        this.shown = { header, body };
      }
    } catch (e) {
      console.warn('[glasses] update failed', e);
    } finally {
      this.flushing = false;
    }
  }

  private upgrade(c: { id: number; name: string }, content: string) {
    return this.bridge.textContainerUpgrade(
      new TextContainerUpgrade({ containerID: c.id, containerName: c.name, content: content.slice(0, 1900) }),
    );
  }

  exitDialog() {
    return this.bridge.shutDownPageContainer(1);
  }

  /** 안경 터치패드·R1 링 입력과 앱 생명주기 이벤트 구독 */
  onInput(cb: (action: GlassAction, source: InputSource) => void) {
    return this.bridge.onEvenHubEvent((ev: EvenHubEvent) => {
      const sys = typeOf(ev.sysEvent);
      const txt = typeOf(ev.textEvent);
      const lst = typeOf(ev.listEvent);
      const types = [sys, txt, lst];
      const has = (t: OsEventTypeList) => types.includes(t);
      const src = sourceName(ev.sysEvent?.eventSource);

      let action: GlassAction | null = null;
      if (sys === OsEventTypeList.FOREGROUND_ENTER_EVENT) action = 'foreground';
      else if (sys === OsEventTypeList.FOREGROUND_EXIT_EVENT) action = 'background';
      else if (sys === OsEventTypeList.SYSTEM_EXIT_EVENT || sys === OsEventTypeList.ABNORMAL_EXIT_EVENT) action = 'exit';
      else if (has(OsEventTypeList.DOUBLE_CLICK_EVENT)) action = 'doubletap';
      else if (has(OsEventTypeList.LONG_PRESS_EVENT)) action = 'longpress';
      else if (has(OsEventTypeList.SCROLL_BOTTOM_EVENT)) action = 'scrollDown';
      else if (has(OsEventTypeList.SCROLL_TOP_EVENT)) action = 'scrollUp';
      else if (has(OsEventTypeList.CLICK_EVENT)) action = 'tap';
      if (!action) return;

      // 같은 이벤트가 50~100ms 간격으로 두 번 오는 경우가 있어 걸러낸다
      const cooldown = action === 'scrollUp' || action === 'scrollDown' ? 300
        : action === 'tap' ? 200 : 600;
      const now = Date.now();
      if (now - (this.lastAt.get(action) ?? 0) < cooldown) return;
      this.lastAt.set(action, now);
      cb(action, src);
    });
  }
}
