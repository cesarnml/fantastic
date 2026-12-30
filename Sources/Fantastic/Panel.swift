import FanCore
import SwiftUI

struct Panel: View {
  @Environment(Model.self) private var model
  @Environment(Shortcuts.self) private var shortcuts
  @Environment(Updates.self) private var updates
  let openSettings: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      readings
      if model.needsHelper { permission } else if model.helperIsSilent { silent } else if let text = problem { Text(text).font(.callout).foregroundStyle(model.noColors ? .primary : Color.orange).fixedSize(horizontal: false, vertical: true) }
      Divider()
      presets
      Divider()
      if let version = updates.ready { Button("Install Fantastic \(version)") { updates.check() }.buttonStyle(.borderedProminent) }
      HStack {
        Button("Settings…", action: openSettings)
        Spacer()
        Button("Version \(About.version)", action: openSettings).font(.caption)
        Spacer()
        Button("Quit") { NSApp.terminate(nil) }
      }
      .buttonStyle(.plain)
      .foregroundStyle(.secondary)
    }
    .padding(16)
    .frame(width: 310)
  }

  private var readings: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text(model.status.chip.map { "\(Int($0))°" } ?? "–")
          .font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit()
          .foregroundStyle(color(model.chipLevel))
          .contentTransition(.numericText())
        VStack(alignment: .leading, spacing: 1) {
          Text(model.chipLevel.word).font(.headline)
          Text(split).font(.caption).foregroundStyle(.secondary).monospacedDigit()
        }
        Spacer()
        Blades(rpm: model.status.rpm ?? 0, tail: Tail(model.selected), noColors: model.noColors)
      }
      ForEach(Array(model.status.fans.enumerated()), id: \.offset) { i, fan in
        row(model.status.fans.count == 2 ? ["Left fan", "Right fan"][i] : "Fan \(i + 1)", fan.rpm < 100 ? "Off" : "\(Int(fan.rpm)) RPM", .normal)
      }
      if let battery = model.status.battery { row("Battery", "\(Int(battery))°C", model.batteryLevel) }
    }
  }

  private func color(_ level: Level) -> Color { model.noColors ? .primary : level.color }

  private var split: String {
    [model.status.cpu.map { "CPU \(Int($0))°" }, model.status.gpu.map { "GPU \(Int($0))°" }].compactMap { $0 }.joined(separator: "  ")
  }

  private func row(_ name: String, _ value: String, _ level: Level) -> some View {
    HStack {
      Text(name).foregroundStyle(.secondary)
      Spacer()
      Text(value).monospacedDigit().foregroundStyle(color(level))
    }
    .font(.callout)
  }

  private var permission: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Let Fantastic run the fans").font(.headline)
      Text("Turn on Fantastic in Login Items. macOS asks for your password once.")
        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      Button("Open Login Items") { model.allowHelper() }.buttonStyle(.borderedProminent)
    }
  }

  private var silent: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Fantastic's fan helper isn't answering, so macOS is running the fans.")
        .font(.callout).foregroundStyle(model.noColors ? .primary : Color.orange).fixedSize(horizontal: false, vertical: true)
      Button("Restart the fan helper") { model.repairHelper() }
    }
  }

  private var problem: String? {
    guard model.selected.curve != nil else { return nil }
    switch model.status.problem {
    case .otherApp: return "Another app is running the fans. Quit that app and Fantastic takes over."
    case .refused: return "This Mac won't let Fantastic run the fans. macOS is running them."
    case .noSensors: return "Fantastic can't read this Mac's temperature. macOS is running the fans."
    case .noFans: return "This Mac has no fans."
    case nil: return nil
    }
  }

  private var presets: some View {
    VStack(alignment: .leading, spacing: 2) {
      ForEach(Preset.all) { preset in
        PresetRow(preset: preset, isOn: preset.id == model.selected.id, keys: shortcuts.text(preset), color: model.noColors ? .primary : Tail(preset).color) { model.select(preset) }
      }
    }
  }
}

private struct PresetRow: View {
  let preset: Preset
  let isOn: Bool
  let keys: String?
  let color: Color
  let select: () -> Void
  @State private var hover = false

  var body: some View {
    Button(action: select) {
      HStack(spacing: 8) {
        TailIcon(tail: Tail(preset)).fill(isOn ? AnyShapeStyle(color) : AnyShapeStyle(.secondary)).frame(width: 24, height: 24)
        VStack(alignment: .leading, spacing: 1) {
          Text(preset.name)
          Text(preset.summary).font(.caption).foregroundStyle(.secondary)
        }
        Spacer(minLength: 0)
        if let keys { Text(keys).font(.callout).foregroundStyle(.secondary) }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isOn ? .isSelected : [])
    .padding(.horizontal, 6).padding(.vertical, 5)
    .background(hover ? AnyShapeStyle(.quaternary.opacity(0.5)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 7))
    .background(isOn ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 7))
    .onHover { hover = $0 }
  }
}

extension Preset {
  var summary: String {
    switch id {
    case "max": "Full blast, 24/7. Loud."
    case "letItBurn": "Apple's way: quiet first, cool later."
    default: "Starts early. Full power at 70°."
    }
  }
}

/// Turns while the fans turn, slowed down so the eye can follow.
private struct Blades: View {
  let rpm: Double
  let tail: Tail
  let noColors: Bool
  @Environment(\.accessibilityReduceMotion) private var still
  @State private var motion = Motion()
  @State private var resting = false

  /// A class, so that moving it on doesn't redraw the view a second time.
  private final class Motion { var spin = Spin() }

  private var off: Bool { rpm < 100 }

  var body: some View {
    TimelineView(.animation(paused: still || resting)) { t in
      TailFan(on: tail, color: noColors ? .primary : tail.color).frame(width: 52, height: 52)
        .rotationEffect(.degrees(still ? 0 : motion.spin.advance(to: t.date.timeIntervalSinceReferenceDate, rpm: rpm)))
    }
    .accessibilityHidden(true)
    // Time to come to a stop before the frames do.
    .task(id: off) {
      if off { try? await Task.sleep(for: .seconds(4)) }
      if !Task.isCancelled { resting = off }
    }
  }
}

/// Which Fantastic this is, and where it comes from.
struct About: View {
  static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"

  var body: some View {
    HStack(spacing: 14) {
      Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 3) {
        Text("Fantastic").font(.title2.bold())
        Text("Version \(Self.version)").foregroundStyle(.secondary).textSelection(.enabled)
        HStack(spacing: 12) {
          Link("Website", destination: URL(string: "https://getfantastic.vercel.app")!)
          Link("What's new", destination: URL(string: "https://github.com/cesarnml/fantastic/releases")!)
          Link("Report a problem", destination: URL(string: "https://github.com/cesarnml/fantastic/issues")!)
        }
        .font(.callout)
      }
    }
  }
}

struct SettingsView: View {
  @Environment(Model.self) private var model
  @Environment(Shortcuts.self) private var shortcuts
  @Environment(Updates.self) private var updates
  @Environment(Lid.self) private var lid

  var body: some View {
    @Bindable var model = model
    @Bindable var lid = lid
    @Bindable var shortcuts = shortcuts
    @Bindable var updates = updates
    Form {
      Section { About() }
      Toggle("Open at login", isOn: $model.opensAtLogin)
      Toggle(isOn: $lid.turnsScreenOff) {
        Text("Turn the screen off when the lid closes")
        Text("For when an app like Amphetamine keeps your Mac awake. Your Mac stays awake.")
      }
      Section("Keyboard shortcuts") {
        Toggle("Switch modes from any app", isOn: $shortcuts.enabled)
        ForEach(Preset.all) { ShortcutField(preset: $0, shortcuts: shortcuts) }.disabled(!shortcuts.enabled)
        if !shortcuts.areStandard { Button("Reset shortcuts") { shortcuts.reset() } }
      }
      Section("Updates") {
        Toggle("Look for a new version every day", isOn: $updates.automatic)
        Button("Check now") { updates.check() }
      }
      Section("Colors") { Toggle("No colors", isOn: $model.noColors) }
      if !model.noColors {
      Section("Chip temperature colors") { levels($model.chipLevels, "°C", 30...100) }
      Section("Fan speed colors, as a share of top speed") { levels($model.fanLevels, "%", 10...100) }
      Button("Reset colors") {
        model.chipLevels = .chip
        model.fanLevels = .fan
      }
      .disabled(model.chipLevels == .chip && model.fanLevels == .fan)
      }
    }
    .formStyle(.grouped)
    .frame(width: 380, height: 640)  // it scrolls, so it fits a small screen
  }

  @ViewBuilder private func levels(_ l: Binding<Levels>, _ unit: String, _ range: ClosedRange<Double>) -> some View {
    let v = l.wrappedValue
    Stepper("Green from \(Int(v.green))\(unit)", value: l.green, in: range.lowerBound...max(range.lowerBound, v.yellow - 1))
    Stepper("Yellow from \(Int(v.yellow))\(unit)", value: l.yellow, in: (v.green + 1)...(v.orange - 1))
    Stepper("Orange from \(Int(v.orange))\(unit)", value: l.orange, in: (v.yellow + 1)...(v.red - 1))
    Stepper("Red from \(Int(v.red))\(unit)", value: l.red, in: (v.orange + 1)...range.upperBound)
  }
}
