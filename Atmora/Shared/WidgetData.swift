import Foundation

nonisolated struct AtmoraWidgetData: Codable, Sendable {
    var city: String
    var latitude: Double
    var longitude: Double
    var temperature: Int
    var kind: Int
    var summary: String
    var updated: Date
    var fahrenheit: Bool
    var isDemo: Bool
    var reminderTitle: String?
    var reminderDate: Date?
    var reminderRepeats: Bool? = nil
    mutating func advanceReminder(now: Date = .now, calendar: Calendar = .current) {
        guard let date = reminderDate, date < now else { return }
        if reminderRepeats == true {
            reminderDate = calendar.nextDate(after: now, matching: calendar.dateComponents([.hour, .minute], from: date), matchingPolicy: .nextTime)
        } else { reminderTitle = nil; reminderDate = nil }
    }
    var displayTemperature: String { "\(fahrenheit ? Int((Double(temperature) * 9 / 5 + 32).rounded()) : temperature)°" }
    var symbol: String {
        switch kind {
        case 0, 6, 16: "sun.max.fill"
        case 1, 9, 20...23: "cloud.rain.fill"
        case 3, 11, 18, 28...33: "cloud.snow.fill"
        case 5, 10, 17, 24...27: "cloud.bolt.rain.fill"
        case 8: "moon.stars.fill"
        case 4, 13: "wind"
        case 14, 34...36: "cloud.fog.fill"
        default: "cloud.fill"
        }
    }
    static let empty = AtmoraWidgetData(city: "Your weather", latitude: 0, longitude: 0, temperature: 0, kind: 7, summary: "Open Atmora to choose a city", updated: .distantPast, fahrenheit: false, isDemo: false)
    static func weather(_ snapshot: LiveWeatherSnapshot, fahrenheit: Bool, isDemo: Bool, previous: AtmoraWidgetData?) -> Self {
        let kind = snapshot.forecast.first?.kind ?? 2
        let names = [0: "Clear skies", 1: "Rain", 3: "Snow", 5: "Thunderstorm", 7: "Partly cloudy", 8: "Clear night", 13: "Wind", 14: "Fog"]
        return .init(city: snapshot.city, latitude: snapshot.place.latitude, longitude: snapshot.place.longitude, temperature: snapshot.forecast.first?.temperature ?? 0, kind: kind, summary: names[kind] ?? "Your local conditions", updated: snapshot.updated, fahrenheit: fahrenheit, isDemo: isDemo, reminderTitle: previous?.reminderTitle, reminderDate: previous?.reminderDate, reminderRepeats: previous?.reminderRepeats)
    }
}
nonisolated enum WidgetDataStore {
    static let group = "group.com.atmora.shared"
    private static let key = "atmora.widget.snapshot.v1"
    static func read() -> AtmoraWidgetData? {
        guard let data = UserDefaults(suiteName: group)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(AtmoraWidgetData.self, from: data)
    }
    static func write(_ value: AtmoraWidgetData) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults(suiteName: group)?.set(data, forKey: key)
    }
    static func reminder(title: String?, date: Date?, repeats: Bool = false) {
        var snapshot = read() ?? .empty
        snapshot.reminderTitle = title; snapshot.reminderDate = date; snapshot.reminderRepeats = repeats
        write(snapshot)
    }
}
