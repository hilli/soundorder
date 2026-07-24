import Darwin
import IOPrioritizerKit

do {
  let snapshot = try CoreAudioDeviceService().snapshot()

  print("Default input:  \(snapshot.defaultInputUID ?? "none")")
  print("Default output: \(snapshot.defaultOutputUID ?? "none")")
  print("System output:  \(snapshot.systemOutputUID ?? "none")")
  print("")

  for device in snapshot.devices.sorted(by: { $0.name < $1.name }) {
    let capabilities = [
      device.supportsInput ? "input" : nil,
      device.supportsOutput ? "output" : nil,
    ].compactMap { $0 }.joined(separator: ", ")
    let builtIn = device.isBuiltIn ? ", built-in" : ""
    let volume: String
    if device.outputVolumeControlAvailable == true {
      let percentage = Int(((device.outputVolume ?? 0) * 100).rounded())
      volume = ", volume \(percentage)%"
    } else if device.outputVolumeControlAvailable == false && device.supportsOutput {
      volume = ", fixed volume"
    } else if device.supportsOutput {
      volume = ", volume unknown"
    } else {
      volume = ""
    }
    print("\(device.name) [\(capabilities)\(builtIn)\(volume)]")
    print("  \(device.uid)")
  }
} catch {
  fputs("Diagnosis failed: \(error.localizedDescription)\n", stderr)
  exit(EXIT_FAILURE)
}
