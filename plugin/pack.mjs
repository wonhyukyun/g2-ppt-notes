// app.json + (있으면) app.local.json 의 whitelist 를 합쳐 패키지를 만든다.
// 내 PC 서버 주소(Tailscale 등)는 app.local.json 에 두고 저장소에는 올리지 않는다.
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';

const app = JSON.parse(fs.readFileSync('app.json', 'utf8'));
if (fs.existsSync('app.local.json')) {
  const extra = JSON.parse(fs.readFileSync('app.local.json', 'utf8')).whitelist ?? [];
  const net = app.permissions.find((p) => p.name === 'network');
  net.whitelist = [...new Set([...net.whitelist, ...extra])];
}
fs.writeFileSync('.app.pack.json', JSON.stringify(app, null, 2));
execFileSync('npx', ['evenhub', 'pack', '.app.pack.json', 'dist', '-o', 'ppt-notes.ehpk'], { stdio: 'inherit' });
fs.rmSync('.app.pack.json');
