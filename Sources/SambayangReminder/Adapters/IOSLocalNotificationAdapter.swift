import Foundation
import UIKit
import UserNotifications
import SambayangDomain

final class IOSLocalNotificationAdapter: NSObject, LocalNotificationPort, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let waterCategoryId = "WATER_REMINDER"
    static let waterAction250Id = "WATER_LOG_250"
    static let waterAction500Id = "WATER_LOG_500"

    private let tapHandlerLock = NSLock()
    private var tapHandler: (@Sendable (NotificationTap) async -> Void)?
    private var isInAppAudioPlayingProvider: (@Sendable () -> Bool) = { false }

    func setTapHandler(_ handler: (@Sendable (NotificationTap) async -> Void)?) {
        tapHandlerLock.withLock {
            tapHandler = handler
        }
    }

    func setInAppAudioPlayingProvider(_ provider: @escaping @Sendable () -> Bool) {
        tapHandlerLock.withLock {
            isInAppAudioPlayingProvider = provider
        }
    }

    private func readInAppAudioPlaying() -> Bool {
        tapHandlerLock.withLock {
            isInAppAudioPlayingProvider()
        }
    }

    private func readTapHandler() -> (@Sendable (NotificationTap) async -> Void)? {
        tapHandlerLock.withLock {
            tapHandler
        }
    }

    func attachDelegate() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self

        let log250 = UNNotificationAction(
            identifier: Self.waterAction250Id,
            title: "+250 mL Drank",
            options: []
        )
        let log500 = UNNotificationAction(
            identifier: Self.waterAction500Id,
            title: "+500 mL Drank",
            options: []
        )
        let waterCategory = UNNotificationCategory(
            identifier: Self.waterCategoryId,
            actions: [log250, log500],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([waterCategory])
    }

    func probeAuthorization() async -> NotificationProbe {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        let authorized = settings.authorizationStatus == .authorized
            || settings.authorizationStatus == .provisional
            || settings.authorizationStatus == .ephemeral
        let timeSensitive = authorized && settings.timeSensitiveSetting != .disabled
        return NotificationProbe(
            notificationsAuthorized: authorized,
            timeSensitiveEnabled: timeSensitive
        )
    }

    func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(
                options: [.alert, .sound, .badge]
            )
        } catch {
            return false
        }
    }

    func cancelAll() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let prayerIds = pending
            .map(\.identifier)
            .filter {
                $0.hasPrefix("prayer_") || $0.hasPrefix("dua_") || $0.hasPrefix("test_adhan_")
            }
        if !prayerIds.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: prayerIds)
        }
    }

    func cancelWaterReminders() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let waterIds = pending
            .map(\.identifier)
            .filter {
                $0.hasPrefix("water_") || $0.hasPrefix("test_water_")
            }
        if !waterIds.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: waterIds)
        }
    }

    func replaceWaterReminders(
        _ reminders: [ScheduledWaterReminder],
        todayTotalMl: Int,
        dailyGoalMl: Int
    ) async {
        await cancelWaterReminders()
        let center = UNUserNotificationCenter.current()
        let goalText = HydrationEngine.formatLiters(dailyGoalMl)
        let todayText = HydrationEngine.formatLiters(todayTotalMl)

        for reminder in reminders.prefix(HydrationEngine.maxWaterNotificationSlots) {
            guard reminder.fireDate > Date() else { continue }

            let content = UNMutableNotificationContent()
            switch reminder.kind {
            case .suhoor:
                content.title = "🌙 Suhoor Hydration"
                content.body = "Pre-Fajr reminder — drink water before fasting begins (Goal: \(goalText))."
            case .iftarEvening:
                content.title = "💧 Iftar Hydration"
                content.body = "Rehydrate toward your \(goalText) daily goal (Today: \(todayText))."
            case .regular:
                content.title = "💧 Time to Hydrate"
                content.body = "Stay on track for your \(goalText) daily water goal."
            }
            content.sound = .default
            content.interruptionLevel = .active
            content.categoryIdentifier = Self.waterCategoryId
            content.userInfo = ["type": "water_reminder"]

            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: reminder.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    func scheduleTestWaterNotification(at fireDate: Date, dailyGoalMl: Int) async throws {
        let interval = max(1.0, fireDate.timeIntervalSinceNow)
        let content = UNMutableNotificationContent()
        content.title = "💧 Test Water Reminder (5s)"
        content.body = "Goal: \(HydrationEngine.formatLiters(dailyGoalMl)). Long-press or swipe to log +250 mL / +500 mL."
        content.sound = .default
        content.interruptionLevel = .active
        content.categoryIdentifier = Self.waterCategoryId
        content.userInfo = ["type": "water_reminder"]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: "test_water_5s", content: content, trigger: trigger)
        try await UNUserNotificationCenter.current().add(request)
    }

    func schedulePrayerNotification(prayer: PrayerName, at fireDate: Date, locationName: String) async throws {
        guard fireDate > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "🕌 Time for \(prayer.rawValue) Prayer"
        content.body = prayer.isFajr
            ? "As-salatu khayrum minan-nawm — Fajr Adhan in \(locationName)."
            : "Hayya 'alas-salah — \(prayer.rawValue) Adhan time in \(locationName)."
        content.sound = UNNotificationSound(
            named: UNNotificationSoundName(prayer.isFajr ? "fajr_adhan_clip.caf" : "adhan_clip.caf")
        )
        content.interruptionLevel = .timeSensitive
        content.userInfo = [
            "type": "adhan_prayer",
            "prayerName": prayer.rawValue,
        ]

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let id = "prayer_\(prayer.rawValue)_\(Int64(fireDate.timeIntervalSince1970))"
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        try await UNUserNotificationCenter.current().add(request)
    }

    func schedulePostSalahDua(prayer: PrayerName, prayerTime: Date, locationName: String) async throws {
        let fireDate = prayerTime.addingTimeInterval(15 * 60)
        guard fireDate > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "🤲 Post-\(prayer.rawValue) Du'a & Tasbih"
        content.body = "Tap to recite Istighfar, Ayat al-Kursi & 33x Tasbih after \(prayer.rawValue) in \(locationName)."
        content.sound = .default
        content.userInfo = [
            "type": "post_salah_dua",
            "prayerName": prayer.rawValue,
        ]

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let id = "dua_\(prayer.rawValue)_\(Int64(fireDate.timeIntervalSince1970))"
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        try await UNUserNotificationCenter.current().add(request)
    }

    func scheduleTestNotification(at fireDate: Date) async throws {
        let interval = max(1.0, fireDate.timeIntervalSinceNow)
        let content = UNMutableNotificationContent()
        content.title = "🕌 Test Adhan Alarm (5s)"
        content.body = "Lock-screen prayer notification & Adhan sound are active. Tap to play full Adhan."
        content.sound = UNNotificationSound(named: UNNotificationSoundName("adhan_clip.caf"))
        content.interruptionLevel = .timeSensitive
        content.userInfo = [
            "type": "adhan_prayer",
            "prayerName": PrayerName.dhuhr.rawValue,
        ]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: "test_adhan_5s", content: content, trigger: trigger)
        try await UNUserNotificationCenter.current().add(request)
    }

    func openSettings(_ target: SettingsTarget) async {
        await MainActor.run {
            let urlString: String
            switch target {
            case .notificationSettings:
                urlString = UIApplication.openNotificationSettingsURLString
            case .locationSettings, .appSettings:
                urlString = UIApplication.openSettingsURLString
            }
            guard let url = URL(string: urlString) else { return }
            UIApplication.shared.open(url)
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        if readInAppAudioPlaying() {
            return [.banner, .list]
        }
        return [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let info = response.notification.request.content.userInfo
        let type = info["type"] as? String ?? ""

        let tap: NotificationTap
        switch response.actionIdentifier {
        case Self.waterAction250Id:
            tap = .waterQuickLog(milliliters: 250)
        case Self.waterAction500Id:
            tap = .waterQuickLog(milliliters: 500)
        default:
            let prayerStr = info["prayerName"] as? String ?? PrayerName.dhuhr.rawValue
            if type == "water_reminder" {
                tap = .openWaterTracker
            } else if type == "post_salah_dua" {
                tap = .postSalahDua(prayerName: prayerStr)
            } else {
                let prayer = PrayerName(rawValue: prayerStr) ?? .dhuhr
                tap = .adhanPrayer(prayer: prayer)
            }
        }

        let handler = readTapHandler()
        await handler?(tap)
    }
}
