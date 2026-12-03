import Foundation

/// Weather snapshot mapped from Open-Meteo WMO weather codes to SF Symbols.
public struct WeatherData: Sendable, Equatable {
    public let temperatureCelsius: Int
    public let weatherCode: Int
    public let conditionLabel: String
    public let symbolName: String

    public init(temperatureCelsius: Int, weatherCode: Int, conditionLabel: String, symbolName: String) {
        self.temperatureCelsius = temperatureCelsius
        self.weatherCode = weatherCode
        self.conditionLabel = conditionLabel
        self.symbolName = symbolName
    }

    public static func from(temperature2m: Double, weatherCode: Int) -> WeatherData {
        let info = info(for: weatherCode)
        return WeatherData(
            temperatureCelsius: Int(temperature2m.rounded()),
            weatherCode: weatherCode,
            conditionLabel: info.label,
            symbolName: info.symbolName
        )
    }

    public static func info(for code: Int) -> (label: String, symbolName: String) {
        switch code {
        case 0:
            return ("Clear Sky", "sun.max.fill")
        case 1:
            return ("Mainly Clear", "cloud.sun.fill")
        case 2:
            return ("Partly Cloudy", "cloud.sun.fill")
        case 3:
            return ("Overcast", "cloud.fill")
        case 45, 48:
            return ("Foggy", "cloud.fog.fill")
        case 51, 53, 55:
            return ("Drizzle", "cloud.drizzle.fill")
        case 61, 63, 65:
            return ("Rain", "cloud.rain.fill")
        case 71, 73, 75, 77:
            return ("Snow", "snowflake")
        case 80, 81, 82:
            return ("Showers", "cloud.rain.fill")
        case 95, 96, 99:
            return ("Thunderstorm", "cloud.bolt.rain.fill")
        default:
            return ("Partly Cloudy", "cloud.sun.fill")
        }
    }
}
