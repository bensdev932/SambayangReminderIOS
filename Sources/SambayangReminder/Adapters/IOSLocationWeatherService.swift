import Foundation
import CoreLocation
import SambayangDomain

private struct OpenMeteoResponse: Decodable {
    struct Current: Decodable {
        let temperature_2m: Double
        let weather_code: Int?
    }
    let current: Current?
}

@MainActor
final class IOSLocationWeatherService: NSObject, CLLocationManagerDelegate {
    private static let cacheKey = "cached_location_weather_v1"
    private static let cachedMaxAgeSec: TimeInterval = 30 * 60
    private static let gpsTimeoutNs: UInt64 = 3_000_000_000

    private let manager = CLLocationManager()
    private let defaults = UserDefaults.standard
    private var authContinuation: CheckedContinuation<CLAuthorizationStatus, Never>?
    private var locationContinuation: CheckedContinuation<CLLocation?, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    var isAuthorized: Bool {
        let status = manager.authorizationStatus
        return status == .authorizedWhenInUse || status == .authorizedAlways
    }

    func loadCachedSnapshot() -> CachedLocationWeather? {
        guard let data = defaults.data(forKey: Self.cacheKey) else { return nil }
        return try? JSONDecoder().decode(CachedLocationWeather.self, from: data)
    }

    func saveCachedSnapshot(_ value: CachedLocationWeather) {
        if let encoded = try? JSONEncoder().encode(value) {
            defaults.set(encoded, forKey: Self.cacheKey)
        }
    }

    func lastKnownLocation() -> GeoCoordinates? {
        guard isAuthorized, let loc = manager.location else { return nil }
        let age = abs(loc.timestamp.timeIntervalSinceNow)
        guard age <= Self.cachedMaxAgeSec else { return nil }
        return GeoCoordinates(latitude: loc.coordinate.latitude, longitude: loc.coordinate.longitude)
    }

    func loadProgressive(onUpdate: @escaping @MainActor (LocationWeatherUpdate) -> Void) async {
        let ports = PortsBridge(service: self)
        await LocationWeatherLoader.load(ports: ports) { update in
            await MainActor.run {
                onUpdate(update)
            }
        }
    }

    private func requestCurrentLocation() async -> GeoCoordinates? {
        var status = manager.authorizationStatus
        if status == .notDetermined {
            status = await withCheckedContinuation { continuation in
                self.authContinuation = continuation
                self.manager.requestWhenInUseAuthorization()

                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 10_000_000_000)
                    guard let self, let pending = self.authContinuation else { return }
                    self.authContinuation = nil
                    pending.resume(returning: self.manager.authorizationStatus)
                }
            }
        }

        if status == .denied || status == .restricted {
            return nil
        }

        let location = await withCheckedContinuation { continuation in
            self.locationContinuation = continuation
            self.manager.requestLocation()

            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: Self.gpsTimeoutNs)
                guard let self, let pending = self.locationContinuation else { return }
                self.locationContinuation = nil
                pending.resume(returning: self.manager.location)
            }
        }

        guard let location else { return nil }
        return GeoCoordinates(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let latest = locations.last
        Task { @MainActor [weak self] in
            guard let self, let cont = self.locationContinuation else { return }
            self.locationContinuation = nil
            cont.resume(returning: latest)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        Task { @MainActor [weak self] in
            guard let self, let cont = self.locationContinuation else { return }
            self.locationContinuation = nil
            cont.resume(returning: self.manager.location)
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let authCont = self.authContinuation, status != .notDetermined {
                self.authContinuation = nil
                authCont.resume(returning: status)
            }
            if status == .denied || status == .restricted, let locCont = self.locationContinuation {
                self.locationContinuation = nil
                locCont.resume(returning: nil)
            }
        }
    }

    nonisolated func reverseGeocode(_ coords: GeoCoordinates) async -> String? {
        do {
            let geocoder = CLGeocoder()
            let location = CLLocation(latitude: coords.latitude, longitude: coords.longitude)
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            guard let place = placemarks.first else { return nil }
            let city = place.locality ?? place.subAdministrativeArea ?? place.administrativeArea
            let country = place.country ?? place.isoCountryCode
            if let city, let country { return "\(city), \(country)" }
            if let city { return city }
            if let country { return country }
            return nil
        } catch {
            return nil
        }
    }

    nonisolated func fetchWeather(_ coords: GeoCoordinates) async -> WeatherData? {
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(coords.latitude)&longitude=\(coords.longitude)&current=temperature_2m,weather_code") else {
            return nil
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 5.0)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")

        for attempt in 0..<2 {
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    if attempt == 0 { continue }
                    return nil
                }
                let decoded = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)
                guard let current = decoded.current else { return nil }
                return WeatherData.from(temperature2m: current.temperature_2m, weatherCode: current.weather_code ?? 0)
            } catch {
                if attempt == 0 { continue }
                return nil
            }
        }
        return nil
    }

    private struct PortsBridge: LocationWeatherPorts {
        let service: IOSLocationWeatherService

        func loadCached() async -> CachedLocationWeather? {
            await MainActor.run { service.loadCachedSnapshot() }
        }

        func saveCached(_ value: CachedLocationWeather) async {
            await MainActor.run { service.saveCachedSnapshot(value) }
        }

        func lastKnownLocation() async -> GeoCoordinates? {
            await MainActor.run { service.lastKnownLocation() }
        }

        func requestFreshLocation() async -> GeoCoordinates? {
            await service.requestCurrentLocation()
        }

        func reverseGeocode(_ coords: GeoCoordinates) async -> String? {
            await service.reverseGeocode(coords)
        }

        func fetchWeather(_ coords: GeoCoordinates) async -> WeatherData? {
            await service.fetchWeather(coords)
        }
    }
}
