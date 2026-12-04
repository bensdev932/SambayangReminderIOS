import Foundation
import XCTest
@testable import SambayangDomain

private final class InMemoryHydrationStore: KeyValueStorePort, @unchecked Sendable {
    private var dict: [String: String] = [:]
    private let lock = NSLock()

    func string(forKey key: String) -> String? {
        lock.withLock { dict[key] }
    }

    func set(_ value: String, forKey key: String) {
        lock.withLock { dict[key] = value }
    }
}

final class HydrationEngineTests: XCTestCase {
    private let manilaTZ = TimeZone(secondsFromGMT: 8 * 3600)!

    private func date(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso)!
    }

    func testLiterFormattingIntakeUndoResetAndRollover() {
        XCTAssertEqual(HydrationEngine.formatLiters(0), "0.00 L")
        XCTAssertEqual(HydrationEngine.formatLiters(1250), "1.25 L")
        XCTAssertEqual(HydrationEngine.formatLiters(2500), "2.50 L")
        XCTAssertEqual(HydrationEngine.formatAmount(250), "250 mL")
        XCTAssertEqual(HydrationEngine.formatAmount(1000), "1.0 L")

        let day1Morning = date("2026-12-04T09:00:00+08:00")
        let day1Afternoon = date("2026-12-04T14:00:00+08:00")
        let day2Morning = date("2026-12-05T08:00:00+08:00")

        var state = HydrationStoreState.initial
        state = HydrationEngine.addIntake(500, at: day1Morning, state: state, timeZone: manilaTZ)
        state = HydrationEngine.addIntake(1000, at: day1Afternoon, state: state, timeZone: manilaTZ)
        XCTAssertEqual(HydrationEngine.todayTotalMl(from: state, on: day1Afternoon, timeZone: manilaTZ), 1500)
        XCTAssertEqual(HydrationEngine.remainingMl(from: state, on: day1Afternoon, timeZone: manilaTZ), 1000)
        XCTAssertEqual(HydrationEngine.progressFraction(from: state, on: day1Afternoon, timeZone: manilaTZ), 0.6, accuracy: 0.0001)
        XCTAssertFalse(HydrationEngine.isGoalReachedToday(state: state, on: day1Afternoon, timeZone: manilaTZ))

        // Undo removes latest entry for day1
        state = HydrationEngine.undoLastTodayEntry(at: day1Afternoon, state: state, timeZone: manilaTZ)
        XCTAssertEqual(HydrationEngine.todayTotalMl(from: state, on: day1Afternoon, timeZone: manilaTZ), 500)

        // Reaching goal on day1
        state = HydrationEngine.addIntake(2000, at: day1Afternoon, state: state, timeZone: manilaTZ)
        XCTAssertTrue(HydrationEngine.isGoalReachedToday(state: state, on: day1Afternoon, timeZone: manilaTZ))

        // Midnight rollover starts day2 at 0 mL while preserving day1 in entries
        XCTAssertEqual(HydrationEngine.todayTotalMl(from: state, on: day2Morning, timeZone: manilaTZ), 0)
        state = HydrationEngine.addIntake(250, at: day2Morning, state: state, timeZone: manilaTZ)
        XCTAssertEqual(HydrationEngine.todayTotalMl(from: state, on: day2Morning, timeZone: manilaTZ), 250)

        // Reset day2 clears only day2
        state = HydrationEngine.resetToday(at: day2Morning, state: state, timeZone: manilaTZ)
        XCTAssertEqual(HydrationEngine.todayTotalMl(from: state, on: day2Morning, timeZone: manilaTZ), 0)
        XCTAssertEqual(HydrationEngine.todayTotalMl(from: state, on: day1Afternoon, timeZone: manilaTZ), 2500)
    }

    func testRegularRemindersSkipPastPauseTodayWhenGoalMetAndCapAt18() {
        let now = date("2026-12-04T10:30:00+08:00")
        let todayKey = "2026-12-04"

        // Default: 07:00..21:00 every 2h (07,09,11,13,15,17,19,21) -> remaining today: 11,13,15,17,19,21 (6 slots) + 8 tomorrow + 4 day after = 18 cap
        var state = HydrationStoreState.initial
        let reminders = HydrationEngine.computeUpcomingReminders(
            state: state,
            coords: .manilaFallback,
            now: now,
            timeZone: manilaTZ
        )
        XCTAssertEqual(reminders.count, 18)
        XCTAssertTrue(reminders.allSatisfy { $0.fireDate > now })
        XCTAssertEqual(reminders.filter { $0.dateKey == todayKey }.count, 6)
        XCTAssertTrue(reminders.allSatisfy { $0.kind == .regular })

        // Meeting daily goal today pauses remaining slots for today while keeping tomorrow scheduled
        state = HydrationEngine.addIntake(2500, at: now, state: state, timeZone: manilaTZ)
        let afterGoal = HydrationEngine.computeUpcomingReminders(
            state: state,
            coords: .manilaFallback,
            now: now,
            timeZone: manilaTZ
        )
        XCTAssertEqual(afterGoal.filter { $0.dateKey == todayKey }.count, 0)
        XCTAssertEqual(afterGoal.filter { $0.dateKey == "2026-12-05" }.count, 8)
    }

    func testFastingModePausesFajrToMaghribSchedulesSuhoorAndIftar() {
        let morning = date("2026-12-04T02:00:00+08:00")
        let todayKey = "2026-12-04"
        let window = PrayerCalendar.computeDailyPrayerWindow(
            coords: .manilaFallback,
            calendarDateKey: todayKey,
            timeZone: manilaTZ
        )
        let fajr = window.prayersList.first(where: { $0.id == .fajr })!.time
        let maghrib = window.prayersList.first(where: { $0.id == .maghrib })!.time

        let settings = WaterSettings(
            dailyGoalMl: 2500,
            remindersEnabled: true,
            intervalMinutes: 120,
            startMinutesFromMidnight: 420,
            endMinutesFromMidnight: 1260,
            fastingModeEnabled: true,
            autoFastingInRamadan: true,
            fastingCutoffMinutesFromMidnight: 23 * 60
        )
        let state = HydrationStoreState(settings: settings, entries: [], dailyGoalHistory: [:])
        let reminders = HydrationEngine.computeUpcomingReminders(
            state: state,
            coords: .manilaFallback,
            now: morning,
            timeZone: manilaTZ
        )

        let todayReminders = reminders.filter { $0.dateKey == todayKey }
        XCTAssertTrue(todayReminders.contains(where: { $0.kind == .suhoor }))
        if let suhoor = todayReminders.first(where: { $0.kind == .suhoor }) {
            XCTAssertEqual(suhoor.fireDate.timeIntervalSince1970, fajr.addingTimeInterval(-1800).timeIntervalSince1970, accuracy: 1.0)
        }
        // Zero reminders permitted during [Fajr, Maghrib)
        XCTAssertFalse(todayReminders.contains(where: { $0.fireDate >= fajr && $0.fireDate < maghrib }))
        XCTAssertTrue(todayReminders.contains(where: { $0.kind == .iftarEvening && $0.fireDate >= maghrib }))

        // Verify auto-fasting triggers automatically in Ramadan (10 Ramadan 1448 AH -> ~2027-02-18)
        let ramadanDay = date("2027-02-18T10:00:00+08:00")
        XCTAssertEqual(PrayerCalendar.getHijriDate(ramadanDay, timeZone: manilaTZ).month, 9)
        XCTAssertTrue(HydrationEngine.isFastingActive(settings: .default, on: ramadanDay, timeZone: manilaTZ))
    }

    func test7DayHistoryStreakAndPersistenceRoundTrip() {
        let store = InMemoryHydrationStore()
        let dayMinus2 = date("2026-12-02T12:00:00+08:00")
        let dayMinus1 = date("2026-12-03T12:00:00+08:00")
        let today = date("2026-12-04T09:00:00+08:00")

        var state = HydrationStoreState.initial
        state = HydrationEngine.addIntake(2500, at: dayMinus2, state: state, timeZone: manilaTZ)
        state = HydrationEngine.addIntake(2500, at: dayMinus1, state: state, timeZone: manilaTZ)
        state = HydrationEngine.addIntake(750, at: today, state: state, timeZone: manilaTZ)

        // Streak remains 2 while today is still in progress
        XCTAssertEqual(HydrationEngine.currentStreakDays(state: state, now: today, timeZone: manilaTZ), 2)

        // Completing today advances streak to 3
        state = HydrationEngine.addIntake(1750, at: today, state: state, timeZone: manilaTZ)
        XCTAssertEqual(HydrationEngine.currentStreakDays(state: state, now: today, timeZone: manilaTZ), 3)

        let summary = HydrationEngine.last7DaysSummary(state: state, now: today, timeZone: manilaTZ)
        XCTAssertEqual(summary.count, 7)
        XCTAssertEqual(summary.last?.totalMl, 2500)
        XCTAssertTrue(summary.last?.goalReached == true)

        HydrationEngine.save(state, to: store, now: today, timeZone: manilaTZ)
        let reloaded = HydrationEngine.load(from: store)
        XCTAssertEqual(reloaded, state)
    }
}
