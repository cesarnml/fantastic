import AppKit
import Observation
import Sparkle

/// Sparkle, with quiet reminders: a daily check that finds an update puts a button in the panel
/// and never opens a window over what you're doing.
@Observable final class Updates: NSObject, SPUStandardUserDriverDelegate {
  private(set) var ready: String?  // the version waiting to be installed
  @ObservationIgnored private lazy var controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: nil, userDriverDelegate: self)
  private var tick = 0

  func start() { controller.startUpdater() }

  var automatic: Bool {
    get { _ = tick; return controller.updater.automaticallyChecksForUpdates }
    set { controller.updater.automaticallyChecksForUpdates = newValue; tick += 1 }
  }

  /// Also brings up an update that a daily check already found.
  func check() {
    NSApp.activate()
    controller.checkForUpdates(nil)
  }

  var supportsGentleScheduledUpdateReminders: Bool { true }
  func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool { false }
  func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
    if !handleShowingUpdate { ready = update.displayVersionString }
  }
  func standardUserDriverWillFinishUpdateSession() { ready = nil }
}
