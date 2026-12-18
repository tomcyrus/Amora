#if DEBUG
import SwiftUI
import AVFoundation
import UIKit

struct AppDebugChecksView: View {
    var body: some View {
        Text("Running Atmora checks…").task {
            do { try await AppDebugChecks.run(); print("ATMORA CHECKS PASSED"); exit(0) }
            catch { print("ATMORA CHECKS FAILED: \(error)"); exit(1) }
        }
    }
}
@MainActor private enum AppDebugChecks {
    struct Failed: Error { let message: String }
    static func check(_ condition: @autoclosure () -> Bool, _ message: String) throws { guard condition() else { throw Failed(message: message) } }
    static func run() async throws {
        if ProcessInfo.processInfo.arguments.contains("--branding-checks") { try await brandingChecks(); return }
        let folder = URL.temporaryDirectory.appendingPathComponent("checks-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let suite = "atmora.checks." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = OutfitPreferences(defaults: defaults)
        let wardrobe = WardrobeStore(directory: folder)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4))
        let png = renderer.pngData { context in UIColor.blue.setFill(); context.fill(CGRect(x: 0, y: 0, width: 4, height: 4)) }
        try wardrobe.add(name: "My rain layer", category: .top, png: png, suitableWeather: .rain)
        let imported = wardrobe.garments.last!
        let sample = wardrobe.garments.first { $0.id == "jacket" }!
        try check(wardrobe.remove(sample), "Delete sample")
        let reloaded = WardrobeStore(directory: folder)
        try check(!reloaded.garments.contains(where: { $0.id == sample.id }) && reloaded.removed.contains(where: { $0.id == sample.id }), "Sample deletion survives relaunch")
        try check(reloaded.remove(imported) && !reloaded.selection.values.contains(imported.id), "Delete imported piece and clear selection")
        let removedReload = WardrobeStore(directory: folder)
        removedReload.restore(imported)
        try check(removedReload.garments.contains(where: { $0.id == imported.id }) && removedReload.images[imported.id] != nil, "Restore image and metadata")
        let saved = SavedOutfitStore(defaults: defaults)
        saved.toggle(title: "Rainy day", ids: [imported.id, "trousers"])
        saved.removeGarment(imported.id)
        try check(saved.outfits.first?.garmentIDs == ["trousers"], "Deleted garments leave saved looks")
        print("PASS deletion, tombstones, restore and saved-outfit cleanup")

        let now = Calendar.current.startOfDay(for: .now)
        let end = Calendar.current.date(byAdding: .day, value: 10, to: now)!
        let snapshot = LiveWeatherSnapshot.demo()
        var plan = TripStore.make(place: .losAngeles, start: now, end: end, activities: ["City walks", "Hiking"], luggage: "Carry-on only", snapshot: snapshot, wardrobe: removedReload, preferences: preferences)
        try check(plan.days.count == 11 && plan.days.last?.kind == nil && plan.days.last?.garmentIDs.isEmpty == true, "No invented future forecast")
        try check(Set(plan.packingIDs).count == plan.packingIDs.count && plan.extras.contains("Water bottle"), "Packing deduplicates items and reflects activities")
        let trips = TripStore(defaults: defaults)
        plan.packed.insert(imported.id); trips.save(plan)
        try check(TripStore(defaults: defaults).trips.first?.packed.contains(imported.id) == true, "Packing checks persist")
        trips.removeGarment(imported.id)
        try check(!trips.trips[0].packingIDs.contains(imported.id) && !trips.trips[0].packed.contains(imported.id), "Deleted garments leave trip packing")
        let refreshedDates = TripStore.make(place: .losAngeles, start: now.addingTimeInterval(-86400), end: end, activities: ["City walks"], luggage: "Carry-on only", snapshot: snapshot, wardrobe: removedReload, preferences: preferences, dayKeys: plan.days.map(\.day))
        try check(refreshedDates.days.map(\.day) == plan.days.map(\.day), "Trip dates stay fixed across timezone refreshes")
        var recurring = AtmoraWidgetData.empty
        recurring.reminderTitle = "Rain layer"; recurring.reminderDate = Date().addingTimeInterval(-3600); recurring.reminderRepeats = true
        recurring.advanceReminder()
        try check(recurring.reminderDate! > .now, "Daily widget reminder advances")
        recurring.reminderDate = Date().addingTimeInterval(-3600); recurring.reminderRepeats = false; recurring.advanceReminder()
        try check(recurring.reminderTitle == nil && recurring.reminderDate == nil, "Expired one-time widget reminder clears")
        let widget = AtmoraWidgetData.weather(snapshot, fahrenheit: true, isDemo: true, previous: nil)
        let decoded = try JSONDecoder().decode(AtmoraWidgetData.self, from: JSONEncoder().encode(widget))
        try check(decoded.city == snapshot.city && decoded.isDemo && decoded.displayTemperature == "63°", "Widget data round-trip and units")
        let settings = AppCustomization(defaults: defaults); settings.haptics = true; settings.appearance = "Light"
        try check(!settings.showListenTab, "Listen is hidden from navigation by default")
        settings.showListenTab = true
        let restoredSettings = AppCustomization(defaults: defaults)
        try check(restoredSettings.haptics && restoredSettings.colorScheme(tab: 0) == .light, "Customization persists")
        try check(restoredSettings.showListenTab, "Showing Listen survives relaunch")
        restoredSettings.showListenTab = false
        try check(!AppCustomization(defaults: defaults).showListenTab, "Hiding Listen survives relaunch")
        print("PASS trip forecast limits, packing persistence, widget data and customization")

        let synthesizer = WeatherSoundSynthesizer()
        var fingerprints: Set<Data> = []
        for sound in Soundscape.allCases {
            let url = try await synthesizer.file(for: sound)
            let file = try AVAudioFile(forReading: url)
            try check(file.length == 264600 && Int(file.processingFormat.sampleRate) == 22050, "Valid 12-second audio")
            let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4096)!
            try file.read(into: buffer, frameCount: 4096)
            let samples = buffer.floatChannelData![0]
            let energy = (0..<Int(buffer.frameLength)).reduce(0.0) { $0 + Double(samples[$1] * samples[$1]) }
            try check(energy > 0.001 && energy < 4096, "Audio is finite and non-silent")
            fingerprints.insert(try Data(contentsOf: url).subdata(in: 44..<2048))
        }
        try check(fingerprints.count == Soundscape.allCases.count, "Distinct soundscapes")
        let player = SoundscapePlayer(); player.volume = 0
        player.play(.rain)
        for _ in 0..<80 { if player.isPlaying || player.message != nil { break }; try await Task.sleep(for: .milliseconds(50)) }
        try check(player.isPlaying, "Playback starts: \(player.message ?? "no error")")
        try await Task.sleep(for: .milliseconds(150)); player.pause()
        let elapsed = player.elapsed(at: .now)
        try await Task.sleep(for: .milliseconds(100))
        try check(!player.isPlaying && abs(player.elapsed(at: .now) - elapsed) < 0.01, "Pause freezes elapsed time")
        player.resume(); try check(player.isPlaying, "Resume works")
        player.setSleepTimer(minutes: 15)
        try check(player.sleepDeadline != nil, "Sleep timer set")
        player.setSleepTimer(minutes: nil); try check(player.sleepDeadline == nil, "Sleep timer cancels")
        player.stop(); try check(!player.isPlaying && !player.isLoading, "Playback stops")
        try check(Soundscape.matched(to: 3) == .snow && Soundscape.matched(to: 5) == .thunder, "Weather-to-audio matching")
        print("PASS six generated sounds, muted playback, pause/resume, elapsed time and sleep timer")
        if ProcessInfo.processInfo.arguments.contains("--live-checks") {
            let client = OpenWeatherClient()
            let places = try await client.search("Rome, IT")
            try check(!places.isEmpty, "Live geocoding returns a city")
            let (live, _) = try await client.weather(for: places[0])
            try check(live.forecast.count > 1 && !live.days.isEmpty && live.pressure != nil, "Live current and forecast decode")
            let nearby = try await client.nearby(places[0])
            try check(!nearby.isEmpty, "Live nearby cities decode")
            print("PASS live OpenWeather geocoding, current readings, forecasts and nearby cities")
        }
        let output = URL.documentsDirectory.appendingPathComponent("DesignChecks", isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let previewPlayer = SoundscapePlayer()
        try await snapshotView(NowPlayingView(player: previewPlayer, place: "Rome"), name: "audio-player", scheme: .dark, output: output)
        try await snapshotView(ScrollView { SoundscapesView(player: previewPlayer, weatherKind: 1, place: "Rome").padding(20) }.background(AtmoraStyle.background), name: "sound-library", scheme: .dark, output: output)
        print("PASS SwiftUI design renders at \(output.path)")
    }
    static func brandingChecks() async throws {
        let icons = Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any]
        let primary = icons?["CFBundlePrimaryIcon"] as? [String: Any]
        try check(primary?["CFBundleIconName"] as? String == "AppIcon", "App icon registered in compiled Info.plist")
        try check(UIImage(named: "BrandMark") != nil && UIColor(named: "LaunchBackground") != nil, "Shared launch assets are bundled")
        try check(Bundle.main.object(forInfoDictionaryKey: "UILaunchStoryboardName") as? String == "LaunchScreen", "Native launch screen configured")
        guard let controller = UIStoryboard(name: "LaunchScreen", bundle: .main).instantiateInitialViewController() else { throw Failed(message: "Launch storyboard missing") }
        func descendants(_ view: UIView) -> [UIView] { [view] + view.subviews.flatMap { descendants($0) } }
        let children = descendants(controller.view)
        try check(children.compactMap { ($0 as? UIImageView)?.image }.count == 1, "Native launch mark resolves")
        try check(children.compactMap { ($0 as? UILabel)?.text }.contains("atmora"), "Native launch wordmark resolves")
        let output = URL.documentsDirectory.appendingPathComponent("DesignChecks", isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        try await snapshotView(SplashScreenView(), name: "splash-screen", scheme: .dark, output: output)
        try await snapshotController(controller, name: "native-launch-screen", scheme: .dark, output: output)
        print("PASS compiled app icon, shared brand assets and native launch storyboard")
        print("PASS branding renders at \(output.path)")
    }

    static func snapshotView<V: View>(_ view: V, name: String, scheme: ColorScheme, output: URL) async throws {
        let controller = UIHostingController(rootView: view.environment(\.colorScheme, scheme).environment(\.atmoraMotionDisabled, true))
        try await snapshotController(controller, name: name, scheme: scheme, output: output)
    }
    static func snapshotController(_ controller: UIViewController, name: String, scheme: ColorScheme, output: URL) async throws {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { throw Failed(message: "No rendering scene") }
        let previous = scene.windows.first { $0.isKeyWindow }
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = scheme == .dark ? .dark : .light
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.setNeedsLayout(); controller.view.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(350))
        let renderer = UIGraphicsImageRenderer(bounds: controller.view.bounds)
        let png = renderer.pngData { _ in controller.view.drawHierarchy(in: controller.view.bounds, afterScreenUpdates: true) }
        try png.write(to: output.appendingPathComponent(name + ".png"))
        window.isHidden = true; previous?.makeKeyAndVisible()
    }

}
#endif
