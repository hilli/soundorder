import Foundation

public struct AppPreferences: Codable, Equatable, Sendable {
  public static let currentVersion = 2

  public var version: Int
  public var inputOrder: [String]
  public var outputOrder: [String]
  public var disabledUIDs: Set<String>
  public var knownDevices: [String: KnownAudioDevice]
  public var preferredOutputVolumes: [String: Float]

  public init(
    version: Int = currentVersion,
    inputOrder: [String] = [],
    outputOrder: [String] = [],
    disabledUIDs: Set<String> = [],
    knownDevices: [String: KnownAudioDevice] = [:],
    preferredOutputVolumes: [String: Float] = [:]
  ) {
    self.version = version
    self.inputOrder = inputOrder
    self.outputOrder = outputOrder
    self.disabledUIDs = disabledUIDs
    self.knownDevices = knownDevices
    self.preferredOutputVolumes = preferredOutputVolumes
  }

  private enum CodingKeys: String, CodingKey {
    case version
    case inputOrder
    case outputOrder
    case disabledUIDs
    case knownDevices
    case preferredOutputVolumes
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
    inputOrder = try container.decodeIfPresent([String].self, forKey: .inputOrder) ?? []
    outputOrder = try container.decodeIfPresent([String].self, forKey: .outputOrder) ?? []
    disabledUIDs =
      try container.decodeIfPresent(Set<String>.self, forKey: .disabledUIDs) ?? []
    knownDevices =
      try container.decodeIfPresent([String: KnownAudioDevice].self, forKey: .knownDevices) ?? [:]
    preferredOutputVolumes =
      try container.decodeIfPresent([String: Float].self, forKey: .preferredOutputVolumes) ?? [:]
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(version, forKey: .version)
    try container.encode(inputOrder, forKey: .inputOrder)
    try container.encode(outputOrder, forKey: .outputOrder)
    try container.encode(disabledUIDs, forKey: .disabledUIDs)
    try container.encode(knownDevices, forKey: .knownDevices)
    try container.encode(preferredOutputVolumes, forKey: .preferredOutputVolumes)
  }

  public func order(for direction: AudioDirection) -> [String] {
    switch direction {
    case .input:
      inputOrder
    case .output:
      outputOrder
    }
  }

  public mutating func setOrder(_ order: [String], for direction: AudioDirection) {
    switch direction {
    case .input:
      inputOrder = order
    case .output:
      outputOrder = order
    }
  }
}

public protocol PreferencesStoring: Sendable {
  func load() throws -> AppPreferences
  func save(_ preferences: AppPreferences) throws
}

public enum PreferencesStoreError: LocalizedError {
  case unsupportedVersion(Int)

  public var errorDescription: String? {
    switch self {
    case .unsupportedVersion(let version):
      "Preferences version \(version) is newer than this app supports."
    }
  }
}

public final class UserDefaultsPreferencesStore: PreferencesStoring, @unchecked Sendable {
  private let defaults: UserDefaults
  private let key: String
  private let legacyDefaults: UserDefaults?
  private let legacyKey: String
  private let encoder = JSONEncoder()
  private let decoder = JSONDecoder()

  public convenience init() {
    self.init(
      defaults: .standard,
      key: "SoundOrder.preferences",
      legacyDefaults: UserDefaults(suiteName: "com.hilli.IOPrioritizer"),
      legacyKey: "IOPrioritizer.preferences"
    )
  }

  public init(
    defaults: UserDefaults,
    key: String,
    legacyDefaults: UserDefaults? = nil,
    legacyKey: String = "IOPrioritizer.preferences"
  ) {
    self.defaults = defaults
    self.key = key
    self.legacyDefaults = legacyDefaults
    self.legacyKey = legacyKey
  }

  public func load() throws -> AppPreferences {
    let currentData = defaults.data(forKey: key)
    let data = currentData ?? legacyDefaults?.data(forKey: legacyKey)
    guard let data else {
      return AppPreferences()
    }

    var preferences = try decoder.decode(AppPreferences.self, from: data)
    guard preferences.version <= AppPreferences.currentVersion else {
      throw PreferencesStoreError.unsupportedVersion(preferences.version)
    }
    preferences.version = AppPreferences.currentVersion
    if currentData == nil {
      defaults.set(try encoder.encode(preferences), forKey: key)
    }
    return preferences
  }

  public func save(_ preferences: AppPreferences) throws {
    defaults.set(try encoder.encode(preferences), forKey: key)
  }
}
