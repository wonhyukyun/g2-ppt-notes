// app.json + (있으면) app.local.json 의 whitelist 를 합쳐 패키지를 만든다.
// 내 PC 서버 주소(Tailscale 등)는 app.local.json 에 두고 저장소에는 올리지 않는다.
//
// --public: 공개 배포용. app.local.json 을 합치지 않고, 빌드 결과에 내 주소가 남아 있으면 멈춘다.
//           (npm run pack:public 이 .env.local 의 VITE_FALLBACK_SERVER 도 비우고 빌드한다)
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const isPublic = process.argv.includes('--public');
const out = isPublic ? 'ppt-notes-public.ehpk' : 'ppt-notes.ehpk';

const app = JSON.parse(fs.readFileSync('app.json', 'utf8'));
const local = fs.existsSync('app.local.json')
  ? JSON.parse(fs.readFileSync('app.local.json', 'utf8')).whitelist ?? []
  : [];

if (isPublic) {
  // 내 환경에만 있는 값: app.local.json 의 주소와 .env.local 의 값
  const secrets = local.map((u) => u.replace(/^https?:\/\//, '').replace(/[:/].*$/, ''));
  if (fs.existsSync('.env.local')) {
    for (const line of fs.readFileSync('.env.local', 'utf8').split('\n')) {
      const v = line.replace(/^[^=]*=/, '').trim().replace(/^["']|["']$/g, '');
      if (line.includes('=') && !line.trim().startsWith('#') && v) secrets.push(v);
    }
  }
  const files = fs.readdirSync('dist', { recursive: true })
    .map((f) => path.join('dist', f))
    .filter((f) => fs.statSync(f).isFile());
  const hits = [];
  for (const f of files) {
    const body = fs.readFileSync(f, 'latin1');
    for (const s of new Set(secrets)) if (body.includes(s)) hits.push(f);
  }
  if (hits.length) {
    console.error(`공개용 패키지를 만들지 않았습니다: 빌드 결과에 내 환경의 주소가 들어 있습니다 (${[...new Set(hits)].join(', ')}).`);
    console.error('npm run pack:public 으로 다시 빌드하세요.');
    process.exit(1);
  }
} else if (local.length) {
  const net = app.permissions.find((p) => p.name === 'network');
  net.whitelist = [...new Set([...net.whitelist, ...local])];
}

fs.writeFileSync('.app.pack.json', JSON.stringify(app, null, 2));
try {
  execFileSync('npx', ['evenhub', 'pack', '.app.pack.json', 'dist', '-o', out], { stdio: 'inherit' });
} finally {
  fs.rmSync('.app.pack.json');
}
