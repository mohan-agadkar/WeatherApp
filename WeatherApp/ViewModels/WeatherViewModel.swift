import CoreLocation
import Observation

@MainActor
@Observable
final class WeatherViewModel {
    private(set) var place: Place?
    private(set) var report: WeatherReport?
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var locationDenied = false

    var providerKind: ProviderKind {
        didSet {
            UserDefaults.standard.set(providerKind.rawValue, forKey: "provider")
            report = nil
            reload()
        }
    }

    /// A searched city, or nil to follow the device's location.
    private var savedCity: Place?
    private let locationService = LocationService()
    private var loadTask: Task<Void, Never>?
    /// When the report on screen was fetched.
    private var lastUpdated: Date?
    /// A report older than this is refreshed when the app comes back to the front.
    private let maxReportAge: TimeInterval = 15 * 60

    /// Restores the chosen weather source and the last searched city.
    init() {
        let defaults = UserDefaults.standard
        providerKind = defaults.string(forKey: "provider").flatMap(ProviderKind.init(rawValue:)) ?? .openMeteo
        savedCity = defaults.data(forKey: "city").flatMap { try? JSONDecoder().decode(Place.self, from: $0) }
    }

    /// Forgets any searched city and follows the device's location again.
    func useCurrentLocation() {
        select(nil)
    }

    /// Switches to a city (nil means current location), remembers it and reloads.
    func select(_ city: Place?) {
        savedCity = city
        UserDefaults.standard.set(city.flatMap { try? JSONEncoder().encode($0) }, forKey: "city")
        place = city
        report = nil
        reload()
    }

    /// Reloads if nothing is showing or the report is out of date. The old report
    /// stays on screen while the new one loads. Does nothing during a load.
    func refreshIfStale() {
        guard !isLoading else { return }
        if report != nil, let lastUpdated, Date().timeIntervalSince(lastUpdated) < maxReportAge { return }
        reload()
    }

    /// Cancels any load in progress and starts a new one. The returned task
    /// lets pull-to-refresh wait until loading has finished.
    @discardableResult
    func reload() -> Task<Void, Never> {
        loadTask?.cancel()  // an older, slower request must not overwrite a newer one
        let task = Task { await load() }
        loadTask = task
        return task
    }

    /// Works out the place, fetches its weather and publishes the result or error.
    private func load() async {
        isLoading = true
        errorMessage = nil
        locationDenied = false

        do {
            let target: Place
            if let savedCity {
                target = savedCity
            } else {
                target = try await devicePlace()
            }
            try Task.checkCancellation()

            let result = try await providerKind.makeProvider().report(for: target)
            try Task.checkCancellation()

            place = target
            report = result
            lastUpdated = Date()
        } catch {
            if Task.isCancelled { return }  // the newer task now owns the state
            errorMessage = error.localizedDescription
            if case LocationError.denied = error { locationDenied = true }
        }
        isLoading = false
    }

    /// Gets the device's location and looks up a readable name for it.
    private func devicePlace() async throws -> Place {
        let location = try await locationService.currentLocation()
        let placemark = try? await CLGeocoder().reverseGeocodeLocation(location).first
        return Place(name: placemark?.locality ?? placemark?.administrativeArea ?? "My Location",
                     latitude: location.coordinate.latitude,
                     longitude: location.coordinate.longitude,
                     timeZoneID: TimeZone.current.identifier)
    }
}
