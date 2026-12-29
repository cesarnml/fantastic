import AppKit
import FanCore
import FanHardware
import Observation
import ServiceManagement

@Observable final class Model {
  private(set) var status = Status(cpu: nil, gpu: nil, battery: nil, fans: [])
  private(set) var access = HelperLink.Access.off
  private(set) var chipLevel = Level.normal
  private(set) var fanLevel = Level.normal
  private(set) var batteryLevel = Level.normal
  private var misses = 0
  private(set) var custom: [Preset] { didSet { store(custom, "custom") } }
  private(set) var selectedID: String { didSet { UserDefaults.standard.set(selectedID, forKey: "preset") } }
  var chipLevels: Levels { didSet { store(chipLevels, "chipLevels"); grade() } }
  var fanLevels: Levels { didSet { store(fanLevels, "fanLevels"); grade() } }

  @ObservationIgnored var changed: (() -> Void)?
  @ObservationIgnored private let link = HelperLink()
  @ObservationIgnored private lazy var hardware = Hardware()
  @ObservationIgnored private var timer: Timer?

  var presets: [Preset] { Preset.builtIn + custom }
  var selected: Preset { presets.first { $0.id == selectedID } ?? .quiet }
  /// macOS allows the helper, but it hasn't answered several times in a row.
  var helperIsSilent: Bool { selected.curve != nil && access == .ready && misses >= 3 }
  /// The chosen preset needs the helper, and macOS hasn't allowed it yet.
  var needsHelper: Bool { selected.curve != nil && access != .ready }

  init() {
    custom = Self.load("custom") ?? []
    selectedID = UserDefaults.standard.string(forKey: "preset") ?? Preset.quiet.id
    chipLevels = Self.load("chipLevels") ?? .chip
    fanLevels = Self.load("fanLevels") ?? .fan
    link.onStatus = { [weak self] in self?.receive($0) }
    link.onLost = { [weak self] in
      self?.misses += 1
      self?.readOurselves()
    }
    readOurselves()
    apply()
  }

  // MARK: Presets

  func select(_ preset: Preset) {
    selectedID = preset.id
    apply()
  }

  func save(_ preset: Preset) {
    if let i = custom.firstIndex(where: { $0.id == preset.id }) { custom[i] = preset } else { custom.append(preset) }
    select(preset)
  }

  func delete(_ preset: Preset) {
    custom.removeAll { $0.id == preset.id }
    if selectedID == preset.id { select(.quiet) }
  }

  func allowHelper() {
    link.ask()
    refreshAccess()
  }

  func repairHelper() {
    misses = 0
    link.repair()
  }

  func refreshAccess() {
    let before = access
    access = link.access
    if access != before && access == .ready { apply() }
  }

  /// Gives the fans back before the app goes away.
  func shutDown() { link.stop() }

  private func apply() {
    access = link.access
    if let curve = selected.curve {
      link.use(curve)
    } else {
      link.stop()
      readOurselves()
    }
  }

  // MARK: Readings

  /// While the helper runs, it sends the readings. Otherwise the app takes its own, so only one of them is ever looking.
  private func readOurselves() {
    guard timer == nil else { return }
    let t = Timer(timeInterval: 5, repeats: true) { [weak self] _ in self?.read() }
    t.tolerance = 1
    RunLoop.main.add(t, forMode: .common)
    timer = t
    read()
  }

  private func read() {
    if let hardware { show(hardware.status(hardware.sample())) }
    if selected.curve != nil {
      refreshAccess()
      if access == .ready { link.use(selected.curve!) }
    }
  }

  private func receive(_ new: Status) {
    guard selected.curve != nil else { return }
    misses = 0
    timer?.invalidate()
    timer = nil
    show(new)
  }

  private func show(_ new: Status) {
    guard new != status else { return }
    status = new
    grade()
  }

  private func grade() {
    if let v = status.chip { chipLevel = chipLevels.level(for: v, was: chipLevel) }
    if let v = status.battery { batteryLevel = Levels.battery.level(for: v, was: batteryLevel, margin: 1) }
    let share = status.fans.map { $0.rpm / $0.max * 100 }.max() ?? 0
    fanLevel = fanLevels.level(for: share, was: fanLevel)
    changed?()
  }

  // MARK: Settings

  var opensAtLogin: Bool {
    get { _ = loginTick; return SMAppService.mainApp.status == .enabled }
    set {
      try? newValue ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
      loginTick += 1
    }
  }
  private var loginTick = 0

  private func store<T: Encodable>(_ value: T, _ key: String) {
    UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: key)
  }

  private static func load<T: Decodable>(_ key: String) -> T? {
    UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
  }
}
