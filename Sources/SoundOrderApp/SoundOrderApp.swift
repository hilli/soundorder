import SoundOrderKit
import SwiftUI

@main
struct SoundOrderApp: App {
  @StateObject private var model = AppModel()

  var body: some Scene {
    MenuBarExtra("SoundOrder", systemImage: "waveform.circle") {
      MenuContentView(model: model)
    }
    .menuBarExtraStyle(.window)

    Settings {
      SettingsView(model: model)
    }
  }
}
