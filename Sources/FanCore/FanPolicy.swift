import Foundation

/// Decides, tick by tick, whether to leave the fans to macOS or hold them, and how fast.
public struct FanPolicy {
  public struct Input {
    public var chip: Double
    /// What macOS asks of each fan. Only meaningful while macOS has them.
    public var appleTargets: [Double]
    public var maxima: [Double]
    /// macOS reports serious thermal pressure.
    public var pressure: Bool
    public init(chip: Double, appleTargets: [Double], maxima: [Double], pressure: Bool = false) {
      self.chip = chip
      self.appleTargets = appleTargets
      self.maxima = maxima
      self.pressure = pressure
    }
  }

  public enum Decision: Equatable {
    case leave
    case hold([Double])
  }

  static let warmFor = 10.0, coolFor = 60.0, shortestHold = 120.0, coolMargin = 4.0
  static let speedUp = 400.0, slowDown = 50.0  // RPM per second

  private struct Hold {
    var since, takeoverTemperature: Double
    var floors, speeds: [Double]
    var coolSince: Double?
  }

  private var smooth: Double?
  private var last = 0.0
  private var warmSince: Double?
  private var hold: Hold?

  public init() {}
  public var isHolding: Bool { hold != nil }

  /// Something wants the fans now, or may soon, so look more often.
  public var isBusy: Bool { hold != nil || warmSince != nil }

  /// The fans went back to macOS for a reason of their own, such as sleep.
  public mutating func reset() { self = FanPolicy() }

  public mutating func decide(_ input: Input, curve: Curve?, now: Double) -> Decision {
    let step = smooth == nil ? 0 : min(max(now - last, 0), 10)
    last = now
    let before = smooth ?? input.chip
    smooth = before + (input.chip - before) * (1 - exp(-step / (input.chip > before ? 10 : 30)))

    guard let curve else {
      warmSince = nil
      hold = nil
      return .leave
    }
    // Short spikes are smoothed away, but real heat counts at once.
    let temperature = input.chip >= 80 ? max(input.chip, smooth!) : smooth!
    let urgent = input.pressure || input.chip >= Safety.fullSpeed
    let wanted = input.maxima.map { urgent ? $0 : curve.speed(at: temperature, max: $0) }

    if hold == nil {
      guard urgent || temperature >= curve.start else {
        warmSince = nil
        return .leave
      }
      let warm = warmSince ?? now
      warmSince = warm
      guard urgent || now - warm >= Self.warmFor else { return .leave }
      // macOS already wants more than the preset does: let it.
      guard zip(wanted, input.appleTargets).allSatisfy({ $0 >= $1 }) else { return .leave }
      let floors = zip(input.appleTargets, input.maxima).map { min(max($0, Safety.slowest), $1) }
      hold = Hold(since: now, takeoverTemperature: temperature, floors: floors, speeds: floors)
      warmSince = nil
    }

    var h = hold!
    if !urgent && temperature < curve.start - Self.coolMargin {
      let cool = h.coolSince ?? now
      h.coolSince = cool
      if now - cool >= Self.coolFor && now - h.since >= Self.shortestHold {
        hold = nil
        return .leave
      }
    } else {
      h.coolSince = nil
    }
    if temperature < h.takeoverTemperature - 10 {
      h.floors = input.maxima.map { min(Safety.slowest, $0) }
    }
    for i in h.speeds.indices {
      let target = max(wanted[i], h.floors[i])
      h.speeds[i] = urgent ? target : min(max(target, h.speeds[i] - Self.slowDown * step), h.speeds[i] + Self.speedUp * step)
    }
    hold = h
    // Rounded up to 50 RPM, so the fans aren't nudged by every tenth of a degree.
    return .hold(zip(h.speeds, input.maxima).map { min(($0 / 50).rounded(.up) * 50, $1) })
  }
}
