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
      let tail = CGMutablePath()
      tail.addPath(svg("M-6,-13 C-26,-24 -38,-40 -31,-62 C-27,-80 -10,-84 -14,-104 C18,-98 40,-76 34,-50 C31,-32 20,-20 6,-13Z"), transform: CGAffineTransform(rotationAngle: 2 * .pi / 3))
      // Upright, so it reads as a lightning bolt.
      return tail.subtracting(svg("M56,-5 C56,-5 29,33 29,33 C29,33 44,33 44,33 C44,33 37,61 37,61 C37,61 66,23 66,23 C66,23 50,23 50,23Z"))
    }(),
    .cool: {
      let flake = CGMutablePath()
      let (x, y, r) = (-58.0, 21.0, 27.0)
      for i in 0..<6 {
        let a = Double(i) * .pi / 3 + .pi / 2
        flake.move(to: CGPoint(x: x, y: y))
        flake.addLine(to: CGPoint(x: x + r * cos(a), y: y + r * sin(a)))
        let fork = CGPoint(x: x + r * 0.52 * cos(a), y: y + r * 0.52 * sin(a))
        for turn in [-0.9, 0.9] {
          flake.move(to: fork)
          flake.addLine(to: CGPoint(x: fork.x + r * 0.42 * cos(a + turn), y: fork.y + r * 0.42 * sin(a + turn)))
        }
      }
      return svg("M-13,-1 C-29,-15 -43,-9 -59,-11 C-77,-13 -86,-25 -86,-42 C-115,-18 -115,29 -90,50 C-56,72 -14,52 -7,11Z")
        .subtracting(flake.copy(strokingWithWidth: 5.2, lineCap: .round, lineJoin: .round, miterLimit: 4))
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

  /// Scales the tail to fit `rect`, centred.
  func fit(_ rect: CGRect) -> CGAffineTransform {
    let b = path.boundingBoxOfPath
    let s = min(rect.width / b.width, rect.height / b.height)
    return CGAffineTransform(translationX: rect.midX, y: rect.midY).scaledBy(x: s, y: s).translatedBy(x: -b.midX, y: -b.midY)
  }

  /// The menu bar mark: only the mode in use, because three tails are too small to read there.
  var menuBarImage: NSImage {
    let image = NSImage(size: NSSize(width: 19, height: 18), flipped: true) { rect in
      guard let g = NSGraphicsContext.current?.cgContext else { return false }
      g.concatenate(fit(rect.insetBy(dx: 0.5, dy: 0.5)))
      g.addPath(path)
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
  func path(in rect: CGRect) -> Path { Path(tail.path).applying(tail.fit(rect)) }
}

/// The whole fan, with its hub in the middle so that it can turn.
struct TailFan: View {
  let on: Tail
  let color: Color
  var body: some View {
    Canvas { g, size in
      g.translateBy(x: size.width / 2, y: size.height / 2)
      g.scaleBy(x: size.width / 226, y: size.width / 226)
      for tail in Tail.allCases { g.fill(Path(tail.path), with: .color(tail == on ? color : .secondary.opacity(0.35))) }
      g.fill(Path(Tail.hub), with: .color(.primary))
    }
  }
}
