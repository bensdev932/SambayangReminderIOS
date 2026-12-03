import Foundation
import UIKit
import UserNotifications
import SambayangDomain

final class IOSLocalNotificationAdapter: NSObject, LocalNotificationPort, UNUserNotificationCenterDelegate, @unchecked Sendable {
    private let tapHandlerLock = NSLock()
    private var tapHandler: (@Sendable (NotificationTap) -> Void)?
    private var isInAppAudioPlayingProvider: (@Sendable () -> Bool) = { false }

    func setTapHandler(_ handler: (@Sendable (NotificationTap) -> Void)?) {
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

    private func readTapHandler() -> (@Sendable (NotificationTap) -> Void)? {
        tapHandlerLock.withLock {
            tapHandler
        }
    }

    func attachDelegate() {
        UNUserNotificationCenter.current().delegate = self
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
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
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
        let prayerStr = info["prayerName"] as? String ?? PrayerName.dhuhr.rawValue

        let tap: NotificationTap
        if type == "post_salah_dua" {
            tap = .postSalahDua(prayerName: prayerStr)
        } else {
            let prayer = PrayerName(rawValue: prayerStr) ?? .dhuhr
            tap = .adhanPrayer(prayer: prayer)
        }

        let handler = readTapHandler()
        handler?(tap)
    }
}
