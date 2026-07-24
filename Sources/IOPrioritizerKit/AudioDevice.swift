import Foundation

public enum AudioDirection: String, CaseIterable, Codable, Sendable {
  case input
  case output
}

public struct AudioDevice: Identifiable, Equatable, Hashable, Sendable {
  public let id: UInt32
  public let uid: String
  public let name: String
  public let supportsInput: Bool
  public let supportsOutput: Bool
  public let isBuiltIn: Bool
  public let outputVolume: Float?
  public let outputVolumeControlAvailable: Bool?

  public var hasOutputVolumeControl: Bool {
    outputVolumeControlAvailable == true
  }

  public init(
    id: UInt32,
    uid: String,
    name: String,
    supportsInput: Bool,
    supportsOutput: Bool,
    isBuiltIn: Bool,
    outputVolume: Float? = nil,
    outputVolumeControlAvailable: Bool? = false
  ) {
    self.id = id
    self.uid = uid
    self.name = name
    self.supportsInput = supportsInput
    self.supportsOutput = supportsOutput
    self.isBuiltIn = isBuiltIn
    self.outputVolume = outputVolume
    self.outputVolumeControlAvailable = outputVolumeControlAvailable
  }

  public func supports(_ direction: AudioDirection) -> Bool {
    switch direction {
    case .input:
      supportsInput
    case .output:
      supportsOutput
    }
  }
}

public struct AudioSnapshot: Equatable, Sendable {
  public let devices: [AudioDevice]
  public let defaultInputUID: String?
  public let defaultOutputUID: String?
  public let systemOutputUID: String?

  public init(
    devices: [AudioDevice],
    defaultInputUID: String?,
    defaultOutputUID: String?,
    systemOutputUID: String?
  ) {
    self.devices = devices
    self.defaultInputUID = defaultInputUID
    self.defaultOutputUID = defaultOutputUID
    self.systemOutputUID = systemOutputUID
  }

  public func defaultUID(for direction: AudioDirection) -> String? {
    switch direction {
    case .input:
      defaultInputUID
    case .output:
      defaultOutputUID
    }
  }
}

public struct KnownAudioDevice: Codable, Equatable, Hashable, Identifiable, Sendable {
  public var id: String { uid }

  public let uid: String
  public var name: String
  public var supportsInput: Bool
  public var supportsOutput: Bool
  public var isBuiltIn: Bool
  public var outputVolumeControlAvailable: Bool?

  public init(device: AudioDevice) {
    uid = device.uid
    name = device.name
    supportsInput = device.supportsInput
    supportsOutput = device.supportsOutput
    isBuiltIn = device.isBuiltIn
    outputVolumeControlAvailable = device.outputVolumeControlAvailable
  }

  public func supports(_ direction: AudioDirection) -> Bool {
    switch direction {
    case .input:
      supportsInput
    case .output:
      supportsOutput
    }
  }
}
