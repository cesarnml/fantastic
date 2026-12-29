import FanCore
import Foundation
import ServiceManagement

/// The app's side of the conversation with the helper. Main thread only, except the XPC callback.
final class HelperLink: NSObject, HelperClientProtocol {
  enum Access { case off, needsApproval, ready }

  private let daemon = SMAppService.daemon(plistName: Link.plist)
  private var connection: NSXPCConnection?
  private var checkedVersion = false
  var onStatus: ((Status) -> Void)?
  var onLost: (() -> Void)?

  var access: Access {
    switch daemon.status {
    case .enabled: .ready
    case .requiresApproval: .needsApproval
    default: .off
    }
  }

  /// Asks macOS to allow the helper. The user approves it in System Settings.
  func ask() {
    try? daemon.register()
    if daemon.status != .enabled { SMAppService.openSystemSettingsLoginItems() }
  }

  /// Registers the helper afresh, for when macOS says it's on but it doesn't answer.
  func repair() {
    stop()
    daemon.unregister { _ in DispatchQueue.main.async { self.ask() } }
  }

  func use(_ curve: Curve) {
    guard access == .ready, let data = try? JSONEncoder().encode(curve) else { return }
    let c = connection ?? connect()
    let helper = c.remoteObjectProxyWithErrorHandler { [weak self] _ in
      DispatchQueue.main.async { self?.lost(c) }
    } as? HelperProtocol
    guard checkedVersion else {
      helper?.version { [weak self] version in
        DispatchQueue.main.async {
          guard let self, self.connection === c else { return }
          if version == Link.version {
            self.checkedVersion = true
            self.use(curve)
          } else {
            // Left over from before an update. It hands the fans back and exits; the next try gets the new one.
            helper?.quit()
            self.lost(c)
          }
        }
      }
      return
    }
    helper?.use(curve: data) { _ in }
  }

  /// Dropping the connection is what tells the helper to give the fans back.
  func stop() {
    let c = connection
    connection = nil
    checkedVersion = false
    c?.invalidate()
  }

  private func connect() -> NSXPCConnection {
    let c = NSXPCConnection(machServiceName: Link.service, options: .privileged)
    c.setCodeSigningRequirement(Link.helperRequirement)
    c.remoteObjectInterface = NSXPCInterface(with: HelperProtocol.self)
    c.exportedInterface = NSXPCInterface(with: HelperClientProtocol.self)
    c.exportedObject = self
    let lost = { [weak self, weak c] in
      DispatchQueue.main.async { if let c { self?.lost(c) } }
    }
    c.interruptionHandler = lost
    c.invalidationHandler = lost
    c.resume()
    connection = c
    return c
  }

  private func lost(_ c: NSXPCConnection) {
    guard connection === c else { return }
    stop()
    onLost?()
  }

  func update(_ data: Data) {
    guard let status = try? JSONDecoder().decode(Status.self, from: data) else { return }
    DispatchQueue.main.async { if self.connection != nil { self.onStatus?(status) } }
  }
}
