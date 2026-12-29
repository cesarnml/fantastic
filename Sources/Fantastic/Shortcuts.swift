// The ways to switch without the panel: global shortcuts, and fantastic:// links for Raycast.
import AppKit
import Carbon
import FanCore
import Observation
import SwiftUI

extension Preset {
  /// fantastic://fantastic, fantastic://max and fantastic://burn
  var link: String { ["max": "max", "letItBurn": "burn"][id] ?? "fantastic" }
  init?(link url: URL) {
    guard url.scheme == "fantastic", let p = Preset.all.first(where: { $0.link == url.host()?.lowercased() }) else { return nil }
    self = p
  }
}

struct Shortcut: Codable, Equatable {
  var code: UInt32
  var modifiers: UInt32
  var key: String

  static func standard(_ preset: Preset) -> Shortcut {
    let (code, key) = switch preset.id {
    case Preset.max.id: (kVK_ANSI_M, "M")
    case Preset.letItBurn.id: (kVK_ANSI_B, "B")
    default: (kVK_ANSI_F, "F")
    }
    return Shortcut(code: UInt32(code), modifiers: UInt32(controlKey | optionKey | cmdKey), key: key)
  }

  init(code: UInt32, modifiers: UInt32, key: String) { (self.code, self.modifiers, self.key) = (code, modifiers, key) }

  /// Nil unless Control, Option or Command is held, so nobody loses a plain letter.
  init?(_ event: NSEvent) {
    var m = 0
    if event.modifierFlags.contains(.control) { m |= controlKey }
    if event.modifierFlags.contains(.option) { m |= optionKey }
    if event.modifierFlags.contains(.command) { m |= cmdKey }
    guard m != 0, let key = event.charactersIgnoringModifiers?.uppercased(), let c = key.unicodeScalars.first, c.isASCII, c.value > 32, c.value < 127 else { return nil }
    if event.modifierFlags.contains(.shift) { m |= shiftKey }
    self.init(code: UInt32(event.keyCode), modifiers: UInt32(m), key: key)
  }

  var text: String {
    [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")].filter { modifiers & UInt32($0.0) != 0 }.map(\.1).joined() + key
  }
}

/// Global shortcuts, from any app. Carbon's hot keys need no permission, and nothing runs until one is pressed.
@Observable final class Shortcuts {
  private static let signature = OSType(0x46414E54)  // "FANT"
  private(set) var keys: [String: Shortcut]
  /// Shortcuts that macOS or another app wouldn't let us have.
  private(set) var taken: Set<String> = []
  var enabled: Bool { didSet { UserDefaults.standard.set(!enabled, forKey: "shortcutsOff"); update() } }

  @ObservationIgnored var pressed: ((Preset) -> Void)?
  @ObservationIgnored private var refs: [EventHotKeyRef] = []
  @ObservationIgnored private var installed = false
  /// The mode whose new shortcut we're waiting for.
  private(set) var recording: String?
  @ObservationIgnored private var monitor: Any?
  @ObservationIgnored private var ends: [NSObjectProtocol] = []

  init() {
    let saved = UserDefaults.standard.data(forKey: "shortcuts").flatMap { try? JSONDecoder().decode([String: Shortcut].self, from: $0) } ?? [:]
    keys = Dictionary(uniqueKeysWithValues: Preset.all.map { ($0.id, saved[$0.id] ?? .standard($0)) })
    enabled = !UserDefaults.standard.bool(forKey: "shortcutsOff")
  }

  /// What to show beside a mode, or nil when its shortcut doesn't work.
  func text(_ preset: Preset) -> String? { enabled && !taken.contains(preset.id) ? keys[preset.id]?.text : nil }

  func set(_ shortcut: Shortcut, for preset: Preset) {
    // Two modes can't share one, so the other mode takes this one's old shortcut.
    if let other = keys.first(where: { $0.key != preset.id && $0.value.code == shortcut.code && $0.value.modifiers == shortcut.modifiers }) {
      keys[other.key] = keys[preset.id]
    }
    keys[preset.id] = shortcut
    save()
  }

  func reset() {
    keys = Dictionary(uniqueKeysWithValues: Preset.all.map { ($0.id, .standard($0)) })
    save()
  }

  var areStandard: Bool { Preset.all.allSatisfy { keys[$0.id] == .standard($0) } }

  private func save() {
    UserDefaults.standard.set(try? JSONEncoder().encode(keys), forKey: "shortcuts")
    update()
  }

  /// Takes the next shortcut pressed in Settings. Ours are off meanwhile, so one in use can be pressed.
  /// Closing the window or leaving it ends this too, or they would stay off.
  func listen(for preset: Preset) {
    stop()
    release()
    recording = preset.id
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      if event.keyCode == UInt16(kVK_Escape) { self?.stop(); return nil }
      guard let new = Shortcut(event) else { return nil }
      self?.set(new, for: preset)
      self?.stop()
      return nil
    }
    ends = [NSWindow.willCloseNotification, NSWindow.didResignKeyNotification, NSApplication.didResignActiveNotification].map {
      NotificationCenter.default.addObserver(forName: $0, object: nil, queue: .main) { [weak self] _ in self?.stop() }
    }
  }

  func stop() {
    guard recording != nil else { return }
    recording = nil
    if let monitor { NSEvent.removeMonitor(monitor) }
    monitor = nil
    ends.forEach(NotificationCenter.default.removeObserver)
    ends = []
    update()
  }

  private func release() {
    refs.forEach { UnregisterEventHotKey($0) }
    refs = []
  }

  func update() {
    release()
    taken = []
    guard enabled else { return }
    install()
    for (i, preset) in Preset.all.enumerated() {
      guard let key = keys[preset.id] else { continue }
      var ref: EventHotKeyRef?
      if RegisterEventHotKey(key.code, key.modifiers, EventHotKeyID(signature: Self.signature, id: UInt32(i)), GetApplicationEventTarget(), 0, &ref) == noErr, let ref {
        refs.append(ref)
      } else {
        taken.insert(preset.id)
      }
    }
  }

  private func install() {
    guard !installed else { return }
    var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    installed = InstallEventHandler(GetApplicationEventTarget(), { _, event, info in
      var id = EventHotKeyID()
      guard let info, GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
        id.signature == Shortcuts.signature, Preset.all.indices.contains(Int(id.id)) else { return OSStatus(eventNotHandledErr) }
      Unmanaged<Shortcuts>.fromOpaque(info).takeUnretainedValue().pressed?(Preset.all[Int(id.id)])
      return noErr
    }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil) == noErr
  }
}

/// A button that takes the next shortcut you press.
struct ShortcutField: View {
  let preset: Preset
  let shortcuts: Shortcuts

  var body: some View {
    let recording = shortcuts.recording == preset.id
    LabeledContent(preset.name) {
      Button(recording ? "Press the new shortcut" : shortcuts.keys[preset.id]?.text ?? "") { recording ? shortcuts.stop() : shortcuts.listen(for: preset) }
        .monospacedDigit()
      if !recording, shortcuts.enabled, shortcuts.taken.contains(preset.id) { Text("Another app uses this one").font(.caption).foregroundStyle(.secondary) }
    }
  }
}

/// A short message near the bottom of the screen, because the menu bar icon may be hidden.
final class Message {
  private var panel: NSPanel?
  private var hiding: DispatchWorkItem?

  func show(_ preset: Preset, color: Color, note: String?) {
    hiding?.cancel()
    let tail = Tail(preset)
    let view = NSHostingView(rootView: HStack(spacing: 12) {
      TailIcon(tail: tail).fill(color).frame(width: 28, height: 28)
      VStack(alignment: .leading, spacing: 1) {
        Text(preset.name).font(.system(size: 15, weight: .semibold))
        if let note { Text(note).font(.callout).foregroundStyle(.secondary) }
      }
    }.padding(.horizontal, 20).padding(.vertical, 12).background(.regularMaterial, in: .capsule).padding(16).fixedSize())
    let size = view.fittingSize
    let p = panel ?? NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    panel = p
    p.level = .statusBar
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    p.ignoresMouseEvents = true
    p.isOpaque = false
    p.backgroundColor = .clear
    p.hidesOnDeactivate = false
    p.isReleasedWhenClosed = false
    p.contentView = view
    let area = (NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main)?.visibleFrame ?? .zero
    p.setFrame(NSRect(x: (area.midX - size.width / 2).rounded(), y: area.minY + 80, width: size.width, height: size.height), display: true)
    p.orderFrontRegardless()
    let hide = DispatchWorkItem { [weak self] in
      self?.panel?.orderOut(nil)
      self?.panel = nil
    }
    hiding = hide
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: hide)
  }
}
