import Foundation

struct AccuWeatherProvider: WeatherProvider {
    let apiKey: String
    private let base = "https://dataservice.accuweather.com"

    /// Looks up the location key, then fetches current, hourly and daily data in parallel.
    func report(for place: Place) async throws -> WeatherReport {
        guard !apiKey.isEmpty else { throw ProviderError.missingAPIKey }

        // AccuWeather works with its own "location key", so look that up first.
        let location: LocationDTO = try await get(
            "/locations/v1/cities/geoposition/search",
            query: ["q": "\(place.latitude),\(place.longitude)"])

        async let currentList: [CurrentDTO] = get(
            "/currentconditions/v1/\(location.Key)", query: ["details": "true"])
        async let hours: [HourDTO] = get(
            "/forecasts/v1/hourly/12hour/\(location.Key)", query: ["metric": "true"])
        async let days: DailyDTO = get(
            "/forecasts/v1/daily/5day/\(location.Key)", query: ["metric": "true"])

        let (currents, hourList, daily) = try await (currentList, hours, days)
        guard let now = currents.first else { throw ProviderError.noData }

        return WeatherReport(
            current: CurrentConditions(
                temperature: now.Temperature.Metric.Value,
                feelsLike: now.RealFeelTemperature?.Metric.Value ?? now.Temperature.Metric.Value,
                humidity: now.RelativeHumidity,
                windSpeed: now.Wind?.Speed.Metric.Value,
                uvIndex: now.UVIndex,
                condition: now.WeatherText,
                symbol: Self.symbol(now.WeatherIcon),
                isDaytime: now.IsDayTime
            ),
            hourly: hourList.map {
                HourPoint(date: $0.DateTime, temperature: $0.Temperature.Value,
                          symbol: Self.symbol($0.WeatherIcon))
            },
            daily: daily.DailyForecasts.map {
                DayPoint(date: $0.Date,
                         low: $0.Temperature.Minimum.Value,
                         high: $0.Temperature.Maximum.Value,
                         symbol: Self.symbol($0.Day.Icon))
            },
            timeZone: location.TimeZone.flatMap { Foundation.TimeZone(identifier: $0.Name) } ?? place.timeZone,
            credit: DataCredit(title: "Weather data by AccuWeather",
                               link: URL(string: "https://www.accuweather.com/")!)
        )
    }

    /// Sends an authorised GET request to AccuWeather and decodes the reply.
    private func get<T: Decodable>(_ path: String, query: [String: String]) async throws -> T {
        var components = URLComponents(string: base + path)!
        components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try await fetchJSON(request, decoder: decoder)
    }

    /// Maps AccuWeather icon numbers to SF Symbols.
    static func symbol(_ icon: Int?) -> String {
        switch icon ?? 0 {
        case 1, 2, 30: return "sun.max.fill"
        case 3, 4, 5: return "cloud.sun.fill"
        case 6, 7, 8, 38: return "cloud.fill"
        case 11: return "cloud.fog.fill"
        case 12, 13, 14, 39, 40: return "cloud.heavyrain.fill"
        case 15, 16, 17, 41, 42: return "cloud.bolt.rain.fill"
        case 18: return "cloud.rain.fill"
        case 19, 20, 21, 22, 23, 43, 44: return "cloud.snow.fill"
        case 24, 25, 26, 29: return "cloud.sleet.fill"
        case 31: return "thermometer.snowflake"
        case 32: return "wind"
        case 33, 34: return "moon.stars.fill"
        case 35, 36, 37: return "cloud.moon.fill"
        default: return "questionmark.circle"
        }
    }

    // MARK: - Response types (property names match the API's JSON)

    private struct Value: Decodable { let Value: Double }
    private struct Measured: Decodable { let Metric: AccuWeatherProvider.Value }

    private struct LocationDTO: Decodable {
        let Key: String
        let TimeZone: Zone?
        struct Zone: Decodable { let Name: String }
    }

    private struct CurrentDTO: Decodable {
        let WeatherText: String
        let WeatherIcon: Int?
        let IsDayTime: Bool
        let Temperature: Measured
        let RealFeelTemperature: Measured?
        let RelativeHumidity: Int?
        let UVIndex: Int?
        let Wind: WindDTO?
        struct WindDTO: Decodable { let Speed: Measured }
    }

    private struct HourDTO: Decodable {
        let DateTime: Date
        let WeatherIcon: Int?
        let Temperature: AccuWeatherProvider.Value
    }

    private struct DailyDTO: Decodable {
        let DailyForecasts: [Day]
        struct Day: Decodable {
            let Date: Foundation.Date
            let Temperature: Range
            let Day: Part
        }
        struct Range: Decodable {
            let Minimum: AccuWeatherProvider.Value
            let Maximum: AccuWeatherProvider.Value
        }
        struct Part: Decodable { let Icon: Int? }
    }
}
