import AppKit
import IOPrioritizerKit
import SwiftUI

struct MenuContentView: View {
  @ObservedObject var model: AppModel
  @Environment(\.openSettings) private var openSettings

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      directionSection(.output)
      Divider()
      directionSection(.input)

      if model.hasOverride {
        Button("Resume Automatic Selection") {
          model.resumeAutomaticSelection()
        }
        .buttonStyle(.borderedProminent)
        .frame(maxWidth: .infinity)
      }

      if let error = model.lastError {
        errorView(error)
      }

      Divider()

      HStack {
        Button("Settings") {
          openSettings()
          DispatchQueue.main.async {
            NSApplication.shared.activate(ignoringOtherApps: true)
          }
        }
        Spacer()
        Button("Quit") {
          NSApplication.shared.terminate(nil)
        }
      }
    }
    .padding(16)
    .frame(width: 340)
    .task {
      model.start()
    }
  }

  @ViewBuilder
  private func directionSection(_ direction: AudioDirection) -> some View {
    let activeUID = model.activeUID(for: direction)
    let overrideUID = model.overrideUID(for: direction)
    let devices = model.availableDevices(for: direction)

    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Label(
          direction == .output ? "Output" : "Input",
          systemImage: direction == .output ? "speaker.wave.2" : "mic"
        )
        .font(.headline)

        Spacer()

        Text(overrideUID == nil ? "Automatic" : "Override")
          .font(.caption)
          .foregroundStyle(overrideUID == nil ? Color.secondary : Color.orange)
      }

      Text(model.deviceName(for: activeUID))
        .font(.subheadline)
        .foregroundStyle(.secondary)

      if direction == .output, let activeDevice = model.deviceState(for: activeUID) {
        OutputVolumeControl(
          model: model,
          device: activeDevice,
          compact: true
        )
      }

      if devices.isEmpty {
        Text("No enabled devices are connected.")
          .font(.caption)
          .foregroundStyle(.secondary)
      } else {
        ForEach(devices) { device in
          Button {
            model.selectManually(uid: device.uid, for: direction)
          } label: {
            HStack {
              Image(systemName: activeUID == device.uid ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(
                  activeUID == device.uid ? Color.accentColor : Color.secondary
                )
              Text(device.name)
                .lineLimit(1)
              Spacer()
              if overrideUID == device.uid {
                Image(systemName: "pin.fill")
                  .foregroundStyle(.orange)
              }
            }
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .padding(.vertical, 3)
        }
      }
    }
  }

  private func errorView(_ error: String) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Label(error, systemImage: "exclamationmark.triangle.fill")
        .font(.caption)
        .foregroundStyle(.red)

      HStack {
        Button("Retry") {
          model.refresh()
        }
        Button("Dismiss") {
          model.clearError()
        }
      }
      .controlSize(.small)
    }
    .padding(10)
    .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
  }
}
