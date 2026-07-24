import XCTest

@testable import IOPrioritizerKit

@MainActor
final class AppModelTests: XCTestCase {
  func testStartSeedsCurrentDefaultsAndKeepsBuiltInFallbackLast() {
    let headphones = device("headphones", output: true)
    let speakers = device("built-in", output: true, builtIn: true)
    let microphone = device("microphone", input: true, builtIn: true)
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers, headphones, microphone],
        input: microphone.uid,
        output: headphones.uid
      )
    )
    let store = InMemoryPreferencesStore()
    let model = makeModel(service: service, store: store)

    model.start()

    XCTAssertEqual(store.preferences.outputOrder, ["headphones", "built-in"])
    XCTAssertEqual(store.preferences.inputOrder, ["microphone"])
    XCTAssertTrue(service.setCalls.isEmpty)
  }

  func testStartAppliesExistingPriorityWithoutRedundantWrites() {
    let headphones = device("headphones", output: true)
    let speakers = device("speakers", output: true)
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers, headphones],
        output: speakers.uid
      )
    )
    let store = InMemoryPreferencesStore(
      preferences: AppPreferences(
        outputOrder: [headphones.uid, speakers.uid]
      )
    )
    let model = makeModel(service: service, store: store)

    model.start()

    XCTAssertEqual(
      service.setCalls,
      [SetCall(uid: headphones.uid, direction: .output)]
    )
    XCTAssertEqual(model.activeUID(for: .output), headphones.uid)
  }

  func testDisconnectedManualOverrideResumesAutomaticSelection() {
    let headphones = device("headphones", output: true)
    let speakers = device("speakers", output: true)
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [headphones, speakers],
        output: headphones.uid
      )
    )
    let store = InMemoryPreferencesStore()
    let model = makeModel(service: service, store: store)
    model.start()

    model.selectManually(uid: speakers.uid, for: .output)
    XCTAssertEqual(model.outputOverrideUID, speakers.uid)

    service.snapshotValue = snapshot(
      devices: [headphones],
      output: headphones.uid
    )
    model.refresh()

    XCTAssertNil(model.outputOverrideUID)
    XCTAssertEqual(model.activeUID(for: .output), headphones.uid)
  }

  func testDisablingActiveDeviceSelectsNextPriority() {
    let display = device("display", output: true)
    let speakers = device("built-in", output: true, builtIn: true)
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [display, speakers],
        output: display.uid
      )
    )
    let store = InMemoryPreferencesStore()
    let model = makeModel(service: service, store: store)
    model.start()

    model.disableDevice(uid: display.uid)

    XCTAssertEqual(model.activeUID(for: .output), speakers.uid)
    XCTAssertEqual(model.disabledDevices.map(\.uid), [display.uid])
    XCTAssertFalse(model.disabledDevices[0].supportsInput)
    XCTAssertTrue(model.disabledDevices[0].supportsOutput)
    XCTAssertEqual(model.availableDevices(for: .output).map(\.uid), [speakers.uid])
  }

  func testExternalSelectionReplacesExistingManualOverride() {
    let headphones = device("headphones", output: true)
    let speakers = device("speakers", output: true)
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [headphones, speakers],
        output: headphones.uid
      )
    )
    let model = makeModel(
      service: service,
      store: InMemoryPreferencesStore()
    )
    model.start()
    model.selectManually(uid: speakers.uid, for: .output)

    service.snapshotValue = snapshot(
      devices: [headphones, speakers],
      output: headphones.uid
    )
    model.refresh()

    XCTAssertEqual(model.outputOverrideUID, headphones.uid)
    XCTAssertEqual(model.activeUID(for: .output), headphones.uid)
  }

  func testMovingDeviceChangesPriorityAndActiveOutput() {
    let speakers = device("speakers", output: true)
    let headphones = device("headphones", output: true)
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers, headphones],
        output: speakers.uid
      )
    )
    let store = InMemoryPreferencesStore()
    let model = makeModel(service: service, store: store)
    model.start()

    model.moveDevices(
      fromOffsets: IndexSet(integer: 1),
      toOffset: 0,
      direction: .output
    )

    XCTAssertEqual(store.preferences.outputOrder, [headphones.uid, speakers.uid])
    XCTAssertEqual(model.activeUID(for: .output), headphones.uid)
  }

  func testNewExternalDeviceIsInsertedBeforeBuiltInFallback() {
    let speakers = device("speakers", output: true)
    let builtIn = device("built-in", output: true, builtIn: true)
    let headphones = device("headphones", output: true)
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers, builtIn],
        output: speakers.uid
      )
    )
    let store = InMemoryPreferencesStore()
    let model = makeModel(service: service, store: store)
    model.start()

    service.snapshotValue = snapshot(
      devices: [speakers, builtIn, headphones],
      output: speakers.uid
    )
    model.refresh()

    XCTAssertEqual(
      store.preferences.outputOrder,
      [speakers.uid, headphones.uid, builtIn.uid]
    )
  }

  func testRetryRegistersMonitoringAfterInitialFailure() {
    let speakers = device("speakers", output: true)
    let microphone = device("microphone", input: true)
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers, microphone],
        input: microphone.uid,
        output: speakers.uid
      )
    )
    service.monitoringFailuresRemaining = 1
    let model = makeModel(
      service: service,
      store: InMemoryPreferencesStore()
    )

    model.start()
    XCTAssertNotNil(model.lastError)
    XCTAssertEqual(service.monitoringAttempts, 1)

    model.refresh()

    XCTAssertNil(model.lastError)
    XCTAssertEqual(service.monitoringAttempts, 2)
    XCTAssertNotNil(service.handler)
  }

  func testFailedManualSelectionDoesNotCreateOverride() {
    let speakers = device("speakers", output: true)
    let headphones = device("headphones", output: true)
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers, headphones],
        output: speakers.uid
      )
    )
    let model = makeModel(
      service: service,
      store: InMemoryPreferencesStore()
    )
    model.start()
    service.setError = TestError.expected

    model.selectManually(uid: headphones.uid, for: .output)

    XCTAssertNil(model.outputOverrideUID)
    XCTAssertEqual(model.activeUID(for: .output), speakers.uid)
    XCTAssertNotNil(model.lastError)
  }

  func testStartSeedsAndAppliesCurrentDeviceVolume() {
    let speakers = device(
      "speakers",
      output: true,
      outputVolume: 0.42,
      hasOutputVolumeControl: true
    )
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers],
        output: speakers.uid
      )
    )
    let store = InMemoryPreferencesStore()
    let model = makeModel(service: service, store: store)

    model.start()

    XCTAssertEqual(store.preferences.preferredOutputVolumes[speakers.uid], 0.42)
    XCTAssertEqual(
      service.volumeCalls,
      [VolumeCall(uid: speakers.uid, volume: 0.42)]
    )
  }

  func testStartAppliesSavedDeviceVolume() {
    let speakers = device(
      "speakers",
      output: true,
      outputVolume: 0.8,
      hasOutputVolumeControl: true
    )
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers],
        output: speakers.uid
      )
    )
    let store = InMemoryPreferencesStore(
      preferences: AppPreferences(
        outputOrder: [speakers.uid],
        preferredOutputVolumes: [speakers.uid: 0.25]
      )
    )
    let model = makeModel(service: service, store: store)

    model.start()

    XCTAssertEqual(
      service.volumeCalls,
      [VolumeCall(uid: speakers.uid, volume: 0.25)]
    )
  }

  func testChangingConnectedDeviceVolumePersistsAndWritesHardware() {
    let speakers = device(
      "speakers",
      output: true,
      outputVolume: 0.5,
      hasOutputVolumeControl: true
    )
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers],
        output: speakers.uid
      )
    )
    let store = InMemoryPreferencesStore()
    let model = makeModel(service: service, store: store)
    model.start()
    service.volumeCalls.removeAll()

    model.setPreferredOutputVolume(uid: speakers.uid, volume: 0.7)

    XCTAssertEqual(store.preferences.preferredOutputVolumes[speakers.uid], 0.7)
    XCTAssertEqual(
      service.volumeCalls,
      [VolumeCall(uid: speakers.uid, volume: 0.7)]
    )
  }

  func testChangingDisconnectedDeviceVolumeOnlyUpdatesPreference() {
    let headphones = device(
      "headphones",
      output: true,
      outputVolume: 0.4,
      hasOutputVolumeControl: true
    )
    let speakers = device("speakers", output: true)
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers],
        output: speakers.uid
      )
    )
    let store = InMemoryPreferencesStore(
      preferences: AppPreferences(
        outputOrder: [headphones.uid, speakers.uid],
        knownDevices: [headphones.uid: KnownAudioDevice(device: headphones)],
        preferredOutputVolumes: [headphones.uid: 0.4]
      )
    )
    let model = makeModel(service: service, store: store)
    model.start()
    service.volumeCalls.removeAll()

    model.setPreferredOutputVolume(uid: headphones.uid, volume: 0.6)

    XCTAssertEqual(store.preferences.preferredOutputVolumes[headphones.uid], 0.6)
    XCTAssertTrue(service.volumeCalls.isEmpty)
  }

  func testFailedConnectedVolumeWriteSurfacesError() {
    let speakers = device(
      "speakers",
      output: true,
      outputVolume: 0.5,
      hasOutputVolumeControl: true
    )
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers],
        output: speakers.uid
      )
    )
    let store = InMemoryPreferencesStore()
    let model = makeModel(service: service, store: store)
    model.start()
    service.volumeError = TestError.expected

    model.setPreferredOutputVolume(uid: speakers.uid, volume: 0.8)

    XCTAssertEqual(store.preferences.preferredOutputVolumes[speakers.uid], 0.8)
    XCTAssertNotNil(model.lastError)
  }

  func testVolumeFailureKeepsSuccessfulManualOverrideAndRetries() {
    let speakers = device("speakers", output: true)
    let headphones = device(
      "headphones",
      output: true,
      outputVolume: 0.4,
      hasOutputVolumeControl: true
    )
    let microphone = device("microphone", input: true)
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers, headphones, microphone],
        input: microphone.uid,
        output: speakers.uid
      )
    )
    let store = InMemoryPreferencesStore(
      preferences: AppPreferences(
        outputOrder: [speakers.uid, headphones.uid],
        preferredOutputVolumes: [headphones.uid: 0.4]
      )
    )
    let model = makeModel(service: service, store: store)
    model.start()
    service.volumeError = TestError.expected

    model.selectManually(uid: headphones.uid, for: .output)

    XCTAssertEqual(model.outputOverrideUID, headphones.uid)
    XCTAssertEqual(model.activeUID(for: .output), headphones.uid)
    XCTAssertNotNil(model.lastError)

    service.volumeError = nil
    model.refresh()

    XCTAssertNil(model.lastError)
    XCTAssertEqual(
      service.volumeCalls.last,
      VolumeCall(uid: headphones.uid, volume: 0.4)
    )
  }

  func testActiveDeviceRestoresSavedVolumeAfterHardwareReset() {
    let speakers = device(
      "speakers",
      output: true,
      outputVolume: 0.5,
      hasOutputVolumeControl: true
    )
    let service = FakeAudioDeviceService(
      snapshot: snapshot(
        devices: [speakers],
        output: speakers.uid
      )
    )
    let model = makeModel(
      service: service,
      store: InMemoryPreferencesStore()
    )
    model.start()
    service.volumeCalls.removeAll()

    service.snapshotValue = snapshot(
      devices: [
        device(
          "speakers",
          output: true,
          outputVolume: 0.2,
          hasOutputVolumeControl: true
        )
      ],
      output: speakers.uid
    )
    model.refresh()

    XCTAssertEqual(
      service.volumeCalls,
      [VolumeCall(uid: speakers.uid, volume: 0.5)]
    )
  }

  private func makeModel(
    service: FakeAudioDeviceService,
    store: InMemoryPreferencesStore
  ) -> AppModel {
    AppModel(
      service: service,
      preferencesStore: store,
      launchAtLoginService: FakeLaunchAtLoginService(),
      refreshDelay: .zero
    )
  }

  private func device(
    _ uid: String,
    input: Bool = false,
    output: Bool = false,
    builtIn: Bool = false,
    outputVolume: Float? = nil,
    hasOutputVolumeControl: Bool = false
  ) -> AudioDevice {
    AudioDevice(
      id: UInt32(truncatingIfNeeded: uid.hashValue),
      uid: uid,
      name: uid,
      supportsInput: input,
      supportsOutput: output,
      isBuiltIn: builtIn,
      outputVolume: outputVolume,
      outputVolumeControlAvailable: hasOutputVolumeControl
    )
  }

  private func snapshot(
    devices: [AudioDevice],
    input: String? = nil,
    output: String? = nil
  ) -> AudioSnapshot {
    AudioSnapshot(
      devices: devices,
      defaultInputUID: input,
      defaultOutputUID: output,
      systemOutputUID: output
    )
  }
}

private struct SetCall: Equatable {
  let uid: String
  let direction: AudioDirection
}

private struct VolumeCall: Equatable {
  let uid: String
  let volume: Float
}

private final class FakeAudioDeviceService: AudioDeviceServing, @unchecked Sendable {
  var snapshotValue: AudioSnapshot
  var setCalls: [SetCall] = []
  var handler: (@Sendable () -> Void)?
  var setError: Error?
  var volumeError: Error?
  var volumeCalls: [VolumeCall] = []
  var monitoringFailuresRemaining = 0
  var monitoringAttempts = 0

  init(snapshot: AudioSnapshot) {
    snapshotValue = snapshot
  }

  func snapshot() throws -> AudioSnapshot {
    snapshotValue
  }

  func setDefaultDevice(uid: String, for direction: AudioDirection) throws {
    if let setError {
      throw setError
    }

    setCalls.append(SetCall(uid: uid, direction: direction))
    switch direction {
    case .input:
      snapshotValue = AudioSnapshot(
        devices: snapshotValue.devices,
        defaultInputUID: uid,
        defaultOutputUID: snapshotValue.defaultOutputUID,
        systemOutputUID: snapshotValue.systemOutputUID
      )
    case .output:
      snapshotValue = AudioSnapshot(
        devices: snapshotValue.devices,
        defaultInputUID: snapshotValue.defaultInputUID,
        defaultOutputUID: uid,
        systemOutputUID: uid
      )
    }
  }

  func setOutputVolume(uid: String, volume: Float) throws {
    if let volumeError {
      throw volumeError
    }
    volumeCalls.append(VolumeCall(uid: uid, volume: volume))
  }

  func startMonitoring(_ handler: @escaping @Sendable () -> Void) throws {
    monitoringAttempts += 1
    if monitoringFailuresRemaining > 0 {
      monitoringFailuresRemaining -= 1
      throw TestError.expected
    }
    self.handler = handler
  }

  func stopMonitoring() {
    handler = nil
  }
}

private enum TestError: LocalizedError {
  case expected

  var errorDescription: String? {
    "Expected test failure."
  }
}

private final class InMemoryPreferencesStore: PreferencesStoring, @unchecked Sendable {
  var preferences: AppPreferences

  init(preferences: AppPreferences = AppPreferences()) {
    self.preferences = preferences
  }

  func load() throws -> AppPreferences {
    preferences
  }

  func save(_ preferences: AppPreferences) throws {
    self.preferences = preferences
  }
}

private final class FakeLaunchAtLoginService: LaunchAtLoginServing, @unchecked Sendable {
  var isEnabled = false

  func setEnabled(_ enabled: Bool) throws {
    isEnabled = enabled
  }
}
