import CSMC
import FanCore
import Foundation

/// The sensors and fans of this Mac. Use it from one queue.
public final class Hardware {
  private let cpuKeys, gpuKeys: [String]
  private let batteryKeys = ["TB0T", "TB1T", "TB2T"]
  private let modeKeys: [String]
  private let cpuNeeded: Int
  public let maxima: [Double]
  public var fanCount: Int { maxima.count }

  public init?() {
    guard smc_open() == 1 else { return nil }
    let m1Pro = ["Tp01", "Tp05", "Tp09", "Tp0D", "Tp0H", "Tp0L", "Tp0P", "Tp0T", "Tp0X", "Tp0b"]
    let model = Self.model
    if model.hasPrefix("MacBookPro18,"), m1Pro.allSatisfy({ Self.temperature($0) != nil }) {
      cpuKeys = m1Pro
      gpuKeys = ["Tg05", "Tg0D"]
      cpuNeeded = m1Pro.count
    } else {
      // Another Mac: take every processor and graphics reading it has. Looked up once.
      let names = (0..<smc_count()).compactMap { i -> String? in
        var name = [CChar](repeating: 0, count: 5)
        return smc_key_at(i, &name) == 1 ? String(cString: name) : nil
      }
      cpuKeys = Array(names.filter { $0.hasPrefix("Tp") && Self.temperature($0) != nil }.prefix(40))
      gpuKeys = Array(names.filter { $0.hasPrefix("Tg") && Self.temperature($0) != nil }.prefix(20))
      cpuNeeded = (cpuKeys.count + 1) / 2  // idle cores may switch their sensor off
    }
    let count = smc_get("FNum")
    let found = (0..<(count.isFinite ? min(Int(count), 8) : 0)).map { smc_get("F\($0)Mx") }
    maxima = found.allSatisfy { $0.isFinite && $0 > Safety.slowest } ? found : []
    modeKeys = maxima.indices.map { smc_get("F\($0)Md").isFinite ? "F\($0)Md" : "F\($0)md" }
  }

  private static var model: String {
    var size = 0
    sysctlbyname("hw.model", nil, &size, nil, 0)
    var text = [CChar](repeating: 0, count: max(size, 1))
    sysctlbyname("hw.model", &text, &size, nil, 0)
    return String(cString: text)
  }

  /// A sleeping GPU reads a made-up 9°C, so anything that low doesn't count.
  private static func temperature(_ key: String) -> Double? {
    let v = smc_get(key)
    return v > 15 && v < 130 ? v : nil
  }

  /// nil when fewer than `needed` sensors answer, so a missing hot one can't pull the average down.
  private func average(_ keys: [String], needed: Int = 1) -> Double? {
    let v = keys.compactMap(Self.temperature)
    return v.count < max(needed, 1) ? nil : v.reduce(0, +) / Double(v.count)
  }

  public struct Sample {
    public let cpu, gpu, battery: Double?
    public let rpm: [Double]
    public var chip: Double? { cpu.map { max($0, gpu ?? $0) } }
  }

  public func sample() -> Sample {
    let battery = batteryKeys.map { smc_get($0) }.filter { $0 > 0 && $0 < 100 }.max()
    let rpm = maxima.indices.map { i in
      let v = smc_get("F\(i)Ac")
      return v.isFinite ? max(v, 0) : 0
    }
    return Sample(cpu: average(cpuKeys, needed: cpuNeeded), gpu: average(gpuKeys), battery: battery, rpm: rpm)
  }

  public func status(_ s: Sample) -> Status {
    var status = Status(cpu: s.cpu, gpu: s.gpu, battery: s.battery, fans: zip(s.rpm, maxima).map { .init(rpm: $0, max: $1) })
    if maxima.isEmpty { status.problem = .noFans } else if s.cpu == nil { status.problem = .noSensors }
    return status
  }

  // MARK: Fans. Writing needs root.

  public var targets: [Double] { maxima.indices.map { smc_get("F\($0)Tg") } }
  /// Some app holds at least one fan.
  public var isManual: Bool { modeKeys.contains { smc_get($0) == 1 } }
  /// Every fan says it's with macOS. One that can't be read doesn't count.
  private var isReleased: Bool { modeKeys.allSatisfy { let m = smc_get($0); return m.isFinite && m != 1 } }
  public var isFullyManual: Bool { modeKeys.allSatisfy { smc_get($0) == 1 } }

  public func take() -> Bool {
    guard modeKeys.allSatisfy({ smc_set_byte($0, 1) == 1 }) else { return false }
    return wait(1) { isFullyManual }
  }

  public func set(_ speeds: [Double]) -> Bool {
    guard speeds.count == maxima.count else { return false }
    return zip(speeds.indices, speeds).allSatisfy { smc_set_float("F\($0)Tg", Float($1)) == 1 }
  }

  /// A mode change can land a moment after it's accepted, so this keeps looking until it has stayed put.
  public func release() -> Bool {
    modeKeys.forEach { _ = smc_set_byte($0, 0) }
    var calm = 0
    return wait(4) {
      if isReleased {
        calm += 1
      } else {
        calm = 0
        for key in modeKeys where smc_get(key) != 0 { _ = smc_set_byte(key, 0) }
      }
      return calm >= 15
    }
  }

  private func wait(_ seconds: Double, until done: () -> Bool) -> Bool {
    let end = Date().addingTimeInterval(seconds)
    while Date() < end {
      if done() { return true }
      usleep(20_000)
    }
    return false
  }
}
