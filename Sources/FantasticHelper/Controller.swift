import FanCore
import FanHardware
import Foundation

/// The one loop that reads the sensors and moves the fans. Everything runs on `queue`.
final class Controller {
  /// Exists exactly while we hold the fans, so a restarted helper knows they were ours. Cleared by a restart of the Mac.
  private static let marker = "/var/run/com.cesar.Fantastic.holding"

  private let queue: DispatchQueue
  private var hardware = Hardware()
  private var policy = FanPolicy()
  private var curve: Curve?
  private var written: [Double]?
  private var mismatches = 0, failures = 0, blind = 0
  private var problem: Status.Problem?
  private var asleep = false
  private var timer: DispatchSourceTimer?
  private var idleExit: DispatchWorkItem?
  private var lastStatus: Status?
  var send: ((Status) -> Void)?

  init(queue: DispatchQueue) { self.queue = queue }

  // MARK: What the app asks for

  func use(_ new: Curve) {
    idleExit?.cancel()
    if curve != new { problem = nil; failures = 0 }
    curve = new
    lastStatus = nil
    tick()
  }

  /// No app, no control: give the fans back, then leave.
  func appLeft() {
    curve = nil
    send = nil
    timer?.cancel()
    timer = nil
    leaveWhenFree()
  }

  func leaveWhenFree() {
    idleExit?.cancel()
    let work = DispatchWorkItem { [weak self] in
      guard let self else { return }
      if self.letGo() { exit(0) }
      self.leaveWhenFree()
    }
    idleExit = work
    if curve == nil && written != nil { _ = letGo() }
    queue.asyncAfter(deadline: .now() + 5, execute: work)
  }

  // MARK: Giving the fans back

  /// After a crash, the fans may still be running at the speed we last set.
  func recover() {
    if FileManager.default.fileExists(atPath: Self.marker) {
      written = []
      print("fans were left held; giving them back: \(letGo())")
    }
    if curve == nil { leaveWhenFree() }
  }

  /// True once macOS has the fans.
  @discardableResult func letGo() -> Bool {
    policy.reset()
    guard written != nil else { return true }
    guard let hardware, hardware.release() else { return false }
    written = nil
    mismatches = 0
    try? FileManager.default.removeItem(atPath: Self.marker)
    return true
  }

  /// Another app has taken the fans. They're its to give back now, so leave them exactly as they are.
  private func yield() {
    policy.reset()
    written = nil
    mismatches = 0
    problem = .otherApp
    try? FileManager.default.removeItem(atPath: Self.marker)
  }

  func sleep() {
    asleep = true
    timer?.cancel()
    timer = nil
    for _ in 0..<3 where letGo() { break }
  }

  func wake() {
    asleep = false
    if curve != nil { tick() }
  }

  // MARK: The loop

  private func schedule(_ seconds: Double) {
    timer?.cancel()
    let t = DispatchSource.makeTimerSource(queue: queue)
    t.schedule(deadline: .now() + seconds, leeway: .milliseconds(Int(seconds * 200)))
    t.setEventHandler { [weak self] in self?.tick() }
    t.resume()
    timer = t
  }

  private func tick() {
    guard !asleep, let curve else { return }
    if hardware == nil { hardware = Hardware() }
    guard let hardware else {
      var status = Status(cpu: nil, gpu: nil, battery: nil, fans: [])
      status.problem = .noSensors
      report(status)
      return schedule(5)
    }
    let sample = hardware.sample()
    var status = hardware.status(sample)
    if status.problem == nil, let chip = sample.chip {
      blind = 0
      steer(hardware, chip: chip, curve: curve)
      status.problem = problem
    } else {
      // One bad reading keeps the speed as it is. Three in a row hand the fans back.
      blind += 1
      if blind >= 3 { letGo() } else if status.problem == .noSensors { return schedule(2) }
    }
    status.holding = policy.isHolding
    report(status)
    schedule(policy.isBusy ? 2 : 5)
  }

  private func steer(_ hardware: Hardware, chip: Double, curve: Curve) {
    if let written, !written.isEmpty {
      // Another app moving the fans, or macOS taking them back.
      let same = zip(hardware.targets, written).allSatisfy { abs($0 - $1) < 5 }
      mismatches = hardware.isFullyManual && same ? 0 : mismatches + 1
      if mismatches >= 2 {
        if hardware.isManual { yield() } else { letGo() }
        return
      }
    } else if written == nil, hardware.isManual {
      policy.reset()
      problem = .otherApp
      return
    } else if written != nil {
      letGo()  // an earlier hand-back that didn't take
      return
    }
    if problem == .otherApp { problem = nil }
    guard problem != .refused else { return }

    let targets = hardware.targets
    guard targets.allSatisfy(\.isFinite) else { return }
    let hot = ProcessInfo.processInfo.thermalState
    let input = FanPolicy.Input(
      chip: chip, appleTargets: targets, maxima: hardware.maxima,
      pressure: hot == .serious || hot == .critical)
    switch policy.decide(input, curve: curve, now: ProcessInfo.processInfo.systemUptime) {
    case .leave:
      letGoKeepingPolicy(hardware)
    case .hold(let speeds):
      guard speeds != written else { return }
      if hold(hardware, speeds) {
        failures = 0
      } else {
        failures += 1
        letGo()
        if failures >= 3 { problem = .refused }
      }
    }
  }

  private func hold(_ hardware: Hardware, _ speeds: [Double]) -> Bool {
    if written == nil {
      // The marker comes first, so no crash can leave the fans held without it.
      guard FileManager.default.createFile(atPath: Self.marker, contents: nil) else { return false }
      written = []
      guard hardware.take() else { return false }
    }
    guard hardware.set(speeds) else { return false }
    written = speeds
    return true
  }

  private func letGoKeepingPolicy(_ hardware: Hardware) {
    guard written != nil else { return }
    let kept = policy
    if letGo() { policy = kept }
  }

  private func report(_ status: Status) {
    guard status != lastStatus else { return }
    lastStatus = status
    send?(status)
  }
}
