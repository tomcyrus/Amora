import SwiftUI

@MainActor @Observable
final class OutfitPreferences {
    private let defaults: UserDefaults
    var activity: String { didSet { defaults.set(activity, forKey: "atmora.activity") } }
    var sensitivity: String { didSet { defaults.set(sensitivity, forKey: "atmora.sensitivity") } }
    var style: String { didSet { defaults.set(style, forKey: "atmora.style") } }
    var fahrenheit: Bool { didSet { defaults.set(fahrenheit, forKey: "atmora.fahrenheit") } }
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        activity = defaults.string(forKey: "atmora.activity") ?? "Everyday"
        sensitivity = defaults.string(forKey: "atmora.sensitivity") ?? "In between"
        style = defaults.string(forKey: "atmora.style") ?? "Casual"
        fahrenheit = defaults.bool(forKey: "atmora.fahrenheit")
    }
    func temperature(_ celsius: Int) -> String {
        "\(fahrenheit ? Int((Double(celsius) * 9 / 5 + 32).rounded()) : celsius)°"
    }
    var unit: String { fahrenheit ? "Fahrenheit" : "Celsius" }
    func recommendation(kind: Int, temperature: Int) -> WardrobeRecommendation {
        let adjusted = temperature + (sensitivity == "Run cold" ? -5 : sensitivity == "Run warm" ? 5 : 0) - (activity == "Outdoors" ? 3 : 0)
        return WardrobeRecommendation(kind: kind, temperature: adjusted, style: style, activity: activity)
    }
}

struct SavedOutfit: Codable, Identifiable {
    let id: UUID
    let title: String
    var garmentIDs: [String]
    let date: Date
}

@MainActor @Observable
final class SavedOutfitStore {
    private var canSave = true
    private let defaults: UserDefaults
    private(set) var outfits: [SavedOutfit] = []
    var error: String?
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: "atmora.savedOutfits") {
            do { outfits = try JSONDecoder().decode([SavedOutfit].self, from: data) }
            catch { canSave = false; self.error = "Saved outfits could not be loaded. The saved data has not been changed." }
        }
    }
    func removeGarment(_ id: String) {
        guard canSave else { return }
        for index in outfits.indices { outfits[index].garmentIDs.removeAll { $0 == id } }
        outfits.removeAll { $0.garmentIDs.isEmpty }
        if let data = try? JSONEncoder().encode(outfits) { defaults.set(data, forKey: "atmora.savedOutfits") }
    }
    func contains(_ ids: [String]) -> Bool { outfits.contains { Set($0.garmentIDs) == Set(ids) } }
    func toggle(title: String, ids: [String]) {
        guard canSave else { error = "Saved outfits could not be loaded. Restart the app to try again."; return }
        guard !ids.isEmpty else { return }
        if contains(ids) { outfits.removeAll { Set($0.garmentIDs) == Set(ids) } }
        else { outfits.insert(.init(id: UUID(), title: title, garmentIDs: ids, date: .now), at: 0) }
        do { defaults.set(try JSONEncoder().encode(outfits), forKey: "atmora.savedOutfits") }
        catch { self.error = "This outfit could not be saved." }
    }
}
