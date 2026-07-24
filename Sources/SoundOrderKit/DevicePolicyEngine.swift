import Foundation

public struct PolicyDecision: Equatable, Sendable {
  public let selectedUID: String?
  public let clearedUnavailableOverride: Bool

  public init(selectedUID: String?, clearedUnavailableOverride: Bool) {
    self.selectedUID = selectedUID
    self.clearedUnavailableOverride = clearedUnavailableOverride
  }
}

public struct DevicePolicyEngine: Sendable {
  public init() {}

  public func selectDevice(
    for direction: AudioDirection,
    from devices: [AudioDevice],
    orderedUIDs: [String],
    disabledUIDs: Set<String>,
    overrideUID: String?
  ) -> PolicyDecision {
    let available = devices.filter {
      $0.supports(direction) && !disabledUIDs.contains($0.uid)
    }
    let byUID = Dictionary(uniqueKeysWithValues: available.map { ($0.uid, $0) })

    if let overrideUID, byUID[overrideUID] != nil {
      return PolicyDecision(
        selectedUID: overrideUID,
        clearedUnavailableOverride: false
      )
    }

    for uid in orderedUIDs where byUID[uid] != nil {
      return PolicyDecision(
        selectedUID: uid,
        clearedUnavailableOverride: overrideUID != nil
      )
    }

    let fallback = available.sorted {
      if $0.isBuiltIn != $1.isBuiltIn {
        return $0.isBuiltIn
      }
      return $0.name.localizedStandardCompare($1.name) == .orderedAscending
    }.first

    return PolicyDecision(
      selectedUID: fallback?.uid,
      clearedUnavailableOverride: overrideUID != nil
    )
  }
}
