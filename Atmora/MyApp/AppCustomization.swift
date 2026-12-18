import SwiftUI

@MainActor @Observable
final class AppCustomization {
    private let defaults: UserDefaults
    var appearance: String { didSet { defaults.set(appearance, forKey: "atmora.appearance") } }
    var reducedMotion: Bool { didSet { defaults.set(reducedMotion, forKey: "atmora.reducedMotion") } }
    var haptics: Bool { didSet { defaults.set(haptics, forKey: "atmora.haptics") } }
    var matchWeather: Bool { didSet { defaults.set(matchWeather, forKey: "atmora.matchWeather") } }
    var showListenTab: Bool { didSet { defaults.set(showListenTab, forKey: "atmora.showListenTab") } }
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        appearance = defaults.string(forKey: "atmora.appearance") ?? "Atmospheric"
        reducedMotion = defaults.bool(forKey: "atmora.reducedMotion")
        haptics = defaults.bool(forKey: "atmora.haptics")
        matchWeather = defaults.object(forKey: "atmora.matchWeather") as? Bool ?? true
        showListenTab = defaults.bool(forKey: "atmora.showListenTab")
    }
    func colorScheme(tab: Int) -> ColorScheme? {
        switch appearance {
        case "Light": .light
        case "Dark": .dark
        case "System": nil
        default: [0, 1, 4].contains(tab) ? .dark : .light
        }
    }
}
private struct MotionDisabledKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var atmoraMotionDisabled: Bool {
        get { self[MotionDisabledKey.self] }
        set { self[MotionDisabledKey.self] = newValue }
    }
}

enum WeatherPalette {
    static func colors(_ kind: Int) -> [Color] {
        switch kind {
        case 0, 6, 16: [Color(red: 0.53, green: 0.27, blue: 0.39), Color(red: 0.87, green: 0.54, blue: 0.43), Color(red: 0.30, green: 0.28, blue: 0.43)]
        case 3, 11, 18, 28...33: [Color(red: 0.20, green: 0.29, blue: 0.43), Color(red: 0.48, green: 0.61, blue: 0.75), Color(red: 0.15, green: 0.21, blue: 0.33)]
        case 14, 34, 35, 36: [Color(red: 0.13, green: 0.29, blue: 0.29), Color(red: 0.42, green: 0.55, blue: 0.48), Color(red: 0.14, green: 0.25, blue: 0.28)]
        case 8: [Color(red: 0.08, green: 0.11, blue: 0.25), Color(red: 0.25, green: 0.28, blue: 0.48), Color(red: 0.07, green: 0.09, blue: 0.18)]
        default: [Color(red: 0.17, green: 0.18, blue: 0.34), Color(red: 0.42, green: 0.41, blue: 0.65), Color(red: 0.13, green: 0.15, blue: 0.29)]
        }
    }
}
