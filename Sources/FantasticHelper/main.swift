import FanCore
import FanHardware
import Foundation
import IOKit.pwr_mgt

setvbuf(stdout, nil, _IOLBF, 0)
guard getuid() == 0 else {
  print("The Fantastic helper is started by macOS, not by hand.")
  exit(1)
}

let queue = DispatchQueue(label: "fantastic.fans")
let controller = Controller(queue: queue)
let service = Service(controller: controller, queue: queue)

// macOS stops the helper with SIGTERM, at shutdown for example.
signal(SIGTERM, SIG_IGN)
let terminate = DispatchSource.makeSignalSource(signal: SIGTERM, queue: queue)
terminate.setEventHandler { exit(controller.letGo() ? 0 : 1) }
terminate.resume()

let power = Power(queue: queue, sleep: controller.sleep, wake: controller.wake)
queue.async { controller.recover() }
service.start()
dispatchMain()

/// Tells the controller before the Mac sleeps, and waits for it to finish.
final class Power {
  private var port: IONotificationPortRef?
  private var notifier: io_object_t = 0
  private var root: io_connect_t = 0
  private let sleep, wake: () -> Void

  init(queue: DispatchQueue, sleep: @escaping () -> Void, wake: @escaping () -> Void) {
    self.sleep = sleep
    self.wake = wake
    let me = Unmanaged.passUnretained(self).toOpaque()
    root = IORegisterForSystemPower(me, &port, { me, _, message, argument in
      let power = Unmanaged<Power>.fromOpaque(me!).takeUnretainedValue()
      switch message {
      case 0xe000_0270:  // kIOMessageCanSystemSleep
        IOAllowPowerChange(power.root, Int(bitPattern: argument))
      case 0xe000_0280:  // kIOMessageSystemWillSleep
        power.sleep()
        IOAllowPowerChange(power.root, Int(bitPattern: argument))
      case 0xe000_0300:  // kIOMessageSystemHasPoweredOn
        power.wake()
      default: break
      }
    }, &notifier)
    if let port { IONotificationPortSetDispatchQueue(port, queue) }
  }
}
