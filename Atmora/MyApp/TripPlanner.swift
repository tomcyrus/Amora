import SwiftUI

struct TripDayPlan: Codable, Identifiable {
    let day: String
    let kind: Int?
    let low: Int?
    let high: Int?
    var garmentIDs: [String]
    let guidance: String
    var id: String { day }
}
struct TripPlan: Codable, Identifiable {
    let id: UUID
    let place: WeatherPlace
    let start: Date
    let end: Date
    let activities: [String]
    let luggage: String
    var days: [TripDayPlan]
    var packed: Set<String>
    let updated: Date
    var packingIDs: [String] { Array(Set(days.flatMap(\.garmentIDs))).sorted() }
    var extras: [String] {
        var result: [String] = []
        if days.contains(where: { [1, 5, 9, 20, 21, 22, 23, 24, 25, 26, 27].contains($0.kind ?? -1) }) { result.append("Umbrella or waterproof shell") }
        if activities.contains("Hiking") { result.append("Water bottle"); result.append("Trail essentials") }
        if activities.contains("Beach") { result.append("Sun protection"); result.append("Swimwear") }
        return result
    }
}

@MainActor @Observable
final class TripStore {
    private let defaults: UserDefaults
    private(set) var trips: [TripPlan] = []
    var message: String?
    private var canSave = true
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: "atmora.trips") {
            do { trips = try JSONDecoder().decode([TripPlan].self, from: data) }
            catch { canSave = false; message = "Saved trips could not be loaded. Your saved data is unchanged." }
        }
    }
    @discardableResult func save(_ plan: TripPlan) -> Bool {
        guard canSave else { return false }
        let old = trips
        if let index = trips.firstIndex(where: { $0.id == plan.id }) { trips[index] = plan }
        else { trips.insert(plan, at: 0) }
        do { defaults.set(try JSONEncoder().encode(trips), forKey: "atmora.trips"); return true }
        catch { trips = old; message = "The trip could not be saved."; return false }
    }
    func remove(_ plan: TripPlan) {
        guard canSave else { return }
        trips.removeAll { $0.id == plan.id }
        if let data = try? JSONEncoder().encode(trips) { defaults.set(data, forKey: "atmora.trips") }
    }
    func removeGarment(_ id: String) {
        guard canSave else { return }
        for index in trips.indices {
            for day in trips[index].days.indices { trips[index].days[day].garmentIDs.removeAll { $0 == id } }
            trips[index].packed.remove(id)
        }
        if let data = try? JSONEncoder().encode(trips) { defaults.set(data, forKey: "atmora.trips") }
    }
    static func dateKeys(start: Date, end: Date, calendar: Calendar = .current) -> [String] {
        let beginning = calendar.startOfDay(for: start)
        let ending = calendar.startOfDay(for: end)
        guard ending >= beginning else { return [] }
        let count = min(30, (calendar.dateComponents([.day], from: beginning, to: ending).day ?? 0) + 1)
        let formatter = DateFormatter(); formatter.calendar = calendar; formatter.timeZone = calendar.timeZone; formatter.dateFormat = "yyyy-MM-dd"; formatter.locale = Locale(identifier: "en_US_POSIX")
        return (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: beginning).map { formatter.string(from: $0) } }
    }
    static func displayDay(_ key: String) -> String {
        let formatter = DateFormatter(); formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.timeZone = .gmt; formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: key) else { return key }
        formatter.dateFormat = "EEE, d MMM yyyy"
        return formatter.string(from: date)
    }
    static func make(place: WeatherPlace, start: Date, end: Date, activities: [String], luggage: String, snapshot: LiveWeatherSnapshot, wardrobe: WardrobeStore, preferences: OutfitPreferences, dayKeys: [String]? = nil) -> TripPlan {
        let formatter = DateFormatter(); formatter.timeZone = snapshot.timezone; formatter.dateFormat = "yyyy-MM-dd"; formatter.locale = Locale(identifier: "en_US_POSIX")
        let available = Dictionary(snapshot.days.map { (formatter.string(from: $0.date), $0) }, uniquingKeysWith: { first, _ in first })
        let days = (dayKeys ?? dateKeys(start: start, end: end)).map { key -> TripDayPlan in
            guard let forecast = available[key] else {
                return .init(day: key, kind: nil, low: nil, high: nil, garmentIDs: [], guidance: "Forecast not available for this date yet. Refresh closer to departure.")
            }
            let sensitivity = preferences.sensitivity == "Run cold" ? -5 : preferences.sensitivity == "Run warm" ? 5 : 0
            let rec = WardrobeRecommendation(kind: forecast.kind, temperature: forecast.low + sensitivity,
                style: activities.contains("Dining out") ? "Smart" : preferences.style, activity: activities.contains("Hiking") ? "Outdoors" : "Everyday")
            let suggestions = rec.items(from: wardrobe.visibleGarments)
            let categories: [GarmentCategory] = suggestions.contains(where: { $0.category == .dress }) ? [.head, .dress, .shoes] : [.head, .top, .bottom, .shoes]
            let ids = categories.compactMap { category in suggestions.first { $0.category == category }?.id }
            return .init(day: key, kind: forecast.kind, low: forecast.low, high: forecast.high, garmentIDs: ids, guidance: rec.explanation)
        }
        return .init(id: UUID(), place: place, start: start, end: end, activities: activities, luggage: luggage, days: days, packed: [], updated: .now)
    }
}
