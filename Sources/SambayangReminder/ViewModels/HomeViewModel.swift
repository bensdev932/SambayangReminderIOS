import Foundation
import Observation
import SambayangDomain
#if canImport(UIKit)
import UIKit
#endif

@MainActor
@Observable
final class HomeViewModel {
    var currentTime = Date()
    var coords = GeoCoordinates.manilaFallback
    var locationName = GeoCoordinates.manilaFallbackName
    var weather: WeatherData?
    var isLocationResolved = false
    var isRefreshing = false

    var isNotificationsEnabled = true
    var alertSnapshot: PrayerAlertSnapshot = .initial
    var isReliabilityExpanded = false

    var isDuaSheetPresented = false
    var isQiblaSheetPresented = false
    var isUpdateSheetPresented = false
    var updateCheckResult: UpdateCheckResult?
    var isUpdateBannerVisible = false

    let audioPlayer = IOSAdhanAudioPlayer()

    @ObservationIgnored
    let coordinator: PrayerAlertCoordinator
    @ObservationIgnored
    let localNotificationAdapter: IOSLocalNotificationAdapter
    @ObservationIgnored
    private let locationService = IOSLocationWeatherService()
    @ObservationIgnored
    private let store = UserDefaultsKeyValueStore()

    @ObservationIgnored
    private var lastAutoPlayedKey: String?
    @ObservationIgnored
    private var clockTimer: Timer?
    @ObservationIgnored
    private let dismissedUpdateKeyPrefix = "dismissed_update_version_v1_"

    init() {
        let notifAdapter = IOSLocalNotificationAdapter()
        let alarmAdapter = IOSAlarmKitAdapter()
        let locService = self.locationService
        let sysReadiness = IOSSystemReadinessAdapter(
            locationAuthorizedProvider: {
                await MainActor.run { locService.isAuthorized }
            }
        )
        let coord = PrayerAlertCoordinator(
            notifications: notifAdapter,
            alarmKit: alarmAdapter,
            systemReadiness: sysReadiness,
            store: self.store
        )
        self.localNotificationAdapter = notifAdapter
        self.coordinator = coord

        notifAdapter.attachDelegate()
        let playerRef = self.audioPlayer
        notifAdapter.setInAppAudioPlayingProvider {
            playerRef.isPlayingSnapshot
        }
        notifAdapter.setTapHandler { [weak self] tap in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch tap {
                case .postSalahDua:
                    self.isDuaSheetPresented = true
                case .adhanPrayer(let prayer):
                    self.audioPlayer.play(prayer: prayer)
                }
            }
        }
        if let cached = self.locationService.loadCachedSnapshot() {
            self.coords = cached.coords
            self.locationName = cached.locationName
            self.weather = cached.weather
        }

        audioPlayer.onNaturalCompletion = { [weak self] in
            self?.isDuaSheetPresented = true
        }
    }

    var calendarDateKey: String {
        PrayerCalendar.toCalendarDateKey(currentTime)
    }

    var dailyWindow: DailyPrayerWindow {
        PrayerCalendar.computeDailyPrayerWindow(coords: coords, calendarDateKey: calendarDateKey)
    }

    var upcomingPrayer: UpcomingPrayer {
        PrayerCalendar.computeUpcomingPrayer(window: dailyWindow, now: currentTime)
    }

    var islamicEvent: IslamicEventInfo {
        PrayerCalendar.getIslamicEventInfo(now: currentTime)
    }

    var qiblaInfo: QiblaInfo {
        QiblaCalculator.compute(from: coords)
    }

    var isLocationAuthorized: Bool {
        locationService.isAuthorized
    }

    var formattedNextPrayerTime: String {
        PrayerCalendar.formatPrayerTime(upcomingPrayer.targetTime)
    }

    var activePrayerNameLabel: String {
        let playing = audioPlayer.playingPrayer
        if playing == .fajr {
            return "Fajr Adhan (Prayer is Better than Sleep)"
        }
        if let playing {
            return "\(playing.rawValue) Adhan Recitation Playing"
        }
        return "Adhan Recitation Playing"
    }

    func start() async {
        await coordinator.setSnapshotHandler { [weak self] next in
            Task { @MainActor [weak self] in
                self?.alertSnapshot = next
            }
        }

        startClock()

        async let locationWork: Void = resolveLocationAndWeather()
        async let updateWork: Void = checkUpdateOnLaunch()
        _ = await (locationWork, updateWork)
        await syncAlerts()
    }

    func onAppBecameActive() async {
        currentTime = Date()
        _ = await coordinator.refreshReadiness()
        if isLocationResolved {
            await syncAlerts()
        }
    }

    func refreshAll() async {
        isRefreshing = true
        defer { isRefreshing = false }
        await resolveLocationAndWeather()
        await syncAlerts()
        let result = await IOSUpdateService.checkForUpdate()
        applyUpdateResult(result, forceBannerIfAvailable: true)
    }

    func toggleNotifications() async {
        isNotificationsEnabled.toggle()
        await syncAlerts()
    }

    func toggleHeroAdhanPlayback() {
        audioPlayer.togglePlayPause()
    }

    func stopAdhanPlayback() {
        audioPlayer.stop()
    }

    func previewPrayerAdhan(_ prayer: PrayerName) {
        if audioPlayer.playingPrayer == prayer && audioPlayer.isPlaying {
            audioPlayer.togglePlayPause()
        } else {
            audioPlayer.play(prayer: prayer)
        }
    }

    func triggerTestAlarm() async {
        _ = await coordinator.triggerTestAlarm()
    }

    func remediate(_ action: RemediationAction) async {
        await coordinator.remediate(action)
        await syncAlerts()
    }

    func dismissReliabilityBanner() async {
        await coordinator.dismissReadinessBanner()
        isReliabilityExpanded = false
    }

    func dismissUpdateBanner() {
        isUpdateBannerVisible = false
        if let ver = updateCheckResult?.latestVersion {
            store.set("true", forKey: dismissedUpdateKeyPrefix + ver)
        }
    }

    private func resolveLocationAndWeather() async {
        await locationService.loadProgressive { [weak self] update in
            guard let self else { return }
            self.coords = update.coords
            self.locationName = update.locationName
            if let w = update.weather {
                self.weather = w
            }
            if update.isLocationResolved {
                self.isLocationResolved = true
            }
        }
        isLocationResolved = true
    }

    private func syncAlerts() async {
        _ = await coordinator.syncSchedule(
            ScheduleSyncRequest(
                enabled: isNotificationsEnabled,
                locationResolved: isLocationResolved,
                coords: coords,
                locationName: locationName,
                calendarDateKey: calendarDateKey
            )
        )
    }

    private func checkUpdateOnLaunch() async {
        let result = await IOSUpdateService.checkForUpdate()
        applyUpdateResult(result, forceBannerIfAvailable: false)
    }

    private func applyUpdateResult(_ result: UpdateCheckResult, forceBannerIfAvailable: Bool) {
        updateCheckResult = result
        guard result.hasUpdate, let latest = result.latestVersion else {
            isUpdateBannerVisible = false
            return
        }
        if forceBannerIfAvailable {
            isUpdateBannerVisible = true
            return
        }
        let dismissed = store.string(forKey: dismissedUpdateKeyPrefix + latest) == "true"
        isUpdateBannerVisible = !dismissed
    }

    private func startClock() {
        clockTimer?.invalidate()
        clockTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let now = Date()
                self.currentTime = now
                self.evaluateArrival(at: now)
            }
        }
    }

    private func evaluateArrival(at now: Date) {
        guard isNotificationsEnabled else { return }
        let eval = PrayerCalendar.evaluatePrayerArrival(
            window: dailyWindow,
            now: now,
            lastPlayedKey: lastAutoPlayedKey
        )
        lastAutoPlayedKey = eval.nextPlayedKey
        if let arrived = eval.arrivedPrayer {
            audioPlayer.play(prayer: arrived)
        }
    }
}
