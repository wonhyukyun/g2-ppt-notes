// Microsoft PowerPoint for Mac 연동 (AppleScript via osascript)
import { execFile } from 'node:child_process';

const RS = '\u001e'; // record separator

function osascript(script, timeoutMs = 4000) {
  return new Promise((resolve, reject) => {
    execFile('osascript', ['-e', script], { timeout: timeoutMs, maxBuffer: 4 * 1024 * 1024 }, (err, stdout, stderr) => {
      if (err) return reject(new Error((stderr || err.message).trim()));
      resolve(stdout.replace(/\n$/, ''));
    });
  });
}

// 슬라이드쇼 중이면 슬라이드쇼 창 기준, 아니면 편집 창 기준으로 현재 슬라이드를 읽는다.
const READ_SCRIPT = `
set RS to (ASCII character 30)
tell application "System Events" to set isRunning to (exists process "Microsoft PowerPoint")
if not isRunning then return "NOAPP"
tell application "Microsoft PowerPoint"
  if (count of presentations) = 0 then return "NOPRES"
  set inShow to false
  set s to missing value
  set pres to missing value
  try
    if (count of slide show windows) > 0 then
      set s to slide of slide show view of slide show window 1
      set inShow to true
      try
        set pres to presentation of slide show window 1
      end try
    end if
  end try
  if s is missing value then
    try
      set s to slide of view of active window
    end try
  end if
  if s is missing value then return "NOSLIDE"
  if pres is missing value then set pres to active presentation
  set idx to slide index of s
  set total to count of slides of pres
  set presName to ""
  try
    set presName to name of pres
  end try
  set notesText to ""
  try
    repeat with sh in (shapes of notes page of s)
      try
        if (placeholder type of placeholder format of sh) is placeholder type body placeholder then
          set notesText to content of text range of text frame of sh
          exit repeat
        end if
      end try
    end repeat
  end try
  if notesText is "" then
    try
      set notesText to content of text range of text frame of place holder 2 of notes page of s
    end try
  end if
  return "OK" & RS & idx & RS & total & RS & inShow & RS & presName & RS & notesText
end tell
`;

// PowerPoint가 설치돼 있지 않으면 PowerPoint 명령이 든 스크립트는 컴파일부터 실패하므로, 실행 여부를 먼저 따로 확인한다
const RUNNING_SCRIPT = 'tell application "System Events" to return (exists process "Microsoft PowerPoint")';
async function pptRunning() {
  try { return (await osascript(RUNNING_SCRIPT)) === 'true'; } catch { return false; }
}

function navScript(action, n) {
  // action: next | prev | goto
  const showCmd =
    action === 'next' ? 'go to next slide ssv'
    : action === 'prev' ? 'go to previous slide ssv'
    : `go to slide ssv number ${n}`;
  const target = action === 'next' ? 'i + 1' : action === 'prev' ? 'i - 1' : String(n);
  return `
tell application "System Events" to set isRunning to (exists process "Microsoft PowerPoint")
if not isRunning then return "NOAPP"
tell application "Microsoft PowerPoint"
  if (count of slide show windows) > 0 then
    set ssv to slide show view of slide show window 1
    ${showCmd}
    return "OK"
  end if
  set v to view of active window
  set i to slide index of slide of v
  set total to count of slides of active presentation
  set t to ${target}
  if t < 1 then set t to 1
  if t > total then set t to total
  go to slide v number t
  return "OK"
end tell
`;
}

export function createPowerPointSource() {
  let busy = false;
  return {
    name: 'powerpoint',
    async read() {
      if (busy) return null;
      busy = true;
      try {
        if (!(await pptRunning())) return { status: 'no-app' };
        const out = await osascript(READ_SCRIPT);
        if (out === 'NOAPP') return { status: 'no-app' };
        if (out === 'NOPRES') return { status: 'no-presentation' };
        if (out === 'NOSLIDE') return { status: 'no-slide' };
        const parts = out.split(RS);
        if (parts[0] !== 'OK') return { status: 'error', error: out };
        const [, idx, total, inShow, presName, ...rest] = parts;
        return {
          status: 'ok',
          slide: Number(idx),
          total: Number(total),
          inShow: inShow === 'true',
          title: presName,
          // PowerPoint 노트의 문단 구분은 \r
          notes: rest.join(RS).replace(/\r\n?/g, '\n').replace(/\u000b/g, '\n').trim(),
        };
      } catch (e) {
        return { status: 'error', error: e.message };
      } finally {
        busy = false;
      }
    },
    async command(action, n) {
      if (!['next', 'prev', 'goto'].includes(action)) throw new Error('unknown action');
      if (action === 'goto' && !(Number.isInteger(n) && n > 0)) throw new Error('bad slide number');
      if (!(await pptRunning())) return 'NOAPP';
      return osascript(navScript(action, n));
    },
  };
}
