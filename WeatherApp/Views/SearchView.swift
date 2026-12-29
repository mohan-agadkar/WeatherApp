import MapKit
import Observation
import SwiftUI

/// City autocomplete using Apple's MapKit (no API key needed).
@Observable
final class CitySearch: NSObject, MKLocalSearchCompleterDelegate {
    private(set) var results: [MKLocalSearchCompletion] = []
    var query = "" {
        didSet {
            if query.isEmpty { results = [] }
            completer.queryFragment = query
        }
    }
    private let completer = MKLocalSearchCompleter()

    /// Limits suggestions to addresses and listens for results.
    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = .address
    }

    /// Publishes new suggestions, ignoring late ones after the query is cleared.
    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        results = query.isEmpty ? [] : completer.results
    }

    /// Clears the list if suggestions can't be fetched.
    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        results = []
    }

    /// Turns a suggestion into a place with coordinates; nil if nothing matches.
    @MainActor
    func resolve(_ completion: MKLocalSearchCompletion) async throws -> Place? {
        let response = try await MKLocalSearch(request: .init(completion: completion)).start()
        guard let item = response.mapItems.first else { return nil }
        return Place(name: completion.title,
                     latitude: item.placemark.coordinate.latitude,
                     longitude: item.placemark.coordinate.longitude,
                     timeZoneID: item.timeZone?.identifier)
    }
}

struct SearchView: View {
    let onSelect: (Place) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var search = CitySearch()
    @State private var failed = false

    var body: some View {
        NavigationStack {
            List(search.results, id: \.self) { result in
                Button {
                    Task { await choose(result) }
                } label: {
                    VStack(alignment: .leading) {
                        Text(result.title)
                        if !result.subtitle.isEmpty {
                            Text(result.subtitle).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .foregroundStyle(.primary)
            }
            .overlay {
                if search.results.isEmpty {
                    ContentUnavailableView("Search for a location",
                                           systemImage: "magnifyingglass",
                                           description: Text("Type a city, town or postcode."))
                }
            }
            .searchable(text: $search.query,
                        placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "City or postcode")
            .autocorrectionDisabled()
            .navigationTitle("Location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .alert("Couldn't open that location", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Check your connection and try another result.")
            }
        }
        .tint(.blue)
    }

    /// Selects the tapped result and closes the sheet, or shows an alert.
    private func choose(_ result: MKLocalSearchCompletion) async {
        if let place = try? await search.resolve(result) {
            onSelect(place)
            dismiss()
        } else {
            failed = true
        }
    }
}
