import Foundation

public enum SettingsTarget: String, Sendable, Equatable {
    case notificationSettings = "notification_settings"
    case locationSettings = "location_settings"
    case appSettings = "app_settings"
}

public enum RemediationAction: Sendable, Equatable {
    case notifications
    case timeSensitiveOrAlarmKit
    case location
    case backgroundRefresh
}

public struct IOSReadinessStatus: Sendable, Equatable {
    public let notificationsAuthorized: Bool
    public let timeSensitiveOrAlarmKitReady: Bool
    public let locationAuthorized: Bool
    public let backgroundRefreshAvailable: Bool
    public let isAlarmKitSupported: Bool
    public let isLowPowerModeEnabled: Bool
    public let bannerDismissed: Bool

    public var allPassed: Bool {
        notificationsAuthorized
            && timeSensitiveOrAlarmKitReady
            && locationAuthorized
            && backgroundRefreshAvailable
    }

    public init(
        notificationsAuthorized: Bool,
        timeSensitiveOrAlarmKitReady: Bool,
        locationAuthorized: Bool,
        backgroundRefreshAvailable: Bool,
        isAlarmKitSupported: Bool,
        isLowPowerModeEnabled: Bool,
        bannerDismissed: Bool
    ) {
        self.notificationsAuthorized = notificationsAuthorized
        self.timeSensitiveOrAlarmKitReady = timeSensitiveOrAlarmKitReady
        self.locationAuthorized = locationAuthorized
        self.backgroundRefreshAvailable = backgroundRefreshAvailable
        self.isAlarmKitSupported = isAlarmKitSupported
        self.isLowPowerModeEnabled = isLowPowerModeEnabled
        self.bannerDismissed = bannerDismissed
    }

    public static let initial = IOSReadinessStatus(
        notificationsAuthorized: false,
        timeSensitiveOrAlarmKitReady: false,
        locationAuthorized: false,
        backgroundRefreshAvailable: true,
        isAlarmKitSupported: false,
        isLowPowerModeEnabled: false,
        bannerDismissed: false
    )
}

public struct TestAlarmStatus: Sendable, Equatable {
    public let pending: Bool
    public let message: String?

    public static let idle = TestAlarmStatus(pending: false, message: nil)
}

public struct PrayerAlertSnapshot: Sendable, Equatable {
    public let readiness: IOSReadinessStatus
    public let testAlarm: TestAlarmStatus
    public let activeEngineMode: ScheduleEngineMode
    public let scheduledPrayerCount: Int
    public let scheduledDuaCount: Int

    public static let initial = PrayerAlertSnapshot(
        readiness: .initial,
        testAlarm: .idle,
        activeEngineMode: .deferred,
        scheduledPrayerCount: 0,
        scheduledDuaCount: 0
    )
}

public enum NotificationTap: Sendable, Equatable {
    case postSalahDua(prayerName: String)
    case adhanPrayer(prayer: PrayerName)
    case openWaterTracker
    case waterQuickLog(milliliters: Int)
}

public struct ScheduleSyncRequest: Sendable, Equatable {
    public let enabled: Bool
    public let locationResolved: Bool
    public let coords: GeoCoordinates
    public let locationName: String
    public let calendarDateKey: String

    public init(
        enabled: Bool,
        locationResolved: Bool,
        coords: GeoCoordinates,
        locationName: String,
        calendarDateKey: String
    ) {
        self.enabled = enabled
        self.locationResolved = locationResolved
        self.coords = coords
        self.locationName = locationName
        self.calendarDateKey = calendarDateKey
    }
}

public enum ScheduleSyncStatus: String, Sendable, Equatable {
    case scheduled
    case muted
    case permissionDenied = "permission_denied"
    case deferredLocation = "deferred_location"
    case superseded
    case failed
}

public enum ScheduleEngineMode: String, Sendable, Equatable {
    case alarmKitRolling = "alarm_kit_rolling"
    case localNotificationRolling = "local_notification_rolling"
    case deferred
    case none
}

public struct ScheduleSyncOutcome: Sendable, Equatable {
    public let status: ScheduleSyncStatus
    public let mode: ScheduleEngineMode
    public let permissionGranted: Bool
    public let prayerAlertCount: Int
    public let postSalahDuaCount: Int
}

public struct TestAlarmOutcome: Sendable, Equatable {
    public let scheduled: Bool
    public let triggerDate: Date?
    public let reason: String?
}

public struct NotificationProbe: Sendable, Equatable {
    public let notificationsAuthorized: Bool
    public let timeSensitiveEnabled: Bool

    public init(notificationsAuthorized: Bool, timeSensitiveEnabled: Bool) {
        self.notificationsAuthorized = notificationsAuthorized
        self.timeSensitiveEnabled = timeSensitiveEnabled
    }
}

public protocol LocalNotificationPort: Sendable {
    func probeAuthorization() async -> NotificationProbe
    func requestAuthorization() async -> Bool
    func cancelAll() async
    func schedulePrayerNotification(prayer: PrayerName, at fireDate: Date, locationName: String) async throws
    func schedulePostSalahDua(prayer: PrayerName, prayerTime: Date, locationName: String) async throws
    func scheduleTestNotification(at fireDate: Date) async throws
    func openSettings(_ target: SettingsTarget) async
}

public struct AlarmKitProbe: Sendable, Equatable {
    public let isSupported: Bool
    public let isAuthorized: Bool

    public init(isSupported: Bool, isAuthorized: Bool) {
        self.isSupported = isSupported
        self.isAuthorized = isAuthorized
    }

    public static let unsupported = AlarmKitProbe(isSupported: false, isAuthorized: false)
}

public protocol AlarmKitPort: Sendable {
    func probeStatus() async -> AlarmKitProbe
    func requestAuthorization() async -> Bool
    func replaceSchedule(alarms: [ScheduledPrayerAlarm], locationName: String) async throws -> Int
    func cancelAll() async
    func scheduleTestAlarm(at fireDate: Date) async throws -> Bool
}

public protocol SystemReadinessPort: Sendable {
    func isLocationAuthorized() async -> Bool
    func isBackgroundRefreshAvailable() async -> Bool
    func isLowPowerModeEnabled() async -> Bool
}

public protocol KeyValueStorePort: Sendable {
    func string(forKey key: String) -> String?
    func set(_ value: String, forKey key: String)
}

/// Deep actor owning every invariant about how Adhan & Post-Salah notifications reach the iPhone:
/// 1. Sequential permissions (never prompts notifications before `locationResolved == true`, at most once/session).
/// 2. Respects Apple's 64 pending `UNNotificationRequest` limit by capping rolling queue at 6 days (<=30 prayers + <=30 du'as = 60).
/// 3. Uses `AlarmKit` on iOS 26+ when available + authorized for prayers so `UNUserNotificationCenter` only carries +15 min Du'a reminders (no double ringing).
public actor PrayerAlertCoordinator {
    public static let testAlarmDelaySeconds: TimeInterval = 5.0
    public static let maxPendingLocalNotifications: Int = 44
    private static let bannerDismissedKey = "prayer_reliability_banner_dismissed_v1"

    private let notifications: any LocalNotificationPort
    private let alarmKit: any AlarmKitPort
    private let systemReadiness: any SystemReadinessPort
    private let store: any KeyValueStorePort
    private let nowProvider: @Sendable () -> Date
    private let timeZoneProvider: @Sendable () -> TimeZone

    private var snapshot: PrayerAlertSnapshot
    private var permissionRequestedThisSession = false
    private var syncEpoch: UInt64 = 0
    private var readinessDismissed: Bool
    private var onSnapshotChange: (@Sendable (PrayerAlertSnapshot) -> Void)?

    public init(
        notifications: any LocalNotificationPort,
        alarmKit: any AlarmKitPort,
        systemReadiness: any SystemReadinessPort,
        store: any KeyValueStorePort,
        nowProvider: @escaping @Sendable () -> Date = { Date() },
        timeZoneProvider: @escaping @Sendable () -> TimeZone = { .current }
    ) {
        self.notifications = notifications
        self.alarmKit = alarmKit
        self.systemReadiness = systemReadiness
        self.store = store
        self.nowProvider = nowProvider
        self.timeZoneProvider = timeZoneProvider
        let dismissed = store.string(forKey: Self.bannerDismissedKey) == "true"
        self.readinessDismissed = dismissed
        self.snapshot = PrayerAlertSnapshot(
            readiness: IOSReadinessStatus(
                notificationsAuthorized: false,
                timeSensitiveOrAlarmKitReady: false,
                locationAuthorized: false,
                backgroundRefreshAvailable: true,
                isAlarmKitSupported: false,
                isLowPowerModeEnabled: false,
                bannerDismissed: dismissed
            ),
            testAlarm: .idle,
            activeEngineMode: .deferred,
            scheduledPrayerCount: 0,
            scheduledDuaCount: 0
        )
    }

    public func setSnapshotHandler(_ handler: (@Sendable (PrayerAlertSnapshot) -> Void)?) {
        self.onSnapshotChange = handler
        handler?(snapshot)
    }

    public func currentSnapshot() -> PrayerAlertSnapshot {
        snapshot
    }

    public func refreshReadiness() async -> IOSReadinessStatus {
        async let notifProbe = notifications.probeAuthorization()
        async let alarmProbe = alarmKit.probeStatus()
        async let locOk = systemReadiness.isLocationAuthorized()
        async let bgOk = systemReadiness.isBackgroundRefreshAvailable()
        async let lowPower = systemReadiness.isLowPowerModeEnabled()

        let np = await notifProbe
        let ap = await alarmProbe
        let loc = await locOk
        let bg = await bgOk
        let lp = await lowPower

        let timeSensitiveOrAlarmKit = ap.isSupported ? (ap.isAuthorized || np.timeSensitiveEnabled) : np.timeSensitiveEnabled

        let updated = IOSReadinessStatus(
            notificationsAuthorized: np.notificationsAuthorized,
            timeSensitiveOrAlarmKitReady: timeSensitiveOrAlarmKit,
            locationAuthorized: loc,
            backgroundRefreshAvailable: bg,
            isAlarmKitSupported: ap.isSupported,
            isLowPowerModeEnabled: lp,
            bannerDismissed: readinessDismissed
        )
        publishSnapshot(
            PrayerAlertSnapshot(
                readiness: updated,
                testAlarm: snapshot.testAlarm,
                activeEngineMode: snapshot.activeEngineMode,
                scheduledPrayerCount: snapshot.scheduledPrayerCount,
                scheduledDuaCount: snapshot.scheduledDuaCount
            )
        )
        return updated
    }

    public func requestNotificationPermission() async -> Bool {
        permissionRequestedThisSession = true
        let granted = await notifications.requestAuthorization()
        _ = await alarmKit.requestAuthorization()
        _ = await refreshReadiness()
        return granted
    }

    public func remediate(_ action: RemediationAction) async {
        switch action {
        case .notifications:
            let granted = await notifications.requestPermissionOrCheck()
            if !granted {
                await notifications.openSettings(.notificationSettings)
            }
        case .timeSensitiveOrAlarmKit:
            let akGranted = await alarmKit.requestAuthorization()
            if !akGranted {
                await notifications.openSettings(.notificationSettings)
            }
        case .location:
            await notifications.openSettings(.locationSettings)
        case .backgroundRefresh:
            await notifications.openSettings(.appSettings)
        }
        _ = await refreshReadiness()
    }

    public func dismissReadinessBanner() {
        readinessDismissed = true
        store.set("true", forKey: Self.bannerDismissedKey)
        let r = snapshot.readiness
        let updated = IOSReadinessStatus(
            notificationsAuthorized: r.notificationsAuthorized,
            timeSensitiveOrAlarmKitReady: r.timeSensitiveOrAlarmKitReady,
            locationAuthorized: r.locationAuthorized,
            backgroundRefreshAvailable: r.backgroundRefreshAvailable,
            isAlarmKitSupported: r.isAlarmKitSupported,
            isLowPowerModeEnabled: r.isLowPowerModeEnabled,
            bannerDismissed: true
        )
        publishSnapshot(
            PrayerAlertSnapshot(
                readiness: updated,
                testAlarm: snapshot.testAlarm,
                activeEngineMode: snapshot.activeEngineMode,
                scheduledPrayerCount: snapshot.scheduledPrayerCount,
                scheduledDuaCount: snapshot.scheduledDuaCount
            )
        )
    }

    public func syncSchedule(_ request: ScheduleSyncRequest) async -> ScheduleSyncOutcome {
        syncEpoch &+= 1
        let myEpoch = syncEpoch

        if !request.enabled {
            await notifications.cancelAll()
            await alarmKit.cancelAll()
            _ = await refreshReadiness()
            publishEngineCounts(mode: .none, prayers: 0, duas: 0)
            return ScheduleSyncOutcome(
                status: .muted,
                mode: .none,
                permissionGranted: snapshot.readiness.notificationsAuthorized,
                prayerAlertCount: 0,
                postSalahDuaCount: 0
            )
        }

        if !request.locationResolved {
            _ = await refreshReadiness()
            publishEngineCounts(mode: .deferred, prayers: 0, duas: 0)
            return ScheduleSyncOutcome(
                status: .deferredLocation,
                mode: .deferred,
                permissionGranted: snapshot.readiness.notificationsAuthorized,
                prayerAlertCount: 0,
                postSalahDuaCount: 0
            )
        }

        var probe = await notifications.probeAuthorization()
        if !probe.notificationsAuthorized && !permissionRequestedThisSession {
            permissionRequestedThisSession = true
            _ = await notifications.requestAuthorization()
            if myEpoch != syncEpoch {
                return ScheduleSyncOutcome(status: .superseded, mode: .none, permissionGranted: false, prayerAlertCount: 0, postSalahDuaCount: 0)
            }
            probe = await notifications.probeAuthorization()
        }

        let alarmProbe = await alarmKit.probeStatus()
        if !probe.notificationsAuthorized && !(alarmProbe.isSupported && alarmProbe.isAuthorized) {
            _ = await refreshReadiness()
            publishEngineCounts(mode: .none, prayers: 0, duas: 0)
            return ScheduleSyncOutcome(
                status: .permissionDenied,
                mode: .none,
                permissionGranted: false,
                prayerAlertCount: 0,
                postSalahDuaCount: 0
            )
        }

        if myEpoch != syncEpoch {
            return ScheduleSyncOutcome(status: .superseded, mode: .none, permissionGranted: probe.notificationsAuthorized, prayerAlertCount: 0, postSalahDuaCount: 0)
        }

        await notifications.cancelAll()
        let now = nowProvider()
        let tz = timeZoneProvider()

        let rollingAlarms = PrayerCalendar.buildRollingPrayerAlarms(
            coords: request.coords,
            calendarDateKey: request.calendarDateKey,
            now: now,
            daysCount: PrayerCalendar.defaultRollingDays,
            timeZone: tz
        )

        let useAlarmKit = alarmProbe.isSupported && alarmProbe.isAuthorized
        var prayerAlertCount = 0
        var duaCount = 0
        var pendingLocalSlots = 0

        if useAlarmKit {
            do {
                prayerAlertCount = try await alarmKit.replaceSchedule(alarms: rollingAlarms, locationName: request.locationName)
            } catch {
                // Fallback safely if AlarmKit fails at runtime
                await alarmKit.cancelAll()
            }
        } else {
            await alarmKit.cancelAll()
        }

        do {
            // Allocate slots carefully inside iOS 60-notification local ceiling
            if !useAlarmKit || prayerAlertCount == 0 {
                // Interleave Day 0..5 prayers & du'as up to maxPendingLocalNotifications (30 prayers + 30 du'as)
                let maxEach = Self.maxPendingLocalNotifications / 2
                for alarm in rollingAlarms.prefix(maxEach) {
                    if myEpoch != syncEpoch {
                        return ScheduleSyncOutcome(status: .superseded, mode: .localNotificationRolling, permissionGranted: probe.notificationsAuthorized, prayerAlertCount: prayerAlertCount, postSalahDuaCount: duaCount)
                    }
                    try await notifications.schedulePrayerNotification(
                        prayer: alarm.prayerName,
                        at: alarm.fireDate,
                        locationName: request.locationName
                    )
                    prayerAlertCount += 1
                    pendingLocalSlots += 1
                }
            }

            if probe.notificationsAuthorized {
                let remainingBudget = max(0, Self.maxPendingLocalNotifications - pendingLocalSlots)
                for alarm in rollingAlarms.prefix(remainingBudget) {
                    if myEpoch != syncEpoch {
                        return ScheduleSyncOutcome(status: .superseded, mode: useAlarmKit ? .alarmKitRolling : .localNotificationRolling, permissionGranted: true, prayerAlertCount: prayerAlertCount, postSalahDuaCount: duaCount)
                    }
                    try await notifications.schedulePostSalahDua(
                        prayer: alarm.prayerName,
                        prayerTime: alarm.fireDate,
                        locationName: request.locationName
                    )
                    duaCount += 1
                }
            }
        } catch {
            _ = await refreshReadiness()
            return ScheduleSyncOutcome(
                status: .failed,
                mode: useAlarmKit ? .alarmKitRolling : .localNotificationRolling,
                permissionGranted: probe.notificationsAuthorized,
                prayerAlertCount: prayerAlertCount,
                postSalahDuaCount: duaCount
            )
        }

        let mode: ScheduleEngineMode = (useAlarmKit && prayerAlertCount > 0) ? .alarmKitRolling : .localNotificationRolling
        _ = await refreshReadiness()
        publishEngineCounts(mode: mode, prayers: prayerAlertCount, duas: duaCount)

        return ScheduleSyncOutcome(
            status: .scheduled,
            mode: mode,
            permissionGranted: probe.notificationsAuthorized,
            prayerAlertCount: prayerAlertCount,
            postSalahDuaCount: duaCount
        )
    }

    public func triggerTestAlarm() async -> TestAlarmOutcome {
        if snapshot.testAlarm.pending {
            return TestAlarmOutcome(scheduled: false, triggerDate: nil, reason: "already_pending")
        }

        var probe = await notifications.probeAuthorization()
        let akProbe = await alarmKit.probeStatus()
        if !probe.notificationsAuthorized && !(akProbe.isSupported && akProbe.isAuthorized) {
            let granted = await requestNotificationPermission()
            probe = await notifications.probeAuthorization()
            if !granted && !probe.notificationsAuthorized {
                return TestAlarmOutcome(scheduled: false, triggerDate: nil, reason: "permission_denied")
            }
        }

        let triggerDate = nowProvider().addingTimeInterval(Self.testAlarmDelaySeconds)
        publishTestAlarm(
            TestAlarmStatus(
                pending: true,
                message: "Test alarm armed! Lock your screen — triggers in 5 seconds..."
            )
        )

        do {
            if akProbe.isSupported && akProbe.isAuthorized {
                let fired = try await alarmKit.scheduleTestAlarm(at: triggerDate)
                if fired {
                    publishTestAlarm(TestAlarmStatus(pending: false, message: "iOS AlarmKit 5s test alarm scheduled!"))
                    return TestAlarmOutcome(scheduled: true, triggerDate: triggerDate, reason: nil)
                }
            }

            try await notifications.scheduleTestNotification(at: triggerDate)
            publishTestAlarm(
                TestAlarmStatus(
                    pending: false,
                    message: "Test Adhan notification scheduled for 5 seconds from now!"
                )
            )
            return TestAlarmOutcome(scheduled: true, triggerDate: triggerDate, reason: nil)
        } catch {
            publishTestAlarm(
                TestAlarmStatus(
                    pending: false,
                    message: "Could not schedule test alarm: \(error.localizedDescription)"
                )
            )
            return TestAlarmOutcome(scheduled: false, triggerDate: nil, reason: "schedule_error")
        }
    }

    private func publishEngineCounts(mode: ScheduleEngineMode, prayers: Int, duas: Int) {
        publishSnapshot(
            PrayerAlertSnapshot(
                readiness: snapshot.readiness,
                testAlarm: snapshot.testAlarm,
                activeEngineMode: mode,
                scheduledPrayerCount: prayers,
                scheduledDuaCount: duas
            )
        )
    }

    private func publishTestAlarm(_ status: TestAlarmStatus) {
        publishSnapshot(
            PrayerAlertSnapshot(
                readiness: snapshot.readiness,
                testAlarm: status,
                activeEngineMode: snapshot.activeEngineMode,
                scheduledPrayerCount: snapshot.scheduledPrayerCount,
                scheduledDuaCount: snapshot.scheduledDuaCount
            )
        )
    }

    private func publishSnapshot(_ next: PrayerAlertSnapshot) {
        snapshot = next
        onSnapshotChange?(next)
    }
}

private extension LocalNotificationPort {
    func requestPermissionOrCheck() async -> Bool {
        let granted = await requestAuthorization()
        if granted { return true }
        return await probeAuthorization().notificationsAuthorized
    }
}
