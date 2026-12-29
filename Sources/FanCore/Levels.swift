import Foundation

public enum Level: Int, Codable, Comparable, Sendable {
  case normal, green, yellow, orange, red
  public static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
}

public struct Levels: Codable, Equatable, Sendable {
  public var green, yellow, orange, red: Double
  public init(_ green: Double, _ yellow: Double, _ orange: Double, _ red: Double) {
    self.green = green
    self.yellow = yellow
    self.orange = orange
    self.red = red
  }

  /// Colors saved before 1.1 have no green, so it starts a little before their yellow.
  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    yellow = try c.decode(Double.self, forKey: .yellow)
    orange = try c.decode(Double.self, forKey: .orange)
    red = try c.decode(Double.self, forKey: .red)
    green = try c.decodeIfPresent(Double.self, forKey: .green) ?? yellow - 7
  }

  public static let chip = Levels(48, 55, 70, 85)
  /// Green starts with yellow, so the battery never shows green.
  public static let battery = Levels(35, 35, 40, 45)
  /// Share of the fan's top speed, in percent. On Cesar's Mac: about 2200, 2700, 3300 and 3850 RPM.
  public static let fan = Levels(51, 63, 77, 90)
  /// What "Reset colors" saved before 1.1, as it loads now.
  public static let oldFan = Levels(43, 50, 70, 90)

  private func plain(_ v: Double) -> Level { v >= red ? .red : v >= orange ? .orange : v >= yellow ? .yellow : v >= green ? .green : .normal }

  /// Goes up at once, and comes down only once the value is clearly lower, so the colour doesn't flicker.
  public func level(for value: Double, was: Level, margin: Double = 3) -> Level {
    let up = plain(value)
    return up >= was ? up : max(up, min(was, plain(value + margin)))
  }
}
