// iPhone USB 연결 (usbmux 프로토콜) — 외부 패키지 없이 구현
//  - macOS/Linux: /var/run/usbmuxd 유닉스 소켓
//  - Windows: Apple Mobile Device Service 의 127.0.0.1:27015
//
// 노트북 → 폰 방향으로만 TCP 연결을 열 수 있으므로, 폰의 보조 앱(EvenPptBridge) 127.0.0.1:8791 에
// "업링크" 연결을 미리 몇 개 열어 둔다. 플러그인 요청이 업링크로 들어오면 로컬 서버(127.0.0.1:PORT)로 이어 준다.
import net from 'node:net';
import fs from 'node:fs';

const MUX_PATH = '/var/run/usbmuxd';
const PLIST_MSG = 8;

export function usbmuxAvailable() {
  return process.platform === 'win32' || fs.existsSync(MUX_PATH);
}

function openMux() {
  return process.platform === 'win32' ? net.connect(27015, '127.0.0.1') : net.connect(MUX_PATH);
}

// ---- 아주 작은 XML plist 직렬화/파서 (usbmux 메시지용) ----
const xmlEsc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
function toPlist(obj) {
  const val = (v) =>
    typeof v === 'number' ? `<integer>${Math.trunc(v)}</integer>`
    : typeof v === 'boolean' ? (v ? '<true/>' : '<false/>')
    : typeof v === 'object' && v ? `<dict>${Object.entries(v).map(([k, x]) => `<key>${xmlEsc(k)}</key>${val(x)}`).join('')}</dict>`
    : `<string>${xmlEsc(v)}</string>`;
  return '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
    + `<plist version="1.0">${val(obj)}</plist>`;
}

export function parsePlist(xml) {
  const re = /<(\/?)(dict|array|key|string|integer|real|true|false|data|date)(\s*\/)?>/g;
  const stack = [];
  let root, key = null, m, textStart = 0;
  const put = (v) => {
    const top = stack[stack.length - 1];
    if (!top) { root = v; return; }
    if (Array.isArray(top)) top.push(v);
    else { top[key] = v; key = null; }
  };
  const unesc = (s) => s.replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&amp;/g, '&');
  while ((m = re.exec(xml))) {
    const [, close, tag, selfClose] = m;
    if (selfClose) { if (tag === 'true') put(true); else if (tag === 'false') put(false); else if (tag === 'dict') put({}); else if (tag === 'array') put([]); else if (tag === 'string') put(''); continue; }
    if (!close) {
      if (tag === 'dict') { const d = {}; put(d); stack.push(d); }
      else if (tag === 'array') { const a = []; put(a); stack.push(a); }
      else textStart = re.lastIndex;
      continue;
    }
    if (tag === 'dict' || tag === 'array') { stack.pop(); continue; }
    const text = unesc(xml.slice(textStart, m.index));
    if (tag === 'key') key = text;
    else if (tag === 'integer' || tag === 'real') put(Number(text));
    else if (tag === 'data') put(text.replace(/\s+/g, ''));
    else put(text);
  }
  return root;
}

// ---- 프레이밍 ----
function frame(obj, tag) {
  const body = Buffer.from(toPlist(obj), 'utf8');
  const h = Buffer.alloc(16);
  h.writeUInt32LE(16 + body.length, 0);
  h.writeUInt32LE(1, 4); // version
  h.writeUInt32LE(PLIST_MSG, 8);
  h.writeUInt32LE(tag, 12);
  return Buffer.concat([h, body]);
}

/** 소켓에서 usbmux 메시지를 하나씩 꺼낸다. stopAfterOne 이면 첫 메시지 뒤 리스너를 떼고 남은 바이트를 돌려준다 */
function reader(sock, onMsg, stopAfterOne = false) {
  let buf = Buffer.alloc(0);
  const onData = (chunk) => {
    buf = Buffer.concat([buf, chunk]);
    while (buf.length >= 16) {
      const len = buf.readUInt32LE(0);
      if (buf.length < len) return;
      const msg = parsePlist(buf.subarray(16, len).toString('utf8'));
      buf = buf.subarray(len);
      if (stopAfterOne) { sock.off('data', onData); onMsg(msg, buf); return; }
      onMsg(msg);
    }
  };
  sock.on('data', onData);
}

const BASE = { ClientVersionString: 'g2-ppt-notes', ProgName: 'g2-ppt-notes', kLibUSBMuxVersion: 3 };
const swap16 = (p) => ((p & 0xff) << 8) | ((p >> 8) & 0xff);
const RESULT_TEXT = { 1: '잘못된 요청', 2: '기기를 찾을 수 없음', 3: '연결 거부(보조 앱이 실행 중이 아님)', 6: '잘못된 버전' };

/** 특정 기기의 포트로 USB TCP 연결을 연다 */
function connectDevice(deviceId, port) {
  return new Promise((resolve, reject) => {
    const s = openMux();
    s.once('error', reject);
    s.once('connect', () => s.write(frame({ ...BASE, MessageType: 'Connect', DeviceID: deviceId, PortNumber: swap16(port) }, 1)));
    reader(s, (msg, rest) => {
      if (msg?.MessageType === 'Result' && msg.Number === 0) {
        s.off('error', reject);
        s.pause(); // 받는 쪽 리스너를 붙일 때까지 데이터를 잃지 않도록
        if (rest?.length) s.unshift(rest);
        resolve(s);
      } else {
        s.destroy();
        const e = new Error(RESULT_TEXT[msg?.Number] ?? `usbmux 결과 ${msg?.Number}`);
        e.code = msg?.Number;
        reject(e);
      }
    }, true);
  });
}

/**
 * USB 업링크 관리자
 * @param {{ devicePort:number, localPort:number, pool?:number, log:(s:string)=>void }} opt
 */
export function startUsbUplinks({ devicePort, localPort, pool = 2, log, simulator = false }) {
  // simulator: iOS 시뮬레이터의 보조 앱은 Mac 루프백을 그대로 쓰므로 usbmux 대신 127.0.0.1로 바로 연결 (개발용)
  const connect = simulator
    ? (_id, port) => new Promise((resolve, reject) => {
        const s = net.connect(port, '127.0.0.1');
        s.once('error', (e) => reject(Object.assign(new Error('연결 거부(보조 앱이 실행 중이 아님)'), { cause: e })));
        s.once('connect', () => { s.removeAllListeners('error'); s.pause(); resolve(s); });
      })
    : connectDevice;
  const devices = new Map(); // DeviceID → { serial, idle:Set<Socket>, connecting:number, retry:Timeout|null, ok:boolean|undefined }
  let listener = null;
  let stopped = false;

  const fill = (id) => {
    const d = devices.get(id);
    if (!d || stopped || d.retry) return;
    while (d.idle.size + d.connecting < pool) {
      d.connecting++;
      connect(id, devicePort).then((sock) => {
        d.connecting--;
        if (!devices.has(id)) return sock.destroy();
        if (d.ok !== true) { log(`[usb] 보조 앱 연결됨 (${d.serial})`); d.ok = true; }
        d.idle.add(sock);
        sock.setKeepAlive(true, 5000);
        sock.on('error', () => {});
        // 첫 바이트가 오면 = 플러그인이 이 업링크를 사용 → 로컬 서버로 이어 주고, 업링크를 하나 더 연다
        sock.once('data', (first) => {
          d.idle.delete(sock);
          const local = net.connect(localPort, '127.0.0.1');
          local.on('error', () => sock.destroy());
          local.write(first);
          sock.pipe(local);
          local.pipe(sock);
          sock.on('close', () => local.destroy());
          local.on('close', () => sock.destroy());
          fill(id);
        });
        sock.resume();
        sock.on('close', () => {
          if (d.idle.delete(sock)) setTimeout(() => fill(id), 500);
        });
      }).catch((e) => {
        d.connecting--;
        if (d.ok !== false) { log(`[usb] ${d.serial}: 보조 앱(EvenPptBridge)에 연결 안 됨 (${e.message}) — 앱을 열어 두세요. 2초마다 재시도`); d.ok = false; }
        if (!d.retry) d.retry = setTimeout(() => { d.retry = null; fill(id); }, 2000);
      });
    }
  };

  const listen = () => {
    if (stopped) return;
    const s = openMux();
    listener = s;
    s.on('error', (e) => {
      log(`[usb] usbmux 연결 실패: ${e.message}${process.platform === 'win32' ? ' (Apple Devices 앱 또는 iTunes 필요)' : ''}`);
    });
    s.on('close', () => {
      for (const [id, d] of devices) { d.idle.forEach((x) => x.destroy()); if (d.retry) clearTimeout(d.retry); devices.delete(id); }
      if (!stopped) setTimeout(listen, 3000);
    });
    s.on('connect', () => s.write(frame({ ...BASE, MessageType: 'Listen' }, 0)));
    reader(s, (msg) => {
      if (msg?.MessageType === 'Attached') {
        const p = msg.Properties ?? {};
        if (p.ConnectionType && p.ConnectionType !== 'USB') return; // Wi-Fi 동기화 기기는 무시
        const id = msg.DeviceID;
        if (devices.has(id)) return;
        const serial = p.SerialNumber ?? String(id);
        devices.set(id, { serial, idle: new Set(), connecting: 0, retry: null, ok: undefined });
        log(`[usb] iPhone 연결됨 (${serial})`);
        fill(id);
      } else if (msg?.MessageType === 'Detached') {
        const d = devices.get(msg.DeviceID);
        if (!d) return;
        d.idle.forEach((x) => x.destroy());
        if (d.retry) clearTimeout(d.retry);
        devices.delete(msg.DeviceID);
        log(`[usb] iPhone 분리됨 (${d.serial})`);
      } else if (msg?.MessageType === 'Result' && msg.Number !== 0) {
        log(`[usb] usbmux Listen 실패: ${msg.Number}`);
      }
    });
  };
  if (simulator) {
    devices.set('sim', { serial: 'iOS Simulator', idle: new Set(), connecting: 0, retry: null, ok: undefined });
    log('[usb] 시뮬레이터 모드: 127.0.0.1:' + devicePort + ' 로 직접 연결');
    fill('sim');
  } else {
    listen();
  }

  return {
    status: () => [...devices.values()].map((d) => ({ serial: d.serial, idle: d.idle.size })),
    stop: () => { stopped = true; listener?.destroy(); },
  };
}
