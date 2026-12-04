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
    var isHydrationSheetPresented = false
    var isUpdateSheetPresented = false
    var updateCheckResult: UpdateCheckResult?
    var isUpdateBannerVisible = false

    var hydrationState: HydrationStoreState
    var waterTestMessage: String?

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
    private var lastHydrationDateKey: String = ""
    @ObservationIgnored
    private var clockTimer: Timer?
    @ObservationIgnored
    private let dismissedUpdateKeyPrefix = "dismissed_update_version_v1_"

    init() {
        let initialHydration = HydrationEngine.load(from: self.store)
        self.hydrationState = initialHydration
        self.lastHydrationDateKey = PrayerCalendar.toCalendarDateKey(Date())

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
            await self?.handleNotificationTap(tap)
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

    var todayWaterEntries: [WaterIntakeEntry] {
        HydrationEngine.todayEntries(from: hydrationState, on: currentTime)
    }

    var todayWaterTotalMl: Int {
        HydrationEngine.todayTotalMl(from: hydrationState, on: currentTime)
    }

    var waterRemainingMl: Int {
        HydrationEngine.remainingMl(from: hydrationState, on: currentTime)
    }

    var waterProgressFraction: Double {
        HydrationEngine.progressFraction(from: hydrationState, on: currentTime)
    }

    var isWaterGoalReached: Bool {
        HydrationEngine.isGoalReachedToday(state: hydrationState, on: currentTime)
    }

    var isFastingModeActive: Bool {
        HydrationEngine.isFastingActive(settings: hydrationState.settings, on: currentTime)
    }

    var waterLast7Days: [WaterDailySummary] {
        HydrationEngine.last7DaysSummary(state: hydrationState, now: currentTime)
    }

    var waterStreakDays: Int {
        HydrationEngine.currentStreakDays(state: hydrationState, now: currentTime)
    }

    var upcomingWaterReminders: [ScheduledWaterReminder] {
        HydrationEngine.computeUpcomingReminders(
            state: hydrationState,
            coords: coords,
            now: currentTime
        )
    }

    var nextWaterReminderDate: Date? {
        upcomingWaterReminders.first?.fireDate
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
        await syncWaterReminders()
    }

    func onAppBecameActive() async {
        let now = Date()
        currentTime = now
        lastHydrationDateKey = PrayerCalendar.toCalendarDateKey(now)
        _ = await coordinator.refreshReadiness()
        if isLocationResolved {
            await syncAlerts()
        }
        await syncWaterReminders()
    }

    func refreshAll() async {
        isRefreshing = true
        defer { isRefreshing = false }
        await resolveLocationAndWeather()
        await syncAlerts()
        await syncWaterReminders()
        let result = await IOSUpdateService.checkForUpdate()
        applyUpdateResult(result, forceBannerIfAvailable: true)
    }

    func handleNotificationTap(_ tap: NotificationTap) async {
        switch tap {
        case .postSalahDua:
            self.isDuaSheetPresented = true
        case .adhanPrayer(let prayer):
            self.audioPlayer.play(prayer: prayer)
        case .openWaterTracker:
            self.isHydrationSheetPresented = true
        case .waterQuickLog(let milliliters):
            await self.logWater(milliliters: milliliters)
        }
    }

    func logWater(milliliters: Int) async {
        let now = Date()
        currentTime = now
        lastHydrationDateKey = PrayerCalendar.toCalendarDateKey(now)
        hydrationState = HydrationEngine.addIntake(milliliters, at: now, state: hydrationState)
        HydrationEngine.save(hydrationState, to: store, now: now)
        await syncWaterReminders()
    }

    func undoLastWaterEntry() async {
        let now = Date()
        currentTime = now
        hydrationState = HydrationEngine.undoLastTodayEntry(at: now, state: hydrationState)
        HydrationEngine.save(hydrationState, to: store, now: now)
        await syncWaterReminders()
    }

    func resetTodayWater() async {
        let now = Date()
        currentTime = now
        hydrationState = HydrationEngine.resetToday(at: now, state: hydrationState)
        HydrationEngine.save(hydrationState, to: store, now: now)
        await syncWaterReminders()
    }

    func updateWaterSettings(_ nextSettings: WaterSettings) async {
        let now = Date()
        let wasEnabled = hydrationState.settings.remindersEnabled
        hydrationState = HydrationEngine.updateSettings(nextSettings, at: now, state: hydrationState)
        HydrationEngine.save(hydrationState, to: store, now: now)

        if !wasEnabled && hydrationState.settings.remindersEnabled {
            let probe = await localNotificationAdapter.probeAuthorization()
            if !probe.notificationsAuthorized {
                _ = await localNotificationAdapter.requestAuthorization()
                _ = await coordinator.refreshReadiness()
            }
        }
        await syncWaterReminders()
    }

    func triggerTestWaterReminder() async {
        var probe = await localNotificationAdapter.probeAuthorization()
        if !probe.notificationsAuthorized {
            _ = await localNotificationAdapter.requestAuthorization()
            probe = await localNotificationAdapter.probeAuthorization()
            _ = await coordinator.refreshReadiness()
        }
        guard probe.notificationsAuthorized else {
            waterTestMessage = "Enable notification permissions in iOS Settings to test water alerts."
            return
        }
        let triggerDate = Date().addingTimeInterval(5.0)
        do {
            try await localNotificationAdapter.scheduleTestWaterNotification(
                at: triggerDate,
                dailyGoalMl: hydrationState.settings.dailyGoalMl
            )
            waterTestMessage = "Test water reminder scheduled in 5s — long-press or swipe it to try +250 mL / +500 mL."
        } catch {
            waterTestMessage = "Could not schedule test reminder: \(error.localizedDescription)"
        }
    }

    func syncWaterReminders() async {
        guard hydrationState.settings.remindersEnabled else {
            await localNotificationAdapter.cancelWaterReminders()
            return
        }
        let probe = await localNotificationAdapter.probeAuthorization()
        guard probe.notificationsAuthorized else {
            await localNotificationAdapter.cancelWaterReminders()
            return
        }
        let now = Date()
        let reminders = HydrationEngine.computeUpcomingReminders(
            state: hydrationState,
            coords: coords,
            now: now
        )
        let todayTotal = HydrationEngine.todayTotalMl(from: hydrationState, on: now)
        await localNotificationAdapter.replaceWaterReminders(
            reminders,
            todayTotalMl: todayTotal,
            dailyGoalMl: hydrationState.settings.dailyGoalMl
        )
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
                let newDateKey = PrayerCalendar.toCalendarDateKey(now)
                if newDateKey != self.lastHydrationDateKey {
                    self.lastHydrationDateKey = newDateKey
                    await self.syncWaterReminders()
                }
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
