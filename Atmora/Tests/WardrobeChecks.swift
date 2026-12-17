import Foundation
import UIKit

@main struct WardrobeChecks {
    struct Failed: Error { let message: String }
    static func check(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        guard condition() else { throw Failed(message: message) }
    }
    @MainActor static func main() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("atmora-wardrobe-checks-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = WardrobeStore(directory: folder)
        let originalCount = store.garments.count
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4))
        let png = renderer.pngData { context in UIColor.blue.setFill(); context.fill(CGRect(x: 0, y: 0, width: 4, height: 4)) }
        try store.add(name: "My coat", category: .top, png: png, suitableWeather: .cold)
        let imported = store.garments.last!
        try check(store.selected(.top)?.id == imported.id && store.garments.count == originalCount + 1, "Import and select")
        let restored = WardrobeStore(directory: folder)
        try check(restored.selected(.top)?.name == "My coat" && restored.images[imported.id] != nil, "Import restoration")
        var edited = restored.garments.first { $0.id == imported.id }!
        edited.name = "My winter coat"; edited.suitableWeather = .rain
        restored.update(edited)
        let updated = WardrobeStore(directory: folder)
        try check(updated.garments.last?.name == "My winter coat" && updated.garments.last?.suitableWeather == .rain, "Edited import restoration")
        let personalRain = WardrobeRecommendation(kind: 1, temperature: 18)
        updated.apply(personalRain)
        try check(updated.selected(.top)?.id == imported.id, "Tagged personal item recommendation")
        try updated.add(name: "My dress", category: .dress, png: png, suitableWeather: .warm)
        try check(updated.selected(.dress) != nil && updated.selected(.top) == nil && updated.selected(.bottom) == nil, "Dress replaces separates")
        updated.apply(WardrobeRecommendation(kind: 0, temperature: 28))
        try check(updated.selected(.dress)?.name == "My dress" && updated.selected(.top) == nil && updated.selected(.bottom) == nil, "Tagged dress recommendation")
        if let top = updated.garments.first(where: { $0.id == "tee" }) { updated.wear(top) }
        try check(updated.selected(.dress) == nil && updated.selected(.top)?.id == "tee" && updated.selected(.bottom) != nil, "Separates replace dress")
        updated.setSampleWardrobe(false)
        updated.apply(personalRain)
        let personalOnly = WardrobeStore(directory: folder)
        try check(!personalOnly.includesSamples && personalOnly.visibleGarments.count == 2, "Personal wardrobe preference persists")
        try check(personalOnly.selected(.top)?.id == imported.id && personalOnly.selected(.bottom) == nil, "Hidden samples are not recommended")
        personalOnly.setSampleWardrobe(true)
        try check(personalOnly.visibleGarments.count == originalCount + 2, "Sample wardrobe can be restored without losing imports")
        print("PASS: wardrobe imports, selections, tags, recommendations and dress replacement persist")
        print("PASS: personal and sample wardrobe modes preserve imported items")

        let brokenFolder = folder.appendingPathComponent("corrupt")
        try FileManager.default.createDirectory(at: brokenFolder, withIntermediateDirectories: true)
        let archive = brokenFolder.appendingPathComponent("inventory.json")
        let corrupt = Data("not an archive".utf8)
        try corrupt.write(to: archive)
        let broken = WardrobeStore(directory: brokenFolder)
        try check(broken.errorMessage != nil, "Corruption reported")
        do { try broken.add(name: "No overwrite", category: .top, png: png); throw Failed(message: "Expected protected archive failure") }
        catch is Failed { throw Failed(message: "Expected protected archive failure") }
        catch {}
        let retained = try Data(contentsOf: archive)
        try check(retained == corrupt && broken.garments.count == originalCount, "Corrupt archive remains unchanged")
        print("PASS: corrupt wardrobe archive is protected and failed import rolls back")

        let suite = "atmora.checks.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = OutfitPreferences(defaults: defaults)
        prefs.activity = "Outdoors"; prefs.sensitivity = "Run cold"; prefs.style = "Sporty"; prefs.fahrenheit = true
        let reread = OutfitPreferences(defaults: defaults)
        try check(reread.activity == "Outdoors" && reread.sensitivity == "Run cold" && reread.style == "Sporty" && reread.fahrenheit, "Preference persistence")
        try check(reread.temperature(0) == "32°" && reread.temperature(100) == "212°", "Fahrenheit conversion")
        try check(reread.recommendation(kind: 2, temperature: 17).weather == .cold, "Sensitivity and outdoor activity affect layers")
        let saved = SavedOutfitStore(defaults: defaults)
        saved.toggle(title: "My outfit", ids: ["jacket", "trousers", "shoes"])
        let restoredSaved = SavedOutfitStore(defaults: defaults)
        try check(restoredSaved.outfits.count == 1 && restoredSaved.contains(["shoes", "trousers", "jacket"]), "Saved outfit persistence")
        restoredSaved.toggle(title: "My outfit", ids: ["shoes", "jacket", "trousers"])
        try check(SavedOutfitStore(defaults: defaults).outfits.isEmpty, "Saved outfit removal")
        let damaged = Data("invalid saved outfit archive".utf8)
        defaults.set(damaged, forKey: "atmora.savedOutfits")
        let damagedSaved = SavedOutfitStore(defaults: defaults)
        damagedSaved.toggle(title: "Protect old data", ids: ["jacket"])
        try check(defaults.data(forKey: "atmora.savedOutfits") == damaged && damagedSaved.error != nil, "Corrupt saved outfit archive protection")
        print("PASS: outfit preferences, units and saved outfits persist")
        print("All wardrobe checks passed.")
    }
}
