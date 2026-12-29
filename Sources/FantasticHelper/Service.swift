import FanCore
import Foundation

/// Lets the Fantastic app, signed by its own team, talk to the controller. One app at a time.
final class Service: NSObject, NSXPCListenerDelegate, HelperProtocol {
  private let controller: Controller
  private let queue: DispatchQueue
  private let listener = NSXPCListener(machServiceName: Link.service)
  private var current: NSXPCConnection?  // on queue

  init(controller: Controller, queue: DispatchQueue) {
    self.controller = controller
    self.queue = queue
  }

  func start() {
    listener.setConnectionCodeSigningRequirement(Link.appRequirement)
    listener.delegate = self
    listener.resume()
  }

  func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
    connection.exportedInterface = NSXPCInterface(with: HelperProtocol.self)
    connection.exportedObject = self
    connection.remoteObjectInterface = NSXPCInterface(with: HelperClientProtocol.self)
    let gone = { [weak self, weak connection] in
      guard let self else { return }
      self.queue.async {
        guard self.current == nil || self.current === connection else { return }
        self.current = nil
        self.controller.appLeft()
      }
    }
    connection.invalidationHandler = gone
    connection.interruptionHandler = gone
    connection.resume()
    return true
  }

  func use(curve data: Data, reply: @escaping (Bool) -> Void) {
    let connection = NSXPCConnection.current()
    queue.async { [self] in
      guard let connection, let curve = try? JSONDecoder().decode(Curve.self, from: data) else { return reply(false) }
      current = connection
      let client = connection.remoteObjectProxyWithErrorHandler { _ in } as? HelperClientProtocol
      controller.send = { status in
        if let data = try? JSONEncoder().encode(status) { client?.update(data) }
      }
      reply(true)
      controller.use(curve)
    }
  }

  func version(reply: @escaping (String) -> Void) { reply(Link.version) }

  func quit() {
    queue.async { [self] in
      current = nil
      controller.appLeft()
      if controller.letGo() { exit(0) }
    }
  }
}
