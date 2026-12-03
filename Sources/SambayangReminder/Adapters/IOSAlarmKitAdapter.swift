import Foundation
import SwiftUI
import SambayangDomain

#if canImport(AlarmKit)
import AlarmKit
import ActivityKit

@available(iOS 26.0, *)
private struct PrayerAlarmMetadata: AlarmMetadata {
    let prayerName: String
    let locationName: String
}
#endif

final class IOSAlarmKitAdapter: AlarmKitPort, @unchecked Sendable {
    func probeStatus() async -> AlarmKitProbe {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            let state = AlarmManager.shared.authorizationState
            return AlarmKitProbe(isSupported: true, isAuthorized: state == .authorized)
        }
        #endif
        return .unsupported
    }

    func requestAuthorization() async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            do {
                let state = try await AlarmManager.shared.requestAuthorization()
                return state == .authorized
            } catch {
                return false
            }
        }
        #endif
        return false
    }

    func replaceSchedule(alarms: [ScheduledPrayerAlarm], locationName: String) async throws -> Int {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            await cancelAll()
            var scheduled = 0
            for alarm in alarms {
                guard alarm.fireDate > Date() else { continue }
                let alert = AlarmPresentation.Alert(
                    title: LocalizedStringResource(stringLiteral: "🕌 Time for \(alarm.prayerName.rawValue) Prayer"),
                    stopButton: AlarmButton(
                        text: LocalizedStringResource("Stop Adhan"),
                        textColor: .white,
                        systemImageName: "stop.circle.fill"
                    )
                )
                let attributes = AlarmAttributes(
                    presentation: AlarmPresentation(alert: alert),
                    metadata: PrayerAlarmMetadata(
                        prayerName: alarm.prayerName.rawValue,
                        locationName: locationName
                    ),
                    tintColor: Color(hex: "#2563EB")
                )
                let soundFile = alarm.isFajr ? "fajr_adhan_clip.caf" : "adhan_clip.caf"
                let config = AlarmManager.AlarmConfiguration.alarm(
                    schedule: .fixed(alarm.fireDate),
                    attributes: attributes,
                    sound: AlertConfiguration.AlertSound.named(soundFile)
                )
                _ = try await AlarmManager.shared.schedule(id: UUID(), configuration: config)
                scheduled += 1
            }
            return scheduled
        }
        #endif
        return 0
    }

    func cancelAll() async {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            do {
                let existing = try AlarmManager.shared.alarms
                for alarm in existing {
                    try? AlarmManager.shared.cancel(id: alarm.id)
                }
            } catch {
                // Best effort cancellation
            }
        }
        #endif
    }

    func scheduleTestAlarm(at fireDate: Date) async throws -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            let alert = AlarmPresentation.Alert(
                title: LocalizedStringResource("🕌 Test Adhan Alarm (5s)"),
                stopButton: AlarmButton(
                    text: LocalizedStringResource("Stop"),
                    textColor: .white,
                    systemImageName: "stop.circle.fill"
                )
            )
            let attributes = AlarmAttributes(
                presentation: AlarmPresentation(alert: alert),
                metadata: PrayerAlarmMetadata(prayerName: "Test", locationName: "iOS AlarmKit"),
                tintColor: Color(hex: "#2563EB")
            )
            let config = AlarmManager.AlarmConfiguration.alarm(
                schedule: .fixed(fireDate),
                attributes: attributes,
                sound: AlertConfiguration.AlertSound.named("adhan_clip.caf")
            )
            _ = try await AlarmManager.shared.schedule(id: UUID(), configuration: config)
            return true
        }
        #endif
        return false
    }
}
