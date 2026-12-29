#!/bin/bash
# Draws the DMG window's background at 1x and 2x: the three-tail fan blows the app from the hot side to the cold side,
# in the icon's colors and the site's font. The icon spots are in settings.py. Needs Google Chrome.
set -euo pipefail
cd "$(dirname "$0")"
SITE="$(cd ../../site && pwd)"
ART=$(sed -e 's/.*scale(3.55)">//' -e 's/<\/g><\/svg>//' ../icon/Fantastic.svg)
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/dmg.html" <<HTML
<!doctype html><meta charset="utf-8"><base href="file://$SITE/"><style>
@font-face{font-family:Recursive;src:url(recursive.woff2);font-weight:300 1000}
*{box-sizing:border-box;margin:0}
body{width:809px;height:520px;overflow:hidden;position:relative;background:#7fd6e8;color:#141414;font:900 50px/1 Recursive;letter-spacing:-.03em}
svg{position:absolute;inset:0}
.name{position:absolute;top:278px;width:150px;height:28px;border-radius:14px;background:#fff}
p{position:absolute;left:0;right:0;top:408px;text-align:center;font-variation-settings:"slnt" -11}
</style>
<svg width="809" height="520" fill="none">
  <path fill="#FF5414" d="M0 0H392C330 60 452 120 388 190C330 254 438 306 372 372C318 426 392 470 340 520H0Z"/>
  <g stroke="#fff" stroke-width="9" stroke-linecap="round"><path d="M476 128C506 112 528 142 560 126"/><path d="M500 172C516 164 526 178 542 172"/><path d="M488 262C508 252 522 272 544 262"/><path d="M478 338C498 328 512 346 534 336"/></g>
  <g fill="#FFC21A"><path d="M98 128C84 106 104 94 100 72C122 90 128 112 114 130Z"/><path d="M286 116C276 100 290 90 288 74C304 88 308 104 298 118Z"/></g>
  <g transform="translate(400,226)"><circle r="96" fill="#141414"/><circle r="85" stroke="#EDE8DC" stroke-width="3"/><g transform="translate(5,8) scale(.72)">$ART</g></g>
  <path d="M384 322h32l8 44h-48Z" fill="#141414"/><path d="M340 372h120" stroke="#141414" stroke-width="14" stroke-linecap="round"/>
</svg>
<div class="name" style="left:126px"></div><div class="name" style="left:531px"></div>
<p>Simply chill</p>
HTML
for s in 1 2; do
  [ $s = 1 ] && out=background.png || out=background@2x.png
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --user-data-dir="$TMP/chrome" --allow-file-access-from-files \
    --hide-scrollbars --window-size=809,520 --force-device-scale-factor=$s --screenshot="$PWD/$out" "file://$TMP/dmg.html" 2>/dev/null
done
