import Foundation

/// The turn of the fan drawn in the panel. It adds up small steps, so a new reading changes the speed and never the angle.
public struct Spin {
  public private(set) var angle = 0.0
  /// Degrees a second: a 60th of the real thing, so the eye can follow.
  public private(set) var speed = 0.0
  private var last: Double?

  public init() {}

  /// Moves on to `now`, in seconds, and returns the angle in degrees.
  @discardableResult
  public mutating func advance(to now: Double, rpm: Double) -> Double {
    let wanted = rpm < 100 ? 0 : rpm / 10
    guard let last else {
      self.last = now
      speed = wanted
      return angle
    }
    // After a pause, carry on from the same place.
    let step = min(max(now - last, 0), 0.1)
    self.last = now
    speed += (wanted - speed) * (1 - exp(-step / 0.5))
    if wanted == 0, speed < 1 { speed = 0 }
    angle = (angle + speed * step).truncatingRemainder(dividingBy: 360)
    return angle
  }
}
