// G2 EvenPptNotes — PC 연동 서버
//  - PowerPoint(또는 데모)의 현재 슬라이드/노트를 감시해 WebSocket으로 푸시
//  - 플러그인이 보낸 next/prev/goto 명령으로 PowerPoint를 넘김
//  - plugin/dist 를 정적 서빙 (폰의 Even 앱이 이 주소를 열어 플러그인을 띄움)
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { WebSocketServer } from 'ws';
import qrcode from 'qrcode-terminal';
import { createPowerPointSource } from './powerpoint.mjs';
import { createDemoSource } from './demo.mjs';
import { startUsbUplinks, usbmuxAvailable } from './usbmux.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const flag = (name) => args.includes(`--${name}`);
const opt = (name, def) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 && args[i + 1] ? args[i + 1] : def;
};

const PORT = Number(opt('port', process.env.PORT || 8790));
const HOST = opt('host', '0.0.0.0');
const POLL_MS = Number(opt('poll', 400));
const DIST = path.resolve(__dirname, '../plugin/dist');
const source = flag('demo') ? createDemoSource() : createPowerPointSource();

// ---- 인증 토큰 (최초 실행 시 생성해서 저장) ----
const TOKEN_FILE = path.join(__dirname, '.token');
let TOKEN = process.env.G2PPT_TOKEN;
if (!TOKEN) {
  if (fs.existsSync(TOKEN_FILE)) TOKEN = fs.readFileSync(TOKEN_FILE, 'utf8').trim();
  else {
    TOKEN = crypto.randomBytes(12).toString('base64url');
    fs.writeFileSync(TOKEN_FILE, TOKEN + '\n', { mode: 0o600 });
  }
}
const tokenOk = (t) => {
  if (typeof t !== 'string') return false;
  const a = Buffer.from(t), b = Buffer.from(TOKEN);
  return a.length === b.length && crypto.timingSafeEqual(a, b);
};

// ---- 정적 파일 서빙 ----
const MIME = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8', '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml', '.png': 'image/png', '.ico': 'image/x-icon',
};

const server = http.createServer((req, res) => {
  const url = new URL(req.url, 'http://x');
  if (url.pathname === '/api/health') {
    // 패키지로 설치된 플러그인(다른 origin)도 서버 생존 확인을 할 수 있게 허용
    res.writeHead(200, { 'content-type': 'application/json', 'access-control-allow-origin': '*', 'cache-control': 'no-store' });
    return res.end(JSON.stringify({ ok: true, source: source.name, clients: wss.clients.size, usb: usb?.status() ?? null }));
  }
  let rel = decodeURIComponent(url.pathname);
  if (rel.endsWith('/')) rel += 'index.html';
  const file = path.resolve(DIST, '.' + rel);
  if (!file.startsWith(DIST + path.sep)) { res.writeHead(403); return res.end(); }
  fs.readFile(file, (err, data) => {
    if (err) {
      res.writeHead(404, { 'content-type': 'text/plain; charset=utf-8' });
      return res.end(fs.existsSync(DIST) ? 'not found' : 'plugin/dist 가 없습니다. plugin 폴더에서 npm run build 를 먼저 실행하세요.');
    }
    res.writeHead(200, { 'content-type': MIME[path.extname(file)] || 'application/octet-stream', 'cache-control': 'no-cache' });
    res.end(data);
  });
});

// ---- WebSocket ----
const wss = new WebSocketServer({ noServer: true });
server.on('upgrade', (req, socket, head) => {
  const url = new URL(req.url, 'http://x');
  if (url.pathname !== '/ws' || !tokenOk(url.searchParams.get('token'))) {
    socket.write('HTTP/1.1 401 Unauthorized\r\n\r\n');
    return socket.destroy();
  }
  wss.handleUpgrade(req, socket, head, (ws) => wss.emit('connection', ws, req));
});

let state = { type: 'state', source: source.name, status: 'starting', seq: 0 };
const send = (ws, msg) => ws.readyState === 1 && ws.send(JSON.stringify(msg));
const broadcast = (msg) => wss.clients.forEach((c) => send(c, msg));

wss.on('connection', (ws, req) => {
  const who = req.socket.remoteAddress;
  console.log(`[ws] 연결됨 ${who} (총 ${wss.clients.size})`);
  send(ws, state);
  ws.isAlive = true;
  ws.on('pong', () => (ws.isAlive = true));
  ws.on('message', async (raw) => {
    let msg;
    try { msg = JSON.parse(raw); } catch { return; }
    if (msg.type === 'ping') return send(ws, { type: 'pong', t: msg.t });
    if (msg.type !== 'cmd') return;
    console.log(`[cmd] ${msg.action}${msg.slide ? ' ' + msg.slide : ''} (from ${msg.via || '?'})`);
    try {
      await source.command(msg.action, msg.slide);
      send(ws, { type: 'ack', id: msg.id, ok: true });
      setTimeout(poll, 60); // 바로 새 상태 반영
    } catch (e) {
      send(ws, { type: 'ack', id: msg.id, ok: false, error: e.message });
    }
  });
  ws.on('close', () => console.log(`[ws] 끊김 ${who} (총 ${wss.clients.size})`));
});

// 끊긴 연결 정리
setInterval(() => {
  wss.clients.forEach((ws) => {
    if (!ws.isAlive) return ws.terminate();
    ws.isAlive = false;
    ws.ping();
  });
}, 15000);

// ---- PowerPoint 감시 ----
let lastKey = '';
async function poll() {
  const r = await source.read();
  if (!r) return; // 이전 읽기가 진행 중
  const key = JSON.stringify(r);
  if (key === lastKey) return;
  lastKey = key;
  state = { type: 'state', source: source.name, ...r, seq: state.seq + 1 };
  if (r.status === 'ok') console.log(`[ppt] 슬라이드 ${r.slide}/${r.total}${r.inShow ? ' (쇼)' : ''} · 노트 ${r.notes.length}자`);
  else console.log(`[ppt] 상태: ${r.status}${r.error ? ' — ' + r.error : ''}`);
  broadcast(state);
}
setInterval(poll, POLL_MS);
poll();

// ---- USB (폰의 EvenPptBridge 보조 앱) ----
const BRIDGE_PORT = 8791;
let usb = null;

// ---- 시작 안내 ----
function tailscaleInfo() {
  try {
    const j = JSON.parse(execFileSync('tailscale', ['status', '--json'], { encoding: 'utf8', timeout: 3000 }));
    return { ip: j.Self?.TailscaleIPs?.find((x) => x.includes('.')), dns: j.Self?.DNSName?.replace(/\.$/, '') };
  } catch { return {}; }
}

server.listen(PORT, HOST, () => {
  const ts = tailscaleInfo();
  const host = ts.ip || 'localhost';
  const url = `http://${host}:${PORT}/?token=${TOKEN}`;
  console.log('\n══════════════════════════════════════════════');
  console.log(` G2 EvenPptNotes 서버 실행 중  (소스: ${source.name})`);
  console.log('══════════════════════════════════════════════');
  console.log(` 로컬 확인:  http://localhost:${PORT}/?token=${TOKEN}`);
  if (ts.ip) console.log(` Tailscale:  ${url}`);
  if (ts.dns) console.log(` HTTPS 사용: tailscale serve --bg ${PORT}  →  https://${ts.dns}/?token=${TOKEN}`);
  if (!flag('no-usb') && (usbmuxAvailable() || flag('usb-sim'))) {
    usb = startUsbUplinks({ devicePort: BRIDGE_PORT, localPort: PORT, log: (s) => console.log(s), simulator: flag('usb-sim') });
    console.log(` USB 모드:   폰에서 EvenPptBridge 앱을 열고, 플러그인 서버 주소를 http://127.0.0.1:${BRIDGE_PORT - 1} 로`);
    console.log(` 토큰:       ${TOKEN}`);
  }
  console.log('\n Even 앱에서 아래 QR을 스캔하세요:\n');
  qrcode.generate(url, { small: true });
});
