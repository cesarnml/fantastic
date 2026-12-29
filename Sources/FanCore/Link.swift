import Foundation

/// What the app shows. Rounded, so it only changes when the display would.
public struct Status: Codable, Equatable, Sendable {
  public struct Fan: Codable, Equatable, Sendable {
    public var rpm, max: Double
    public init(rpm: Double, max: Double) {
      self.rpm = (rpm / 50).rounded() * 50
      self.max = max
    }
  }
  public enum Problem: String, Codable, Sendable { case otherApp, refused, noSensors, noFans }

  public var cpu, gpu, battery: Double?
  public var fans: [Fan]
  public var holding = false
  public var problem: Problem?

  public init(cpu: Double?, gpu: Double?, battery: Double?, fans: [Fan]) {
    self.cpu = cpu?.rounded()
    self.gpu = gpu?.rounded()
    self.battery = battery?.rounded()
    self.fans = fans
  }

  /// The CPU and GPU share a chip, so the hotter side speaks for it.
  public var chip: Double? { [cpu, gpu].compactMap { $0 }.max() }
  public var rpm: Double? { fans.isEmpty ? nil : fans.map(\.rpm).reduce(0, +) / Double(fans.count) }
}

/// App to helper. `use` takes a JSON `Curve`.
@objc public protocol HelperProtocol {
  func use(curve: Data, reply: @escaping (Bool) -> Void)
  func version(reply: @escaping (String) -> Void)
  func quit()
}

/// Helper to app: a JSON `Status`.
@objc public protocol HelperClientProtocol {
  func update(_ status: Data)
}

public enum Link {
  public static let service = "com.cesar.Fantastic.helper"
  public static let plist = "com.cesar.Fantastic.helper.plist"
  /// Raise this whenever the helper changes, so a new app replaces the old one.
  public static let version = "1"
  private static let team = "anchor apple generic and certificate leaf[subject.OU] = \"928CA6F2BP\""
  public static let appRequirement = "\(team) and identifier \"com.cesar.Fantastic\""
  public static let helperRequirement = "\(team) and identifier \"com.cesar.Fantastic.helper\""
}
