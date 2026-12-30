import AppKit
import FanCore
import SwiftUI

@main enum Main {
  static func main() {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
  }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
  private let model = Model()
  private let shortcuts = Shortcuts()
  private let updates = Updates()
  private let lid = Lid()
  private let message = Message()
  private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  private let popover = NSPopover()
  private var settings: NSWindow?
  private var shownTail: Tail?

  func applicationDidFinishLaunching(_ notification: Notification) {
    // Two copies would take turns with the one helper.
    let copies = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
    if copies.contains(where: { $0 != .current }) { return NSApp.terminate(nil) }
    item.button?.target = self
    item.button?.action = #selector(toggle)
    popover.behavior = .transient
    popover.delegate = self
    model.changed = { [weak self] in self?.draw() }
    draw()
    shortcuts.pressed = { [weak self] preset in
      guard let self else { return }
      self.model.select(preset)
      self.message.show(preset, color: self.model.noColors ? .primary : Tail(preset).color, note: self.model.needsHelper ? "Turn on fan control in Fantastic first" : nil)
    }
    shortcuts.update()
    updates.start()
    lid.start()
    if model.needsHelper { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.toggle() } }  // once the menu bar has placed the icon
  }

  /// fantastic://fantastic, max or burn, from Raycast or anything else that opens links.
  func application(_ application: NSApplication, open urls: [URL]) {
    if let preset = urls.compactMap(Preset.init(link:)).last { model.select(preset) }
  }

  func applicationWillTerminate(_ notification: Notification) { model.shutDown() }

  /// The mode's mark, then two small lines: temperature over fan speed. Without a colour, the text follows the menu bar's light or dark look.
  private func draw() {
    guard let button = item.button else { return }
    let tail = Tail(model.selected)
    if tail != shownTail {
      button.image = tail.menuBarImage
      button.imagePosition = .imageLeading
      shownTail = tail
    }
    let s = model.status
    let top = s.chip.map { "\(Int($0))°C" } ?? "–"
    let bottom = s.rpm.map { $0 < 100 ? "off" : "\(Int(($0 / 50).rounded() * 50))" } ?? "–"
    let style = NSMutableParagraphStyle()
    style.alignment = .right
    style.maximumLineHeight = 10
    style.minimumLineHeight = 10
    func line(_ text: String, _ level: Level) -> NSAttributedString {
      var a: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold), .paragraphStyle: style, .baselineOffset: -4.5,
      ]
      if !model.noColors, let c = level.nsColor { a[.foregroundColor] = c }
      return NSAttributedString(string: text, attributes: a)
    }
    let title = NSMutableAttributedString(attributedString: line(top + "\n", model.chipLevel))
    title.append(line(bottom, model.fanLevel))
    button.attributedTitle = title
    button.setAccessibilityLabel("Fantastic. \(model.selected.name). Chip \(top), \(model.chipLevel.word). Fans \(bottom == "off" ? "off" : bottom + " RPM").")
  }

  @objc private func toggle() {
    if popover.isShown { return popover.performClose(nil) }
    guard let button = item.button else { return }
    model.refreshAccess()
    // Built fresh and thrown away on close, so nothing is drawn while it's shut.
    popover.contentViewController = NSHostingController(rootView: Panel(openSettings: { [weak self] in self?.openSettings() }).environment(model).environment(shortcuts).environment(updates))
    popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    NSApp.activate()
    popover.contentViewController?.view.window?.makeKey()
  }

  func popoverDidClose(_ notification: Notification) { popover.contentViewController = nil }

  private func openSettings() {
    popover.performClose(nil)
    if settings == nil {
      let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView().environment(model).environment(shortcuts).environment(updates).environment(lid)))
      w.title = "Fantastic Settings"
      w.styleMask = [.titled, .closable]
      w.isReleasedWhenClosed = false
      w.center()
      settings = w
    }
    NSApp.activate()
    settings?.makeKeyAndOrderFront(nil)
  }
}

extension Level {
  var nsColor: NSColor? {
    switch self {
    case .normal: nil
    case .green: .systemGreen
    case .yellow: .systemYellow
    case .orange: .systemOrange
    case .red: .systemRed
    }
  }
  var color: Color { nsColor.map { Color(nsColor: $0) } ?? .primary }
  var word: String { ["Cool", "Cool", "Warm", "Hot", "Very hot"][rawValue] }
}
