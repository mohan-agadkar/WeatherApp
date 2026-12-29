# WeatherApp (SwiftUI)

Requires Xcode 16 or later; runs on iOS 17+.

## Run
1. Open `WeatherApp.xcodeproj`.
2. Pick an iPhone simulator and press Run.
3. Allow location access, or tap "Search for a City".

In the simulator, set a location with Features > Location > Custom Location.
To run on a real iPhone, select your Team under Signing & Capabilities and
change the bundle identifier from `com.example.WeatherApp` to your own.

## Behaviour
- First launch asks for location permission; city search works without it.
- A searched city is remembered. The location arrow switches back to GPS.
- Current conditions, hourly and daily forecast, pull to refresh, °C/°F.
- Returning to the app refreshes weather that is more than 15 minutes old.

## Satellite view (globe button, once weather has loaded)
- **Clouds:** NASA GIBS daily true-colour imagery (VIIRS, NOAA-20). Defaults to
  yesterday; step back up to 7 days. Daytime pictures, not a live feed.
- **Aerial:** Apple Maps satellite imagery of the place. It does not show current weather.

## Weather sources (the "..." menu)
| Source | Setup | Forecast shown |
|---|---|---|
| Open-Meteo (default) | None. Free for non-commercial use only | 24 h, 7 days |
| Apple WeatherKit | Paid Apple Developer Program | 24 h, 7 days |
| AccuWeather | API key (14-day free trial, then paid) | 12 h, 5 days |

**Apple WeatherKit**
1. In the Apple Developer portal, register your bundle ID and enable
   WeatherKit under BOTH the Capabilities and App Services tabs.
2. In Xcode: target > Signing & Capabilities > + Capability > WeatherKit.
3. Wait a little for activation, then choose Apple WeatherKit in the app.

**AccuWeather**
Put your key in `WeatherApp/Config.swift`. Each refresh uses 4 API calls.

## Code layout
- `Services/` location and the three providers (one `WeatherProvider` protocol)
- `ViewModels/` app state and loading
- `Views/` main screen, forecast, city search, satellite view

## Status
Written and syntax-checked on Linux; not yet compiled in Xcode or run on a device.
