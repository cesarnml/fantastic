import AppKit
import FanCore
import IOKit
import Observation
import os

/// Turns the screen off when the lid closes and an app such as Amphetamine keeps the Mac awake. It waits for macOS to say so, and never polls.
@Observable final class Lid {
  var turnsScreenOff: Bool { didSet { UserDefaults.standard.set(turnsScreenOff, forKey: "lidTurnsScreenOff"); look(in: 1) } }

  @ObservationIgnored private let log = Logger(subsystem: "com.cesar.Fantastic", category: "lid")
  @ObservationIgnored private let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
  @ObservationIgnored private var port: IONotificationPortRef?
  @ObservationIgnored private var notifier: io_object_t = 0
  @ObservationIgnored private var next: DispatchWorkItem?

  init() { turnsScreenOff = UserDefaults.standard.object(forKey: "lidTurnsScreenOff") as? Bool ?? true }

  func start() {
    // A Mac without a lid has nothing to watch.
    guard isClosed != nil, let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
    self.port = port
    IONotificationPortSetDispatchQueue(port, .main)
    IOServiceAddInterestNotification(port, root, kIOGeneralInterest, { me, _, message, _ in
      guard message == 0xe003_4100 else { return }  // kIOPMMessageClamshellStateChange
      // Time for the Mac to go to sleep by itself, or to move to another screen.
      Unmanaged<Lid>.fromOpaque(me!).takeUnretainedValue().look(in: 3)
    }, Unmanaged.passUnretained(self).toOpaque(), &notifier)
    // Something can light the screen again while the lid is still shut.
    NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in self?.look(in: 15) }
    look(in: 3)
  }

  private var isClosed: Bool? {
    IORegistryEntryCreateCFProperty(root, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Bool
  }

  private func look(in seconds: Double) {
    next?.cancel()
    next = nil
    guard turnsScreenOff, isClosed == true else { return }
    let work = DispatchWorkItem { [weak self] in self?.look() }
    next = work
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
  }

  private func look() {
    var ids = [CGDirectDisplayID](repeating: 0, count: 16)
    var count: UInt32 = 0
    guard CGGetOnlineDisplayList(16, &ids, &count) == .success else { return }
    let screens = ids.prefix(Int(count))
    let rule = LidRule(
      closed: isClosed == true,
      screenIsOn: screens.contains { CGDisplayIsBuiltin($0) != 0 && CGDisplayIsAsleep($0) == 0 },
      hasOtherScreen: screens.contains { CGDisplayIsBuiltin($0) == 0 })
    log.notice("lid closed: \(rule.closed), screen on: \(rule.screenIsOn), other screen: \(rule.hasOtherScreen), turning it off: \(rule.turnsScreenOff)")
    guard rule.turnsScreenOff else { return }
    // Works even while an app is keeping the screen on, and the Mac itself stays awake.
    let pmset = Process()
    pmset.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
    pmset.arguments = ["displaysleepnow"]
    do { try pmset.run() } catch { log.error("pmset didn't start: \(error)") }
  }
}
