import IOPrioritizerKit
import SwiftUI

@main
struct IOPrioritizerApp: App {
  @StateObject private var model = AppModel()

  var body: some Scene {
    MenuBarExtra("IO Prioritizer", systemImage: "waveform.circle") {
      MenuContentView(model: model)
    }
    .menuBarExtraStyle(.window)

    Settings {
      SettingsView(model: model)
    }
  }
}
