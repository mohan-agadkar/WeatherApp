import CoreLocation
import WeatherKit

/// Needs a paid Apple Developer membership and the WeatherKit capability (see README).
struct AppleWeatherProvider: WeatherProvider {

    /// Fetches from WeatherKit and converts the values to the app's units (°C, km/h).
    func report(for place: Place) async throws -> WeatherReport {
        let location = CLLocation(latitude: place.latitude, longitude: place.longitude)
        let weather = try await WeatherService.shared.weather(for: location)
        let attribution = try await WeatherService.shared.attribution
        let now = weather.currentWeather
        let oneHourAgo = Date().addingTimeInterval(-3600)

        return WeatherReport(
            current: CurrentConditions(
                temperature: now.temperature.converted(to: .celsius).value,
                feelsLike: now.apparentTemperature.converted(to: .celsius).value,
                humidity: Int((now.humidity * 100).rounded()),
                windSpeed: now.wind.speed.converted(to: .kilometersPerHour).value,
                uvIndex: now.uvIndex.value,
                condition: now.condition.description,
                symbol: now.symbolName,
                isDaytime: now.isDaylight
            ),
            hourly: weather.hourlyForecast.forecast
                .filter { $0.date > oneHourAgo }
                .prefix(24)
                .map {
                    HourPoint(date: $0.date,
                              temperature: $0.temperature.converted(to: .celsius).value,
                              symbol: $0.symbolName)
                },
            daily: weather.dailyForecast.forecast.prefix(7).map {
                DayPoint(date: $0.date,
                         low: $0.lowTemperature.converted(to: .celsius).value,
                         high: $0.highTemperature.converted(to: .celsius).value,
                         symbol: $0.symbolName)
            },
            timeZone: place.timeZone,
            credit: DataCredit(title: "Apple Weather · Data sources",
                               link: attribution.legalPageURL,
                               logo: attribution.combinedMarkDarkURL)
        )
    }
}
