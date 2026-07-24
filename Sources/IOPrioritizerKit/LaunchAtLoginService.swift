import ServiceManagement

public enum LaunchAtLoginError: LocalizedError {
  case requiresApproval

  public var errorDescription: String? {
    switch self {
    case .requiresApproval:
      "Launch at Login needs approval in System Settings > General > Login Items."
    }
  }
}

public protocol LaunchAtLoginServing: Sendable {
  var isEnabled: Bool { get }
  func setEnabled(_ enabled: Bool) throws
}

public struct SMAppServiceLaunchAtLoginService: LaunchAtLoginServing {
  public init() {}

  public var isEnabled: Bool {
    SMAppService.mainApp.status == .enabled
  }

  public func setEnabled(_ enabled: Bool) throws {
    if enabled {
      guard SMAppService.mainApp.status != .enabled else {
        return
      }
      try SMAppService.mainApp.register()
      guard SMAppService.mainApp.status == .enabled else {
        throw LaunchAtLoginError.requiresApproval
      }
    } else {
      guard SMAppService.mainApp.status != .notRegistered else {
        return
      }
      try SMAppService.mainApp.unregister()
    }
  }
}
