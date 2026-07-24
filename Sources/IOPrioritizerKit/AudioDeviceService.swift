import CoreAudio
import Foundation

public protocol AudioDeviceServing: AnyObject, Sendable {
  func snapshot() throws -> AudioSnapshot
  func setDefaultDevice(uid: String, for direction: AudioDirection) throws
  func startMonitoring(_ handler: @escaping @Sendable () -> Void) throws
  func stopMonitoring()
}

public enum CoreAudioDeviceError: LocalizedError {
  case osStatus(operation: String, status: OSStatus)
  case missingDevice(uid: String)
  case missingStringProperty(deviceID: AudioDeviceID, selector: AudioObjectPropertySelector)

  public var errorDescription: String? {
    switch self {
    case .osStatus(let operation, let status):
      "\(operation) failed with Core Audio status \(status)."
    case .missingDevice(let uid):
      "Audio device \(uid) is no longer available."
    case .missingStringProperty(let deviceID, let selector):
      "Audio device \(deviceID) has no string property \(selector)."
    }
  }
}

public final class CoreAudioDeviceService: AudioDeviceServing, @unchecked Sendable {
  private let listenerQueue = DispatchQueue(label: "com.hilli.IOPrioritizer.core-audio")
  private var eventHandler: (@Sendable () -> Void)?
  private var isMonitoring = false

  private lazy var propertyListener: AudioObjectPropertyListenerBlock = {
    [weak self] _, _ in
    self?.eventHandler?()
  }

  public init() {}

  deinit {
    stopMonitoring()
  }

  public func snapshot() throws -> AudioSnapshot {
    let devices = try deviceIDs().compactMap { try readDevice($0) }
    let uidByID = Dictionary(uniqueKeysWithValues: devices.map { ($0.id, $0.uid) })

    return AudioSnapshot(
      devices: devices,
      defaultInputUID: try defaultDeviceUID(
        selector: kAudioHardwarePropertyDefaultInputDevice,
        uidByID: uidByID
      ),
      defaultOutputUID: try defaultDeviceUID(
        selector: kAudioHardwarePropertyDefaultOutputDevice,
        uidByID: uidByID
      ),
      systemOutputUID: try defaultDeviceUID(
        selector: kAudioHardwarePropertyDefaultSystemOutputDevice,
        uidByID: uidByID
      )
    )
  }

  public func setDefaultDevice(uid: String, for direction: AudioDirection) throws {
    let current = try snapshot()
    guard
      let device = current.devices.first(where: {
        $0.uid == uid && $0.supports(direction)
      })
    else {
      throw CoreAudioDeviceError.missingDevice(uid: uid)
    }

    switch direction {
    case .input:
      if current.defaultInputUID != uid {
        try setSystemDevice(
          device.id,
          selector: kAudioHardwarePropertyDefaultInputDevice
        )
      }
    case .output:
      if current.defaultOutputUID != uid {
        try setSystemDevice(
          device.id,
          selector: kAudioHardwarePropertyDefaultOutputDevice
        )
      }
      if current.systemOutputUID != uid {
        try setSystemDevice(
          device.id,
          selector: kAudioHardwarePropertyDefaultSystemOutputDevice
        )
      }
    }
  }

  public func startMonitoring(_ handler: @escaping @Sendable () -> Void) throws {
    guard !isMonitoring else {
      eventHandler = handler
      return
    }

    eventHandler = handler
    var addedAddresses: [AudioObjectPropertyAddress] = []

    do {
      for var address in Self.monitoredAddresses {
        let status = AudioObjectAddPropertyListenerBlock(
          AudioObjectID(kAudioObjectSystemObject),
          &address,
          listenerQueue,
          propertyListener
        )
        guard status == noErr else {
          throw CoreAudioDeviceError.osStatus(
            operation: "Register audio-device listener",
            status: status
          )
        }
        addedAddresses.append(address)
      }
      isMonitoring = true
    } catch {
      for var address in addedAddresses {
        AudioObjectRemovePropertyListenerBlock(
          AudioObjectID(kAudioObjectSystemObject),
          &address,
          listenerQueue,
          propertyListener
        )
      }
      eventHandler = nil
      throw error
    }
  }

  public func stopMonitoring() {
    guard isMonitoring else {
      eventHandler = nil
      return
    }

    for var address in Self.monitoredAddresses {
      AudioObjectRemovePropertyListenerBlock(
        AudioObjectID(kAudioObjectSystemObject),
        &address,
        listenerQueue,
        propertyListener
      )
    }
    isMonitoring = false
    eventHandler = nil
  }

  private static let monitoredAddresses = [
    AudioObjectPropertyAddress(
      mSelector: kAudioHardwarePropertyDevices,
      mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain
    ),
    AudioObjectPropertyAddress(
      mSelector: kAudioHardwarePropertyDefaultInputDevice,
      mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain
    ),
    AudioObjectPropertyAddress(
      mSelector: kAudioHardwarePropertyDefaultOutputDevice,
      mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain
    ),
    AudioObjectPropertyAddress(
      mSelector: kAudioHardwarePropertyDefaultSystemOutputDevice,
      mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain
    ),
  ]

  private func deviceIDs() throws -> [AudioDeviceID] {
    var address = Self.monitoredAddresses[0]
    var size: UInt32 = 0
    try check(
      AudioObjectGetPropertyDataSize(
        AudioObjectID(kAudioObjectSystemObject),
        &address,
        0,
        nil,
        &size
      ),
      operation: "Read audio-device list size"
    )

    let count = Int(size) / MemoryLayout<AudioDeviceID>.size
    var devices = [AudioDeviceID](repeating: 0, count: count)
    try devices.withUnsafeMutableBytes { buffer in
      guard let baseAddress = buffer.baseAddress else {
        return
      }
      try check(
        AudioObjectGetPropertyData(
          AudioObjectID(kAudioObjectSystemObject),
          &address,
          0,
          nil,
          &size,
          baseAddress
        ),
        operation: "Read audio-device list"
      )
    }
    return devices
  }

  private func readDevice(_ id: AudioDeviceID) throws -> AudioDevice? {
    let isAlive = try uint32Property(
      deviceID: id,
      selector: kAudioDevicePropertyDeviceIsAlive
    )
    guard isAlive != 0 else {
      return nil
    }

    let uid = try stringProperty(
      deviceID: id,
      selector: kAudioDevicePropertyDeviceUID
    )
    let name = try stringProperty(
      deviceID: id,
      selector: kAudioObjectPropertyName
    )
    let transportType = try uint32Property(
      deviceID: id,
      selector: kAudioDevicePropertyTransportType
    )
    let supportsInput =
      try hasStreams(deviceID: id, scope: kAudioDevicePropertyScopeInput)
      && uint32Property(
        deviceID: id,
        selector: kAudioDevicePropertyDeviceCanBeDefaultDevice,
        scope: kAudioDevicePropertyScopeInput
      ) != 0
    let supportsOutput =
      try hasStreams(deviceID: id, scope: kAudioDevicePropertyScopeOutput)
      && uint32Property(
        deviceID: id,
        selector: kAudioDevicePropertyDeviceCanBeDefaultDevice,
        scope: kAudioDevicePropertyScopeOutput
      ) != 0
      && uint32Property(
        deviceID: id,
        selector: kAudioDevicePropertyDeviceCanBeDefaultSystemDevice,
        scope: kAudioDevicePropertyScopeOutput
      ) != 0

    return AudioDevice(
      id: id,
      uid: uid,
      name: name,
      supportsInput: supportsInput,
      supportsOutput: supportsOutput,
      isBuiltIn: transportType == kAudioDeviceTransportTypeBuiltIn
    )
  }

  private func defaultDeviceUID(
    selector: AudioObjectPropertySelector,
    uidByID: [AudioDeviceID: String]
  ) throws -> String? {
    var address = AudioObjectPropertyAddress(
      mSelector: selector,
      mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain
    )
    var deviceID = AudioDeviceID(kAudioObjectUnknown)
    var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    try check(
      AudioObjectGetPropertyData(
        AudioObjectID(kAudioObjectSystemObject),
        &address,
        0,
        nil,
        &size,
        &deviceID
      ),
      operation: "Read default audio device"
    )
    return uidByID[deviceID]
  }

  private func setSystemDevice(
    _ deviceID: AudioDeviceID,
    selector: AudioObjectPropertySelector
  ) throws {
    var address = AudioObjectPropertyAddress(
      mSelector: selector,
      mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain
    )
    var mutableDeviceID = deviceID
    try check(
      AudioObjectSetPropertyData(
        AudioObjectID(kAudioObjectSystemObject),
        &address,
        0,
        nil,
        UInt32(MemoryLayout<AudioDeviceID>.size),
        &mutableDeviceID
      ),
      operation: "Set default audio device"
    )
  }

  private func stringProperty(
    deviceID: AudioDeviceID,
    selector: AudioObjectPropertySelector
  ) throws -> String {
    var address = AudioObjectPropertyAddress(
      mSelector: selector,
      mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain
    )
    var value: Unmanaged<CFString>?
    var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    try check(
      AudioObjectGetPropertyData(
        deviceID,
        &address,
        0,
        nil,
        &size,
        &value
      ),
      operation: "Read audio-device string property"
    )
    guard let value = value?.takeUnretainedValue() else {
      throw CoreAudioDeviceError.missingStringProperty(
        deviceID: deviceID,
        selector: selector
      )
    }
    return value as String
  }

  private func uint32Property(
    deviceID: AudioDeviceID,
    selector: AudioObjectPropertySelector,
    scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
  ) throws -> UInt32 {
    var address = AudioObjectPropertyAddress(
      mSelector: selector,
      mScope: scope,
      mElement: kAudioObjectPropertyElementMain
    )
    var value: UInt32 = 0
    var size = UInt32(MemoryLayout<UInt32>.size)
    try check(
      AudioObjectGetPropertyData(
        deviceID,
        &address,
        0,
        nil,
        &size,
        &value
      ),
      operation: "Read audio-device integer property"
    )
    return value
  }

  private func hasStreams(
    deviceID: AudioDeviceID,
    scope: AudioObjectPropertyScope
  ) throws -> Bool {
    var address = AudioObjectPropertyAddress(
      mSelector: kAudioDevicePropertyStreams,
      mScope: scope,
      mElement: kAudioObjectPropertyElementMain
    )
    var size: UInt32 = 0
    try check(
      AudioObjectGetPropertyDataSize(
        deviceID,
        &address,
        0,
        nil,
        &size
      ),
      operation: "Read audio-device streams"
    )
    return size >= UInt32(MemoryLayout<AudioStreamID>.size)
  }

  private func check(_ status: OSStatus, operation: String) throws {
    guard status == noErr else {
      throw CoreAudioDeviceError.osStatus(
        operation: operation,
        status: status
      )
    }
  }
}
