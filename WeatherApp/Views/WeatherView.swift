import SwiftUI

struct WeatherView: View {
    let place: Place
    let report: WeatherReport
    let unit: TemperatureUnit

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                header
                details
                card("Hourly") { hourly }
                card("Daily") { daily }
                credit
            }
            .padding()
        }
    }

    /// Place name, current temperature and condition.
    private var header: some View {
        VStack(spacing: 6) {
            Text(place.name).font(.title.weight(.semibold))
            Image(systemName: report.current.symbol)
                .symbolVariant(.fill)
                .symbolRenderingMode(.multicolor)
                .font(.system(size: 64))
            Text(unit.format(report.current.temperature))
                .font(.system(size: 84, weight: .thin))
            Text(report.current.condition).font(.title3)
            Text("Feels like \(unit.format(report.current.feelsLike))")
        }
        .accessibilityElement(children: .combine)
    }

    /// Humidity, wind and UV tiles; a tile is hidden if the value is missing.
    private var details: some View {
        HStack {
            if let humidity = report.current.humidity {
                detail("Humidity", "humidity.fill", "\(humidity)%")
            }
            if let wind = report.current.windSpeed {
                detail("Wind", "wind", unit.formatWind(wind))
            }
            if let uv = report.current.uvIndex {
                detail("UV index", "sun.max.fill", "\(uv)")
            }
        }
    }

    /// One tile in the details row.
    private func detail(_ title: String, _ symbol: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Label(title, systemImage: symbol).font(.caption)
            Text(value).font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 14))
    }

    /// Horizontally scrolling hourly forecast in the place's time zone.
    private var hourly: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 20) {
                ForEach(report.hourly) { hour in
                    VStack(spacing: 8) {
                        Text(hour.date, format: Date.FormatStyle(timeZone: report.timeZone).hour())
                            .font(.caption)
                        icon(hour.symbol)
                        Text(unit.format(hour.temperature))
                    }
                }
            }
        }
    }

    /// One row per day with icon, low and high.
    private var daily: some View {
        VStack(spacing: 12) {
            ForEach(report.daily) { day in
                HStack {
                    Text(day.date, format: Date.FormatStyle(timeZone: report.timeZone).weekday(.abbreviated).day())
                        .frame(maxWidth: .infinity, alignment: .leading)
                    icon(day.symbol)
                    Text(unit.format(day.low))
                        .opacity(0.7)
                        .frame(width: 56, alignment: .trailing)
                    Text(unit.format(day.high))
                        .frame(width: 48, alignment: .trailing)
                }
            }
        }
    }

    /// Weather symbol at a fixed size, so columns line up.
    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .symbolVariant(.fill)
            .symbolRenderingMode(.multicolor)
            .frame(width: 32, height: 28)
    }

    /// Titled, translucent container for a section.
    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            content()
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 16))
    }

    /// Attribution link (and logo, if any) required by the data provider.
    private var credit: some View {
        VStack(spacing: 6) {
            if let logo = report.credit.logo {
                AsyncImage(url: logo) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    ProgressView()
                }
                .frame(height: 14)
            }
            Link(report.credit.title, destination: report.credit.link)
                .font(.footnote)
                .underline()
        }
    }
}
