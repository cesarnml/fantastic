#!/bin/bash
# Draws Fantastic.icns from Fantastic.svg. Run it after changing the SVG.
set -euo pipefail
cd "$(dirname "$0")"
SET=$(mktemp -d)/Fantastic.iconset; mkdir "$SET"
swift - "$SET" <<'SWIFT'
import AppKit
let svg = NSImage(contentsOfFile: "Fantastic.svg")!
for pt in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let px = pt * scale
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    svg.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
    NSGraphicsContext.current?.flushGraphics()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(CommandLine.arguments[1])/icon_\(pt)x\(pt)\(scale == 2 ? "@2x" : "").png"))
  }
}
SWIFT
iconutil -c icns -o Fantastic.icns "$SET"
