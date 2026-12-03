import Foundation
import XCTest
@testable import SambayangDomain

final class PrayerCalendarTests: XCTestCase {
    func testDailyWindowRollingQueueAndArrivalDetection() {
        let coords = GeoCoordinates.manilaFallback
        let dateKey = "2026-10-18"
        let tz = TimeZone(secondsFromGMT: 8 * 3600)!
        let window = PrayerCalendar.computeDailyPrayerWindow(coords: coords, calendarDateKey: dateKey, timeZone: tz)

        XCTAssertEqual(window.calendarDateKey, dateKey)
        XCTAssertEqual(window.prayersList.count, 5)
        XCTAssertEqual(window.prayersList.map(\.id), [.fajr, .dhuhr, .asr, .maghrib, .isha])

        let beforeDay0Fajr = window.prayersList[0].time.addingTimeInterval(-60)
        let rolling = PrayerCalendar.buildRollingPrayerAlarms(
            coords: coords,
            calendarDateKey: dateKey,
            now: beforeDay0Fajr,
            daysCount: 6,
            timeZone: tz
        )
        XCTAssertEqual(rolling.count, 30)
        for i in 1..<rolling.count {
            XCTAssertGreaterThanOrEqual(rolling[i].fireDate, rolling[i - 1].fireDate)
        }
        XCTAssertTrue(rolling.first?.isFajr == true)

        let afterDay0Fajr = window.prayersList[0].time.addingTimeInterval(1)
        let afterRolling = PrayerCalendar.buildRollingPrayerAlarms(
            coords: coords,
            calendarDateKey: dateKey,
            now: afterDay0Fajr,
            daysCount: 6,
            timeZone: tz
        )
        XCTAssertEqual(afterRolling.count, 29)

        // Arrival window detection + duplicate suppression + clock rewind
        let arrival = PrayerCalendar.evaluatePrayerArrival(window: window, now: afterDay0Fajr, lastPlayedKey: nil)
        XCTAssertEqual(arrival.arrivedPrayer, .fajr)
        XCTAssertEqual(arrival.nextPlayedKey, "\(dateKey)-Fajr")

        let duplicate = PrayerCalendar.evaluatePrayerArrival(
            window: window,
            now: window.prayersList[0].time.addingTimeInterval(10),
            lastPlayedKey: arrival.nextPlayedKey
        )
        XCTAssertNil(duplicate.arrivedPrayer)

        let rewound = PrayerCalendar.evaluatePrayerArrival(
            window: window,
            now: window.prayersList[0].time.addingTimeInterval(-20),
            lastPlayedKey: arrival.nextPlayedKey
        )
        XCTAssertNil(rewound.nextPlayedKey)
    }

    func testHijriConversionEventCycleAndMonthWindowCountdown() {
        let tz = TimeZone(secondsFromGMT: 0)!
        let sampleDate = ISO8601DateFormatter().date(from: "2026-10-18T12:00:00Z")!

        let hijri = PrayerCalendar.getHijriDate(sampleDate, timeZone: tz)
        XCTAssertTrue((1447...1450).contains(hijri.year))
        XCTAssertTrue((1...12).contains(hijri.month))
        XCTAssertTrue((1...30).contains(hijri.day))
        XCTAssertTrue(PrayerCalendar.formatHijriDate(sampleDate, timeZone: tz).contains("AH"))

        let tabular = PrayerCalendar.getTabularHijriDate(sampleDate, timeZone: tz)
        XCTAssertTrue((1447...1450).contains(tabular.year))

        let eventInfo = PrayerCalendar.getIslamicEventInfo(now: sampleDate, timeZone: tz)
        XCTAssertFalse(eventInfo.targetTitle.isEmpty)
        XCTAssertFalse(eventInfo.targetHijriLabel.isEmpty)

        // Calendar month window stepping across variable month lengths
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let start = cal.date(from: DateComponents(year: 2026, month: 1, day: 31, hour: 12, minute: 0, second: 0))!
        let target = cal.date(from: DateComponents(year: 2026, month: 4, day: 2, hour: 13, minute: 5, second: 10))!
        let countdown = PrayerCalendar.computeCalendarWindow(from: start, to: target, timeZone: tz)
        XCTAssertEqual(countdown.months, 2) // Jan 31 -> Feb 28 (1) -> Mar 31 (2)
        XCTAssertEqual(countdown.days, 2)
        XCTAssertEqual(countdown.hours, 1)
        XCTAssertEqual(countdown.minutes, 5)
        XCTAssertEqual(countdown.seconds, 10)
    }
}
