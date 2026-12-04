import './style.css';
import { paginate, textUnits } from './paginate';
import { Connection, type ConnStatus, type DeckState } from './connection';
import { Glasses, inEvenApp, type GlassAction, type InputSource } from './glasses';
import { MonitorLink, MONITOR_URL, type MonCmd, type MonState } from './monitor';
import { GoogleSlides, GoogleError, type DriveFile, type GDeck } from './google';
import { readPptx, blobSource } from './pptx';
import { PdfSlides } from './pdf';
import { idbGet, idbPut, idbDel } from './store';

// ---------- 설정 (URL 쿼리 → localStorage 순으로 읽음) ----------
const qs = new URLSearchParams(location.search);
function setting(key: string, def: string): string {
  const v = qs.get(key);
  if (v !== null) { localStorage.setItem('g2ppt.' + key, v); return v; }
  return localStorage.getItem('g2ppt.' + key) ?? def;
}
const save = (key: string, v: string) => localStorage.setItem('g2ppt.' + key, v);

// 실행 모드
//  pc         : PC 서버(PowerPoint · Tailscale · USB 보조 앱)
//  gs-notes   : Google Slides 노트만 안경에 (발표 화면은 다른 PC 등에서 따로 넘김)
//  gs-present : Google Slides 슬라이드를 이 폰 화면에 띄우고(미러링) 노트와 함께 넘김
//  file       : 폰에 받아 둔 .pptx(노트)·.pdf(슬라이드 화면)를 앱에서 바로 연다 (인터넷 불필요)
type Mode = 'pc' | 'gs-notes' | 'gs-present' | 'file';
const MODES: Mode[] = ['pc', 'gs-notes', 'gs-present', 'file'];
// 서버가 띄운 QR(…/?token=)로 열린 경우 → 페이지를 준 그 서버가 곧 연결 대상, 모드는 PC
if (qs.has('token') && !qs.has('server') && location.protocol.startsWith('http')) {
  save('server', location.origin);
  save('mode', 'pc');
}
const storedMode = setting('mode', 'file') as Mode; // 기본은 폰의 파일
const MODE: Mode = MODES.includes(storedMode) ? storedMode : 'file';
// PC 연결 · Google Slides 는 베타 기능: "베타 기능 사용"을 켜야 모드 목록에 보인다 (이미 쓰고 있으면 자동으로 켜짐)
const BETA = setting('beta', '') === 'on' || MODE !== 'file';
const isGoogle = MODE === 'gs-notes' || MODE === 'gs-present';
const isFile = MODE === 'file';
const isLocal = MODE !== 'pc'; // 슬라이드 목록을 앱이 들고 직접 넘기는 모드 (Google·파일)

// PC 모드 설정. 패키지(.ehpk)로 설치한 경우 app.json whitelist에 있어야 접속 가능
// 기본 PC 서버 주소: plugin/.env.local 의 VITE_FALLBACK_SERVER (커밋 안 함), 없으면 USB 보조 앱 주소
const FALLBACK_SERVER: string = (import.meta as any).env?.VITE_FALLBACK_SERVER || 'http://127.0.0.1:8790';
const SERVER = setting('server', FALLBACK_SERVER).replace(/\/$/, '');
const TOKEN = setting('token', '');
// USB 보조 앱(EvenPptBridge)이 폰 안에서 여는 주소. 저장된 서버로 안 되면 자동으로 이쪽도 시도한다
const USB_SERVER = 'http://127.0.0.1:8790';
const servers = [...new Set([SERVER, USB_SERVER])];
const toWs = (s: string) => s.replace(/^http/, 'ws') + '/ws?token=' + encodeURIComponent(TOKEN);

// Google Slides 모드 설정
const gs = new GoogleSlides(setting('gsUrl', '').trim(), setting('gsKey', '').trim(), setting('gsPres', '').trim());

let CPL = Number(setting('cpl', '58')); // 한 줄 칸 수 (영문 1칸, 한글 2칸)
let LINES = Number(setting('lines', '8')); // 페이지당 줄 수

// ---------- 상태 ----------
let deck: DeckState | null = null; // PC 모드에서 서버가 보내 준 상태
let conn: ConnStatus = 'connecting';
let gdeck: GDeck | null = null; // Google·파일 모드에서 불러온 슬라이드 목록
let gidx = 0; // gdeck.slides 안의 현재 위치(0부터)
let gStatus: ConnStatus = 'connecting';
let gError = '';
let pages: string[] = [''];
let page = 0;
let lastSlideKey = '';
let glasses: Glasses | null = null;
let presenting = false; // 발표 화면이 떠 있는지
let monitor: MonitorLink | null = null; // 외장 모니터 앱(EvenPptBridge) 연결
let pdfDoc: PdfSlides | null = null; // 파일 모드: 슬라이드 화면용 PDF
const fileNames = { pptx: '', pdf: '' };
const log: string[] = [];

/** 모드와 관계없이 지금 보여 줄 슬라이드 정보 */
function current(): { ok: boolean; slide: number; total: number; title: string; notes: string; inShow: boolean } | null {
  if (!isLocal) {
    if (deck?.status !== 'ok') return null;
    return { ok: true, slide: deck.slide!, total: deck.total!, title: deck.title ?? '', notes: deck.notes ?? '', inShow: !!deck.inShow };
  }
  const s = gdeck?.slides[gidx];
  if (!s) return null;
  return { ok: true, slide: s.index, total: gdeck!.slides.length, title: s.title, notes: s.notes, inShow: presenting };
}
const linkStatus = (): ConnStatus => (isLocal ? gStatus : conn);

// ---------- 안경에 보낼 텍스트 ----------
function statusMessage(): string | null {
  if (isFile) {
    if (gStatus === 'connecting') return '파일 여는 중...';
    if (!gdeck) return gError ? '파일을 열지 못했습니다\n' + gError : '폰 앱에서 [파일 열기]로\n.pptx 또는 .pdf를 열어 주세요';
    if (!gdeck.slides.length) return '슬라이드가 없습니다';
    return null;
  }
  if (isGoogle) {
    if (!gs.configured) return 'Google Slides 설정이 필요합니다\n폰 앱 설정에서 입력하세요';
    if (gStatus === 'unauthorized') return 'Google Slides 웹 앱 KEY가\n맞지 않습니다';
    if (gStatus === 'offline') return 'Google Slides 불러오기 실패\n' + gError;
    if (!gdeck) return 'Google Slides 불러오는 중...\n큰 .pptx는 처음에 20초 이상 걸릴 수 있습니다';
    if (!gdeck.slides.length) return '슬라이드가 없습니다';
    return null;
  }
  if (conn === 'unauthorized') return 'PC 서버 인증 실패\n폰 앱 설정에서 토큰을 확인하세요';
  if (!deck) return conn === 'online' ? '불러오는 중...' : 'PC 서버 연결 중...';
  switch (deck.status) {
    case 'ok': return null;
    case 'no-app': return 'PowerPoint가 실행되어 있지 않습니다';
    case 'no-presentation': return '열린 프레젠테이션이 없습니다';
    case 'no-slide': return '슬라이드를 선택해 주세요';
    case 'starting': return '불러오는 중...';
    default: return 'PowerPoint 읽기 오류';
  }
}

/** 화면 폭(칸 수)에 맞게 자르기 */
function fitUnits(s: string, max: number): string {
  if (max <= 1) return '';
  if (textUnits(s) <= max) return s;
  let out = '';
  for (const ch of s) {
    if (textUnits(out + ch) > max - 1) break;
    out += ch;
  }
  return out + '…';
}

function glassText(): { header: string; body: string } {
  const offline = !isLocal && conn !== 'online' ? '  ! 연결끊김' : '';
  const msg = statusMessage();
  const cur = current();
  if (msg || !cur) return { header: 'EvenPptNotes' + offline, body: msg ?? '' };
  const pg = pages.length > 1 ? `   노트 ${page + 1}/${pages.length}` : '';
  const head = `${cur.slide}/${cur.total}`;
  // Google 모드: 발표 화면과 따로 넘기므로(A) 제목을 같이 보여 줘서 어긋났는지 바로 알 수 있게
  const title = isLocal && cur.title ? '  ' + fitUnits(cur.title, CPL - textUnits(head + pg + offline) - 2) : '';
  return { header: head + title + pg + offline, body: pages[page] || '(노트 없음)' };
}

function repaginate() {
  pages = paginate(current()?.notes ?? '', CPL, LINES);
  page = Math.min(page, pages.length - 1);
}

function slideChanged() {
  const cur = current();
  const key = `${MODE}:${cur?.slide ?? '-'}:${statusMessage() ?? ''}`;
  if (key !== lastSlideKey) { lastSlideKey = key; page = 0; }
  repaginate();
  render();
  if (presenting) void showStageSlide();
}

// ---------- 동작 ----------
function addLog(s: string) {
  const t = new Date().toLocaleTimeString('ko-KR', { hour12: false });
  log.unshift(`${t}  ${s}`);
  log.length = Math.min(log.length, 30);
}

/** 숨김 처리된 슬라이드는 건너뛰고 이동 */
function googleStep(dir: 1 | -1): boolean {
  if (!gdeck) return false;
  for (let i = gidx + dir; i >= 0 && i < gdeck.slides.length; i += dir) {
    if (!gdeck.slides[i].skipped) { gidx = i; return true; }
  }
  return false;
}

function command(action: 'next' | 'prev', via: string) {
  const label = action === 'next' ? '다음' : '이전';
  if (isLocal) {
    const moved = googleStep(action === 'next' ? 1 : -1);
    addLog(`${label} 슬라이드 ← ${via}${moved ? '' : ' (더 이상 없음)'}`);
    slideChanged();
    return;
  }
  const ok = connection?.command(action, via) ?? false;
  addLog(`${label} 슬라이드 ← ${via}${ok ? '' : ' (전송 실패: 오프라인)'}`);
  render();
}

/** 슬라이드 번호(발표 파일의 원래 번호)로 바로 이동. 숨긴 슬라이드면 그 뒤(없으면 앞)의 보이는 슬라이드로 */
function gotoSlide(n: number, via: string) {
  if (!isLocal || !gdeck?.slides.length) return;
  const slides = gdeck.slides;
  let i = slides.findIndex((s) => s.index === n);
  if (i < 0) i = n < slides[0].index ? 0 : slides.length - 1;
  if (slides[i].skipped) {
    let j = slides.findIndex((s, k) => k > i && !s.skipped);
    if (j < 0) for (let k = i - 1; k >= 0; k--) if (!slides[k].skipped) { j = k; break; }
    if (j >= 0) i = j;
  }
  gidx = i;
  addLog(`${slides[i].index}번 슬라이드로 이동 ← ${via}`);
  slideChanged();
}

function turnPage(delta: number) {
  const np = Math.max(0, Math.min(pages.length - 1, page + delta));
  if (np !== page) { page = np; render(); }
}

function onGlass(action: GlassAction, src: InputSource) {
  const via = src === 'ring' ? 'R1 링' : src === 'unknown' ? '안경/링' : '안경 터치패드';
  switch (action) {
    case 'tap': return command('next', via);
    case 'longpress': return command('prev', via);
    case 'scrollDown': addLog(`노트 다음 페이지 ← ${via}`); return turnPage(+1);
    case 'scrollUp': addLog(`노트 이전 페이지 ← ${via}`); return turnPage(-1);
    case 'doubletap': addLog('종료 확인창 표시'); void glasses?.exitDialog(); return;
    case 'foreground': addLog('앱 다시 활성화'); connection?.kick(); void glasses?.rebuild(); return;
    case 'background': addLog('앱 백그라운드'); return;
    case 'exit': addLog('앱 종료'); return;
  }
}

// ---------- 폰 키보드 / 블루투스 프레젠터 ----------
// 프레젠터는 보통 PageDown/PageUp 또는 방향키를 보낸다. B/./F5 등은 기록만 한다.
const NEXT_KEYS = new Set(['PageDown', 'ArrowRight', 'ArrowDown', ' ', 'Enter', 'n', 'N']);
const PREV_KEYS = new Set(['PageUp', 'ArrowLeft', 'ArrowUp', 'Backspace', 'p', 'P']);
let lastKey = '-';
document.addEventListener('keydown', (e) => {
  const target = e.target as HTMLElement | null;
  if (target && /^(INPUT|TEXTAREA|SELECT)$/.test(target.tagName)) return;
  lastKey = e.key === ' ' ? 'Space' : e.key;
  if (NEXT_KEYS.has(e.key)) { e.preventDefault(); command('next', `폰 키(${lastKey})`); }
  else if (PREV_KEYS.has(e.key)) { e.preventDefault(); command('prev', `폰 키(${lastKey})`); }
  else if (e.key === 'Escape' && presenting) { exitPresent(); }
  else { addLog(`키 입력(무시): ${lastKey}`); render(); }
});

// ---------- 폰 화면 ----------
const app = document.getElementById('app')!;
const CONN_LABEL: Record<ConnStatus, string> = {
  connecting: '연결 중', online: '연결됨', offline: '끊김 · 재연결 중', unauthorized: '인증 실패',
};
const G_LABEL: Record<ConnStatus, string> = {
  connecting: '불러오는 중', online: '불러옴', offline: '불러오기 실패', unauthorized: 'KEY 오류',
};
const MODE_LABEL: Record<Mode, string> = {
  pc: 'PC 연결', 'gs-notes': 'Google · 노트만', 'gs-present': 'Google · 발표 화면', file: '폰의 파일',
};

app.innerHTML = `
  <header class="top">
    <h1>EvenPptNotes</h1>
    <div class="pills">
      <span id="pc" class="pill"></span><span id="gl" class="pill"></span>
      <button id="openFile" class="gear" aria-label="파일 열기">📂</button>
      <button id="gear" class="gear" aria-label="설정">⚙︎</button>
    </div>
    <input id="fileIn" type="file" multiple hidden
      accept=".pptx,.pdf,application/pdf,application/vnd.openxmlformats-officedocument.presentationml.presentation">
  </header>
  <section class="card setup" id="settings" hidden>
    <div class="label">모드</div>
    <div class="modes" role="radiogroup">
      <label><input type="radio" name="mode" value="file"> 폰의 파일 <small>받아 둔 .pptx(노트) · .pdf(슬라이드 화면)를 바로 열기, 인터넷 불필요</small></label>
      <label class="beta-mode"><input type="radio" name="mode" value="pc"> PC 연결 <small>PowerPoint · Tailscale · USB</small></label>
      <label class="beta-mode"><input type="radio" name="mode" value="gs-notes"> Google Slides · 노트만 <small>발표 화면은 다른 PC에서 따로 넘김</small></label>
      <label class="beta-mode"><input type="radio" name="mode" value="gs-present"> Google Slides · 발표 화면 <small>이 폰에 슬라이드를 띄워 미러링</small></label>
    </div>
    <label class="beta-toggle"><input type="checkbox" id="beta"> 베타 기능 사용 <small>PC 연결(PowerPoint · USB) · Google Slides 모드 표시</small></label>

    <div id="fileSet">
      <div class="label" style="margin-top:14px">폰의 파일</div>
      <p class="muted">📂 버튼을 누르고 iPhone 파일 앱에서 고르세요. <b>.pptx</b>는 노트를, <b>.pdf</b>는 발표 화면을 맡습니다. 같은 발표의 두 파일을 함께 골라도 됩니다.</p>
      <div id="fileInfo" class="mono muted"></div>
      <label class="beta-toggle"><input type="checkbox" id="autoBridge"> 파일을 열면 EvenPptBridge 앱 자동으로 띄우기 <small>외장 모니터 · Apple Watch 리모컨용. Bridge가 설치돼 있어야 합니다</small></label>
      <button id="clearFiles" class="ghost">열어 둔 파일 지우기</button>
    </div>

    <div id="pcSet">
      <div class="label" style="margin-top:14px">PC 서버 연결</div>
      <label class="col">서버 주소 <input id="srv" type="url" inputmode="url" autocapitalize="off" autocorrect="off" spellcheck="false" placeholder="http://100.x.x.x:8790"></label>
      <label class="col">토큰 <input id="tok" type="text" autocapitalize="off" autocorrect="off" spellcheck="false" placeholder="서버 터미널에 표시된 token= 뒤의 값"></label>
      <button id="usb" class="ghost">USB 보조 앱(EvenPptBridge) 주소 넣기</button>
      <p class="muted">Mac 터미널의 <span class="mono">Tailscale: http://…:8790/?token=…</span> 줄을 보고 입력하세요. 토큰 칸에 그 줄의 주소 전체를 붙여 넣어도 됩니다.</p>
    </div>

    <div id="gsSet">
      <div class="label" style="margin-top:14px">Google Slides</div>
      <label class="col">Apps Script 웹 앱 URL <input id="gsUrl" type="url" inputmode="url" autocapitalize="off" autocorrect="off" spellcheck="false" placeholder="https://script.google.com/macros/s/…/exec"></label>
      <label class="col">KEY <input id="gsKey" type="text" autocapitalize="off" autocorrect="off" spellcheck="false" placeholder="스크립트 속성에 넣은 KEY"></label>
      <label class="col">프레젠테이션 링크 <input id="gsPres" type="url" inputmode="url" autocapitalize="off" autocorrect="off" spellcheck="false" placeholder="https://docs.google.com/presentation/d/…"></label>
      <button id="pickDrive" class="ghost">📁 Drive에서 고르기</button>
      <p class="muted">링크를 붙여 넣는 대신 <b>📁 Drive에서 고르기</b>로 내 Drive의 Google Slides · .pptx 파일을 바로 고를 수 있습니다.</p>
    </div>

    <button id="save" class="primary" style="margin-top:12px">저장하고 적용</button>

    <div class="label" style="margin-top:16px">안경 글자 배치</div>
    <label>한 줄 칸 수 <input id="cpl" type="number" min="10" max="80"></label>
    <label>페이지당 줄 수 <input id="lines" type="number" min="1" max="12"></label>
    <p class="muted">안경에서 글자가 잘리거나 넘치면 값을 줄이세요. (영문 1칸 · 한글 2칸)</p>
  </section>
  <section class="card">
    <div class="row"><b id="slide">-</b><span id="title" class="muted"></span></div>
    <div class="nav">
      <button id="prev">◀ 이전</button>
      <button id="next" class="primary">다음 ▶</button>
    </div>
    <div class="nav small" id="gsTools">
      <button id="drive2">📁 Drive</button>
      <button id="reload">노트 다시 불러오기</button>
      <button id="openFile2">📂 파일 열기</button>
      <button id="bridgeBtn">📺 EvenPptBridge</button>
      <button id="present" class="primary">▶ 발표 시작</button>
    </div>
  </section>
  <section class="card">
    <div class="label">안경 화면 미리보기</div>
    <div class="hud"><div id="hud-h" class="hud-h"></div><div id="hud-b" class="hud-b"></div></div>
    <div class="nav small">
      <button id="pup">▲ 노트 이전</button>
      <button id="pdn">노트 다음 ▼</button>
    </div>
  </section>
  <section class="card">
    <div class="label">전체 노트</div>
    <pre id="notes" class="notes"></pre>
  </section>
  <section class="card" id="keys">
    <div class="label">폰에 연결한 프레젠터 테스트 <span class="muted">(실험적)</span></div>
    <p class="muted">이 화면을 열어 둔 상태에서 프레젠터 버튼을 눌러 보세요. 아래에 키가 찍히면 동작하는 것입니다.</p>
    <div class="row"><span>마지막 키</span><b id="lastkey">-</b></div>
    <button id="focus">키 입력 받기 (탭해서 포커스)</button>
  </section>
  <section class="card">
    <div class="label">입력 기록</div>
    <pre id="log" class="log"></pre>
  </section>
  <section class="card help">
    <div class="label">조작법</div>
    <ul>
      <li>탭: 다음 슬라이드 · 길게 누르기: 이전 슬라이드</li>
      <li>위/아래 스와이프: 노트 페이지 넘기기</li>
      <li>더블탭: 앱 종료</li>
      <li id="helpMode"></li>
    </ul>
  </section>
  <div id="drive" class="sheet" hidden>
    <div class="sheet-top"><b>Drive에서 고르기</b><button id="driveClose" class="gear" aria-label="닫기">✕</button></div>
    <input id="driveQ" type="search" placeholder="파일 이름 검색" autocapitalize="off" autocorrect="off" spellcheck="false">
    <div id="driveMsg" class="muted"></div>
    <div id="driveList" class="drive-list"></div>
  </div>
  <div id="stage" class="stage" hidden>
    <div id="stageInner" class="stage-inner">
      <img id="stageImg" alt="">
      <div class="zone zl" id="zPrev"></div><div class="zone zm" id="zMid"></div><div class="zone zr" id="zNext"></div>
      <div id="stageMsg" class="stage-msg"></div>
      <div class="stage-tools ui">
        <button id="sRot">⟳ 가로</button>
        <button id="sHide">버튼 숨기기</button>
        <button id="stageClose" aria-label="발표 끝내기">✕ 끝내기</button>
      </div>
      <div class="stage-bar ui">
        <button id="sPrev" aria-label="이전 슬라이드">◀</button>
        <button id="sNup" aria-label="노트 이전 페이지">▲ 노트</button>
        <span id="sInfo"></span>
        <button id="sNdn" aria-label="노트 다음 페이지">노트 ▼</button>
        <button id="sNext" aria-label="다음 슬라이드">▶</button>
      </div>
    </div>
  </div>
`;
const $ = (id: string) => document.getElementById(id)!;
$('prev').onclick = () => command('prev', '폰 버튼');
$('next').onclick = () => command('next', '폰 버튼');
$('pup').onclick = () => turnPage(-1);
$('pdn').onclick = () => turnPage(+1);
$('focus').onclick = () => { app.focus(); addLog('키 입력 대기 중'); render(); };
$('reload').onclick = () => void loadGoogle();
$('present').onclick = () => enterPresent();
$('helpMode').textContent =
  MODE === 'pc' ? 'PC에 연결한 프레젠터로 넘기면 안경이 자동으로 따라갑니다'
  : MODE === 'gs-notes' ? '발표 화면(다른 PC)과 안경은 따로 넘어갑니다. 안경 위쪽의 제목으로 맞는지 확인하세요'
  : MODE === 'file' ? '.pdf도 열었다면 "발표 시작"으로 폰 화면에 슬라이드를 띄울 수 있습니다(왼쪽 탭: 이전 · 오른쪽 탭: 다음). .pptx만 열면 노트만 넘깁니다'
  : '"발표 시작"을 누르고 폰 화면을 미러링하세요. 화면 왼쪽 탭: 이전 · 오른쪽 탭: 다음';

const cplIn = $('cpl') as HTMLInputElement, linesIn = $('lines') as HTMLInputElement;
cplIn.value = String(CPL); linesIn.value = String(LINES);
const onSetting = () => {
  CPL = Math.max(10, Number(cplIn.value) || 58); LINES = Math.max(1, Number(linesIn.value) || 8);
  save('cpl', String(CPL)); save('lines', String(LINES));
  repaginate(); render();
};
cplIn.onchange = onSetting; linesIn.onchange = onSetting;

// 설정 카드: 설정이 비었거나 인증에 실패하면 자동으로 맨 위에 펼침, 그 외엔 ⚙︎ 버튼으로 열고 닫음
let settingsPinned: boolean | null = null;
$('gear').onclick = () => {
  settingsPinned = $('settings').hidden;
  render();
  if (settingsPinned) app.scrollTo({ top: 0, behavior: 'smooth' });
};

const radios = [...document.querySelectorAll<HTMLInputElement>('input[name=mode]')];
const betaIn = $('beta') as HTMLInputElement;
const showModeFields = () => {
  const beta = betaIn.checked;
  document.querySelectorAll<HTMLElement>('.beta-mode').forEach((el) => { el.hidden = !beta; });
  if (!beta && radios.find((r) => r.checked)?.value !== 'file') radios.forEach((r) => { r.checked = r.value === 'file'; });
  const m = radios.find((r) => r.checked)?.value ?? 'file';
  $('pcSet').hidden = m !== 'pc';
  $('gsSet').hidden = !m.startsWith('gs');
  $('fileSet').hidden = m !== 'file';
};
radios.forEach((r) => { r.checked = r.value === MODE; r.onchange = showModeFields; });
betaIn.checked = BETA;
betaIn.onchange = () => { save('beta', betaIn.checked ? 'on' : ''); showModeFields(); };
showModeFields();

const field = (id: string) => $(id) as HTMLInputElement;
field('srv').value = SERVER; field('tok').value = TOKEN;
field('gsUrl').value = gs.scriptUrl; field('gsKey').value = gs.key; field('gsPres').value = gs.presentation;
$('usb').onclick = () => { field('srv').value = USB_SERVER; field('tok').focus(); };
$('save').onclick = () => {
  const mode = (radios.find((r) => r.checked)?.value ?? 'file') as Mode;
  if (mode === 'pc') {
    let srv = field('srv').value.trim().replace(/\/+$/, '');
    if (srv && !/^https?:\/\//.test(srv)) srv = 'http://' + srv;
    // 붙여넣은 값이 "…?token=xxx" 형태의 전체 주소면 토큰만 뽑아 쓴다
    const tok = field('tok').value.trim().replace(/^.*[?&]token=/, '').replace(/&.*$/, '');
    if (!srv || !tok) { addLog('서버 주소와 토큰을 모두 입력하세요'); render(); return; }
    try { new URL(srv); } catch { addLog('서버 주소 형식이 올바르지 않습니다'); render(); return; }
    save('server', srv); save('token', tok);
  } else if (mode !== 'file') {
    const url = field('gsUrl').value.trim(), key = field('gsKey').value.trim(), pres = field('gsPres').value.trim();
    if (!url || !key || !pres) { addLog('웹 앱 URL, KEY, 프레젠테이션 링크를 모두 입력하세요'); render(); return; }
    try { new URL(url); } catch { addLog('웹 앱 URL 형식이 올바르지 않습니다'); render(); return; }
    save('gsUrl', url); save('gsKey', key); save('gsPres', pres);
  }
  save('mode', mode);
  // 주소창의 쿼리가 저장값을 덮어쓰지 않도록 쿼리 없이 다시 연다
  location.replace(location.pathname);
};

function render() {
  const { header, body } = glassText();
  glasses?.show(header, body);
  monitorShow();

  const st = linkStatus();
  const pc = $('pc');
  pc.textContent = isFile ? (gdeck ? '파일 열림' : st === 'connecting' ? '파일 여는 중' : '파일 없음')
    : isGoogle ? 'Google ' + (gFromSaved && st === 'online' ? '저장본' : G_LABEL[st]) : 'PC ' + CONN_LABEL[st];
  pc.className = 'pill ' + (isFile ? (gdeck ? 'ok' : 'warn') : st === 'online' ? 'ok' : st === 'unauthorized' || (isGoogle && st === 'offline') ? 'bad' : 'warn');
  const gl = $('gl');
  gl.textContent = glasses ? '안경 연결됨' : inEvenApp() ? '안경 연결 중' : '브라우저 미리보기';
  gl.className = 'pill ' + (glasses ? 'ok' : 'warn');

  const cur = current();
  const show = cur?.inShow && !isLocal ? ' · 쇼 진행 중' : '';
  $('slide').textContent = cur ? `슬라이드 ${cur.slide} / ${cur.total}${show}` : (statusMessage() ?? '-');
  $('title').textContent = cur ? (isLocal ? cur.title || (gdeck?.name ?? '') : cur.title) : MODE_LABEL[MODE];
  $('hud-h').textContent = header;
  const cs = current();
  $('sInfo').textContent = cs ? `${cs.slide}/${cs.total}` + (pages.length > 1 ? ` · 노트 ${page + 1}/${pages.length}` : '') : '';
  ($('sNup') as HTMLButtonElement).disabled = page <= 0;
  ($('sNdn') as HTMLButtonElement).disabled = page >= pages.length - 1;
  $('hud-b').textContent = body;
  $('notes').textContent = cur ? (cur.notes || '(노트 없음)') : '';
  $('lastkey').textContent = lastKey;
  $('log').textContent = log.join('\n');
  $('gsTools').hidden = !isLocal;
  $('reload').hidden = !isGoogle;
  $('drive2').hidden = !isGoogle;
  $('openFile2').hidden = !isFile;
  $('bridgeBtn').hidden = !isFile;
  $('present').hidden = !(MODE === 'gs-present' || (isFile && pdfDoc));
  $('fileInfo').textContent = fileNames.pptx || fileNames.pdf
    ? `노트: ${fileNames.pptx || '없음'}\n화면: ${fileNames.pdf ? `${fileNames.pdf} (${pdfDoc?.pageCount ?? '?'}쪽)` : '없음'}`
    : '열어 둔 파일이 없습니다';

  const needSetup = isFile ? false : isGoogle ? !gs.configured || st === 'unauthorized' : !TOKEN || st === 'unauthorized';
  $('settings').hidden = !(settingsPinned ?? needSetup);
}

// ---------- Drive에서 고르기 (링크 복사 없이) ----------
const driveSheet = $('drive'), driveList = $('driveList'), driveMsg = $('driveMsg'), driveQ = $('driveQ') as HTMLInputElement;
let driveSeq = 0;
let driveTimer: ReturnType<typeof setTimeout> | undefined;
// 설정 칸에 입력만 하고 아직 저장하지 않은 값으로도 바로 고를 수 있게
const driveClient = () => new GoogleSlides(field('gsUrl').value.trim(), field('gsKey').value.trim(), '');

function openDrive() {
  const c = driveClient();
  if (!c.scriptUrl || !c.key) {
    settingsPinned = true;
    radios.forEach((r) => { if (!r.checked && r.value === 'gs-notes' && !isGoogle) r.checked = true; });
    showModeFields();
    addLog('Drive에서 고르려면 먼저 Apps Script 웹 앱 URL과 KEY를 입력하세요');
    render();
    field(c.scriptUrl ? 'gsKey' : 'gsUrl').focus();
    return;
  }
  driveSheet.hidden = false;
  void searchDrive();
}
function closeDrive() { driveSheet.hidden = true; driveSeq++; }

const fmtDate = (iso: string) => {
  const d = new Date(iso);
  return isNaN(+d) ? '' : `${d.getFullYear()}. ${d.getMonth() + 1}. ${d.getDate()}.`;
};
const fmtSize = (n: number) => (n >= 1048576 ? (n / 1048576).toFixed(1) + 'MB' : n ? Math.max(1, Math.round(n / 1024)) + 'KB' : '');

async function searchDrive() {
  const seq = ++driveSeq;
  driveMsg.textContent = '불러오는 중…';
  try {
    const files = await driveClient().listFiles(driveQ.value.trim());
    if (seq !== driveSeq) return;
    driveMsg.textContent = files.length ? '' : driveQ.value.trim() ? '검색 결과가 없습니다' : 'Drive에 프레젠테이션이 없습니다';
    const presentMode = (radios.find((r) => r.checked)?.value ?? MODE) === 'gs-present';
    driveList.replaceChildren(...files.map((f) => {
      const b = document.createElement('button');
      b.className = 'drive-item' + (f.id === gs.presentation ? ' current' : '');
      const name = document.createElement('div');
      name.className = 'drive-name';
      name.textContent = (f.format === 'pptx' ? '🟧 ' : '🟨 ') + f.name;
      const sub = document.createElement('div');
      sub.className = 'muted';
      sub.textContent = [f.format === 'pptx' ? 'PowerPoint' : 'Google Slides', fmtDate(f.modified), f.format === 'pptx' ? fmtSize(f.size) : '',
        f.format === 'pptx' && presentMode ? '노트만 (발표 화면은 .pdf로)' : ''].filter(Boolean).join(' · ');
      b.append(name, sub);
      b.onclick = () => pickDrive(f);
      return b;
    }));
  } catch (e) {
    if (seq !== driveSeq) return;
    driveList.replaceChildren();
    driveMsg.textContent = '목록을 불러오지 못했습니다: ' + (e as Error).message;
  }
}

function pickDrive(f: DriveFile) {
  const url = field('gsUrl').value.trim(), key = field('gsKey').value.trim();
  try { new URL(url); } catch { driveMsg.textContent = '웹 앱 URL 형식이 올바르지 않습니다'; return; }
  const checked = radios.find((r) => r.checked)?.value as Mode | undefined;
  let mode: Mode = checked?.startsWith('gs') ? checked : isGoogle ? MODE : 'gs-notes';
  // .pptx는 Google이 슬라이드 이미지를 만들지 못해서 노트만 (발표 화면은 폰의 파일 모드에서 .pdf로)
  if (f.format === 'pptx' && mode === 'gs-present') mode = 'gs-notes';
  save('gsUrl', url); save('gsKey', key); save('gsPres', f.id); save('mode', mode);
  location.replace(location.pathname);
}

$('pickDrive').onclick = $('drive2').onclick = openDrive;
$('driveClose').onclick = closeDrive;
driveQ.oninput = () => { clearTimeout(driveTimer); driveTimer = setTimeout(() => void searchDrive(), 500); };
driveQ.onkeydown = (e) => { if (e.key === 'Enter') { clearTimeout(driveTimer); driveQ.blur(); void searchDrive(); } };

// ---------- 발표 화면 (B: 폰 하나로 발표) ----------
let wakeLock: { release(): Promise<void> } | null = null;
const stage = $('stage'), stageImg = $('stageImg') as HTMLImageElement, stageMsg = $('stageMsg');

async function enterPresent() {
  if (!gdeck?.slides.length) { addLog('먼저 슬라이드를 불러오세요'); render(); return; }
  if (isFile && !pdfDoc) { addLog('발표 화면을 쓰려면 같은 발표의 .pdf 파일도 열어 주세요'); render(); return; }
  presenting = true;
  stage.hidden = false;
  addLog('발표 화면 시작');
  try { wakeLock = await (navigator as any).wakeLock?.request('screen'); } catch { /* 지원 안 하면 무시 */ }
  render();
  void showStageSlide();
}
function exitPresent() {
  presenting = false;
  stage.hidden = true;
  void wakeLock?.release().catch(() => {});
  wakeLock = null;
  addLog('발표 화면 끝');
  render();
}
async function showStageSlide() {
  const s = gdeck?.slides[gidx];
  if (!s) return;
  const want = s.id;
  stageMsg.textContent = '';
  const slow = setTimeout(() => { if (gdeck?.slides[gidx]?.id === want) stageMsg.textContent = '슬라이드 불러오는 중…'; }, 400);
  try {
    const url = await slideImage(gidx);
    if (gdeck?.slides[gidx]?.id !== want) return; // 그사이 다른 슬라이드로 넘어감
    stageImg.src = url;
    stageMsg.textContent = '';
  } catch (e) {
    if (gdeck?.slides[gidx]?.id === want) stageMsg.textContent = '슬라이드 이미지를 불러오지 못했습니다: ' + (e as Error).message;
  } finally {
    clearTimeout(slow);
  }
  // 앞뒤 슬라이드를 미리 받아 두기
  for (const d of [1, 2, -1]) {
    const n = gdeck?.slides[gidx + d];
    if (n && !n.skipped) slideImage(gidx + d).catch(() => {});
  }
}
// 화면 왼쪽 30% 탭 = 이전, 오른쪽 40% = 다음, 가운데 = 버튼 보이기/숨기기 (돌려 놓아도 돌아간 화면 기준)
$('zPrev').onclick = () => command('prev', '폰 화면 탭');
$('zNext').onclick = () => command('next', '폰 화면 탭');
$('sPrev').onclick = () => command('prev', '폰 버튼');
$('sNext').onclick = () => command('next', '폰 버튼');
$('sNup').onclick = () => turnPage(-1);
$('sNdn').onclick = () => turnPage(+1);
$('stageClose').onclick = () => exitPresent();

// 버튼 숨기기: 미러링할 때 청중 화면에 버튼이 안 보이게. 가운데를 탭하면 다시 나타남
const applyStageUi = () => stage.classList.toggle('bare', setting('stageUi', 'on') === 'off');
$('sHide').onclick = () => { save('stageUi', 'off'); applyStageUi(); };
$('zMid').onclick = () => { save('stageUi', setting('stageUi', 'on') === 'off' ? 'on' : 'off'); applyStageUi(); };

// 가로 보기: Even 앱 화면이 세로로 고정돼 있어서 슬라이드를 직접 90° 돌려 그린다 (세로 → 가로 → 반대 가로)
const ROTS = ['0', '90', '-90'];
const applyRot = () => {
  const r = setting('stageRot', '0');
  stage.classList.toggle('rot90', r === '90');
  stage.classList.toggle('rotm90', r === '-90');
  $('sRot').textContent = r === '0' ? '⟳ 가로' : r === '90' ? '⟳ 반대 가로' : '⟳ 세로';
};
$('sRot').onclick = () => { save('stageRot', ROTS[(ROTS.indexOf(setting('stageRot', '0')) + 1) % ROTS.length]); applyRot(); };
applyStageUi(); applyRot();

// ---------- 시작 ----------
// 한 번 불러온 노트는 폰에 저장해 두고, 다음에 열 때 바로 보여 준 뒤 뒤에서 새로 고친다
// (큰 .pptx는 웹 앱 첫 응답이 20초 이상 걸릴 수 있어서)
const DECK_KEY = 'g2ppt.gsDeck';
let gFromSaved = false;
function loadSavedDeck(): GDeck | null {
  try {
    const j = JSON.parse(localStorage.getItem(DECK_KEY) ?? 'null');
    return j && j.pres === gs.presentation && Array.isArray(j.deck?.slides) ? j.deck : null;
  } catch { return null; }
}
function saveDeck(deck: GDeck) {
  try { localStorage.setItem(DECK_KEY, JSON.stringify({ pres: gs.presentation, savedAt: Date.now(), deck })); }
  catch { /* 저장 공간 부족 등은 무시 */ }
}

function applyDeck(deck: GDeck) {
  const keepId = gdeck?.slides[gidx]?.id;
  gdeck = deck;
  // 다시 불러와도 보고 있던 슬라이드 유지
  const i = keepId ? gdeck.slides.findIndex((s) => s.id === keepId) : -1;
  gidx = i >= 0 ? i : Math.max(0, gdeck.slides.findIndex((s) => !s.skipped));
}

async function loadGoogle() {
  if (!gs.configured) { gStatus = 'offline'; gError = ''; slideChanged(); return; }
  if (!gdeck) {
    const saved = loadSavedDeck();
    if (saved) {
      applyDeck(saved);
      gFromSaved = true;
      gStatus = 'online';
      addLog(`저장된 노트로 시작: ${saved.name} (${saved.slides.length}장) · 최신 노트 확인 중`);
      slideChanged();
    }
  }
  if (!gFromSaved) { gStatus = 'connecting'; render(); }
  try {
    const deck = await gs.loadNotes();
    applyDeck(deck);
    saveDeck(deck);
    gFromSaved = false;
    gStatus = 'online';
    addLog(`Google Slides 불러옴: ${deck.name} (${deck.slides.length}장)`);
  } catch (e) {
    const err = e as GoogleError;
    if (gdeck && !err.unauthorized) {
      // 저장본으로 계속 발표 가능. 상태만 알려 준다
      addLog('최신 노트를 불러오지 못해 저장된 노트를 계속 씁니다: ' + err.message);
    } else {
      gStatus = err.unauthorized ? 'unauthorized' : 'offline';
      gError = err.message;
      addLog('Google Slides 불러오기 실패: ' + err.message);
    }
  }
  slideChanged();
}

// ---------- 파일 모드: 폰의 .pptx / .pdf ----------
const baseName = (n: string) => n.replace(/\.[^.]+$/, '').trim().toLowerCase();

/** 현재 슬라이드(목록 위치 i)에 해당하는 PDF 쪽 번호. PDF가 숨긴 슬라이드를 빼고 만들어졌어도 맞춘다 */
function pdfPageFor(i: number): number {
  const n = pdfDoc!.pageCount, slides = gdeck!.slides;
  if (n === slides.length) return i + 1;
  const visible = slides.filter((s) => !s.skipped);
  if (n === visible.length) return Math.max(1, visible.indexOf(slides[i]) + 1);
  return Math.min(i + 1, n);
}

/** 발표 화면에 띄울 슬라이드 이미지 */
function slideImage(i: number): Promise<string> {
  if (isFile) return pdfDoc ? pdfDoc.image(pdfPageFor(i)) : Promise.reject(new Error('.pdf 파일이 없습니다'));
  return gs.thumb(gdeck!.slides[i].id);
}

/** PDF만 있을 때: 쪽마다 빈 노트의 슬라이드로 */
/** PDF만 열었을 때의 슬라이드 목록. 페이지에 단 메모(주석)가 있으면 그것을 노트로 쓴다 */
async function deckFromPdf(name: string, pdf: PdfSlides): Promise<GDeck> {
  const notes = await pdf.notes();
  if (notes) addLog(`PDF 메모를 노트로 사용: ${notes.filter(Boolean).length}쪽`);
  return {
    name: name.replace(/\.pdf$/i, ''),
    slides: Array.from({ length: pdf.pageCount }, (_, i) => ({ index: i + 1, id: 'pdf-' + (i + 1), title: '', notes: notes?.[i] ?? '', skipped: false })),
  };
}

function checkPairing() {
  if (!pdfDoc || !gdeck || !fileNames.pptx) return;
  const total = gdeck.slides.length, visible = gdeck.slides.filter((s) => !s.skipped).length;
  if (pdfDoc.pageCount !== total && pdfDoc.pageCount !== visible) {
    addLog(`주의: PDF ${pdfDoc.pageCount}쪽과 pptx ${total}장이 맞지 않습니다. 같은 발표의 파일인지 확인하세요`);
  }
}

async function fileKind(f: File): Promise<'pptx' | 'pdf' | null> {
  const h = new Uint8Array(await f.slice(0, 4).arrayBuffer());
  if (h[0] === 0x25 && h[1] === 0x50 && h[2] === 0x44 && h[3] === 0x46) return 'pdf'; // %PDF
  if (h[0] === 0x50 && h[1] === 0x4b) return 'pptx'; // PK (zip)
  return null;
}

async function openFiles(files: File[]) {
  if (!files.length) return;
  gStatus = 'connecting'; gError = ''; render();
  try {
    let newDeck: GDeck | null = null, pptxName = '', pdfFile: File | null = null;
    for (const f of files) {
      const kind = await fileKind(f);
      if (kind === 'pptx') { newDeck = { name: f.name.replace(/\.pptx$/i, ''), slides: await readPptx(blobSource(f)) }; pptxName = f.name; }
      else if (kind === 'pdf') pdfFile = f;
      else addLog(`지원하지 않는 파일: ${f.name} (.pptx 또는 .pdf만)`);
    }
    if (!newDeck && !pdfFile) throw new Error('.pptx 또는 .pdf 파일을 골라 주세요');

    // 새로 고른 파일과 이름이 다른 이전 파일은 같은 발표가 아니라고 보고 지운다
    if (newDeck && !pdfFile && fileNames.pdf && baseName(fileNames.pdf) !== baseName(pptxName)) await forgetPdf();
    if (pdfFile && !newDeck && fileNames.pptx && baseName(fileNames.pptx) !== baseName(pdfFile.name)) await forgetPptx();

    if (newDeck) {
      await idbPut('deck', { pptxName, deck: newDeck });
      fileNames.pptx = pptxName;
      addLog(`.pptx 열림: ${pptxName} (${newDeck.slides.length}장)`);
    }
    if (pdfFile) {
      const buf = await pdfFile.arrayBuffer();
      await idbPut('pdf', { name: pdfFile.name, data: buf.slice(0) }); // pdf.js가 원본 버퍼를 가져가므로 복사본 저장
      pdfDoc?.destroy();
      pdfDoc = await PdfSlides.open(buf);
      fileNames.pdf = pdfFile.name;
      addLog(`.pdf 열림: ${pdfFile.name} (${pdfDoc.pageCount}쪽)`);
    }
    if (!isFile) { save('mode', 'file'); location.replace(location.pathname); return; } // 파일 모드로 전환
    const keep = newDeck ?? (fileNames.pptx ? gdeck : null);
    gdeck = null;
    applyDeck(keep ?? (await deckFromPdf(fileNames.pdf, pdfDoc!)));
    gStatus = 'online';
    checkPairing();
    monitor?.hello(); // 모니터 앱에 새 PDF를 보내도록
    if (setting('autoBridge', 'off') === 'on') void openBridge();
  } catch (e) {
    gStatus = 'offline';
    gError = (e as Error).message;
    addLog('파일을 열지 못했습니다: ' + gError);
  }
  slideChanged();
}

async function forgetPdf() { pdfDoc?.destroy(); pdfDoc = null; fileNames.pdf = ''; await idbDel('pdf'); }
async function forgetPptx() { fileNames.pptx = ''; await idbDel('deck'); }

/** 앱을 다시 열었을 때 지난번 파일로 바로 시작 */
async function restoreFiles() {
  gStatus = 'connecting'; render();
  try {
    const d = await idbGet<{ pptxName: string; deck: GDeck }>('deck');
    const p = await idbGet<{ name: string; data: ArrayBuffer }>('pdf');
    if (p) { pdfDoc = await PdfSlides.open(p.data); fileNames.pdf = p.name; }
    if (d) fileNames.pptx = d.pptxName;
    const deckToUse = d?.deck ?? (pdfDoc ? await deckFromPdf(fileNames.pdf, pdfDoc) : null);
    if (deckToUse) {
      applyDeck(deckToUse);
      addLog(`지난번 파일로 시작: ${[fileNames.pptx, fileNames.pdf].filter(Boolean).join(' + ')}`);
      checkPairing();
    }
    gStatus = 'online';
  } catch (e) {
    gStatus = 'offline';
    gError = (e as Error).message;
  }
  slideChanged();
}

const fileIn = $('fileIn') as HTMLInputElement;
fileIn.onchange = () => { const f = [...(fileIn.files ?? [])]; fileIn.value = ''; void openFiles(f); };
$('openFile').onclick = $('openFile2').onclick = () => fileIn.click();
$('clearFiles').onclick = async () => { await forgetPdf(); await forgetPptx(); gdeck = null; addLog('열어 둔 파일을 지웠습니다'); slideChanged(); };
// ---------- 외장 모니터: EvenPptBridge 앱이 모니터에 슬라이드를 띄움 ----------
const monitorPage = () => (gdeck ? (pdfDoc ? pdfPageFor(gidx) : gidx + 1) : 0);
function monitorShow() {
  if (!monitor?.connected) return;
  const c = current();
  monitor.show({
    page: monitorPage(),
    slide: c ? `${c.slide} / ${c.total}` : '',
    title: c?.title ?? '',
    notes: c ? pages[page] ?? '' : (statusMessage() ?? ''),
    noteInfo: pages.length > 1 ? `노트 ${page + 1}/${pages.length}` : '',
    canUp: page > 0,
    canDown: page < pages.length - 1,
  });
}
async function onMonitorState(st: MonState) {
  const p = await idbGet<{ name: string; data: ArrayBuffer }>('pdf');
  if (p && (st.pdf?.name !== p.name || st.pdf?.size !== p.data.byteLength)) {
    addLog(`모니터 앱으로 PDF 보내는 중: ${p.name}`);
    monitor!.sendPdf(p.name, p.data);
  } else if (st.localMoved && st.page > 0 && gdeck) {
    // 이 플러그인이 꺼져 있는 동안 모니터 앱에서 넘긴 위치를 따라간다
    const i = gdeck.slides.findIndex((s, k) => !s.skipped && (pdfDoc ? pdfPageFor(k) : k + 1) === st.page);
    if (i >= 0 && i !== gidx) { gidx = i; addLog(`모니터 앱 위치로 이동: ${st.page}쪽`); slideChanged(); return; }
  }
  render();
}
if (isFile) {
  monitor = new MonitorLink(MONITOR_URL, {
    onOpen: () => { addLog('모니터 앱(EvenPptBridge) 연결됨'); monitor!.hello(); render(); },
    onClose: () => { addLog('모니터 앱 연결 끊김'); render(); },
    onState: (st) => void onMonitorState(st),
    onCmd: (a: MonCmd, n?: number) => {
      if (a === 'goto') { if (n) gotoSlide(n, '모니터 앱'); }
      else if (a === 'next' || a === 'prev') command(a, '모니터 앱');
      else turnPage(a === 'noteUp' ? -1 : +1);
    },
  });
}

// ---------- EvenPptBridge 앱 띄우기 (pptbridge://) ----------
// Even SDK에는 다른 앱을 여는 기능이 없어서, 웹뷰가 URL 스킴을 넘겨 주기를 기대한다.
// 자동 실행은 숨은 iframe으로 시도하고(이 화면은 그대로), 버튼은 링크를 직접 연다.
const BRIDGE_URL = 'pptbridge://present';
async function openBridge() {
  // 자동 실행: Bridge가 이미 연결돼 있으면 새 PDF를 다 보낸 다음에 넘어간다 (뒤로 가면 전송이 멈출 수 있음)
  if (monitor?.connected) {
    const t0 = Date.now();
    await new Promise((r) => setTimeout(r, 400)); // hello → state → pdf 전송 시작까지
    while (monitor.pending > 0 && Date.now() - t0 < 8000) await new Promise((r) => setTimeout(r, 200));
  }
  addLog('EvenPptBridge 자동 실행');
  const f = document.createElement('iframe');
  f.style.display = 'none';
  f.src = BRIDGE_URL;
  document.body.appendChild(f);
  setTimeout(() => f.remove(), 3000);
}

/** 버튼: 웹뷰는 탭한 그 순간에만 다른 앱 열기를 허락하는 경우가 많아서, 기다리지 않고 바로 여러 방법으로 시도한다 */
function openBridgeNow() {
  addLog('EvenPptBridge 열기 시도');
  let left = false;
  const onHide = () => { if (document.visibilityState === 'hidden' && !left) { left = true; addLog('EvenPptBridge로 전환됨'); } };
  document.addEventListener('visibilitychange', onHide);
  setTimeout(() => {
    document.removeEventListener('visibilitychange', onHide);
    if (!left) { addLog('Even 앱이 다른 앱 열기를 막았습니다. 앱 전환(화면 아래에서 위로 밀기)으로 EvenPptBridge를 여세요'); alert('Even 앱에서는 다른 앱을 바로 열 수 없습니다.\n\n화면 아래 가장자리에서 위로 밀어 앱 전환 화면을 열고 EvenPptBridge를 고르세요.\n(설정 → 손쉬운 사용 → 터치 → 뒷면 탭에 단축어를 지정하면 폰 뒷면 두 번 톡으로 열 수 있습니다)'); }
  }, 2500);
  // ① 새 창 링크 ② window.open ③ 이 화면을 그 주소로 (실패해도 이 화면은 그대로)
  const a = document.createElement('a');
  a.href = BRIDGE_URL; a.target = '_blank'; a.rel = 'noopener';
  document.body.appendChild(a); a.click(); a.remove();
  try { window.open(BRIDGE_URL, '_blank'); } catch { /* 막힘 */ }
  try { location.href = BRIDGE_URL; } catch { /* 막힘 */ }
}
$('bridgeBtn').onclick = () => openBridgeNow();
const autoBridgeIn = $('autoBridge') as HTMLInputElement;
autoBridgeIn.checked = setting('autoBridge', 'off') === 'on';
autoBridgeIn.onchange = () => save('autoBridge', autoBridgeIn.checked ? 'on' : 'off');

// 브라우저 테스트용 훅
(window as any).__g2ppt = { openFiles };

let connection: Connection | null = null;
if (!isLocal) {
  connection = new Connection(
    servers.map(toWs),
    (s) => { deck = s; slideChanged(); },
    (s) => {
      conn = s;
      const via = connection?.url.includes('127.0.0.1') ? ' (USB)' : '';
      addLog('PC 서버 ' + CONN_LABEL[s] + (s === 'online' ? via : ''));
      render();
    },
  );
}

addLog('모드: ' + MODE_LABEL[MODE]);
render();
// 개발 서버(npm run dev)에서만: ?devFile=경로[,경로] 로 그 파일을 열고 시작 (시뮬레이터 시험 · 스토어 스크린샷용)
// import.meta.env.DEV 는 배포 빌드에서 false 로 바뀌어 이 코드가 빠진다
async function openDevFiles(list: string) {
  const files = await Promise.all(list.split(',').map(async (u) => {
    const r = await fetch(u);
    if (!r.ok) throw new Error(`${u}: ${r.status}`);
    return new File([await r.blob()], decodeURIComponent(u.split('/').pop() ?? u));
  }));
  await openFiles(files);
}
const devFile = import.meta.env.DEV ? qs.get('devFile') : null;
if (isFile) {
  void (devFile ? openDevFiles(devFile).catch((e) => addLog('devFile: ' + (e as Error).message)) : restoreFiles());
  monitor!.start();
}
else if (isGoogle) void loadGoogle();
else {
  if (!TOKEN) addLog('토큰 없음: 설정에서 서버 주소와 토큰을 입력하세요');
  connection!.start();
}

Glasses.connect().then(async (g) => {
  if (!g) { render(); return; }
  glasses = g;
  const { header, body } = glassText();
  await g.start(header, body);
  g.onInput(onGlass);
  addLog('안경 연결됨');
  render();
});
