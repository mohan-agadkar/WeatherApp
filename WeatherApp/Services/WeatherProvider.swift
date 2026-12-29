import Foundation

protocol WeatherProvider {
    /// Fetches current, hourly and daily weather for a place.
    func report(for place: Place) async throws -> WeatherReport
}

enum ProviderKind: String, CaseIterable, Identifiable {
    case openMeteo, apple, accuWeather

    var id: String { rawValue }

    var title: String {
        switch self {
        case .openMeteo: return "Open-Meteo (no key)"
        case .apple: return "Apple WeatherKit"
        case .accuWeather: return "AccuWeather"
        }
    }

    /// Creates the provider that matches the selected source.
    func makeProvider() -> WeatherProvider {
        switch self {
        case .openMeteo: return OpenMeteoProvider()
        case .apple: return AppleWeatherProvider()
        case .accuWeather: return AccuWeatherProvider(apiKey: Config.accuWeatherAPIKey)
        }
    }
}

enum ProviderError: LocalizedError {
    case missingAPIKey
    case server(Int)
    case noData

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Add your AccuWeather API key in Config.swift, or pick another source."
        case .server(401), .server(403):
            return "The weather service rejected the API key."
        case .server(429), .server(503):
            return "The weather service's request limit was reached, or it is unavailable. Try again later."
        case .server(let code):
            return "The weather service returned an error (\(code))."
        case .noData:
            return "No weather data is available for this location."
        }
    }
}

/// Runs a request and decodes the JSON reply. Any status other than 200 throws.
func fetchJSON<T: Decodable>(_ request: URLRequest, decoder: JSONDecoder = JSONDecoder()) async throws -> T {
    let (data, response) = try await URLSession.shared.data(for: request)
    let status = (response as? HTTPURLResponse)?.statusCode ?? -1
    guard status == 200 else { throw ProviderError.server(status) }
    return try decoder.decode(T.self, from: data)
}
