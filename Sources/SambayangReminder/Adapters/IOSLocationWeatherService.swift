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
    private let manager = CLLocationManager()
    private var locationContinuation: CheckedContinuation<CLLocation?, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    var isAuthorized: Bool {
        let status = manager.authorizationStatus
        return status == .authorizedWhenInUse || status == .authorizedAlways
    }

    func resolveLocationAndWeather() async -> (coords: GeoCoordinates, name: String, weather: WeatherData?) {
        var coords = GeoCoordinates.manilaFallback
        var resolvedName = GeoCoordinates.manilaFallbackName

        if let location = await requestCurrentLocation() {
            coords = GeoCoordinates(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude
            )
            resolvedName = await reverseGeocode(location) ?? GeoCoordinates.manilaFallbackName
        }

        let weather = await fetchWeather(coords: coords)
        return (coords, resolvedName, weather)
    }

    private func requestCurrentLocation() async -> CLLocation? {
        let status = manager.authorizationStatus
        if status == .denied || status == .restricted {
            return nil
        }

        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }

        return await withCheckedContinuation { continuation in
            self.locationContinuation = continuation
            self.manager.requestLocation()

            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                guard let self, let pending = self.locationContinuation else { return }
                self.locationContinuation = nil
                pending.resume(returning: nil)
            }
        }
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
            cont.resume(returning: nil)
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.requestLocation()
        } else if status == .denied || status == .restricted {
            Task { @MainActor [weak self] in
                guard let self, let cont = self.locationContinuation else { return }
                self.locationContinuation = nil
                cont.resume(returning: nil)
            }
        }
    }

    private func reverseGeocode(_ location: CLLocation) async -> String? {
        do {
            let geocoder = CLGeocoder()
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

    private func fetchWeather(coords: GeoCoordinates) async -> WeatherData? {
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(coords.latitude)&longitude=\(coords.longitude)&current=temperature_2m,weather_code") else {
            return nil
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return nil
            }
            let decoded = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)
            guard let current = decoded.current else { return nil }
            return WeatherData.from(temperature2m: current.temperature_2m, weatherCode: current.weather_code ?? 0)
        } catch {
            return nil
        }
    }
}
