import CoreLocation

enum LocationError: LocalizedError {
    case denied
    case unavailable

    var errorDescription: String? {
        switch self {
        case .denied: return "Location access is off. Search for a city, or allow access in Settings."
        case .unavailable: return "Couldn't find your location. Try again, or search for a city."
        }
    }
}

/// Wraps CLLocationManager in a single async call. Use from the main actor only.
final class LocationService: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var waiting: [CheckedContinuation<CLLocation, Error>] = []

    /// Sets up the location manager with coarse accuracy.
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer  // plenty for weather, and faster
    }

    /// Shows the permission prompt if needed, then returns one location fix.
    @MainActor
    func currentLocation() async throws -> CLLocation {
        try await withCheckedThrowingContinuation { continuation in
            waiting.append(continuation)
            proceed()
        }
    }

    /// Takes the next step for waiting callers, based on the permission status.
    private func proceed() {
        guard !waiting.isEmpty else { return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
        default: finish(.failure(LocationError.denied))
        }
    }

    /// Delivers one result to every waiting caller and clears the queue.
    private func finish(_ result: Result<CLLocation, Error>) {
        let pending = waiting
        waiting = []
        pending.forEach { $0.resume(with: result) }
    }

    /// Continues once the user has answered the permission prompt.
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus != .notDetermined { proceed() }
    }

    /// Receives the location fix.
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let location = locations.last { finish(.success(location)) }
    }

    /// Reports that no location could be obtained.
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(.failure(LocationError.unavailable))
    }
}
