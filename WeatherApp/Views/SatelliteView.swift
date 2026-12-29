import MapKit
import SwiftUI

struct SatelliteView: View {
    let place: Place

    private enum Mode: String, CaseIterable {
        case aerial = "Aerial"
        case clouds = "Clouds"
    }

    @Environment(\.dismiss) private var dismiss
    @State private var mode = Mode.clouds
    @State private var daysAgo = 1  // yesterday: today's image is often incomplete

    private var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
    }

    private var imageDate: Date {
        Date().addingTimeInterval(Double(-daysAgo) * 86_400)
    }

    var body: some View {
        NavigationStack {
            Group {
                switch mode {
                case .aerial:
                    Map(initialPosition: .region(MKCoordinateRegion(
                        center: coordinate,
                        latitudinalMeters: 5_000,
                        longitudinalMeters: 5_000))) {
                        Marker(place.name, coordinate: coordinate)
                    }
                    .mapStyle(.hybrid(elevation: .realistic))
                case .clouds:
                    CloudMap(coordinate: coordinate, title: place.name, date: imageDate)
                        .ignoresSafeArea(edges: .bottom)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if mode == .clouds { dateBar }
            }
            .navigationTitle(place.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .principal) {
                    Picker("View", selection: $mode) {
                        ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 200)
                }
            }
        }
        .tint(.blue)
    }

    /// Buttons to step through the last seven days of imagery.
    private var dateBar: some View {
        VStack(spacing: 4) {
            HStack {
                Button("Earlier day", systemImage: "chevron.left") { daysAgo += 1 }
                    .disabled(daysAgo >= 7)
                Spacer()
                Text(imageDate, format: Date.FormatStyle(timeZone: .gmt).day().month().year())
                    .font(.headline)
                Spacer()
                Button("Later day", systemImage: "chevron.right") { daysAgo -= 1 }
                    .disabled(daysAgo <= 0)
            }
            .labelStyle(.iconOnly)
            Text("Daily daytime image from NASA GIBS, not live")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(.regularMaterial)
    }
}

/// MKMapView showing NASA's daily true-colour satellite tiles, clouds included.
/// (VIIRS on the NOAA-20 satellite, global coverage, no API key.)
private struct CloudMap: UIViewRepresentable {
    let coordinate: CLLocationCoordinate2D
    let title: String
    let date: Date

    private var template: String {
        let day = date.formatted(.iso8601.year().month().day())  // UTC, yyyy-MM-dd
        return "https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/"
            + "VIIRS_NOAA20_CorrectedReflectance_TrueColor/default/\(day)/"
            + "GoogleMapsCompatible_Level9/{z}/{y}/{x}.jpg"
    }

    /// Creates the map delegate.
    func makeCoordinator() -> Coordinator { Coordinator() }

    /// Builds the map once: zoom limit, starting region and pin.
    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.isPitchEnabled = false
        // The imagery is about 300 m per pixel, so don't allow street-level zoom.
        map.cameraZoomRange = MKMapView.CameraZoomRange(minCenterCoordinateDistance: 1_000_000)
        map.region = MKCoordinateRegion(center: coordinate,
                                        span: MKCoordinateSpan(latitudeDelta: 12, longitudeDelta: 12))
        let pin = MKPointAnnotation()
        pin.coordinate = coordinate
        pin.title = title
        map.addAnnotation(pin)
        return map
    }

    /// Replaces the cloud tiles only when the selected date changes.
    func updateUIView(_ map: MKMapView, context: Context) {
        let current = map.overlays.first as? MKTileOverlay
        guard current?.urlTemplate != template else { return }
        map.removeOverlays(map.overlays)

        let overlay = MKTileOverlay(urlTemplate: template)
        overlay.maximumZ = 9
        overlay.canReplaceMapContent = true
        map.addOverlay(overlay, level: .aboveLabels)
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        /// Tells the map how to draw the tile overlay.
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tiles = overlay as? MKTileOverlay {
                return MKTileOverlayRenderer(tileOverlay: tiles)
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}
