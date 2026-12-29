import FanCore
import SwiftUI

struct Panel: View {
  @Environment(Model.self) private var model
  let openSettings: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      readings
      if model.needsHelper { permission } else if model.helperIsSilent { silent } else if let text = problem { Text(text).font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true) }
      Divider()
      presets
      Divider()
      HStack {
        Button("Settings…", action: openSettings)
        Spacer()
        Button("Quit") { NSApp.terminate(nil) }
      }
      .buttonStyle(.plain)
      .foregroundStyle(.secondary)
    }
    .padding(16)
    .frame(width: 290)
  }

  private var readings: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text(model.status.chip.map { "\(Int($0))°" } ?? "–")
          .font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit()
          .foregroundStyle(model.chipLevel.color)
          .contentTransition(.numericText())
        VStack(alignment: .leading, spacing: 1) {
          Text(model.chipLevel.word).font(.headline)
          Text(split).font(.caption).foregroundStyle(.secondary).monospacedDigit()
        }
        Spacer()
        Blades(rpm: model.status.rpm ?? 0, tail: Tail(model.selected))
      }
      ForEach(Array(model.status.fans.enumerated()), id: \.offset) { i, fan in
        row(model.status.fans.count == 2 ? ["Left fan", "Right fan"][i] : "Fan \(i + 1)", fan.rpm < 100 ? "Off" : "\(Int(fan.rpm)) RPM", .normal)
      }
      if let battery = model.status.battery { row("Battery", "\(Int(battery))°C", model.batteryLevel) }
    }
  }

  private var split: String {
    [model.status.cpu.map { "CPU \(Int($0))°" }, model.status.gpu.map { "GPU \(Int($0))°" }].compactMap { $0 }.joined(separator: "  ")
  }

  private func row(_ name: String, _ value: String, _ level: Level) -> some View {
    HStack {
      Text(name).foregroundStyle(.secondary)
      Spacer()
      Text(value).monospacedDigit().foregroundStyle(level.color)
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
        .font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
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
        PresetRow(preset: preset, isOn: preset.id == model.selected.id) { model.select(preset) }
      }
    }
  }
}

private struct PresetRow: View {
  let preset: Preset
  let isOn: Bool
  let select: () -> Void
  @State private var hover = false

  var body: some View {
    Button(action: select) {
      HStack(spacing: 8) {
        TailIcon(tail: Tail(preset)).fill(isOn ? AnyShapeStyle(Tail(preset).color) : AnyShapeStyle(.secondary)).frame(width: 24, height: 24)
        VStack(alignment: .leading, spacing: 1) {
          Text(preset.name)
          Text(preset.summary).font(.caption).foregroundStyle(.secondary)
        }
        Spacer(minLength: 0)
        if isOn { Image(systemName: "checkmark").font(.callout.weight(.semibold)).foregroundStyle(.secondary) }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isOn ? .isSelected : [])
    .padding(.horizontal, 6).padding(.vertical, 5)
    .background(hover ? AnyShapeStyle(.quaternary.opacity(0.5)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 7))
    .onHover { hover = $0 }
  }
}

extension Preset {
  var summary: String {
    switch id {
    case "max": "Full speed, all the time. Loud."
    case "letItBurn": "Apple's way: quiet first, cool later."
    default: "Starts early. Full power at 70°."
    }
  }
}

/// Turns while the fans turn, slowed down so the eye can follow.
private struct Blades: View {
  let rpm: Double
  let tail: Tail
  @Environment(\.accessibilityReduceMotion) private var still

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: still || rpm < 100)) { t in
      TailFan(on: tail).frame(width: 52, height: 52)
        .rotationEffect(.degrees(still || rpm < 100 ? 0 : (t.date.timeIntervalSinceReferenceDate * rpm / 10).truncatingRemainder(dividingBy: 360)))
    }
    .accessibilityHidden(true)
  }
}

struct SettingsView: View {
  @Environment(Model.self) private var model

  var body: some View {
    @Bindable var model = model
    Form {
      Toggle("Open at login", isOn: $model.opensAtLogin)
      Section("Chip temperature colors") { levels($model.chipLevels, "°C", 30...100) }
      Section("Fan speed colors, as a share of top speed") { levels($model.fanLevels, "%", 10...100) }
      Button("Reset colors") {
        model.chipLevels = .chip
        model.fanLevels = .fan
      }
      .disabled(model.chipLevels == .chip && model.fanLevels == .fan)
    }
    .formStyle(.grouped)
    .frame(width: 380)
    .fixedSize(horizontal: false, vertical: true)
  }

  @ViewBuilder private func levels(_ l: Binding<Levels>, _ unit: String, _ range: ClosedRange<Double>) -> some View {
    let v = l.wrappedValue
    Stepper("Yellow from \(Int(v.yellow))\(unit)", value: l.yellow, in: range.lowerBound...(v.orange - 1))
    Stepper("Orange from \(Int(v.orange))\(unit)", value: l.orange, in: (v.yellow + 1)...(v.red - 1))
    Stepper("Red from \(Int(v.red))\(unit)", value: l.red, in: (v.orange + 1)...range.upperBound)
  }
}
