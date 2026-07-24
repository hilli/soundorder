import Foundation

public struct AppPreferences: Codable, Equatable, Sendable {
  public static let currentVersion = 1

  public var version: Int
  public var inputOrder: [String]
  public var outputOrder: [String]
  public var disabledUIDs: Set<String>
  public var knownDevices: [String: KnownAudioDevice]

  public init(
    version: Int = currentVersion,
    inputOrder: [String] = [],
    outputOrder: [String] = [],
    disabledUIDs: Set<String> = [],
    knownDevices: [String: KnownAudioDevice] = [:]
  ) {
    self.version = version
    self.inputOrder = inputOrder
    self.outputOrder = outputOrder
    self.disabledUIDs = disabledUIDs
    self.knownDevices = knownDevices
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
  private let encoder = JSONEncoder()
  private let decoder = JSONDecoder()

  public init(
    defaults: UserDefaults = .standard,
    key: String = "IOPrioritizer.preferences"
  ) {
    self.defaults = defaults
    self.key = key
  }

  public func load() throws -> AppPreferences {
    guard let data = defaults.data(forKey: key) else {
      return AppPreferences()
    }

    let preferences = try decoder.decode(AppPreferences.self, from: data)
    guard preferences.version <= AppPreferences.currentVersion else {
      throw PreferencesStoreError.unsupportedVersion(preferences.version)
    }
    return preferences
  }

  public func save(_ preferences: AppPreferences) throws {
    defaults.set(try encoder.encode(preferences), forKey: key)
  }
}
