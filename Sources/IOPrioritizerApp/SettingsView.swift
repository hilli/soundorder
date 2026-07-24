import IOPrioritizerKit
import SwiftUI

struct SettingsView: View {
  @ObservedObject var model: AppModel

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Device Priorities")
        .font(.title2.bold())

      Text("Drag devices into priority order. Disconnected devices keep their position.")
        .foregroundStyle(.secondary)

      HStack(alignment: .top, spacing: 16) {
        priorityList(for: .output)
        priorityList(for: .input)
      }

      GroupBox("Disabled Devices") {
        if model.disabledDevices.isEmpty {
          Text("No devices are disabled.")
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)
        } else {
          VStack(spacing: 8) {
            ForEach(model.disabledDevices) { device in
              HStack {
                deviceStatus(device)
                Spacer()
                Button("Restore") {
                  model.enableDevice(uid: device.uid)
                }
              }
            }
          }
          .padding(.vertical, 6)
        }
      }

      Toggle(
        "Launch IO Prioritizer at login",
        isOn: Binding(
          get: { model.launchAtLoginEnabled },
          set: { enabled in
            model.setLaunchAtLogin(enabled)
          }
        )
      )
    }
    .padding(20)
    .frame(minWidth: 760, minHeight: 560)
    .task {
      model.start()
    }
  }

  private func priorityList(for direction: AudioDirection) -> some View {
    GroupBox(direction == .output ? "Output" : "Input") {
      List {
        ForEach(model.orderedDevices(for: direction)) { device in
          HStack {
            deviceStatus(device)
            Spacer()
            Button {
              model.disableDevice(uid: device.uid)
            } label: {
              Image(systemName: "nosign")
            }
            .buttonStyle(.borderless)
            .help("Disable \(device.name)")
          }
        }
        .onMove { offsets, destination in
          model.moveDevices(
            fromOffsets: offsets,
            toOffset: destination,
            direction: direction
          )
        }
      }
      .frame(minHeight: 280)
    }
  }

  private func deviceStatus(_ device: DeviceViewState) -> some View {
    HStack(spacing: 8) {
      Image(systemName: device.isConnected ? "circle.fill" : "circle")
        .font(.system(size: 8))
        .foregroundStyle(device.isConnected ? .green : .secondary)
      Text(device.name)
        .lineLimit(1)
      if device.isBuiltIn {
        Text("Built-in")
          .font(.caption2)
          .foregroundStyle(.secondary)
      }
    }
  }
}
