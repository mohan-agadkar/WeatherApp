import Foundation

struct Place: Codable, Equatable {
    var name: String
    var latitude: Double
    var longitude: Double
    var timeZoneID: String?

    var timeZone: TimeZone { timeZoneID.flatMap { TimeZone(identifier: $0) } ?? .current }
}

/// Provider-neutral weather data. Temperatures are °C and wind is km/h;
/// the views convert for display.
struct WeatherReport {
    var current: CurrentConditions
    var hourly: [HourPoint]
    var daily: [DayPoint]
    var timeZone: TimeZone
    var credit: DataCredit
}

struct CurrentConditions {
    var temperature: Double
    var feelsLike: Double
    var humidity: Int?
    var windSpeed: Double?
    var uvIndex: Int?
    var condition: String
    var symbol: String
    var isDaytime: Bool
}

struct HourPoint: Identifiable {
    var date: Date
    var temperature: Double
    var symbol: String
    var id: Date { date }
}

struct DayPoint: Identifiable {
    var date: Date
    var low: Double
    var high: Double
    var symbol: String
    var id: Date { date }
}

/// Every weather provider requires visible attribution.
struct DataCredit {
    var title: String
    var link: URL
    var logo: URL? = nil
}

enum TemperatureUnit: String {
    case celsius, fahrenheit

    static var deviceDefault: TemperatureUnit {
        Locale.current.measurementSystem == .us ? .fahrenheit : .celsius
    }

    /// Formats a Celsius temperature in this unit, rounded to a whole degree.
    func format(_ celsius: Double) -> String {
        let value = self == .celsius ? celsius : celsius * 9 / 5 + 32
        return "\(Int(value.rounded()))°"
    }

    /// Formats a km/h wind speed: km/h with Celsius, mph with Fahrenheit.
    func formatWind(_ kmh: Double) -> String {
        self == .celsius
            ? "\(Int(kmh.rounded())) km/h"
            : "\(Int((kmh / 1.609344).rounded())) mph"
    }
}
