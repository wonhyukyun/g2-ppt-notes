#!/usr/bin/env bash
# G2 EvenPptNotes 실행: 필요하면 설치/빌드 후 PC 서버를 띄운다.
#   ./start.sh          PowerPoint 연동
#   ./start.sh --demo   PowerPoint 없이 데모 슬라이드로 테스트
set -euo pipefail
cd "$(dirname "$0")"

[ -d plugin/node_modules ] || (cd plugin && npm install)
[ -d server/node_modules ] || (cd server && npm install)
if [ ! -f plugin/dist/index.html ] || [ -n "$(find plugin/src plugin/index.html -newer plugin/dist/index.html 2>/dev/null)" ]; then
  (cd plugin && npm run build)
fi

exec node server/index.mjs "$@"
