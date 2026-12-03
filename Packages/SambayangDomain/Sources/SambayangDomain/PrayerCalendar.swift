import Foundation

public enum PrayerName: String, CaseIterable, Codable, Sendable, Equatable {
    case fajr = "Fajr"
    case dhuhr = "Dhuhr"
    case asr = "Asr"
    case maghrib = "Maghrib"
    case isha = "Isha"

    public var isFajr: Bool { self == .fajr }

    public var symbolName: String {
        switch self {
        case .fajr: return "sunrise.fill"
        case .dhuhr: return "sun.max.fill"
        case .asr: return "sun.haze.fill"
        case .maghrib: return "sunset.fill"
        case .isha: return "moon.stars.fill"
        }
    }

    public var skyGradientHexes: (String, String, String) {
        switch self {
        case .fajr: return ("#1E1B4B", "#312E81", "#4F46E5")
        case .dhuhr: return ("#1E40AF", "#2563EB", "#38BDF8")
        case .asr: return ("#0369A1", "#0284C7", "#38BDF8")
        case .maghrib: return ("#7C2D12", "#C2410C", "#7C3AED")
        case .isha: return ("#0F172A", "#1E1B4B", "#1E293B")
        }
    }
}

public struct GeoCoordinates: Sendable, Equatable {
    public let latitude: Double
    public let longitude: Double

    public static let manilaFallback = GeoCoordinates(latitude: 14.5995, longitude: 120.9842)
    public static let manilaFallbackName = "Manila, Philippines"

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct PrayerSlot: Sendable, Equatable, Identifiable {
    public let id: PrayerName
    public let time: Date
    public let formattedTime: String

    public init(id: PrayerName, time: Date, formattedTime: String) {
        self.id = id
        self.time = time
        self.formattedTime = formattedTime
    }
}

public struct DailyPrayerWindow: Sendable, Equatable {
    public let calendarDateKey: String
    public let prayersList: [PrayerSlot]
    public let tomorrowPrayerMap: [PrayerName: Date]

    public init(calendarDateKey: String, prayersList: [PrayerSlot], tomorrowPrayerMap: [PrayerName: Date]) {
        self.calendarDateKey = calendarDateKey
        self.prayersList = prayersList
        self.tomorrowPrayerMap = tomorrowPrayerMap
    }
}

public struct UpcomingPrayer: Sendable, Equatable {
    public let upcomingName: PrayerName
    public let targetTime: Date
    public let totalSeconds: Int
    public let countdownString: String
}

public struct ScheduledPrayerAlarm: Sendable, Equatable {
    public let prayerName: PrayerName
    public let timestampMs: Int64
    public let fireDate: Date
    public let isFajr: Bool
}

public struct HijriDate: Sendable, Equatable {
    public let year: Int
    public let month: Int
    public let day: Int
    public let monthName: String
}

public enum IslamicEventToken: String, Sendable, Equatable {
    case ramadanCountdown = "ramadan_countdown"
    case eidFitrCountdown = "eid_fitr_countdown"
    case eidFitrCelebration = "eid_fitr_celebration"
    case eidAdhaCountdown = "eid_adha_countdown"

    public var symbolName: String {
        switch self {
        case .ramadanCountdown: return "moon.fill"
        case .eidFitrCountdown, .eidFitrCelebration: return "sparkles"
        case .eidAdhaCountdown: return "star.fill"
        }
    }
}

public struct IslamicEventInfo: Sendable, Equatable {
    public let eventToken: IslamicEventToken
    public let targetTitle: String
    public let targetHijriLabel: String
    public let greeting: String?
    public let targetDate: Date
    public let targetDateFormatted: String
    public let days: Int
    public let hours: Int
    public let minutes: Int
    public let isAnticipatingRamadan: Bool
    public let daysUntilShaban: Int
    public let preparationProgressPercent: Int
    public let duaArabic: String
    public let duaTranslation: String
}

public struct CalendarWindowCountdown: Sendable, Equatable {
    public let months: Int
    public let days: Int
    public let hours: Int
    public let minutes: Int
    public let seconds: Int
}

public struct PrayerArrivalEvaluation: Sendable, Equatable {
    public let arrivedPrayer: PrayerName?
    public let nextPlayedKey: String?
}

public enum PrayerCalendar {
    public static let arrivalWindowSeconds: TimeInterval = 120
    public static let defaultRollingDays: Int = 6 // 6 * 5 prayers + 6 * 5 du'as = 60 pending notifications (under iOS 64 cap)

    private static let hijriMonthNames = [
        "Muharram",
        "Safar",
        "Rabi' al-Awwal",
        "Rabi' al-Thani",
        "Jumada al-Ula",
        "Jumada al-Akhirah",
        "Rajab",
        "Sha'ban",
        "Ramadan",
        "Shawwal",
        "Dhu al-Qi'dah",
        "Dhu al-Hijjah",
    ]

    public static func toCalendarDateKey(_ date: Date, timeZone: TimeZone = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let y = cal.component(.year, from: date)
        let m = cal.component(.month, from: date)
        let d = cal.component(.day, from: date)
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    public static func parseCalendarDateKey(_ key: String) -> (year: Int, month: Int, day: Int)? {
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]) else {
            return nil
        }
        return (y, m, d)
    }

    private static func dayComponents(from dateKey: String, dayOffset: Int, timeZone: TimeZone) -> (year: Int, month: Int, day: Int) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let parsed = parseCalendarDateKey(dateKey) ?? (1970, 1, 1)
        var comps = DateComponents()
        comps.year = parsed.year
        comps.month = parsed.month
        comps.day = parsed.day
        comps.hour = 12
        comps.minute = 0
        comps.second = 0
        let base = cal.date(from: comps) ?? Date()
        let shifted = cal.date(byAdding: .day, value: dayOffset, to: base) ?? base
        return (
            cal.component(.year, from: shifted),
            cal.component(.month, from: shifted),
            cal.component(.day, from: shifted)
        )
    }

    public static func formatGregorianDate(_ date: Date, timeZone: TimeZone = .current) -> String {
        let days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        let months = [
            "January", "February", "March", "April", "May", "June",
            "July", "August", "September", "October", "November", "December",
        ]
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let weekdayIdx = max(0, min(6, cal.component(.weekday, from: date) - 1))
        let monthIdx = max(0, min(11, cal.component(.month, from: date) - 1))
        let dayNum = cal.component(.day, from: date)
        return "\(days[weekdayIdx]), \(dayNum) \(months[monthIdx])"
    }

    public static func formatPrayerTime(_ date: Date, timeZone: TimeZone = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let hour24 = cal.component(.hour, from: date)
        let minute = cal.component(.minute, from: date)
        let ampm = hour24 >= 12 ? "PM" : "AM"
        let hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12
        return String(format: "%02d:%02d %@", hour12, minute, ampm)
    }

    public static func formatAudioDuration(_ seconds: TimeInterval) -> String {
        let clamped = max(0, Int(seconds.rounded(.down)))
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }

    /// Kuwaiti tabular Hijri conversion matching `getTabularHijriDate` in `src/domain/prayer-calendar.ts`.
    public static func getTabularHijriDate(_ date: Date, timeZone: TimeZone = .current) -> HijriDate {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let year = cal.component(.year, from: date)
        let month = cal.component(.month, from: date)
        let day = cal.component(.day, from: date)

        let mAdj = floorDiv(month - 14, 12)
        let jd = floorDiv(1461 * (year + 4800 + mAdj), 4)
            + floorDiv(367 * (month - 2 - 12 * mAdj), 12)
            - floorDiv(3 * floorDiv(year + 4900 + mAdj, 100), 4)
            + day
            - 32075

        let l = jd - 1948440 + 10632
        let n = floorDiv(l - 1, 10631)
        let l1 = l - 10631 * n + 354
        let j = floorDiv(10985 - l1, 5316) * floorDiv(50 * l1, 17719)
            + floorDiv(l1, 5670) * floorDiv(43 * l1, 15238)
        let l2 = l1
            - floorDiv(30 - j, 15) * floorDiv(17719 * j, 50)
            - floorDiv(j, 16) * floorDiv(15238 * j, 43)
            + 29
        let hMonth = floorDiv(24 * l2, 709)
        let hDay = l2 - floorDiv(709 * hMonth, 24)
        let hYear = 30 * n + j - 30
        let monthName = hijriMonthNames[max(0, min(hijriMonthNames.count - 1, hMonth - 1))]

        return HijriDate(year: hYear, month: hMonth, day: hDay, monthName: monthName)
    }

    private static func floorDiv(_ a: Int, _ b: Int) -> Int {
        Int(floor(Double(a) / Double(b)))
    }

    /// Uses Apple's native `islamicUmmAlQura` calendar when valid, falling back to `getTabularHijriDate`.
    public static func getHijriDate(_ date: Date, timeZone: TimeZone = .current) -> HijriDate {
        var cal = Calendar(identifier: .islamicUmmAlQura)
        cal.timeZone = timeZone
        let year = cal.component(.year, from: date)
        let month = cal.component(.month, from: date)
        let day = cal.component(.day, from: date)
        if year >= 1400 && year <= 1600 && month >= 1 && month <= 12 && day >= 1 && day <= 30 {
            return HijriDate(year: year, month: month, day: day, monthName: hijriMonthNames[month - 1])
        }
        return getTabularHijriDate(date, timeZone: timeZone)
    }

    public static func formatHijriDate(_ date: Date, timeZone: TimeZone = .current) -> String {
        let hijri = getHijriDate(date, timeZone: timeZone)
        return "\(hijri.day) \(hijri.monthName) \(hijri.year) AH"
    }

    public static func getIslamicEventInfo(now: Date, timeZone: TimeZone = .current) -> IslamicEventInfo {
        let hijri = getHijriDate(now, timeZone: timeZone)
        let month = hijri.month
        let day = hijri.day

        var eventToken: IslamicEventToken = .ramadanCountdown
        var targetTitle = "Countdown to Ramadan"
        var targetHijriLabel = "1 Ramadan"
        var greeting: String? = nil
        var targetMonth = 9
        var targetDay = 1

        if month == 9 {
            eventToken = .eidFitrCountdown
            greeting = "Ramadan Mubarak! 🌙"
            targetTitle = "Countdown to Eid al-Fitr"
            targetHijriLabel = "1 Shawwal"
            targetMonth = 10
            targetDay = 1
        } else if month == 10 && day <= 3 {
            eventToken = .eidFitrCelebration
            greeting = "Eid Mubarak! 🎉"
            targetTitle = "Countdown to Eid al-Adha"
            targetHijriLabel = "10 Dhu al-Hijjah"
            targetMonth = 12
            targetDay = 10
        } else if month > 9 && (month < 12 || (month == 12 && day < 10)) {
            eventToken = .eidAdhaCountdown
            targetTitle = "Countdown to Eid al-Adha"
            targetHijriLabel = "10 Dhu al-Hijjah"
            targetMonth = 12
            targetDay = 10
        } else if month == 12 && day >= 10 && day <= 13 {
            greeting = "Eid al-Adha Mubarak! 🐑"
        }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let startDay = cal.startOfDay(for: now)
        var targetDate = startDay.addingTimeInterval(30 * 86_400)
        for offset in 1...400 {
            if let candidate = cal.date(byAdding: .day, value: offset, to: startDay) {
                let h = getHijriDate(candidate, timeZone: timeZone)
                if h.month == targetMonth && h.day == targetDay {
                    targetDate = candidate
                    break
                }
            }
        }

        let diffSeconds = max(0, Int(targetDate.timeIntervalSince(now)))
        let days = diffSeconds / 86_400
        let hours = (diffSeconds % 86_400) / 3600
        let minutes = (diffSeconds % 3600) / 60

        let formatter = DateFormatter()
        formatter.calendar = cal
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "EEE, MMM d, yyyy"
        let targetDateFormatted = formatter.string(from: targetDate)

        let isAnticipatingRamadan = month < 9
        var daysUntilShaban = 0
        if isAnticipatingRamadan && month < 8 {
            for offset in 1...300 {
                if let candidate = cal.date(byAdding: .day, value: offset, to: startDay) {
                    let h = getHijriDate(candidate, timeZone: timeZone)
                    if h.month == 8 && h.day == 1 {
                        daysUntilShaban = max(0, Int(candidate.timeIntervalSince(now) / 86_400))
                        break
                    }
                }
            }
        }

        let totalDaysIntoYear = (month - 1) * 30 + day
        let preparationProgressPercent = min(100, max(8, Int((Double(totalDaysIntoYear) / 240.0 * 100.0).rounded())))

        return IslamicEventInfo(
            eventToken: eventToken,
            targetTitle: targetTitle,
            targetHijriLabel: targetHijriLabel,
            greeting: greeting,
            targetDate: targetDate,
            targetDateFormatted: targetDateFormatted,
            days: days,
            hours: hours,
            minutes: minutes,
            isAnticipatingRamadan: isAnticipatingRamadan,
            daysUntilShaban: daysUntilShaban,
            preparationProgressPercent: preparationProgressPercent,
            duaArabic: "اللَّهُمَّ بَلِّغْنَا رَمَضَان",
            duaTranslation: "O Allah, allow us to reach Ramadan."
        )
    }

    /// Calendar-aligned multi-month countdown matching `MonthWindowCountdown` (`MO / DAYS / HOURS / MIN / SEC`).
    public static func computeCalendarWindow(
        from now: Date,
        to target: Date?,
        timeZone: TimeZone = .current
    ) -> CalendarWindowCountdown {
        guard let target, now < target else {
            return CalendarWindowCountdown(months: 0, days: 0, hours: 0, minutes: 0, seconds: 0)
        }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let baseComps = cal.dateComponents([.day, .hour, .minute, .second, .nanosecond], from: now)
        let anchorDay = baseComps.day ?? 1

        var months = 0
        var cursor = now

        while true {
            let curY = cal.component(.year, from: cursor)
            let curM = cal.component(.month, from: cursor)
            let nextMonthYear = curY + (curM == 12 ? 1 : 0)
            let nextMonthVal = (curM % 12) + 1

            var firstOfNextComps = DateComponents()
            firstOfNextComps.year = nextMonthYear
            firstOfNextComps.month = nextMonthVal
            firstOfNextComps.day = 1
            let firstOfNext = cal.date(from: firstOfNextComps) ?? cursor
            let daysInNextMonth = cal.range(of: .day, in: .month, for: firstOfNext)?.count ?? 30

            var candidateComps = DateComponents()
            candidateComps.year = nextMonthYear
            candidateComps.month = nextMonthVal
            candidateComps.day = min(anchorDay, daysInNextMonth)
            candidateComps.hour = baseComps.hour
            candidateComps.minute = baseComps.minute
            candidateComps.second = baseComps.second
            candidateComps.nanosecond = baseComps.nanosecond

            guard let nextMonthDate = cal.date(from: candidateComps), nextMonthDate <= target else {
                break
            }
            months += 1
            cursor = nextMonthDate
        }

        var diffMs = max(0, Int64((target.timeIntervalSince(cursor) * 1000.0).rounded(.down)))
        let dayMs: Int64 = 86_400_000
        let hourMs: Int64 = 3_600_000
        let minMs: Int64 = 60_000

        let days = Int(diffMs / dayMs)
        diffMs -= Int64(days) * dayMs

        let hours = Int(diffMs / hourMs)
        diffMs -= Int64(hours) * hourMs

        let minutes = Int(diffMs / minMs)
        diffMs -= Int64(minutes) * minMs

        let seconds = Int(diffMs / 1000)

        return CalendarWindowCountdown(months: months, days: days, hours: hours, minutes: minutes, seconds: seconds)
    }

    private static func prayerMap(
        coords: GeoCoordinates,
        calendarDateKey: String,
        dayOffset: Int,
        timeZone: TimeZone
    ) -> [PrayerName: Date] {
        let d = dayComponents(from: calendarDateKey, dayOffset: dayOffset, timeZone: timeZone)
        let moments = Astronomy.prayerMoments(
            coordinates: Astronomy.Coordinates(latitude: coords.latitude, longitude: coords.longitude),
            year: d.year,
            month: d.month,
            day: d.day,
            parameters: .muslimWorldLeagueShafi
        )
        return [
            .fajr: moments.fajr,
            .dhuhr: moments.dhuhr,
            .asr: moments.asr,
            .maghrib: moments.maghrib,
            .isha: moments.isha,
        ]
    }

    public static func computeDailyPrayerWindow(
        coords: GeoCoordinates,
        calendarDateKey: String,
        timeZone: TimeZone = .current
    ) -> DailyPrayerWindow {
        let today = prayerMap(coords: coords, calendarDateKey: calendarDateKey, dayOffset: 0, timeZone: timeZone)
        let tomorrow = prayerMap(coords: coords, calendarDateKey: calendarDateKey, dayOffset: 1, timeZone: timeZone)

        let slots: [PrayerSlot] = PrayerName.allCases.map { prayer in
            let time = today[prayer]!
            return PrayerSlot(
                id: prayer,
                time: time,
                formattedTime: formatPrayerTime(time, timeZone: timeZone)
            )
        }

        return DailyPrayerWindow(
            calendarDateKey: calendarDateKey,
            prayersList: slots,
            tomorrowPrayerMap: tomorrow
        )
    }

    public static func computeUpcomingPrayer(window: DailyPrayerWindow, now: Date) -> UpcomingPrayer {
        let next = window.prayersList.first { now < $0.time }
        let targetTime = next?.time ?? window.tomorrowPrayerMap[.fajr]!
        let upcomingName = next?.id ?? .fajr

        let totalSeconds = Int(max(0, floor(targetTime.timeIntervalSince(now))))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        let countdownString = String(format: "%02d:%02d:%02d remaining time", hours, minutes, seconds)

        return UpcomingPrayer(
            upcomingName: upcomingName,
            targetTime: targetTime,
            totalSeconds: totalSeconds,
            countdownString: countdownString
        )
    }

    public static func nextPrayerOccurrence(
        window: DailyPrayerWindow,
        prayer: PrayerName,
        now: Date
    ) -> Date? {
        if let today = window.prayersList.first(where: { $0.id == prayer })?.time, today > now {
            return today
        }
        guard let tomorrow = window.tomorrowPrayerMap[prayer], tomorrow > now else {
            return nil
        }
        return tomorrow
    }

    /// Builds a strictly future, ascending rolling alarm queue across `daysCount` days (default 6 days = 30 prayers).
    public static func buildRollingPrayerAlarms(
        coords: GeoCoordinates,
        calendarDateKey: String,
        now: Date,
        daysCount: Int = defaultRollingDays,
        timeZone: TimeZone = .current
    ) -> [ScheduledPrayerAlarm] {
        var alarms: [ScheduledPrayerAlarm] = []
        for offset in 0..<daysCount {
            let map = prayerMap(coords: coords, calendarDateKey: calendarDateKey, dayOffset: offset, timeZone: timeZone)
            for prayer in PrayerName.allCases {
                guard let fireDate = map[prayer], fireDate > now else { continue }
                alarms.append(
                    ScheduledPrayerAlarm(
                        prayerName: prayer,
                        timestampMs: Int64((fireDate.timeIntervalSince1970 * 1000.0).rounded()),
                        fireDate: fireDate,
                        isFajr: prayer.isFajr
                    )
                )
            }
        }
        return alarms.sorted { $0.fireDate < $1.fireDate }
    }

    public static func evaluatePrayerArrival(
        window: DailyPrayerWindow,
        now: Date,
        lastPlayedKey: String?
    ) -> PrayerArrivalEvaluation {
        var key = lastPlayedKey
        for slot in window.prayersList {
            let elapsed = now.timeIntervalSince(slot.time)
            let prayerKey = "\(window.calendarDateKey)-\(slot.id.rawValue)"

            if elapsed < -10.0 && key == prayerKey {
                key = nil
            }
            if elapsed >= 0.0 && elapsed <= arrivalWindowSeconds && key != prayerKey {
                return PrayerArrivalEvaluation(arrivedPrayer: slot.id, nextPlayedKey: prayerKey)
            }
        }
        return PrayerArrivalEvaluation(arrivedPrayer: nil, nextPlayedKey: key)
    }
}
