import Foundation

public struct WaterSettings: Codable, Sendable, Equatable {
    public var dailyGoalMl: Int
    public var remindersEnabled: Bool
    public var intervalMinutes: Int
    public var startMinutesFromMidnight: Int
    public var endMinutesFromMidnight: Int
    public var fastingModeEnabled: Bool
    public var autoFastingInRamadan: Bool
    public var fastingCutoffMinutesFromMidnight: Int

    public static let `default` = WaterSettings(
        dailyGoalMl: 2500,
        remindersEnabled: true,
        intervalMinutes: 120,
        startMinutesFromMidnight: 7 * 60,
        endMinutesFromMidnight: 21 * 60,
        fastingModeEnabled: false,
        autoFastingInRamadan: true,
        fastingCutoffMinutesFromMidnight: 23 * 60
    )

    public init(
        dailyGoalMl: Int = 2500,
        remindersEnabled: Bool = true,
        intervalMinutes: Int = 120,
        startMinutesFromMidnight: Int = 7 * 60,
        endMinutesFromMidnight: Int = 21 * 60,
        fastingModeEnabled: Bool = false,
        autoFastingInRamadan: Bool = true,
        fastingCutoffMinutesFromMidnight: Int = 23 * 60
    ) {
        self.dailyGoalMl = min(5000, max(1000, dailyGoalMl))
        self.remindersEnabled = remindersEnabled
        self.intervalMinutes = min(360, max(30, intervalMinutes))
        self.startMinutesFromMidnight = min(1439, max(0, startMinutesFromMidnight))
        self.endMinutesFromMidnight = min(1439, max(0, endMinutesFromMidnight))
        self.fastingModeEnabled = fastingModeEnabled
        self.autoFastingInRamadan = autoFastingInRamadan
        self.fastingCutoffMinutesFromMidnight = min(1439, max(0, fastingCutoffMinutesFromMidnight))
    }
}

public struct WaterIntakeEntry: Codable, Sendable, Equatable, Identifiable {
    public let id: String
    public let timestamp: Date
    public let milliliters: Int
    public let dateKey: String

    public init(id: String, timestamp: Date, milliliters: Int, dateKey: String) {
        self.id = id
        self.timestamp = timestamp
        self.milliliters = milliliters
        self.dateKey = dateKey
    }
}

public struct WaterDailySummary: Codable, Sendable, Equatable, Identifiable {
    public var id: String { dateKey }
    public let dateKey: String
    public let weekdayLabel: String
    public let totalMl: Int
    public let goalMl: Int
    public let goalReached: Bool

    public init(dateKey: String, weekdayLabel: String, totalMl: Int, goalMl: Int, goalReached: Bool) {
        self.dateKey = dateKey
        self.weekdayLabel = weekdayLabel
        self.totalMl = totalMl
        self.goalMl = goalMl
        self.goalReached = goalReached
    }
}

public struct HydrationStoreState: Codable, Sendable, Equatable {
    public var settings: WaterSettings
    public var entries: [WaterIntakeEntry]
    public var dailyGoalHistory: [String: Int]

    public static let initial = HydrationStoreState(
        settings: .default,
        entries: [],
        dailyGoalHistory: [:]
    )

    public init(
        settings: WaterSettings = .default,
        entries: [WaterIntakeEntry] = [],
        dailyGoalHistory: [String: Int] = [:]
    ) {
        self.settings = settings
        self.entries = entries
        self.dailyGoalHistory = dailyGoalHistory
    }
}

public enum WaterReminderKind: String, Sendable, Equatable {
    case regular
    case iftarEvening = "iftar_evening"
    case suhoor
}

public struct ScheduledWaterReminder: Sendable, Equatable, Identifiable {
    public let id: String
    public let fireDate: Date
    public let dateKey: String
    public let kind: WaterReminderKind

    public init(id: String, fireDate: Date, dateKey: String, kind: WaterReminderKind) {
        self.id = id
        self.fireDate = fireDate
        self.dateKey = dateKey
        self.kind = kind
    }
}

public enum HydrationEngine {
    public static let storageKey = "hydration_tracker_state_v1"
    public static let maxWaterNotificationSlots = 18
    public static let minGoalMl = 1000
    public static let maxGoalMl = 5000
    public static let goalStepMl = 250
    public static let quickAddPresetsMl = [250, 500, 750, 1000]
    public static let goalPresetsMl = [2000, 2500, 3000, 3500]
    public static let intervalPresetsMinutes = [60, 90, 120, 180]
    private static let retentionDays = 14

    public static func formatLiters(_ ml: Int) -> String {
        let liters = Double(max(0, ml)) / 1000.0
        return String(format: "%.2f L", locale: Locale(identifier: "en_US_POSIX"), liters)
    }

    public static func formatGoalShort(_ ml: Int) -> String {
        let liters = Double(max(0, ml)) / 1000.0
        if ml % 1000 == 0 {
            return String(format: "%.1f L", locale: Locale(identifier: "en_US_POSIX"), liters)
        }
        if ml % 100 == 0 {
            return String(format: "%.1f L", locale: Locale(identifier: "en_US_POSIX"), liters)
        }
        return formatLiters(ml)
    }

    public static func formatAmount(_ ml: Int) -> String {
        if ml >= 1000 && ml % 1000 == 0 {
            return "\(ml / 1000).0 L"
        }
        return "\(ml) mL"
    }

    public static func formatInterval(_ minutes: Int) -> String {
        if minutes % 60 == 0 {
            return "\(minutes / 60)h"
        }
        if minutes == 90 {
            return "1.5h"
        }
        let hours = Double(minutes) / 60.0
        return String(format: "%.1fh", locale: Locale(identifier: "en_US_POSIX"), hours)
    }

    public static func load(from store: any KeyValueStorePort) -> HydrationStoreState {
        guard let raw = store.string(forKey: Self.storageKey),
              let data = raw.data(using: .utf8) else {
            return .initial
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let decoded = try? decoder.decode(HydrationStoreState.self, from: data) else {
            return .initial
        }
        return decoded
    }

    public static func save(
        _ state: HydrationStoreState,
        to store: any KeyValueStorePort,
        now: Date = Date(),
        timeZone: TimeZone = .current
    ) {
        let pruned = pruneOldHistory(state, now: now, timeZone: timeZone)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(pruned),
              let json = String(data: data, encoding: .utf8) else {
            return
        }
        store.set(json, forKey: Self.storageKey)
    }

    public static func isFastingActive(
        settings: WaterSettings,
        on date: Date,
        timeZone: TimeZone = .current
    ) -> Bool {
        if settings.fastingModeEnabled {
            return true
        }
        if settings.autoFastingInRamadan {
            return PrayerCalendar.getHijriDate(date, timeZone: timeZone).month == 9
        }
        return false
    }

    public static func todayEntries(
        from state: HydrationStoreState,
        on date: Date,
        timeZone: TimeZone = .current
    ) -> [WaterIntakeEntry] {
        let todayKey = PrayerCalendar.toCalendarDateKey(date, timeZone: timeZone)
        return state.entries.filter { $0.dateKey == todayKey }
    }

    public static func todayTotalMl(
        from state: HydrationStoreState,
        on date: Date,
        timeZone: TimeZone = .current
    ) -> Int {
        todayEntries(from: state, on: date, timeZone: timeZone)
            .reduce(0) { $0 + max(0, $1.milliliters) }
    }

    public static func remainingMl(
        from state: HydrationStoreState,
        on date: Date,
        timeZone: TimeZone = .current
    ) -> Int {
        let total = todayTotalMl(from: state, on: date, timeZone: timeZone)
        return max(0, state.settings.dailyGoalMl - total)
    }

    public static func progressFraction(
        from state: HydrationStoreState,
        on date: Date,
        timeZone: TimeZone = .current
    ) -> Double {
        let goal = max(1, state.settings.dailyGoalMl)
        let total = todayTotalMl(from: state, on: date, timeZone: timeZone)
        return min(1.0, max(0.0, Double(total) / Double(goal)))
    }

    public static func isGoalReachedToday(
        state: HydrationStoreState,
        on date: Date,
        timeZone: TimeZone = .current
    ) -> Bool {
        todayTotalMl(from: state, on: date, timeZone: timeZone) >= state.settings.dailyGoalMl
    }

    public static func addIntake(
        _ ml: Int,
        at now: Date,
        state: HydrationStoreState,
        timeZone: TimeZone = .current
    ) -> HydrationStoreState {
        guard ml > 0 else { return state }
        let dateKey = PrayerCalendar.toCalendarDateKey(now, timeZone: timeZone)
        var next = state
        next.dailyGoalHistory[dateKey] = next.settings.dailyGoalMl
        next.entries.append(
            WaterIntakeEntry(
                id: UUID().uuidString,
                timestamp: now,
                milliliters: ml,
                dateKey: dateKey
            )
        )
        return next
    }

    public static func undoLastTodayEntry(
        at now: Date,
        state: HydrationStoreState,
        timeZone: TimeZone = .current
    ) -> HydrationStoreState {
        let dateKey = PrayerCalendar.toCalendarDateKey(now, timeZone: timeZone)
        guard let idx = state.entries.lastIndex(where: { $0.dateKey == dateKey }) else {
            return state
        }
        var next = state
        next.entries.remove(at: idx)
        return next
    }

    public static func resetToday(
        at now: Date,
        state: HydrationStoreState,
        timeZone: TimeZone = .current
    ) -> HydrationStoreState {
        let dateKey = PrayerCalendar.toCalendarDateKey(now, timeZone: timeZone)
        var next = state
        next.entries.removeAll { $0.dateKey == dateKey }
        return next
    }

    public static func updateSettings(
        _ settings: WaterSettings,
        at now: Date,
        state: HydrationStoreState,
        timeZone: TimeZone = .current
    ) -> HydrationStoreState {
        let clamped = WaterSettings(
            dailyGoalMl: min(maxGoalMl, max(minGoalMl, settings.dailyGoalMl)),
            remindersEnabled: settings.remindersEnabled,
            intervalMinutes: min(360, max(30, settings.intervalMinutes)),
            startMinutesFromMidnight: min(1439, max(0, settings.startMinutesFromMidnight)),
            endMinutesFromMidnight: min(1439, max(0, settings.endMinutesFromMidnight)),
            fastingModeEnabled: settings.fastingModeEnabled,
            autoFastingInRamadan: settings.autoFastingInRamadan,
            fastingCutoffMinutesFromMidnight: min(1439, max(0, settings.fastingCutoffMinutesFromMidnight))
        )
        var next = state
        next.settings = clamped
        let dateKey = PrayerCalendar.toCalendarDateKey(now, timeZone: timeZone)
        next.dailyGoalHistory[dateKey] = clamped.dailyGoalMl
        return next
    }

    public static func last7DaysSummary(
        state: HydrationStoreState,
        now: Date,
        timeZone: TimeZone = .current
    ) -> [WaterDailySummary] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let startOfToday = cal.startOfDay(for: now)

        let formatter = DateFormatter()
        formatter.calendar = cal
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE"

        var summaries: [WaterDailySummary] = []
        for offset in (-6)...0 {
            let dayDate = cal.date(byAdding: .day, value: offset, to: startOfToday) ?? now
            let key = PrayerCalendar.toCalendarDateKey(dayDate, timeZone: timeZone)
            let total = state.entries
                .filter { $0.dateKey == key }
                .reduce(0) { $0 + max(0, $1.milliliters) }
            let goal = state.dailyGoalHistory[key] ?? state.settings.dailyGoalMl
            let weekday = String(formatter.string(from: dayDate).prefix(1))
            summaries.append(
                WaterDailySummary(
                    dateKey: key,
                    weekdayLabel: weekday,
                    totalMl: total,
                    goalMl: goal,
                    goalReached: total >= goal
                )
            )
        }
        return summaries
    }

    public static func currentStreakDays(
        state: HydrationStoreState,
        now: Date,
        timeZone: TimeZone = .current
    ) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let startOfToday = cal.startOfDay(for: now)

        func isDayReached(_ offset: Int) -> Bool {
            let dayDate = cal.date(byAdding: .day, value: offset, to: startOfToday) ?? now
            let key = PrayerCalendar.toCalendarDateKey(dayDate, timeZone: timeZone)
            let total = state.entries
                .filter { $0.dateKey == key }
                .reduce(0) { $0 + max(0, $1.milliliters) }
            let goal = state.dailyGoalHistory[key] ?? state.settings.dailyGoalMl
            return total >= goal
        }

        let startOffset = isDayReached(0) ? 0 : -1
        var streak = 0
        var offset = startOffset
        while offset >= -retentionDays {
            if isDayReached(offset) {
                streak += 1
                offset -= 1
            } else {
                break
            }
        }
        return streak
    }

    public static func computeUpcomingReminders(
        state: HydrationStoreState,
        coords: GeoCoordinates,
        now: Date,
        timeZone: TimeZone = .current,
        maxSlots: Int = maxWaterNotificationSlots
    ) -> [ScheduledWaterReminder] {
        guard state.settings.remindersEnabled else { return [] }

        let cap = max(0, min(maxSlots, Self.maxWaterNotificationSlots))
        guard cap > 0 else { return [] }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let startOfToday = cal.startOfDay(for: now)
        let todayGoalMet = isGoalReachedToday(state: state, on: now, timeZone: timeZone)

        let stepMinutes = max(30, state.settings.intervalMinutes)
        let startMin = max(0, min(1439, state.settings.startMinutesFromMidnight))
        let endMin = max(startMin, min(1439, state.settings.endMinutesFromMidnight))
        let fastingCutoffMin = max(0, min(1439, state.settings.fastingCutoffMinutesFromMidnight))

        var candidates: [ScheduledWaterReminder] = []

        for dayOffset in 0...2 {
            if dayOffset == 0 && todayGoalMet {
                continue
            }

            let dayStart = cal.date(byAdding: .day, value: dayOffset, to: startOfToday) ?? now
            let dayMidday = dayStart.addingTimeInterval(12 * 3600)
            let dateKey = PrayerCalendar.toCalendarDateKey(dayStart, timeZone: timeZone)
            let fasting = isFastingActive(settings: state.settings, on: dayMidday, timeZone: timeZone)

            if !fasting {
                var minute = startMin
                while minute <= endMin {
                    if let fireDate = cal.date(byAdding: .minute, value: minute, to: dayStart),
                       fireDate > now {
                        let epoch = Int64(fireDate.timeIntervalSince1970)
                        candidates.append(
                            ScheduledWaterReminder(
                                id: "water_regular_\(epoch)",
                                fireDate: fireDate,
                                dateKey: dateKey,
                                kind: .regular
                            )
                        )
                    }
                    minute += stepMinutes
                }
            } else {
                let window = PrayerCalendar.computeDailyPrayerWindow(
                    coords: coords,
                    calendarDateKey: dateKey,
                    timeZone: timeZone
                )
                let fajr = window.prayersList.first(where: { $0.id == .fajr })?.time
                let maghrib = window.prayersList.first(where: { $0.id == .maghrib })?.time

                if let fajr {
                    let suhoorDate = fajr.addingTimeInterval(-30 * 60)
                    if suhoorDate > now {
                        let epoch = Int64(suhoorDate.timeIntervalSince1970)
                        candidates.append(
                            ScheduledWaterReminder(
                                id: "water_suhoor_\(epoch)",
                                fireDate: suhoorDate,
                                dateKey: dateKey,
                                kind: .suhoor
                            )
                        )
                    }
                }

                if let maghrib,
                   let cutoffDate = cal.date(byAdding: .minute, value: fastingCutoffMin, to: dayStart) {
                    var cursor = maghrib
                    while cursor <= cutoffDate {
                        let insideFastWindow: Bool
                        if let fajr {
                            insideFastWindow = cursor >= fajr && cursor < maghrib
                        } else {
                            insideFastWindow = false
                        }
                        if !insideFastWindow && cursor > now {
                            let epoch = Int64(cursor.timeIntervalSince1970)
                            candidates.append(
                                ScheduledWaterReminder(
                                    id: "water_iftar_\(epoch)",
                                    fireDate: cursor,
                                    dateKey: dateKey,
                                    kind: .iftarEvening
                                )
                            )
                        }
                        cursor = cursor.addingTimeInterval(TimeInterval(stepMinutes * 60))
                    }
                }
            }
        }

        var seenEpochs = Set<Int64>()
        let sorted = candidates.sorted { $0.fireDate < $1.fireDate }
        var deduplicated: [ScheduledWaterReminder] = []
        for item in sorted {
            let epoch = Int64(item.fireDate.timeIntervalSince1970)
            if seenEpochs.insert(epoch).inserted {
                deduplicated.append(item)
                if deduplicated.count >= cap {
                    break
                }
            }
        }
        return deduplicated
    }

    private static func pruneOldHistory(
        _ state: HydrationStoreState,
        now: Date,
        timeZone: TimeZone
    ) -> HydrationStoreState {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let startOfToday = cal.startOfDay(for: now)
        guard let cutoffDate = cal.date(byAdding: .day, value: -(retentionDays - 1), to: startOfToday) else {
            return state
        }
        let cutoffKey = PrayerCalendar.toCalendarDateKey(cutoffDate, timeZone: timeZone)

        var next = state
        next.entries = state.entries.filter { $0.dateKey >= cutoffKey }
        next.dailyGoalHistory = state.dailyGoalHistory.filter { $0.key >= cutoffKey }
        return next
    }
}
