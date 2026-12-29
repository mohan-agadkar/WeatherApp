import Foundation

struct OpenMeteoProvider: WeatherProvider {

    /// Fetches everything in one request. Hours or days with missing values are skipped.
    func report(for place: Place) async throws -> WeatherReport {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(place.latitude)),
            URLQueryItem(name: "longitude", value: String(place.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,uv_index,weather_code,is_day"),
            URLQueryItem(name: "hourly", value: "temperature_2m,weather_code,is_day"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "forecast_hours", value: "24"),
            URLQueryItem(name: "forecast_days", value: "7"),
            URLQueryItem(name: "timeformat", value: "unixtime"),
            URLQueryItem(name: "timezone", value: "auto")
        ]

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        let dto: Response = try await fetchJSON(URLRequest(url: components.url!), decoder: decoder)

        let now = Self.describe(dto.current.weather_code, isDay: dto.current.is_day == 1)

        let h = dto.hourly
        let hourCount = min(h.time.count, h.temperature_2m.count, h.weather_code.count, h.is_day.count)
        let hourly: [HourPoint] = (0..<hourCount).compactMap { i in
            guard let temperature = h.temperature_2m[i], let code = h.weather_code[i] else { return nil }
            return HourPoint(date: h.time[i],
                             temperature: temperature,
                             symbol: Self.describe(code, isDay: h.is_day[i] == 1).symbol)
        }

        let d = dto.daily
        let dayCount = min(d.time.count, d.weather_code.count, d.temperature_2m_max.count, d.temperature_2m_min.count)
        let daily: [DayPoint] = (0..<dayCount).compactMap { i in
            guard let low = d.temperature_2m_min[i], let high = d.temperature_2m_max[i],
                  let code = d.weather_code[i] else { return nil }
            return DayPoint(date: d.time[i], low: low, high: high,
                            symbol: Self.describe(code, isDay: true).symbol)
        }

        return WeatherReport(
            current: CurrentConditions(
                temperature: dto.current.temperature_2m,
                feelsLike: dto.current.apparent_temperature,
                humidity: dto.current.relative_humidity_2m.map { Int($0.rounded()) },
                windSpeed: dto.current.wind_speed_10m,
                uvIndex: dto.current.uv_index.map { Int($0.rounded()) },
                condition: now.text,
                symbol: now.symbol,
                isDaytime: dto.current.is_day == 1
            ),
            hourly: hourly,
            daily: daily,
            timeZone: TimeZone(identifier: dto.timezone) ?? place.timeZone,
            credit: DataCredit(title: "Weather data by Open-Meteo.com",
                               link: URL(string: "https://open-meteo.com/")!)
        )
    }

    /// Maps WMO weather codes to text and an SF Symbol.
    static func describe(_ code: Int, isDay: Bool) -> (text: String, symbol: String) {
        switch code {
        case 0: return ("Clear", isDay ? "sun.max.fill" : "moon.stars.fill")
        case 1, 2: return ("Partly cloudy", isDay ? "cloud.sun.fill" : "cloud.moon.fill")
        case 3: return ("Overcast", "cloud.fill")
        case 45, 48: return ("Fog", "cloud.fog.fill")
        case 51, 53, 55: return ("Drizzle", "cloud.drizzle.fill")
        case 56, 57, 66, 67: return ("Freezing rain", "cloud.sleet.fill")
        case 61, 63, 65: return ("Rain", "cloud.rain.fill")
        case 80, 81, 82: return ("Rain showers", "cloud.heavyrain.fill")
        case 71, 73, 75, 77, 85, 86: return ("Snow", "cloud.snow.fill")
        case 95, 96, 99: return ("Thunderstorm", "cloud.bolt.rain.fill")
        default: return ("Unknown", "questionmark.circle")
        }
    }

    private struct Response: Decodable {
        let timezone: String
        let current: Current
        let hourly: Hourly
        let daily: Daily

        struct Current: Decodable {
            let temperature_2m: Double
            let apparent_temperature: Double
            let relative_humidity_2m: Double?
            let wind_speed_10m: Double?
            let uv_index: Double?
            let weather_code: Int
            let is_day: Int
        }
        struct Hourly: Decodable {
            let time: [Date]
            let temperature_2m: [Double?]
            let weather_code: [Int?]
            let is_day: [Int]
        }
        struct Daily: Decodable {
            let time: [Date]
            let weather_code: [Int?]
            let temperature_2m_max: [Double?]
            let temperature_2m_min: [Double?]
        }
    }
}
