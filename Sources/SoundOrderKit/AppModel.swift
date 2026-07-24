import Combine
import Foundation
import OSLog

public struct DeviceViewState: Identifiable, Equatable, Sendable {
  public var id: String { uid }

  public let uid: String
  public let name: String
  public let isConnected: Bool
  public let isBuiltIn: Bool
  public let isDisabled: Bool
  public let supportsInput: Bool
  public let supportsOutput: Bool
  public let preferredOutputVolume: Float?
  public let outputVolumeControlAvailable: Bool?

  public init(
    uid: String,
    name: String,
    isConnected: Bool,
    isBuiltIn: Bool,
    isDisabled: Bool,
    supportsInput: Bool,
    supportsOutput: Bool,
    preferredOutputVolume: Float?,
    outputVolumeControlAvailable: Bool?
  ) {
    self.uid = uid
    self.name = name
    self.isConnected = isConnected
    self.isBuiltIn = isBuiltIn
    self.isDisabled = isDisabled
    self.supportsInput = supportsInput
    self.supportsOutput = supportsOutput
    self.preferredOutputVolume = preferredOutputVolume
    self.outputVolumeControlAvailable = outputVolumeControlAvailable
  }
}

private struct AppliedOutputVolume: Equatable {
  let uid: String
  let volume: Float?
}

@MainActor
public final class AppModel: ObservableObject {
  @Published public private(set) var snapshot = AudioSnapshot(
    devices: [],
    defaultInputUID: nil,
    defaultOutputUID: nil,
    systemOutputUID: nil
  )
  @Published public private(set) var inputOverrideUID: String?
  @Published public private(set) var outputOverrideUID: String?
  @Published public private(set) var lastError: String?
  @Published public private(set) var launchAtLoginEnabled = false
  @Published private var preferences = AppPreferences()

  private let service: AudioDeviceServing
  private let preferencesStore: PreferencesStoring
  private let launchAtLoginService: LaunchAtLoginServing
  private let policyEngine: DevicePolicyEngine
  private let refreshDelay: Duration
  private let logger = Logger(
    subsystem: "com.hilli.SoundOrder",
    category: "AppModel"
  )

  private var refreshTask: Task<Void, Never>?
  private var hasStarted = false
  private var isMonitoring = false
  private var canPersistPreferences = true
  private var lastAppliedOutputVolume: AppliedOutputVolume?

  public init(
    service: AudioDeviceServing = CoreAudioDeviceService(),
    preferencesStore: PreferencesStoring = UserDefaultsPreferencesStore(),
    launchAtLoginService: LaunchAtLoginServing = SMAppServiceLaunchAtLoginService(),
    policyEngine: DevicePolicyEngine = DevicePolicyEngine(),
    refreshDelay: Duration = .milliseconds(250)
  ) {
    self.service = service
    self.preferencesStore = preferencesStore
    self.launchAtLoginService = launchAtLoginService
    self.policyEngine = policyEngine
    self.refreshDelay = refreshDelay
  }

  deinit {
    refreshTask?.cancel()
    service.stopMonitoring()
  }

  public var hasOverride: Bool {
    inputOverrideUID != nil || outputOverrideUID != nil
  }

  public func start() {
    guard !hasStarted else {
      return
    }
    hasStarted = true

    do {
      preferences = try preferencesStore.load()
    } catch {
      canPersistPreferences = false
      record(error)
    }
    launchAtLoginEnabled = launchAtLoginService.isEnabled
    launchAtLoginEnabled = launchAtLoginService.isEnabled

    performRefresh(clearExistingErrorOnSuccess: false)
  }

  public func refresh() {
    performRefresh(clearExistingErrorOnSuccess: true)
  }

  private func performRefresh(clearExistingErrorOnSuccess: Bool) {
    refreshTask?.cancel()
    refreshTask = nil

    var errors: [Error] = []
    do {
      try ensureMonitoring()
    } catch {
      errors.append(error)
    }

    do {
      let newSnapshot = try service.snapshot()
      if let lastAppliedOutputVolume,
        !newSnapshot.devices.contains(where: {
          $0.uid == lastAppliedOutputVolume.uid
        })
      {
        self.lastAppliedOutputVolume = nil
      }
      let preferencesChanged = mergeKnownDevices(from: newSnapshot)
      snapshot = newSnapshot
      reconcileOverrides()

      if preferencesChanged && canPersistPreferences {
        do {
          try preferencesStore.save(preferences)
        } catch {
          canPersistPreferences = false
          errors.append(error)
        }
      }

      for direction in AudioDirection.allCases {
        do {
          try applyPolicy(for: direction)
        } catch {
          errors.append(error)
        }
      }

    } catch {
      errors.append(error)
    }

    if let firstError = errors.first {
      record(firstError)
    } else if clearExistingErrorOnSuccess {
      lastError = nil
    }
  }

  public func availableDevices(for direction: AudioDirection) -> [DeviceViewState] {
    let connected = Dictionary(uniqueKeysWithValues: snapshot.devices.map { ($0.uid, $0) })
    return preferences.order(for: direction).compactMap { uid in
      guard
        !preferences.disabledUIDs.contains(uid),
        let known = preferences.knownDevices[uid],
        known.supports(direction),
        connected[uid] != nil
      else {
        return nil
      }
      return viewState(for: known, connected: true)
    }
  }

  public func orderedDevices(for direction: AudioDirection) -> [DeviceViewState] {
    let connectedUIDs = Set(snapshot.devices.map(\.uid))
    return preferences.order(for: direction).compactMap { uid in
      guard
        !preferences.disabledUIDs.contains(uid),
        let known = preferences.knownDevices[uid],
        known.supports(direction)
      else {
        return nil
      }
      return viewState(for: known, connected: connectedUIDs.contains(uid))
    }
  }

  public var disabledDevices: [DeviceViewState] {
    let connectedUIDs = Set(snapshot.devices.map(\.uid))
    return preferences.disabledUIDs.compactMap { uid in
      guard let known = preferences.knownDevices[uid] else {
        return nil
      }
      return viewState(for: known, connected: connectedUIDs.contains(uid))
    }.sorted {
      $0.name.localizedStandardCompare($1.name) == .orderedAscending
    }
  }

  public func activeUID(for direction: AudioDirection) -> String? {
    snapshot.defaultUID(for: direction)
  }

  public func deviceName(for uid: String?) -> String {
    guard let uid else {
      return "No device"
    }
    return preferences.knownDevices[uid]?.name ?? "Unknown device"
  }

  public func deviceState(for uid: String?) -> DeviceViewState? {
    guard let uid, let known = preferences.knownDevices[uid] else {
      return nil
    }
    let connected = snapshot.devices.contains { $0.uid == uid }
    return viewState(for: known, connected: connected)
  }

  public func overrideUID(for direction: AudioDirection) -> String? {
    switch direction {
    case .input:
      inputOverrideUID
    case .output:
      outputOverrideUID
    }
  }

  public func selectManually(uid: String, for direction: AudioDirection) {
    guard
      !preferences.disabledUIDs.contains(uid),
      let device = snapshot.devices.first(where: { $0.uid == uid }),
      device.supports(direction)
    else {
      record(AppModelError.unavailableDevice(uid))
      return
    }

    do {
      let didSwitch = try switchDeviceIfNeeded(uid: uid, for: direction)
      setOverride(uid, for: direction)
      if direction == .output {
        try applyPreferredOutputVolumeIfNeeded(to: uid, didSwitch: didSwitch)
      }
      lastError = nil
    } catch {
      record(error)
    }
  }

  public func resumeAutomaticSelection() {
    inputOverrideUID = nil
    outputOverrideUID = nil
    refresh()
  }

  public func disableDevice(uid: String) {
    guard preferences.knownDevices[uid] != nil else {
      return
    }
    preferences.disabledUIDs.insert(uid)
    if inputOverrideUID == uid {
      inputOverrideUID = nil
    }
    if outputOverrideUID == uid {
      outputOverrideUID = nil
    }
    saveAndRefresh()
  }

  public func enableDevice(uid: String) {
    preferences.disabledUIDs.remove(uid)
    saveAndRefresh()
  }

  public func moveDevices(
    fromOffsets: IndexSet,
    toOffset: Int,
    direction: AudioDirection
  ) {
    var enabledOrder = preferences.order(for: direction).filter {
      !preferences.disabledUIDs.contains($0)
    }
    move(&enabledOrder, fromOffsets: fromOffsets, toOffset: toOffset)

    var enabledIterator = enabledOrder.makeIterator()
    let rebuiltOrder = preferences.order(for: direction).compactMap { uid in
      if preferences.disabledUIDs.contains(uid) {
        return uid
      }
      return enabledIterator.next()
    }
    preferences.setOrder(rebuiltOrder, for: direction)
    saveAndRefresh()
  }

  public func setPreferredOutputVolume(uid: String, volume: Float) {
    guard
      let known = preferences.knownDevices[uid],
      known.outputVolumeControlAvailable == true
    else {
      record(CoreAudioDeviceError.outputVolumeUnsupported(uid: uid))
      return
    }

    let clampedVolume = min(max(volume, 0), 1)
    preferences.preferredOutputVolumes[uid] = clampedVolume

    guard canPersistPreferences else {
      record(AppModelError.preferencesUnavailable)
      return
    }

    do {
      try preferencesStore.save(preferences)
      if snapshot.devices.contains(where: { $0.uid == uid }) {
        try service.setOutputVolume(uid: uid, volume: clampedVolume)
        if snapshot.defaultOutputUID == uid {
          lastAppliedOutputVolume = AppliedOutputVolume(
            uid: uid,
            volume: clampedVolume
          )
        }
      }
      lastError = nil
    } catch {
      if snapshot.defaultOutputUID == uid {
        lastAppliedOutputVolume = nil
      }
      record(error)
    }
  }

  public func setLaunchAtLogin(_ enabled: Bool) {
    do {
      try launchAtLoginService.setEnabled(enabled)
      launchAtLoginEnabled = launchAtLoginService.isEnabled
      lastError = nil
    } catch {
      launchAtLoginEnabled = launchAtLoginService.isEnabled
      record(error)
    }
  }

  public func clearError() {
    lastError = nil
  }

  private func scheduleRefresh() {
    refreshTask?.cancel()
    refreshTask = Task { [weak self, refreshDelay] in
      do {
        try await Task.sleep(for: refreshDelay)
      } catch is CancellationError {
        return
      } catch {
        self?.record(error)
        return
      }

      guard !Task.isCancelled else {
        return
      }
      self?.refresh()
    }
  }

  private func ensureMonitoring() throws {
    guard !isMonitoring else {
      return
    }

    try service.startMonitoring { [weak self] in
      Task { @MainActor [weak self] in
        self?.scheduleRefresh()
      }
    }
    isMonitoring = true
  }

  private func applyPolicy(for direction: AudioDirection) throws {
    let decision = policyEngine.selectDevice(
      for: direction,
      from: snapshot.devices,
      orderedUIDs: preferences.order(for: direction),
      disabledUIDs: preferences.disabledUIDs,
      overrideUID: overrideUID(for: direction)
    )

    if decision.clearedUnavailableOverride {
      setOverride(nil, for: direction)
    }
    guard let selectedUID = decision.selectedUID else {
      throw AppModelError.noAvailableDevice(direction)
    }
    let didSwitch = try switchDeviceIfNeeded(uid: selectedUID, for: direction)
    if direction == .output {
      try applyPreferredOutputVolumeIfNeeded(
        to: selectedUID,
        didSwitch: didSwitch
      )
    }
  }

  private func switchDeviceIfNeeded(
    uid: String,
    for direction: AudioDirection
  ) throws -> Bool {
    let needsSwitch: Bool
    switch direction {
    case .input:
      needsSwitch = snapshot.defaultInputUID != uid
    case .output:
      needsSwitch = snapshot.defaultOutputUID != uid || snapshot.systemOutputUID != uid
    }
    guard needsSwitch else {
      return false
    }

    try service.setDefaultDevice(uid: uid, for: direction)
    switch direction {
    case .input:
      snapshot = AudioSnapshot(
        devices: snapshot.devices,
        defaultInputUID: uid,
        defaultOutputUID: snapshot.defaultOutputUID,
        systemOutputUID: snapshot.systemOutputUID
      )
    case .output:
      snapshot = AudioSnapshot(
        devices: snapshot.devices,
        defaultInputUID: snapshot.defaultInputUID,
        defaultOutputUID: uid,
        systemOutputUID: uid
      )
    }
    return true
  }

  private func reconcileOverrides() {
    for direction in AudioDirection.allCases {
      guard let existingOverride = overrideUID(for: direction) else {
        continue
      }

      let availableUIDs = Set(
        snapshot.devices.filter {
          $0.supports(direction) && !preferences.disabledUIDs.contains($0.uid)
        }.map(\.uid)
      )
      guard availableUIDs.contains(existingOverride) else {
        setOverride(nil, for: direction)
        continue
      }

      if let currentUID = snapshot.defaultUID(for: direction),
        currentUID != existingOverride,
        availableUIDs.contains(currentUID)
      {
        setOverride(currentUID, for: direction)
      }
    }
  }

  private func mergeKnownDevices(from newSnapshot: AudioSnapshot) -> Bool {
    let original = preferences

    for device in newSnapshot.devices {
      preferences.knownDevices[device.uid] = KnownAudioDevice(device: device)
      if device.hasOutputVolumeControl,
        preferences.preferredOutputVolumes[device.uid] == nil,
        let outputVolume = device.outputVolume
      {
        preferences.preferredOutputVolumes[device.uid] = min(max(outputVolume, 0), 1)
      }
    }

    for direction in AudioDirection.allCases {
      var order = normalizedOrder(for: direction)
      let currentDefault = newSnapshot.defaultUID(for: direction)
      let currentDevices = newSnapshot.devices.filter { $0.supports(direction) }

      if order.isEmpty {
        order = currentDevices.sorted {
          if $0.uid == currentDefault {
            return true
          }
          if $1.uid == currentDefault {
            return false
          }
          if $0.isBuiltIn != $1.isBuiltIn {
            return !$0.isBuiltIn
          }
          return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }.map(\.uid)
      } else {
        let missing = currentDevices.filter { !order.contains($0.uid) }
        for device in missing {
          insertNewDevice(device, into: &order, for: direction)
        }
      }

      preferences.setOrder(order, for: direction)
    }

    return preferences != original
  }

  private func normalizedOrder(for direction: AudioDirection) -> [String] {
    var seen: Set<String> = []
    return preferences.order(for: direction).filter { uid in
      guard
        seen.insert(uid).inserted,
        let known = preferences.knownDevices[uid]
      else {
        return false
      }
      return known.supports(direction)
    }
  }

  private func insertNewDevice(
    _ device: AudioDevice,
    into order: inout [String],
    for direction: AudioDirection
  ) {
    guard !device.isBuiltIn else {
      order.append(device.uid)
      return
    }

    let builtInIndex = order.firstIndex { uid in
      preferences.knownDevices[uid]?.isBuiltIn == true
        && preferences.knownDevices[uid]?.supports(direction) == true
    }
    order.insert(device.uid, at: builtInIndex ?? order.endIndex)
  }

  private func setOverride(_ uid: String?, for direction: AudioDirection) {
    switch direction {
    case .input:
      inputOverrideUID = uid
    case .output:
      outputOverrideUID = uid
    }
  }

  private func saveAndRefresh() {
    guard canPersistPreferences else {
      record(AppModelError.preferencesUnavailable)
      refresh()
      return
    }

    do {
      try preferencesStore.save(preferences)
    } catch {
      canPersistPreferences = false
      record(error)
      return
    }
    refresh()
  }

  private func viewState(
    for known: KnownAudioDevice,
    connected: Bool
  ) -> DeviceViewState {
    DeviceViewState(
      uid: known.uid,
      name: known.name,
      isConnected: connected,
      isBuiltIn: known.isBuiltIn,
      isDisabled: preferences.disabledUIDs.contains(known.uid),
      supportsInput: known.supportsInput,
      supportsOutput: known.supportsOutput,
      preferredOutputVolume: preferences.preferredOutputVolumes[known.uid],
      outputVolumeControlAvailable: known.outputVolumeControlAvailable
    )
  }

  private func applyPreferredOutputVolumeIfNeeded(
    to uid: String,
    didSwitch: Bool
  ) throws {
    let device = snapshot.devices.first { $0.uid == uid }
    let target = AppliedOutputVolume(
      uid: uid,
      volume: device?.hasOutputVolumeControl == true
        ? preferences.preferredOutputVolumes[uid]
        : nil
    )
    let hardwareVolumeDiffers =
      if let currentVolume = device?.outputVolume,
        let preferredVolume = target.volume
      {
        abs(currentVolume - preferredVolume) > 0.005
      } else {
        false
      }
    guard
      didSwitch || lastAppliedOutputVolume != target || hardwareVolumeDiffers
    else {
      return
    }

    do {
      if let volume = target.volume {
        try service.setOutputVolume(uid: uid, volume: volume)
      }
      lastAppliedOutputVolume = target
    } catch {
      lastAppliedOutputVolume = nil
      throw error
    }
  }

  private func move(
    _ values: inout [String],
    fromOffsets: IndexSet,
    toOffset: Int
  ) {
    let moving = fromOffsets.sorted().map { values[$0] }
    for offset in fromOffsets.sorted(by: >) {
      values.remove(at: offset)
    }
    let removedBeforeDestination = fromOffsets.filter { $0 < toOffset }.count
    let destination = min(
      max(0, toOffset - removedBeforeDestination),
      values.count
    )
    values.insert(contentsOf: moving, at: destination)
  }

  private func record(_ error: Error) {
    lastError = error.localizedDescription
    logger.error("\(error.localizedDescription, privacy: .public)")
  }
}

public enum AppModelError: LocalizedError {
  case noAvailableDevice(AudioDirection)
  case preferencesUnavailable
  case unavailableDevice(String)

  public var errorDescription: String? {
    switch self {
    case .noAvailableDevice(let direction):
      "No enabled \(direction.rawValue) device is available."
    case .preferencesUnavailable:
      "Preferences could not be loaded, so changes cannot be saved."
    case .unavailableDevice(let uid):
      "Audio device \(uid) is unavailable or disabled."
    }
  }
}
