import IOPrioritizerKit
import SwiftUI

struct OutputVolumeControl: View {
  @ObservedObject var model: AppModel
  let device: DeviceViewState
  var compact = false

  var body: some View {
    if device.outputVolumeControlAvailable == true,
      device.preferredOutputVolume != nil
    {
      HStack(spacing: 8) {
        Image(systemName: "speaker.wave.1")
          .foregroundStyle(.secondary)

        Slider(
          value: Binding(
            get: {
              Double(device.preferredOutputVolume ?? 1)
            },
            set: { volume in
              model.setPreferredOutputVolume(
                uid: device.uid,
                volume: Float(volume)
              )
            }
          ),
          in: 0...1
        )

        Text("\(Int(((device.preferredOutputVolume ?? 1) * 100).rounded()))%")
          .font(.caption.monospacedDigit())
          .foregroundStyle(.secondary)
          .frame(width: 36, alignment: .trailing)
      }
      .controlSize(.small)
      .frame(maxWidth: compact ? 280 : .infinity)
    } else if device.outputVolumeControlAvailable == true {
      Label("Volume level unavailable", systemImage: "exclamationmark.circle")
        .font(.caption)
        .foregroundStyle(.secondary)
    } else if device.outputVolumeControlAvailable == false {
      Label("Fixed volume", systemImage: "speaker.slash")
        .font(.caption)
        .foregroundStyle(.secondary)
    } else {
      Label("Volume available when reconnected", systemImage: "questionmark.circle")
        .font(.caption)
        .foregroundStyle(.secondary)
    }
  }
}
