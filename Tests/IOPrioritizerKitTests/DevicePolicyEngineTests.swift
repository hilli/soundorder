import XCTest

@testable import IOPrioritizerKit

final class DevicePolicyEngineTests: XCTestCase {
  private let engine = DevicePolicyEngine()

  func testSelectsHighestPriorityAvailableDevice() {
    let decision = engine.selectDevice(
      for: .output,
      from: [
        device("speakers", output: true),
        device("headphones", output: true),
      ],
      orderedUIDs: ["headphones", "speakers"],
      disabledUIDs: [],
      overrideUID: nil
    )

    XCTAssertEqual(decision.selectedUID, "headphones")
    XCTAssertFalse(decision.clearedUnavailableOverride)
  }

  func testSkipsDisabledAndUnsupportedDevices() {
    let decision = engine.selectDevice(
      for: .input,
      from: [
        device("headphones", output: true),
        device("usb-codec", input: true),
        device("microphone", input: true),
      ],
      orderedUIDs: ["headphones", "usb-codec", "microphone"],
      disabledUIDs: ["usb-codec"],
      overrideUID: nil
    )

    XCTAssertEqual(decision.selectedUID, "microphone")
  }

  func testKeepsAvailableOverride() {
    let decision = engine.selectDevice(
      for: .output,
      from: [
        device("speakers", output: true),
        device("headphones", output: true),
      ],
      orderedUIDs: ["headphones", "speakers"],
      disabledUIDs: [],
      overrideUID: "speakers"
    )

    XCTAssertEqual(decision.selectedUID, "speakers")
    XCTAssertFalse(decision.clearedUnavailableOverride)
  }

  func testClearsUnavailableOverrideAndResumesPriority() {
    let decision = engine.selectDevice(
      for: .output,
      from: [device("speakers", output: true)],
      orderedUIDs: ["headphones", "speakers"],
      disabledUIDs: [],
      overrideUID: "headphones"
    )

    XCTAssertEqual(decision.selectedUID, "speakers")
    XCTAssertTrue(decision.clearedUnavailableOverride)
  }

  func testUsesBuiltInDeviceBeforeUnrankedExternalFallback() {
    let decision = engine.selectDevice(
      for: .output,
      from: [
        device("external", output: true),
        device("built-in", output: true, builtIn: true),
      ],
      orderedUIDs: [],
      disabledUIDs: [],
      overrideUID: nil
    )

    XCTAssertEqual(decision.selectedUID, "built-in")
  }

  func testReturnsNilWhenNoDeviceSupportsDirection() {
    let decision = engine.selectDevice(
      for: .input,
      from: [device("speakers", output: true)],
      orderedUIDs: ["speakers"],
      disabledUIDs: [],
      overrideUID: nil
    )

    XCTAssertNil(decision.selectedUID)
  }

  private func device(
    _ uid: String,
    input: Bool = false,
    output: Bool = false,
    builtIn: Bool = false
  ) -> AudioDevice {
    AudioDevice(
      id: UInt32(truncatingIfNeeded: uid.hashValue),
      uid: uid,
      name: uid,
      supportsInput: input,
      supportsOutput: output,
      isBuiltIn: builtIn
    )
  }
}
