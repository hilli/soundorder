import AppKit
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
      .frame(maxHeight: .infinity)

      GroupBox("Disabled Devices") {
        if model.disabledDevices.isEmpty {
          Text("No devices are disabled.")
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)
        } else {
          ScrollView {
            LazyVStack(spacing: 8) {
              ForEach(model.disabledDevices) { device in
                HStack {
                  VStack(alignment: .leading, spacing: 4) {
                    deviceStatus(device)
                    capabilityLabels(device)
                  }
                  Spacer()
                  Button("Restore") {
                    model.enableDevice(uid: device.uid)
                  }
                }
              }
            }
            .padding(.trailing, 8)
          }
          .frame(minHeight: 44, maxHeight: 120)
          .scrollIndicators(.visible)
        }
      }

      Divider()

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
    .frame(minWidth: 760, minHeight: 620)
    .task {
      model.start()
    }
    .onAppear {
      DispatchQueue.main.async {
        NSApplication.shared.activate(ignoringOtherApps: true)
      }
    }
  }

  private func priorityList(for direction: AudioDirection) -> some View {
    GroupBox(direction == .output ? "Output" : "Input") {
      List {
        ForEach(model.orderedDevices(for: direction)) { device in
          VStack(alignment: .leading, spacing: 8) {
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

            if direction == .output {
              OutputVolumeControl(model: model, device: device)
            }
          }
          .padding(.vertical, 3)
        }
        .onMove { offsets, destination in
          model.moveDevices(
            fromOffsets: offsets,
            toOffset: destination,
            direction: direction
          )
        }
      }
      .frame(minHeight: 200)
    }
  }

  private func capabilityLabels(_ device: DeviceViewState) -> some View {
    HStack(spacing: 10) {
      if device.supportsInput {
        Label("Input", systemImage: "mic")
      }
      if device.supportsOutput {
        Label("Output", systemImage: "speaker.wave.2")
      }
      if !device.supportsInput && !device.supportsOutput {
        Text("Not selectable")
      }
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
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
