import Foundation

public enum Level: Int, Codable, Comparable, Sendable {
  case normal, yellow, orange, red
  public static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
}

public struct Levels: Codable, Equatable, Sendable {
  public var yellow, orange, red: Double
  public init(_ yellow: Double, _ orange: Double, _ red: Double) {
    self.yellow = yellow
    self.orange = orange
    self.red = red
  }

  public static let chip = Levels(55, 70, 85)
  public static let battery = Levels(35, 40, 45)
  /// Share of the fan's top speed, in percent.
  public static let fan = Levels(50, 70, 90)

  private func plain(_ v: Double) -> Level { v >= red ? .red : v >= orange ? .orange : v >= yellow ? .yellow : .normal }

  /// Goes up at once, and comes down only once the value is clearly lower, so the colour doesn't flicker.
  public func level(for value: Double, was: Level, margin: Double = 3) -> Level {
    let up = plain(value)
    return up >= was ? up : max(up, min(was, plain(value + margin)))
  }
}
