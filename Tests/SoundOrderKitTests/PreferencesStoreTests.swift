import Foundation
import XCTest

@testable import SoundOrderKit

final class PreferencesStoreTests: XCTestCase {
  func testDecodesPreferencesCreatedBeforePerDeviceVolume() throws {
    let data = Data(
      """
      {
        "version": 1,
        "inputOrder": [],
        "outputOrder": ["speakers"],
        "disabledUIDs": [],
        "knownDevices": {
          "speakers": {
            "uid": "speakers",
            "name": "Speakers",
            "supportsInput": false,
            "supportsOutput": true,
            "isBuiltIn": true
          }
        }
      }
      """.utf8
    )

    let preferences = try JSONDecoder().decode(AppPreferences.self, from: data)

    XCTAssertEqual(preferences.version, 1)
    XCTAssertEqual(preferences.outputOrder, ["speakers"])
    XCTAssertTrue(preferences.preferredOutputVolumes.isEmpty)
    XCTAssertNil(
      preferences.knownDevices["speakers"]?.outputVolumeControlAvailable
    )
  }

  func testMigratesLegacyProductPreferences() throws {
    let currentSuite = "SoundOrderTests.current.\(UUID().uuidString)"
    let legacySuite = "SoundOrderTests.legacy.\(UUID().uuidString)"
    let currentDefaults = try XCTUnwrap(UserDefaults(suiteName: currentSuite))
    let legacyDefaults = try XCTUnwrap(UserDefaults(suiteName: legacySuite))
    defer {
      UserDefaults.standard.removePersistentDomain(forName: currentSuite)
      UserDefaults.standard.removePersistentDomain(forName: legacySuite)
    }

    let legacyPreferences = AppPreferences(
      outputOrder: ["headphones"],
      preferredOutputVolumes: ["headphones": 0.35]
    )
    legacyDefaults.set(
      try JSONEncoder().encode(legacyPreferences),
      forKey: "IOPrioritizer.preferences"
    )
    let store = UserDefaultsPreferencesStore(
      defaults: currentDefaults,
      key: "SoundOrder.preferences",
      legacyDefaults: legacyDefaults
    )

    let migrated = try store.load()

    XCTAssertEqual(migrated.outputOrder, ["headphones"])
    XCTAssertEqual(migrated.preferredOutputVolumes["headphones"], 0.35)
    XCTAssertNotNil(currentDefaults.data(forKey: "SoundOrder.preferences"))
  }
}
