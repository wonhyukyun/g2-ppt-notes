#!/bin/zsh
# art/icon.svg, art/icon-mac.svg → 각 앱 아이콘 PNG·ICO
set -e
cd "${0:A:h}"
R=${TMPDIR:-/tmp}/svgrender
[[ -x $R ]] || swiftc -O render.swift -o $R
$R icon.svg ../ios-bridge/Bridge/Assets.xcassets/AppIcon.appiconset/icon-1024.png 1024
$R icon.svg ../ios-bridge/Watch/Assets.xcassets/AppIcon.appiconset/icon-1024.png 1024
M=../clicker-mac/Resources/Assets.xcassets/AppIcon.appiconset
for s in 16 32 128 256 512; do
  $R icon-mac.svg $M/icon_${s}x${s}@1x.png $s
  $R icon-mac.svg $M/icon_${s}x${s}@2x.png $((s*2))
done
T=$(mktemp -d)
for s in 16 32 48 256; do $R icon-mac.svg $T/$s.png $s; done
python3 - $T ../clicker-windows/icon.ico <<'PY'
import struct, sys
t, out = sys.argv[1], sys.argv[2]
sizes = [16, 32, 48, 256]
pngs = [open(f"{t}/{s}.png", "rb").read() for s in sizes]
head = struct.pack("<HHH", 0, 1, len(sizes))
off = 6 + 16 * len(sizes); ents = b""
for s, d in zip(sizes, pngs):
    ents += struct.pack("<BBBBHHII", s % 256, s % 256, 0, 0, 1, 32, len(d), off); off += len(d)
open(out, "wb").write(head + ents + b"".join(pngs))
PY
echo done
