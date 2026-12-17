import SwiftUI
import UIKit

enum GarmentCategory: String, Codable, CaseIterable, Identifiable {
    case head = "Headwear", top = "Top", bottom = "Bottom", shoes = "Shoes", dress = "Dress"
    var id: String { rawValue }
    var region: CGRect {
        switch self {
        case .head: CGRect(x: 0.17, y: 0, width: 0.66, height: 0.17)
        case .top: CGRect(x: 0.15, y: 0.155, width: 0.7, height: 0.25)
        case .bottom: CGRect(x: 0.16, y: 0.34, width: 0.68, height: 0.36)
        case .shoes: CGRect(x: 0.3, y: 0.70, width: 0.4, height: 0.18)
        case .dress: CGRect(x: 0.17, y: 0.17, width: 0.66, height: 0.53)
        }
    }
}

struct WardrobeGarment: Identifiable, Codable {
    var id: String
    var name: String
    var category: GarmentCategory
    var asset: String?
    var crop: CGRect?
    var png: Data?
    var suitableWeather: ClothingWeather?
    var modelFilename: String?

    static let defaults: [WardrobeGarment] = [
        .init(id: "hood", name: "Gray hood", category: .head, asset: "WardrobeHood"),
        .init(id: "jacket", name: "Trail anorak", category: .top, asset: "WardrobeJacket"),
        .init(id: "tee", name: "T-shirt", category: .top, asset: "WardrobeTee"),
        .init(id: "knit", name: "Utility shell", category: .top, asset: "WardrobeKnit"),
        .init(id: "sweater", name: "Cream sweater", category: .top, asset: "WardrobeSweater",
              crop: CGRect(x: 0, y: 0.24, width: 1, height: 0.58)),
        .init(id: "cardigan", name: "Green cardigan", category: .top, asset: "WardrobeCardigan"),
        .init(id: "coat", name: "Puffer coat", category: .top, asset: "WardrobeCoat"),
        .init(id: "trousers", name: "Trail trousers", category: .bottom, asset: "WardrobeTrousers"),
        .init(id: "shoes", name: "Trail shoes", category: .shoes, asset: "WardrobeLoafers"),
        .init(id: "sneakers", name: "Burgundy sneakers", category: .shoes, asset: "WardrobeSneakers"),
        .init(id: "cap", name: "Black cap", category: .head, asset: "WardrobeCap")
    ]

    @MainActor func image() -> UIImage? {
        if let png { return UIImage(data: png) }
        guard let asset, let original = UIImage(named: asset) else { return nil }
        guard let crop, let cg = original.cgImage else { return original }
        let rect = CGRect(x: crop.minX * Double(cg.width), y: crop.minY * Double(cg.height),
                          width: crop.width * Double(cg.width), height: crop.height * Double(cg.height))
        guard let clipped = cg.cropping(to: rect) else { return nil }
        return UIImage(cgImage: clipped)
    }
}

@MainActor @Observable
final class WardrobeStore {
    private struct Archive: Codable {
        var garments: [WardrobeGarment]
        var selection: [String: String]
        var edits: [WardrobeGarment]?
        var includesSamples: Bool?
        var removed: [WardrobeGarment]?
        var deletedSampleIDs: [String]?
    }

    private(set) var removed: [WardrobeGarment] = []
    private var deletedSampleIDs: Set<String> = []
    private(set) var includesSamples = true
    var visibleGarments: [WardrobeGarment] { garments.filter { includesSamples || $0.png != nil || $0.modelFilename != nil } }
    private(set) var garments = WardrobeGarment.defaults
    private(set) var selection: [String: String] = [
        GarmentCategory.head.rawValue: "hood", GarmentCategory.top.rawValue: "jacket",
        GarmentCategory.bottom.rawValue: "trousers", GarmentCategory.shoes.rawValue: "shoes"
    ]
    private(set) var images: [String: UIImage] = [:]
    var errorMessage: String?
    private var canSave = true
    private let fileURL: URL

    init(directory: URL? = nil) {
        let folder = directory ?? URL.applicationSupportDirectory.appendingPathComponent("Wardrobe", isDirectory: true)
        fileURL = folder.appendingPathComponent("inventory.json")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: fileURL.path) {
                let saved = try JSONDecoder().decode(Archive.self, from: Data(contentsOf: fileURL))
                deletedSampleIDs = Set(saved.deletedSampleIDs ?? [])
                garments.removeAll { deletedSampleIDs.contains($0.id) }
                removed = saved.removed ?? []
                garments += saved.garments
                selection = saved.selection
                includesSamples = saved.includesSamples ?? true
                for edit in saved.edits ?? [] {
                    if let index = garments.firstIndex(where: { $0.id == edit.id }) { garments[index] = edit }
                }
            }
        } catch {
            canSave = false
            errorMessage = "Your saved wardrobe could not be loaded. Restart the app to try again. Your saved file has not been changed."
        }
        for garment in garments { images[garment.id] = garment.image() }
    }

    func selected(_ category: GarmentCategory) -> WardrobeGarment? {
        garments.first { $0.id == selection[category.rawValue] && $0.category == category }
    }

    func wear(_ garment: WardrobeGarment) {
        let previous = selection
        selection[garment.category.rawValue] = garment.id
        if garment.category == .dress {
            selection.removeValue(forKey: GarmentCategory.top.rawValue)
            selection.removeValue(forKey: GarmentCategory.bottom.rawValue)
        } else if garment.category == .top || garment.category == .bottom {
            selection.removeValue(forKey: GarmentCategory.dress.rawValue)
            if selected(.top) == nil, let top = visibleGarments.first(where: { $0.category == .top }) { selection[GarmentCategory.top.rawValue] = top.id }
            if selected(.bottom) == nil, let bottom = visibleGarments.first(where: { $0.category == .bottom }) { selection[GarmentCategory.bottom.rawValue] = bottom.id }
        }
        do { try persist() } catch {
            selection = previous
            errorMessage = "The outfit could not be saved. Please try again."
        }
    }

    func apply(_ recommendation: WardrobeRecommendation) {
        let previous = selection
        let suggestions = recommendation.items(from: visibleGarments)
        selection = [:]
        let categories: [GarmentCategory] = suggestions.contains(where: { $0.category == .dress })
            ? [.head, .dress, .shoes] : [.head, .top, .bottom, .shoes]
        for category in categories {
            if let item = suggestions.first(where: { $0.category == category }) {
                selection[category.rawValue] = item.id
            }
        }
        do { try persist() } catch {
            selection = previous
            errorMessage = "The suggested outfit could not be saved. Please try again."
        }
    }

    func add(name: String, category: GarmentCategory, png: Data, suitableWeather: ClothingWeather? = nil) throws {
        guard UIImage(data: png) != nil else { throw CocoaError(.fileReadCorruptFile) }
        let garment = WardrobeGarment(id: UUID().uuidString, name: name, category: category, png: png, suitableWeather: suitableWeather)
        garments.append(garment)
        do { try persist() } catch { garments.removeLast(); throw error }
        images[garment.id] = garment.image()
        wear(garment)
    }

    func modelURL(for item: WardrobeGarment) -> URL? {
        item.modelFilename.map { fileURL.deletingLastPathComponent().appendingPathComponent($0) }
    }

    func addModel(name: String, category: GarmentCategory, source: URL, preview: Data?, weather: ClothingWeather) throws {
        let filename = UUID().uuidString + ".usdz"
        let destination = fileURL.deletingLastPathComponent().appendingPathComponent(filename)
        try FileManager.default.copyItem(at: source, to: destination)
        let item = WardrobeGarment(id: UUID().uuidString, name: name, category: category, png: preview, suitableWeather: weather, modelFilename: filename)
        garments.append(item)
        do { try persist() } catch { garments.removeLast(); try? FileManager.default.removeItem(at: destination); throw error }
        images[item.id] = item.image()
        wear(item)
    }

    @discardableResult func remove(_ item: WardrobeGarment) -> Bool {
        guard let index = garments.firstIndex(where: { $0.id == item.id }) else { return false }
        let oldSelection = selection
        garments.remove(at: index)
        removed.append(item)
        selection = selection.filter { $0.value != item.id }
        if item.png == nil && item.modelFilename == nil { deletedSampleIDs.insert(item.id) }
        do { try persist(); images.removeValue(forKey: item.id); return true }
        catch {
            garments.insert(item, at: index); removed.removeLast(); selection = oldSelection
            deletedSampleIDs.remove(item.id)
            errorMessage = "The item could not be removed. Please try again."
            return false
        }
    }

    func restore(_ item: WardrobeGarment) {
        guard let index = removed.firstIndex(where: { $0.id == item.id }) else { return }
        removed.remove(at: index); garments.append(item); deletedSampleIDs.remove(item.id)
        do { try persist(); images[item.id] = item.image() }
        catch { garments.removeLast(); removed.insert(item, at: index); if item.png == nil && item.modelFilename == nil { deletedSampleIDs.insert(item.id) }; errorMessage = "The item could not be restored." }
    }

    func setSampleWardrobe(_ enabled: Bool) {
        let previous = includesSamples
        let previousSelection = selection
        includesSamples = enabled
        if !enabled {
            let personalIDs = Set(garments.filter { $0.png != nil || $0.modelFilename != nil }.map(\.id))
            selection = selection.filter { personalIDs.contains($0.value) }
        }
        do { try persist() } catch {
            includesSamples = previous; selection = previousSelection
            errorMessage = "The wardrobe preference could not be saved. Please try again."
        }
    }

    func update(_ garment: WardrobeGarment) {
        guard let index = garments.firstIndex(where: { $0.id == garment.id }) else { return }
        let previous = garments[index]
        garments[index] = garment
        do { try persist() } catch {
            garments[index] = previous
            errorMessage = "The item could not be updated. Please try again."
        }
    }

    var outfitItems: [WardrobeGarment] {
        [GarmentCategory.head, .top, .dress, .bottom, .shoes].compactMap { selected($0) }
    }

    private func persist() throws {
        guard canSave else { throw CocoaError(.fileWriteUnknown) }
        let archive = Archive(garments: garments.filter { $0.png != nil || $0.modelFilename != nil }, selection: selection, edits: garments.filter { $0.png == nil && $0.modelFilename == nil }, includesSamples: includesSamples, removed: removed, deletedSampleIDs: Array(deletedSampleIDs))
        try JSONEncoder().encode(archive).write(to: fileURL, options: .atomic)
    }
}
