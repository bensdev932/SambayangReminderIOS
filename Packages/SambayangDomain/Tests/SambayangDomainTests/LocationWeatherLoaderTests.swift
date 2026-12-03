import Foundation
import XCTest
@testable import SambayangDomain

private actor MockWeatherPorts: LocationWeatherPorts {
    var cached: CachedLocationWeather?
    var lastKnown: GeoCoordinates?
    var freshGPS: GeoCoordinates?
    var gpsDelayNs: UInt64 = 0
    var geocodeDelayNs: UInt64 = 0
    var weatherDelayNs: UInt64 = 0
    var geocodeResult: String? = "Cebu City, Philippines"

    private(set) var weatherFetchCoords: [GeoCoordinates] = []
    private(set) var savedCache: CachedLocationWeather?

    init(
        cached: CachedLocationWeather? = nil,
        lastKnown: GeoCoordinates? = nil,
        freshGPS: GeoCoordinates? = nil,
        gpsDelayNs: UInt64 = 0,
        geocodeDelayNs: UInt64 = 0,
        weatherDelayNs: UInt64 = 0,
        geocodeResult: String? = "Cebu City, Philippines"
    ) {
        self.cached = cached
        self.lastKnown = lastKnown
        self.freshGPS = freshGPS
        self.gpsDelayNs = gpsDelayNs
        self.geocodeDelayNs = geocodeDelayNs
        self.weatherDelayNs = weatherDelayNs
        self.geocodeResult = geocodeResult
    }

    func loadCached() async -> CachedLocationWeather? { cached }
    func saveCached(_ value: CachedLocationWeather) async { savedCache = value }
    func lastKnownLocation() async -> GeoCoordinates? { lastKnown }

    func requestFreshLocation() async -> GeoCoordinates? {
        if gpsDelayNs > 0 { try? await Task.sleep(nanoseconds: gpsDelayNs) }
        return freshGPS
    }

    func reverseGeocode(_ coords: GeoCoordinates) async -> String? {
        if geocodeDelayNs > 0 { try? await Task.sleep(nanoseconds: geocodeDelayNs) }
        return geocodeResult
    }

    func fetchWeather(_ coords: GeoCoordinates) async -> WeatherData? {
        weatherFetchCoords.append(coords)
        if weatherDelayNs > 0 { try? await Task.sleep(nanoseconds: weatherDelayNs) }
        return WeatherData(temperatureCelsius: 30, weatherCode: 1, conditionLabel: "Mainly Clear", symbolName: "cloud.sun.fill")
    }
}

private actor UpdateLog {
    struct Entry {
        let elapsedMs: Double
        let update: LocationWeatherUpdate
    }
    var entries: [Entry] = []

    func append(elapsedMs: Double, update: LocationWeatherUpdate) {
        entries.append(Entry(elapsedMs: elapsedMs, update: update))
    }
}

final class LocationWeatherLoaderTests: XCTestCase {
    func testWeatherResolvesWithoutWaitingForSlowGPSOrReverseGeocode() async {
        let cached = CachedLocationWeather(
            latitude: 14.5995,
            longitude: 120.9842,
            locationName: "Manila, Philippines",
            temperatureCelsius: 28,
            weatherCode: 0,
            updatedAtEpochSec: 1770000000
        )
        // Nearby fresh GPS (< 2 km from Manila fallback) takes 350ms, geocode takes 300ms, weather takes 30ms
        let ports = MockWeatherPorts(
            cached: cached,
            lastKnown: nil,
            freshGPS: GeoCoordinates(latitude: 14.602, longitude: 120.986),
            gpsDelayNs: 350_000_000,
            geocodeDelayNs: 300_000_000,
            weatherDelayNs: 30_000_000,
            geocodeResult: "Manila, Philippines"
        )

        let start = Date()
        let log = UpdateLog()

        await LocationWeatherLoader.load(ports: ports, nowEpochSec: 1770000100) { update in
            let elapsed = Date().timeIntervalSince(start) * 1000.0
            await log.append(elapsedMs: elapsed, update: update)
        }

        let entries = await log.entries
        // 1. Instant cached emission happens before GPS
        XCTAssertGreaterThanOrEqual(entries.count, 2)
        XCTAssertEqual(entries[0].update.weather?.temperatureCelsius, 28)
        XCTAssertLessThan(entries[0].elapsedMs, 100.0)

        // 2. Fresh weather (30C) arrives strictly BEFORE slow 350ms GPS finishes!
        let freshWeatherEntry = entries.first { $0.update.weather?.temperatureCelsius == 30 }
        XCTAssertNotNil(freshWeatherEntry)
        XCTAssertLessThan(freshWeatherEntry!.elapsedMs, 220.0)

        // 3. Distance < 2km means only 1 Open-Meteo call was needed
        let fetchedCount = await ports.weatherFetchCoords.count
        XCTAssertEqual(fetchedCount, 1)

        // 4. Cache updated with fresh weather
        let saved = await ports.savedCache
        XCTAssertEqual(saved?.temperatureCelsius, 30)
    }

    func testSignificantCityShiftRefreshesWeatherInParallelWithGeocode() async {
        // Fresh GPS is in Cebu (~570 km away from Manila fallback)
        let ports = MockWeatherPorts(
            cached: nil,
            lastKnown: GeoCoordinates.manilaFallback,
            freshGPS: GeoCoordinates(latitude: 10.3157, longitude: 123.8854),
            gpsDelayNs: 100_000_000,
            geocodeDelayNs: 200_000_000,
            weatherDelayNs: 200_000_000,
            geocodeResult: "Cebu City, Philippines"
        )

        let log = UpdateLog()
        await LocationWeatherLoader.load(ports: ports, nowEpochSec: 1770000200) { update in
            await log.append(elapsedMs: 0, update: update)
        }

        let fetchCoords = await ports.weatherFetchCoords
        XCTAssertEqual(fetchCoords.count, 2)
        XCTAssertEqual(fetchCoords[1].latitude, 10.3157, accuracy: 0.001)
        let saved = await ports.savedCache
        XCTAssertEqual(saved?.locationName, "Cebu City, Philippines")
    }
}
