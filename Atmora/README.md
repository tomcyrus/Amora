# Atmora

A native SwiftUI weather, soundscape, wardrobe, and trip-planning app. The expanded design follows the [new Figma reference](https://www.figma.com/design/ljfILObyMqzYhV2TFo4Gzw/Untitled), retaining Atmora’s weather artwork and condition animations. The audio player uses the supplied dark, floating purple player references.

Open **ATMORA.xcodeproj**, select the **ATMORA** scheme, and run on an iPhone simulator or device. The original **Untitled Project.xcodeproj** entry point also builds the same app and widgets, including its **MyApp** scheme alias. The app keeps the original development bundle identifier `com.atmora.app` so an update can retain its existing local wardrobe. Earlier project metadata is preserved under `Design/Legacy*.xcproj`.

## What’s implemented

- **Weather:** current conditions, 3-hour forecasts, daily outlooks, feels-like temperature, humidity, wind, pressure, visibility, sunrise and sunset. Rain, snow, sunshine, clouds, fog, wind and storms use the original animated artwork and particles. Refresh works when returning to the app and by pulling down.
- **Places:** device location with permission, worldwide city search, saved places, and nearby city readings with geographic distances. Results are deduplicated; failed requests show an explicit recovery state.
- **Listen:** six offline, procedurally generated soundscapes; play/pause, previous/next, volume, elapsed time, optional weather matching, Lock Screen transport metadata, background audio, interruption/headphone-disconnection handling, and a sleep timer with a five-second fade. Optional weather haptics run while the app is in the foreground. System volume is never changed.
- **Closet:** an outfit/wardrobe switch, weather and style preferences, saved looks, camera and Photos import, foreground subject cutouts, item tags, and interactive photo models. Garments can be deleted after confirmation and restored from Recently removed. Removed items leave current selections, saved looks, and saved packing lists; deleted samples stay deleted after relaunch.
- **3D & AR:** a single photo becomes a curved, textured interactive preview. On supported iPhones, guided Object Capture reconstructs a full USDZ model. Supported devices can also reconstruct from at least 20 overlapping gallery photographs. Saved models support orbit viewing and AR placement, with clear unavailable/error states. A photo preview estimates depth; it does not recover unseen details. AR placement does not measure fit or simulate fabric.
- **Trips:** destination search, departure/return dates, activities and luggage questions, daily forecast-based outfits, a deduplicated packing checklist, extra items based on plans, packing progress, saved trips, refresh, and trip deletion. Dates beyond the provider’s forecast remain explicitly unavailable. No future weather is invented.
- **Widgets:** an embedded WidgetKit extension with weather, reminder and sound-shortcut widgets. Weather widgets use the shared selected city and units and can refresh from OpenWeather. The sound widget opens the app’s weather-matched player; audio and optional haptics start in the app after the user taps it.
- **More:** theme selection, reduced animation, weather appearances, audio matching, haptics, temperature units, outfit preferences, saved outfits, sample wardrobe control, widget setup, and scheduled local reminders.

Four native iOS tabs are visible by default: Weather, Closet, Trips, More. Listen opens from More, where **Show Listen in navigation** enables or disables its optional tab. This choice persists across launches, and sound widgets still open the player when the tab is hidden. Places, detailed forecasts, wardrobe capture, widgets, and reminders open within their relevant flows.

## Weather configuration

The supplied OpenWeather key is configured in **MyApp/OpenWeather.local.plist**, which Git ignores. The app and widget extension bundle that local resource. On a new checkout create a plist dictionary containing the string key `APIKey` with your own value. Never commit it.

The app uses current weather, the 5-day/3-hour forecast, direct city geocoding and nearby city readings. Calendar days and solar times use the city’s provider timezone. Daily ranges aggregate the available forecast readings; partial first/last days are identified. UV and precipitation-radar data are not supplied by these endpoints.

A bundled mobile credential can be extracted from the binary. Route requests through a backend if a production key must remain private.

## Device setup

The app and extension share `group.com.atmora.shared`. For a physical-device build, use your Apple Development team and enable that App Group for **both** targets. The project embeds the extension automatically. Add widgets through the iOS Home Screen widget gallery.

Camera, location and notification permission are requested in the relevant user actions. Audio never starts merely because a forecast changes; automatic matching only switches an already-playing sound. Widgets do not continuously run animations, audio or vibration on their own.

The project currently targets the installed iOS 27.2 SDK. Full Object Capture, AR placement, haptic feel, real notification delivery and Home Screen widget placement require a compatible physical device for final acceptance.

## Verification

Simulator build:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild \
  -project ATMORA.xcodeproj -scheme ATMORA -configuration Debug \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/atmora-expanded CODE_SIGNING_ALLOWED=NO build
```

Device compilation (without signing): use `-sdk iphoneos -destination 'generic/platform=iOS'` with a separate derived-data directory.

Provider regression checks use the production client, covering city search, day/night and precipitation mapping, local dates, daily ranges, nearby-city deduplication/distance, partial forecast outages, authentication, rate limiting, malformed responses, and missing credentials:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swiftc \
  MyApp/OpenWeatherClient.swift Tests/OpenWeatherChecks.swift \
  -o /tmp/atmora-weather-checks
/tmp/atmora-weather-checks
```

`Tests/WardrobeChecks.swift` covers existing inventory compatibility, import restoration, tag edits, recommendations, dresses, personal/sample modes, corrupt-file protection, preferences and saved outfits.

Debug builds also support `--run-checks`. Run the app with that argument to check deletion/restore, trip packing and unavailable forecast dates, widget serialization, customization persistence, six non-silent/distinct generated sounds, muted playback, pause/resume, elapsed time and sleep timer control. These checks use temporary wardrobe data and a separate defaults suite, then exit. They also render the audio views for design review under the simulator app’s `Documents/DesignChecks`. Release builds do not include this runner.

```sh
xcrun simctl launch --console --terminate-running-process DEVICE_ID \
  com.atmora.app --run-checks
```

Project files can be regenerated after adding source files with `python3 Scripts/generate_project.py`.

Design guidance: [Apple tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars), [WidgetKit interactivity](https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities), and [RealityKit Object Capture](https://developer.apple.com/documentation/realitykit/creating-3d-objects-from-photographs).

Latest results are recorded in [Design/verification.md](Design/verification.md). The optional `--live-checks` argument checks the bundled OpenWeather integration against the live service.

## App icon and splash

The app has a shared cloud-and-orbit identity, with default/dark/tinted Home Screen icons, a native launch storyboard, and a matching splash that fades into the app without waiting for weather requests. Reduced-motion preferences shorten the fade. See [Design/Branding/README.md](Design/Branding/README.md) for the vector master, asset regeneration and branding verification.
