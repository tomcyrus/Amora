import SwiftUI

enum ClothingWeather: String, Codable, CaseIterable, Identifiable {
    case warm = "Warm weather", mild = "Mild weather", cold = "Cold weather", rain = "Rainy weather"
    var id: String { rawValue }
}

struct WardrobeRecommendation: Equatable {
    let weather: ClothingWeather
    var preferredIDs: [String]
    let explanation: String

    init(kind: Int, temperature: Int, style: String = "Casual", activity: String = "Everyday") {
        if temperature <= 10 || [3, 11, 18, 28, 29, 30, 31, 32, 33].contains(kind) {
            weather = .cold
            preferredIDs = ["coat", "hood", "trousers", "sneakers", "knit", "sweater"]
            explanation = "Cold conditions: a warm coat and covered layers."
        } else if [1, 5, 9, 10, 12, 17, 20, 21, 22, 23, 24, 25, 26, 27].contains(kind) {
            weather = .rain
            preferredIDs = ["jacket", "hood", "trousers", "sneakers"]
            explanation = "Layers for wet weather. Water resistance of these items is not verified; add waterproof outerwear."
        } else if temperature >= 24 && ![4, 13, 15, 36].contains(kind) {
            weather = .warm
            preferredIDs = ["tee", "cap", "trousers", "shoes"]
            explanation = "Warm conditions: a lighter top and cap."
        } else {
            weather = .mild
            preferredIDs = ["knit", "trousers", "sneakers", "cardigan", "sweater", "jacket"]
            explanation = "Cool or breezy conditions: a comfortable extra layer."
        }
        if style == "Smart", weather != .cold, weather != .rain {
            preferredIDs.removeAll { $0 == "shoes" || $0 == "sneakers" }
            preferredIDs.insert("shoes", at: 0)
        } else if style == "Sporty" || activity == "Outdoors" {
            preferredIDs.removeAll { $0 == "shoes" || $0 == "sneakers" }
            preferredIDs.insert("sneakers", at: 0)
        }
    }

    func items(from garments: [WardrobeGarment]) -> [WardrobeGarment] {
        let defaults = preferredIDs.compactMap { id in garments.first { $0.id == id } }
        let personal = garments.filter { $0.suitableWeather == weather }
        return personal + defaults
    }
}

