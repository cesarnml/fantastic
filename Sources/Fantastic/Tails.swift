import AppKit
import FanCore
import SwiftUI

/// The logo: a fan with a fox tail for each mode. The shapes have to say which is which without colour, for the menu bar.
/// Drawn around a hub at 0,0 with y pointing down. `assets/icon/make-icon.sh` draws the app icon from its own SVG.
enum Tail: CaseIterable {
  case burn, shake, cool

  init(_ preset: Preset) {
    switch preset.id {
    case Preset.max.id: self = .shake
    case Preset.letItBurn.id: self = .burn
    default: self = .cool
    }
  }

  var color: Color {
    switch self {
    case .burn: Color(red: 1, green: 0.33, blue: 0.08)
    case .shake: Color(red: 0.95, green: 0.68, blue: 0)
    case .cool: Color(red: 0.2, green: 0.68, blue: 0.82)
    }
  }

  var path: CGPath { Self.paths[self]! }

  private static let paths: [Tail: CGPath] = [
    .burn: svg("M-7,-13 C-34,-20 -42,-44 -30,-66 C-28,-58 -24,-54 -19,-53 C-22,-74 -10,-90 8,-102 C6,-86 14,-78 22,-68 C26,-72 27,-76 27,-82 C44,-58 40,-22 7,-13Z")
      .subtracting(svg("M0,-25 C11,-28 15,-38 10,-47 C8,-51 3,-55 2,-63 C-7,-56 -13,-47 -12,-38 C-11,-31 -7,-26 0,-25Z")),
    .shake: {
      let p = CGMutablePath()
      let turn = CGAffineTransform(rotationAngle: 2 * .pi / 3)
      p.addPath(svg("M-5,-13 C-8,-28 -17,-38 -14,-56 C-12,-72 -3,-80 -6,-94 C12,-88 20,-74 16,-56 C13,-42 16,-28 5,-13Z"), transform: turn)
      p.addPath(svg("M-27,-28 C-36,-42 -30,-56 -34,-72 M27,-28 C36,-42 28,-56 34,-74").copy(strokingWithWidth: 8, lineCap: .round, lineJoin: .round, miterLimit: 4), transform: turn)
      return p
    }(),
    .cool: {
      let flake = CGMutablePath()
      for i in 0..<3 {
        let a = Double(i) * .pi / 3 + .pi / 2
        flake.move(to: CGPoint(x: -62 - 21 * cos(a), y: 22 - 21 * sin(a)))
        flake.addLine(to: CGPoint(x: -62 + 21 * cos(a), y: 22 + 21 * sin(a)))
      }
      return svg("M-13,-1 C-30,-12 -44,-6 -58,-8 C-74,-10 -82,-20 -82,-36 C-108,-14 -108,28 -86,46 C-56,66 -14,50 -7,10Z")
        .subtracting(flake.copy(strokingWithWidth: 8, lineCap: .round, lineJoin: .round, miterLimit: 4))
    }(),
  ]

  /// Just enough SVG for the paths above: absolute M, C and Z.
  private static func svg(_ d: String) -> CGPath {
    let path = CGMutablePath()
    let scan = Scanner(string: d)
    scan.charactersToBeSkipped = CharacterSet(charactersIn: " ,")
    func point() -> CGPoint { CGPoint(x: scan.scanDouble() ?? 0, y: scan.scanDouble() ?? 0) }
    while let c = scan.scanCharacter() {
      switch c {
      case "M": path.move(to: point())
      case "C":
        let (a, b, end) = (point(), point(), point())
        path.addCurve(to: end, control1: a, control2: b)
      default: path.closeSubpath()
      }
    }
    return path
  }

  static let hub = CGPath(ellipseIn: CGRect(x: -8, y: -8, width: 16, height: 16), transform: nil)

  /// The menu bar mark: one colour, with the mode in use solid and the others faded.
  static func menuBarImage(_ on: Tail) -> NSImage {
    let image = NSImage(size: NSSize(width: 21, height: 18), flipped: true) { rect in
      guard let g = NSGraphicsContext.current?.cgContext else { return false }
      g.translateBy(x: rect.midX + 1.1, y: rect.midY + 2.3)
      g.scaleBy(x: 0.1, y: 0.1)
      for tail in allCases {
        g.setFillColor(gray: 0, alpha: tail == on ? 1 : 0.35)
        g.addPath(tail.path)
        g.fillPath()
      }
      g.setFillColor(gray: 0, alpha: 1)
      g.addPath(hub)
      g.fillPath()
      return true
    }
    image.isTemplate = true
    return image
  }
}

/// One tail on its own, filling the space it's given.
struct TailIcon: Shape {
  let tail: Tail
  func path(in rect: CGRect) -> Path {
    let b = tail.path.boundingBoxOfPath
    let s = min(rect.width / b.width, rect.height / b.height)
    return Path(tail.path).applying(CGAffineTransform(translationX: rect.midX, y: rect.midY).scaledBy(x: s, y: s).translatedBy(x: -b.midX, y: -b.midY))
  }
}

/// The whole fan, with its hub in the middle so that it can turn.
struct TailFan: View {
  let on: Tail
  var body: some View {
    Canvas { g, size in
      g.translateBy(x: size.width / 2, y: size.height / 2)
      g.scaleBy(x: size.width / 216, y: size.width / 216)
      for tail in Tail.allCases { g.fill(Path(tail.path), with: .color(tail == on ? tail.color : .secondary.opacity(0.35))) }
      g.fill(Path(Tail.hub), with: .color(.primary))
    }
  }
}
