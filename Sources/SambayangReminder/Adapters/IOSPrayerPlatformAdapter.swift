import Foundation
import UIKit
import SambayangDomain

final class UserDefaultsKeyValueStore: KeyValueStorePort, @unchecked Sendable {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func string(forKey key: String) -> String? {
        defaults.string(forKey: key)
    }

    func set(_ value: String, forKey key: String) {
        defaults.set(value, forKey: key)
    }
}

final class IOSSystemReadinessAdapter: SystemReadinessPort, @unchecked Sendable {
    private let locationAuthorizedProvider: @Sendable () async -> Bool

    init(locationAuthorizedProvider: @escaping @Sendable () async -> Bool) {
        self.locationAuthorizedProvider = locationAuthorizedProvider
    }

    func isLocationAuthorized() async -> Bool {
        await locationAuthorizedProvider()
    }

    func isBackgroundRefreshAvailable() async -> Bool {
        await MainActor.run {
            UIApplication.shared.backgroundRefreshStatus == .available
        }
    }

    func isLowPowerModeEnabled() async -> Bool {
        ProcessInfo.processInfo.isLowPowerModeEnabled
    }
}
