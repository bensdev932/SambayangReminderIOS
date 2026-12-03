import Foundation

public struct CachedLocationWeather: Codable, Sendable, Equatable {
    public let latitude: Double
    public let longitude: Double
    public let locationName: String
    public let temperatureCelsius: Int
    public let weatherCode: Int
    public let updatedAtEpochSec: TimeInterval

    public var coords: GeoCoordinates {
        GeoCoordinates(latitude: latitude, longitude: longitude)
    }

    public var weather: WeatherData {
        let info = WeatherData.info(for: weatherCode)
        return WeatherData(
            temperatureCelsius: temperatureCelsius,
            weatherCode: weatherCode,
            conditionLabel: info.label,
            symbolName: info.symbolName
        )
    }

    public init(
        latitude: Double,
        longitude: Double,
        locationName: String,
        temperatureCelsius: Int,
        weatherCode: Int,
        updatedAtEpochSec: TimeInterval
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.locationName = locationName
        self.temperatureCelsius = temperatureCelsius
        self.weatherCode = weatherCode
        self.updatedAtEpochSec = updatedAtEpochSec
    }
}

public struct LocationWeatherUpdate: Sendable, Equatable {
    public let coords: GeoCoordinates
    public let locationName: String
    public let weather: WeatherData?
    public let isLocationResolved: Bool
}

public protocol LocationWeatherPorts: Sendable {
    func loadCached() async -> CachedLocationWeather?
    func saveCached(_ value: CachedLocationWeather) async
    func lastKnownLocation() async -> GeoCoordinates?
    func requestFreshLocation() async -> GeoCoordinates?
    func reverseGeocode(_ coords: GeoCoordinates) async -> String?
    func fetchWeather(_ coords: GeoCoordinates) async -> WeatherData?
}

/// Progressive non-blocking loader that hydrates cached data at 0ms, fires Open-Meteo
/// immediately on the best available coordinates in parallel with fresh GPS acquisition,
/// and only re-fetches weather if GPS moves >= 2 km (never waiting for reverse geocoding).
public enum LocationWeatherLoader {
    public static let weatherRefreshDistanceThresholdKm = 2.0

    private actor State {
        var coords: GeoCoordinates
        var locationName: String
        var weather: WeatherData?
        var isLocationResolved: Bool

        init(coords: GeoCoordinates, locationName: String, weather: WeatherData?, isLocationResolved: Bool) {
            self.coords = coords
            self.locationName = locationName
            self.weather = weather
            self.isLocationResolved = isLocationResolved
        }

        func applyWeather(_ w: WeatherData, coords maybeCoords: GeoCoordinates? = nil) -> LocationWeatherUpdate {
            if let maybeCoords { self.coords = maybeCoords }
            self.weather = w
            return snapshot()
        }

        func applyLocationName(_ name: String?, coords: GeoCoordinates, resolved: Bool) -> LocationWeatherUpdate {
            self.coords = coords
            if let name, !name.isEmpty {
                self.locationName = name
            }
            self.isLocationResolved = resolved
            return snapshot()
        }

        func markResolved() -> LocationWeatherUpdate {
            self.isLocationResolved = true
            return snapshot()
        }

        func snapshot() -> LocationWeatherUpdate {
            LocationWeatherUpdate(
                coords: coords,
                locationName: locationName,
                weather: weather,
                isLocationResolved: isLocationResolved
            )
        }
    }

    public static func load(
        ports: any LocationWeatherPorts,
        nowEpochSec: TimeInterval = Date().timeIntervalSince1970,
        onUpdate: @escaping @Sendable (LocationWeatherUpdate) async -> Void
    ) async {
        let cached = await ports.loadCached()
        let lastKnown = await ports.lastKnownLocation()

        let initialCoords = lastKnown ?? cached?.coords ?? .manilaFallback
        let initialName = cached?.locationName ?? GeoCoordinates.manilaFallbackName
        let initialWeather = cached?.weather

        let state = State(
            coords: initialCoords,
            locationName: initialName,
            weather: initialWeather,
            isLocationResolved: false
        )

        if cached != nil || lastKnown != nil {
            await onUpdate(await state.snapshot())
        }

        // Fire speculative weather immediately in parallel with fresh GPS acquisition
        async let initialWeatherFetch: WeatherData? = {
            let fetched = await ports.fetchWeather(initialCoords)
            if let fetched {
                let update = await state.applyWeather(fetched, coords: initialCoords)
                await onUpdate(update)
            }
            return fetched
        }()

        async let freshGpsTask = ports.requestFreshLocation()

        let freshCoords = await freshGpsTask
        let speculativeWeather = await initialWeatherFetch

        guard let resolvedCoords = freshCoords else {
            let finalUpdate = await state.markResolved()
            await onUpdate(finalUpdate)
            await persistIfAvailable(state: state, ports: ports, nowEpochSec: nowEpochSec)
            return
        }

        let movedKm = QiblaCalculator.haversineKm(from: initialCoords, to: resolvedCoords)
        let shouldRefetchWeather = movedKm >= weatherRefreshDistanceThresholdKm || speculativeWeather == nil

        async let geocodeStep: Void = {
            let geocodedName = await ports.reverseGeocode(resolvedCoords)
            let update = await state.applyLocationName(geocodedName, coords: resolvedCoords, resolved: true)
            await onUpdate(update)
        }()

        async let weatherRefetchStep: Void = {
            if shouldRefetchWeather, let freshWeather = await ports.fetchWeather(resolvedCoords) {
                let update = await state.applyWeather(freshWeather, coords: resolvedCoords)
                await onUpdate(update)
            }
        }()

        _ = await (geocodeStep, weatherRefetchStep)
        await persistIfAvailable(state: state, ports: ports, nowEpochSec: nowEpochSec)
    }

    private static func persistIfAvailable(
        state: State,
        ports: any LocationWeatherPorts,
        nowEpochSec: TimeInterval
    ) async {
        let snap = await state.snapshot()
        guard let w = snap.weather else { return }
        await ports.saveCached(
            CachedLocationWeather(
                latitude: snap.coords.latitude,
                longitude: snap.coords.longitude,
                locationName: snap.locationName,
                temperatureCelsius: w.temperatureCelsius,
                weatherCode: w.weatherCode,
                updatedAtEpochSec: nowEpochSec
            )
        )
    }
}
