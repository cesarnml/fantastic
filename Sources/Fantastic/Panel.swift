import FanCore
import SwiftUI

struct Panel: View {
  @Environment(Model.self) private var model
  let openSettings: () -> Void
  @State private var editing: Preset?

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      if let editing {
        PresetEditor(preset: editing, isNew: !model.custom.contains { $0.id == editing.id }) { self.editing = nil }
      } else {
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
        Blades(rpm: model.status.rpm ?? 0).foregroundStyle(model.fanLevel.color)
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
      ForEach(model.presets) { preset in
        PresetRow(preset: preset, isOn: preset.id == model.selected.id, isCustom: model.custom.contains { $0.id == preset.id },
                  select: { model.select(preset) }, edit: { editing = preset })
      }
      Button { editing = .custom(name: "", start: 50, full: 75) } label: { Label("New preset", systemImage: "plus") }
        .buttonStyle(.plain).foregroundStyle(.secondary).font(.callout).padding(.top, 6).padding(.leading, 6)
    }
  }
}

private struct PresetRow: View {
  let preset: Preset
  let isOn, isCustom: Bool
  let select, edit: () -> Void
  @State private var hover = false

  var body: some View {
    HStack(spacing: 8) {
      Button(action: select) {
        HStack(spacing: 8) {
          Image(systemName: isOn ? "checkmark.circle.fill" : "circle").foregroundStyle(isOn ? Color.accentColor : .secondary)
          VStack(alignment: .leading, spacing: 1) {
            Text(preset.name)
            Text(preset.summary).font(.caption).foregroundStyle(.secondary)
          }
          Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(isOn ? .isSelected : [])
      if isCustom {
        Button("Edit", systemImage: "slider.horizontal.3", action: edit).labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
      }
    }
    .padding(.horizontal, 6).padding(.vertical, 5)
    .background(hover ? AnyShapeStyle(.quaternary.opacity(0.5)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 7))
    .onHover { hover = $0 }
  }
}

extension Preset {
  var summary: String {
    switch id {
    case "apple": return "macOS runs the fans"
    case "quiet": return "Quiet unless the Mac gets very hot"
    case "coolLap": return "Cooler and louder. Full speed at 70°"
    case "fullBlast": return "As fast as they go. Loud."
    default: return "Starts at \(Int(curve?.points.first?.temperature ?? 0))°, full speed at \(Int(curve?.points.last?.temperature ?? 0))°"
    }
  }
}

private struct PresetEditor: View {
  @Environment(Model.self) private var model
  let preset: Preset
  let isNew: Bool
  let done: () -> Void
  @State private var name: String
  @State private var start: Double
  @State private var full: Double

  init(preset: Preset, isNew: Bool, done: @escaping () -> Void) {
    self.preset = preset
    self.isNew = isNew
    self.done = done
    _name = State(initialValue: preset.name)
    _start = State(initialValue: preset.curve?.points.first?.temperature ?? 50)
    _full = State(initialValue: preset.curve?.points.last?.temperature ?? 75)
  }

  private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(isNew ? "New preset" : "Edit preset").font(.headline)
      TextField("Name", text: $name).textFieldStyle(.roundedBorder)
      slider("Start the fans at", $start, 35...80)
      slider("Full speed at", $full, 45...90)
      HStack {
        if !isNew { Button("Delete", role: .destructive) { model.delete(preset); done() } }
        Spacer()
        Button("Cancel", action: done).keyboardShortcut(.cancelAction)
        Button("Save") {
          model.save(.custom(id: preset.id, name: trimmed, start: start, full: full))
          done()
        }
        .keyboardShortcut(.defaultAction).disabled(trimmed.isEmpty)
      }
    }
    .onChange(of: start) { if full < start + 5 { full = start + 5 } }
    .onChange(of: full) { if start > full - 5 { start = full - 5 } }
  }

  private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack { Text(title); Spacer(); Text("\(Int(value.wrappedValue))°C").monospacedDigit() }.font(.callout)
      Slider(value: Binding(get: { value.wrappedValue }, set: { value.wrappedValue = $0.rounded() }), in: range).accessibilityLabel(title)
    }
  }
}

/// Turns while the fans turn, slowed down so the eye can follow.
private struct Blades: View {
  let rpm: Double
  @Environment(\.accessibilityReduceMotion) private var still

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: still || rpm < 100)) { t in
      Image(systemName: "fanblades.fill").font(.system(size: 30))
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
