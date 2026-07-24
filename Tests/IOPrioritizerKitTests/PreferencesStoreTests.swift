import Foundation
import XCTest

@testable import IOPrioritizerKit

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
}
