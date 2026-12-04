import Foundation
import XCTest
@testable import SambayangDomain

private actor MockLocalNotifications: LocalNotificationPort {
    var authorized = false
    var timeSensitive = false
    var permissionRequestCount = 0
    var cancelCount = 0
    var scheduledPrayers: [(PrayerName, Date)] = []
    var scheduledDuas: [(PrayerName, Date)] = []
    var scheduledTests: [Date] = []

    func setAuth(authorized: Bool, timeSensitive: Bool = false) {
        self.authorized = authorized
        self.timeSensitive = timeSensitive
    }

    func probeAuthorization() async -> NotificationProbe {
        NotificationProbe(notificationsAuthorized: authorized, timeSensitiveEnabled: timeSensitive)
    }

    func requestAuthorization() async -> Bool {
        permissionRequestCount += 1
        authorized = true
        timeSensitive = true
        return true
    }

    func cancelAll() async {
        cancelCount += 1
        scheduledPrayers.removeAll()
        scheduledDuas.removeAll()
    }

    func schedulePrayerNotification(prayer: PrayerName, at fireDate: Date, locationName: String) async throws {
        scheduledPrayers.append((prayer, fireDate))
    }

    func schedulePostSalahDua(prayer: PrayerName, prayerTime: Date, locationName: String) async throws {
        scheduledDuas.append((prayer, prayerTime))
    }

    func scheduleTestNotification(at fireDate: Date) async throws {
        scheduledTests.append(fireDate)
    }

    func openSettings(_ target: SettingsTarget) async {}
}

private actor MockAlarmKit: AlarmKitPort {
    var supported = false
    var authorized = false
    var scheduledCount = 0
    var cancelledCount = 0

    func configure(supported: Bool, authorized: Bool) {
        self.supported = supported
        self.authorized = authorized
    }

    func probeStatus() async -> AlarmKitProbe {
        AlarmKitProbe(isSupported: supported, isAuthorized: authorized)
    }

    func requestAuthorization() async -> Bool {
        if supported { authorized = true }
        return authorized
    }

    func replaceSchedule(alarms: [ScheduledPrayerAlarm], locationName: String) async throws -> Int {
        scheduledCount = alarms.count
        return alarms.count
    }

    func cancelAll() async {
        cancelledCount += 1
        scheduledCount = 0
    }

    func scheduleTestAlarm(at fireDate: Date) async throws -> Bool {
        supported && authorized
    }
}

private actor MockSystemReadiness: SystemReadinessPort {
    var locationAuthorized = true
    var bgRefreshAvailable = true
    var lowPowerMode = false

    func isLocationAuthorized() async -> Bool { locationAuthorized }
    func isBackgroundRefreshAvailable() async -> Bool { bgRefreshAvailable }
    func isLowPowerModeEnabled() async -> Bool { lowPowerMode }
}

private final class InMemoryStore: KeyValueStorePort, @unchecked Sendable {
    private var dict: [String: String] = [:]
    private let lock = NSLock()

    func string(forKey key: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        return dict[key]
    }

    func set(_ value: String, forKey key: String) {
        lock.lock()
        defer { lock.unlock() }
        dict[key] = value
    }
}

final class CoordinatorTests: XCTestCase {
    func testSequentialPermission60SlotCapAndMute() async {
        let fixedNow = ISO8601DateFormatter().date(from: "2026-10-17T18:00:00Z")!
        let notifMock = MockLocalNotifications()
        let akMock = MockAlarmKit()
        let sysMock = MockSystemReadiness()
        let store = InMemoryStore()

        let coordinator = PrayerAlertCoordinator(
            notifications: notifMock,
            alarmKit: akMock,
            systemReadiness: sysMock,
            store: store,
            nowProvider: { fixedNow },
            timeZoneProvider: { TimeZone(secondsFromGMT: 8 * 3600)! }
        )

        // 1. Deferred when location unresolved; must NOT prompt notifications prematurely
        let deferred = await coordinator.syncSchedule(
            ScheduleSyncRequest(
                enabled: true,
                locationResolved: false,
                coords: .manilaFallback,
                locationName: GeoCoordinates.manilaFallbackName,
                calendarDateKey: "2026-10-18"
            )
        )
        XCTAssertEqual(deferred.status, .deferredLocation)
        let promptsBeforeLoc = await notifMock.permissionRequestCount
        XCTAssertEqual(promptsBeforeLoc, 0)

        // 2. LocalNotification rolling mode caps strictly at 22 prayers + 22 du'as = 44 pending requests
        // (leaving 20 slots under iOS's 64-notification ceiling for up to 18 water reminders + test alert + buffer)
        let scheduled = await coordinator.syncSchedule(
            ScheduleSyncRequest(
                enabled: true,
                locationResolved: true,
                coords: .manilaFallback,
                locationName: GeoCoordinates.manilaFallbackName,
                calendarDateKey: "2026-10-18"
            )
        )
        XCTAssertEqual(scheduled.status, .scheduled)
        XCTAssertEqual(scheduled.mode, .localNotificationRolling)
        XCTAssertEqual(scheduled.prayerAlertCount + scheduled.postSalahDuaCount, 44)

        // 3. Test alarm schedules cleanly for +5s
        let testRes = await coordinator.triggerTestAlarm()
        XCTAssertTrue(testRes.scheduled)
        let testCount = await notifMock.scheduledTests.count
        XCTAssertEqual(testCount, 1)

        // 4. Mute cancels all pending alerts
        let muted = await coordinator.syncSchedule(
            ScheduleSyncRequest(
                enabled: false,
                locationResolved: true,
                coords: .manilaFallback,
                locationName: GeoCoordinates.manilaFallbackName,
                calendarDateKey: "2026-10-18"
            )
        )
        XCTAssertEqual(muted.status, .muted)
        let pCount = await notifMock.scheduledPrayers.count
        XCTAssertEqual(pCount, 0)

        // 5. AlarmKit on iOS 26+ owns prayers without duplicating prayer notifications in UNUserNotificationCenter
        await akMock.configure(supported: true, authorized: true)
        let akScheduled = await coordinator.syncSchedule(
            ScheduleSyncRequest(
                enabled: true,
                locationResolved: true,
                coords: .manilaFallback,
                locationName: GeoCoordinates.manilaFallbackName,
                calendarDateKey: "2026-10-18"
            )
        )
        XCTAssertEqual(akScheduled.status, .scheduled)
        XCTAssertEqual(akScheduled.mode, .alarmKitRolling)
        let localPrayerCount = await notifMock.scheduledPrayers.count
        XCTAssertEqual(localPrayerCount, 0)
        XCTAssertEqual(akScheduled.postSalahDuaCount, 30)
    }
}
