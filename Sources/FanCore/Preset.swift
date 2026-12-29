import Foundation

/// Limits that hold for every preset. The helper applies them, so the app can't get around them.
public enum Safety {
  /// Apple never asked for more than 1522 / 1643 RPM in our tests (docs/research.md).
  public static let slowest = 1700.0
  /// Every preset is at full speed from here on.
  public static let fullSpeed = 95.0
}

/// Fan speed by chip temperature.
public struct Curve: Codable, Equatable, Sendable {
  public struct Point: Codable, Equatable, Sendable {
    public var temperature, rpm: Double
    public init(_ temperature: Double, _ rpm: Double) {
      self.temperature = temperature
      self.rpm = rpm
    }
  }

  public let points: [Point]

  /// Sorts the points, never lets speed fall as temperature rises, and never goes below the slowest speed.
  public init(_ raw: [Point]) {
    var fastest = Safety.slowest
    points = raw.filter { $0.temperature.isFinite && $0.rpm.isFinite }
      .sorted { $0.temperature < $1.temperature }
      .map { p in
        fastest = max(fastest, min(p.rpm, 20_000))
        return Point(min(p.temperature, Safety.fullSpeed - 5), fastest)
      }
  }

  public init(from decoder: Decoder) throws {
    self.init(try decoder.singleValueContainer().decode([Point].self))
    guard !points.isEmpty else {
      throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "empty curve"))
    }
  }

  public func encode(to encoder: Encoder) throws {
    var c = encoder.singleValueContainer()
    try c.encode(points)
  }

  /// Where the curve begins to need the fans.
  public var start: Double { points.first?.temperature ?? Safety.fullSpeed }

  public func speed(at temperature: Double, max top: Double) -> Double {
    guard temperature < Safety.fullSpeed, let first = points.first else { return top }
    if temperature <= first.temperature { return min(first.rpm, top) }
    let all = points + [Point(Safety.fullSpeed, top)]
    for (a, b) in zip(all, all.dropFirst()) where temperature <= b.temperature {
      let span = b.temperature - a.temperature
      let part = span > 0 ? (temperature - a.temperature) / span : 1
      return min(min(a.rpm, top) + (min(b.rpm, top) - min(a.rpm, top)) * part, top)
    }
    return top
  }
}

public struct Preset: Codable, Equatable, Identifiable, Sendable {
  public var id, name: String
  /// nil leaves the fans to macOS.
  public var curve: Curve?

  public init(id: String, name: String, curve: Curve?) {
    self.id = id
    self.name = name
    self.curve = curve
  }

  public static let apple = Preset(id: "apple", name: "Apple", curve: nil)
  /// 2200 RPM is as fast as Cesar can't hear.
  public static let quiet = Preset(id: "quiet", name: "Quiet", curve: Curve([.init(48, 1700), .init(55, 2200), .init(80, 2200)]))
  public static let coolLap = Preset(id: "coolLap", name: "Cool Lap", curve: Curve([.init(45, 1700), .init(52, 2200), .init(60, 3200), .init(70, 20_000)]))
  public static let fullBlast = Preset(id: "fullBlast", name: "Full Blast", curve: Curve([.init(0, 20_000)]))
  public static let builtIn = [apple, quiet, coolLap, fullBlast]

  public static func custom(id: String = UUID().uuidString, name: String, start: Double, full: Double) -> Preset {
    Preset(id: id, name: name, curve: Curve([.init(start, Safety.slowest), .init(max(full, start + 5), 20_000)]))
  }
}
