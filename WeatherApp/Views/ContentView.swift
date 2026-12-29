import SwiftUI

struct ContentView: View {
    @State private var model = WeatherViewModel()
    @State private var showingSearch = false
    @State private var showingSatellite = false
    @AppStorage("unit") private var unit = TemperatureUnit.deviceDefault
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ZStack {
                background.ignoresSafeArea()
                content
            }
            .foregroundStyle(.white)
            .toolbar { toolbar }
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .tint(.white)
        .sheet(isPresented: $showingSearch) {
            SearchView { model.select($0) }
        }
        .fullScreenCover(isPresented: $showingSatellite) {
            if let place = model.place { SatelliteView(place: place) }
        }
        // On launch: load the last searched city, or ask for location permission.
        .task { model.reload() }
        // Coming back (for example from Settings) retries a failed load or refreshes old data.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.refreshIfStale() }
        }
    }

    /// Blue gradient by day, dark gradient at night.
    private var background: LinearGradient {
        let isDay = model.report?.current.isDaytime ?? true
        let colors: [Color] = isDay
            ? [Color(red: 0.10, green: 0.36, blue: 0.70), Color(red: 0.30, green: 0.60, blue: 0.86)]
            : [Color(red: 0.04, green: 0.06, blue: 0.18), Color(red: 0.16, green: 0.20, blue: 0.40)]
        return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }

    /// The weather screen, or loading, error and location choices when there is no report.
    @ViewBuilder
    private var content: some View {
        if let report = model.report, let place = model.place {
            WeatherView(place: place, report: report, unit: unit)
                .refreshable { await model.reload().value }
                .safeAreaInset(edge: .bottom) {
                    // A failed refresh keeps the old report, so say that it is old.
                    if let message = model.errorMessage {
                        Text("Couldn't refresh. \(message)")
                            .font(.footnote)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .background(.black.opacity(0.7))
                    }
                }
        } else {
            VStack(spacing: 16) {
                Image(systemName: "cloud.sun.fill")
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 72))

                if model.isLoading {
                    ProgressView("Loading weather…")
                } else if let message = model.errorMessage {
                    Text(message).multilineTextAlignment(.center)
                    Button("Try Again") { model.reload() }
                }

                Button("Use My Location", systemImage: "location.fill") { model.useCurrentLocation() }
                Button("Search for a City", systemImage: "magnifyingglass") { showingSearch = true }

                if model.locationDenied {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
            }
            .buttonStyle(.bordered)
            .padding(32)
        }
    }

    /// Location, satellite, search and options buttons.
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("My location", systemImage: "location.fill") { model.useCurrentLocation() }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            if model.report != nil {
                Button("Satellite view", systemImage: "globe.asia.australia.fill") { showingSatellite = true }
            }
            Button("Search", systemImage: "magnifyingglass") { showingSearch = true }
            Menu("Options", systemImage: "ellipsis.circle") {
                Picker("Units", selection: $unit) {
                    Text("Celsius").tag(TemperatureUnit.celsius)
                    Text("Fahrenheit").tag(TemperatureUnit.fahrenheit)
                }
                Picker("Weather source", selection: $model.providerKind) {
                    ForEach(ProviderKind.allCases) { Text($0.title).tag($0) }
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
