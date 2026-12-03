import Foundation
import XCTest
@testable import SambayangDomain

final class AstronomyParityTests: XCTestCase {
    private func parseISO(_ iso: String) -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = formatter.date(from: iso) { return d }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: iso)!
    }

    private func assertCityParity(
        label: String,
        lat: Double,
        lng: Double,
        year: Int,
        month: Int,
        day: Int,
        fajrISO: String,
        dhuhrISO: String,
        asrISO: String,
        maghribISO: String,
        ishaISO: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let moments = Astronomy.prayerMoments(
            coordinates: Astronomy.Coordinates(latitude: lat, longitude: lng),
            year: year,
            month: month,
            day: day,
            parameters: .muslimWorldLeagueShafi
        )

        XCTAssertEqual(moments.fajr, parseISO(fajrISO), "\(label) Fajr mismatch", file: file, line: line)
        XCTAssertEqual(moments.dhuhr, parseISO(dhuhrISO), "\(label) Dhuhr mismatch", file: file, line: line)
        XCTAssertEqual(moments.asr, parseISO(asrISO), "\(label) Asr mismatch", file: file, line: line)
        XCTAssertEqual(moments.maghrib, parseISO(maghribISO), "\(label) Maghrib mismatch", file: file, line: line)
        XCTAssertEqual(moments.isha, parseISO(ishaISO), "\(label) Isha mismatch", file: file, line: line)
    }

    func testExactParityWithNodeAdhanReferenceVectors() {
        // Manila (14.5995, 120.9842)
        assertCityParity(
            label: "Manila 2026-10-18",
            lat: 14.5995, lng: 120.9842, year: 2026, month: 10, day: 18,
            fajrISO: "2026-10-17T20:36:00.000Z",
            dhuhrISO: "2026-10-18T03:42:00.000Z",
            asrISO: "2026-10-18T07:02:00.000Z",
            maghribISO: "2026-10-18T09:35:00.000Z",
            ishaISO: "2026-10-18T10:42:00.000Z"
        )
        assertCityParity(
            label: "Manila 2026-06-21",
            lat: 14.5995, lng: 120.9842, year: 2026, month: 6, day: 21,
            fajrISO: "2026-06-20T20:08:00.000Z",
            dhuhrISO: "2026-06-21T03:59:00.000Z",
            asrISO: "2026-06-21T07:23:00.000Z",
            maghribISO: "2026-06-21T10:28:00.000Z",
            ishaISO: "2026-06-21T11:43:00.000Z"
        )
        assertCityParity(
            label: "Manila 2026-12-21",
            lat: 14.5995, lng: 120.9842, year: 2026, month: 12, day: 21,
            fajrISO: "2026-12-20T20:59:00.000Z",
            dhuhrISO: "2026-12-21T03:55:00.000Z",
            asrISO: "2026-12-21T07:08:00.000Z",
            maghribISO: "2026-12-21T09:32:00.000Z",
            ishaISO: "2026-12-21T10:44:00.000Z"
        )

        // Mecca (21.4225, 39.8262)
        assertCityParity(
            label: "Mecca 2026-10-18",
            lat: 21.4225, lng: 39.8262, year: 2026, month: 10, day: 18,
            fajrISO: "2026-10-18T02:03:00.000Z",
            dhuhrISO: "2026-10-18T09:07:00.000Z",
            asrISO: "2026-10-18T12:25:00.000Z",
            maghribISO: "2026-10-18T14:54:00.000Z",
            ishaISO: "2026-10-18T16:04:00.000Z"
        )
        assertCityParity(
            label: "Mecca 2026-06-21",
            lat: 21.4225, lng: 39.8262, year: 2026, month: 6, day: 21,
            fajrISO: "2026-06-21T01:14:00.000Z",
            dhuhrISO: "2026-06-21T09:23:00.000Z",
            asrISO: "2026-06-21T12:42:00.000Z",
            maghribISO: "2026-06-21T16:06:00.000Z",
            ishaISO: "2026-06-21T17:26:00.000Z"
        )
        assertCityParity(
            label: "Mecca 2026-12-21",
            lat: 21.4225, lng: 39.8262, year: 2026, month: 12, day: 21,
            fajrISO: "2026-12-21T02:34:00.000Z",
            dhuhrISO: "2026-12-21T09:20:00.000Z",
            asrISO: "2026-12-21T12:23:00.000Z",
            maghribISO: "2026-12-21T14:44:00.000Z",
            ishaISO: "2026-12-21T15:59:00.000Z"
        )

        // London (51.5074, -0.1278) - including solstice middle-of-the-night fallback
        assertCityParity(
            label: "London 2026-10-18",
            lat: 51.5074, lng: -0.1278, year: 2026, month: 10, day: 18,
            fajrISO: "2026-10-18T04:38:00.000Z",
            dhuhrISO: "2026-10-18T11:47:00.000Z",
            asrISO: "2026-10-18T14:27:00.000Z",
            maghribISO: "2026-10-18T17:01:00.000Z",
            ishaISO: "2026-10-18T18:46:00.000Z"
        )
        assertCityParity(
            label: "London 2026-06-21",
            lat: 51.5074, lng: -0.1278, year: 2026, month: 6, day: 21,
            fajrISO: "2026-06-21T00:02:00.000Z",
            dhuhrISO: "2026-06-21T12:03:00.000Z",
            asrISO: "2026-06-21T16:25:00.000Z",
            maghribISO: "2026-06-21T20:22:00.000Z",
            ishaISO: "2026-06-22T00:02:00.000Z"
        )
        assertCityParity(
            label: "London 2026-12-21",
            lat: 51.5074, lng: -0.1278, year: 2026, month: 12, day: 21,
            fajrISO: "2026-12-21T05:59:00.000Z",
            dhuhrISO: "2026-12-21T12:00:00.000Z",
            asrISO: "2026-12-21T13:38:00.000Z",
            maghribISO: "2026-12-21T15:53:00.000Z",
            ishaISO: "2026-12-21T17:51:00.000Z"
        )

        // New York (40.7128, -74.0060)
        assertCityParity(
            label: "NewYork 2026-10-18",
            lat: 40.7128, lng: -74.0060, year: 2026, month: 10, day: 18,
            fajrISO: "2026-10-18T09:39:00.000Z",
            dhuhrISO: "2026-10-18T16:42:00.000Z",
            asrISO: "2026-10-18T19:42:00.000Z",
            maghribISO: "2026-10-18T22:11:00.000Z",
            ishaISO: "2026-10-18T23:37:00.000Z"
        )
        assertCityParity(
            label: "NewYork 2026-06-21",
            lat: 40.7128, lng: -74.0060, year: 2026, month: 6, day: 21,
            fajrISO: "2026-06-21T07:19:00.000Z",
            dhuhrISO: "2026-06-21T16:59:00.000Z",
            asrISO: "2026-06-21T20:58:00.000Z",
            maghribISO: "2026-06-22T00:31:00.000Z",
            ishaISO: "2026-06-22T02:28:00.000Z"
        )
        assertCityParity(
            label: "NewYork 2026-12-21",
            lat: 40.7128, lng: -74.0060, year: 2026, month: 12, day: 21,
            fajrISO: "2026-12-21T10:38:00.000Z",
            dhuhrISO: "2026-12-21T16:55:00.000Z",
            asrISO: "2026-12-21T19:14:00.000Z",
            maghribISO: "2026-12-21T21:32:00.000Z",
            ishaISO: "2026-12-21T23:05:00.000Z"
        )
    }
}
