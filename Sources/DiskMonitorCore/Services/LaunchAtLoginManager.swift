import Foundation
import ServiceManagement
import Combine

/// Manages registration of the application in macOS login items using SMAppService.
@MainActor
public final class LaunchAtLoginManager: ObservableObject {
    public static let shared = LaunchAtLoginManager()

    @Published public private(set) var isEnabled: Bool = false

    private init() {
        checkStatus()
    }

    /// Queries the system status for login item registration.
    public func checkStatus() {
        isEnabled = SMAppService.mainApp.status == .enabled
    }

    /// Enables or disables launch at login.
    public func setEnabled(_ enable: Bool) {
        do {
            if enable {
                if SMAppService.mainApp.status == .enabled {
                    isEnabled = true
                    return
                }
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("Failed to update launch at login status: \(error)")
        }
        checkStatus()
    }

    /// Toggles launch at login state.
    public func toggle() {
        setEnabled(!isEnabled)
    }
}
