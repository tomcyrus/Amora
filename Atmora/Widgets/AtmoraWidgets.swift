import WidgetKit
import SwiftUI

struct AtmoraEntry: TimelineEntry { let date: Date; let weather: AtmoraWidgetData }
struct AtmoraProvider: TimelineProvider {
    func placeholder(in context: Context) -> AtmoraEntry { .init(date: .now, weather: .empty) }
    func getSnapshot(in context: Context, completion: @escaping (AtmoraEntry) -> Void) { completion(.init(date: .now, weather: WidgetDataStore.read() ?? .empty)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<AtmoraEntry>) -> Void) {
        Task {
            var value = WidgetDataStore.read() ?? .empty
            if !value.isDemo && value.updated != .distantPast && Date().timeIntervalSince(value.updated) > 900 {
                let place = WeatherPlace(name: value.city, country: "", latitude: value.latitude, longitude: value.longitude)
                if let (snapshot, _) = try? await OpenWeatherClient().weather(for: place) {
                    value = .weather(snapshot, fahrenheit: value.fahrenheit, isDemo: false, previous: value)
                    WidgetDataStore.write(value)
                }
            }
            value.advanceReminder()
            WidgetDataStore.write(value)
            completion(Timeline(entries: [.init(date: .now, weather: value)], policy: .after(Date().addingTimeInterval(1800))))
        }
    }
}
struct WeatherWidgetView: View {
    let entry: AtmoraEntry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { Text("ATMORA").font(.caption2.weight(.semibold)).tracking(1); Spacer(); Image(systemName: entry.weather.symbol) }
            if entry.weather.updated == .distantPast {
                Text("Your next forecast").font(.title3.bold())
                Text("Choose a city in Atmora").font(.caption)
            } else {
                Text(entry.weather.city).font(family == .systemSmall ? .headline : .title2.bold()).lineLimit(1).minimumScaleFactor(0.7)
                HStack(alignment: .firstTextBaseline) {
                    Text(entry.weather.displayTemperature).font(.system(size: family == .systemSmall ? 40 : 52, weight: .light))
                    if family != .systemSmall { Spacer(); Text(entry.weather.summary).font(.subheadline) }
                }
                if family == .systemSmall { Text(entry.weather.summary).font(.caption).lineLimit(1) }
                Spacer(minLength: 0)
                Text(entry.weather.isDemo ? "Sample weather" : "Updated \(entry.weather.updated.formatted(date: .omitted, time: .shortened))").font(.system(size: 9)).opacity(0.75)
            }
        }.foregroundStyle(.white).containerBackground(for: .widget) { LinearGradient(colors: [Color(red: 0.19, green: 0.21, blue: 0.38), Color(red: 0.43, green: 0.42, blue: 0.65)], startPoint: .bottomLeading, endPoint: .topTrailing) }
            .widgetURL(URL(string: "atmora://weather"))
    }
}
struct WeatherHomeWidget: Widget {
    let kind = "AtmoraWeather"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AtmoraProvider()) { WeatherWidgetView(entry: $0) }
            .configurationDisplayName("Your sky").description("Local conditions, a quiet glance away.").supportedFamilies([.systemSmall, .systemMedium])
    }
}
struct ReminderWidget: Widget {
    let kind = "AtmoraReminder"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AtmoraProvider()) { entry in
            VStack(alignment: .leading, spacing: 12) {
                Label("ATMORA / REMINDER", systemImage: "bell").font(.caption2.bold())
                Text(entry.weather.reminderTitle ?? "A little heads-up").font(.headline)
                if let date = entry.weather.reminderDate { Text(date, style: .time).font(.title2) }
                else { Text("Set a clothing or trip reminder in Atmora.").font(.caption) }
                Spacer(minLength: 0)
            }.containerBackground(for: .widget) { Color(red: 0.89, green: 0.87, blue: 0.96) }.foregroundStyle(Color(red: 0.17, green: 0.15, blue: 0.27)).widgetURL(URL(string: "atmora://reminders"))
        }.configurationDisplayName("Before you go").description("Your next weather or packing reminder.").supportedFamilies([.systemSmall, .systemMedium])
    }
}
struct SoundWidget: Widget {
    let kind = "AtmoraSound"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AtmoraProvider()) { entry in
            VStack(alignment: .leading, spacing: 12) {
                Label("ATMORA / LISTEN", systemImage: "waveform").font(.caption2.bold())
                HStack { Image(systemName: entry.weather.symbol).font(.largeTitle); Spacer(); Image(systemName: "play.circle.fill").font(.largeTitle) }
                Text("Listen to your sky").font(.headline)
                Text("Opens the weather-matched player").font(.caption)
            }.containerBackground(for: .widget) { Color(red: 0.13, green: 0.15, blue: 0.26) }.foregroundStyle(.white).widgetURL(URL(string: "atmora://listen?play=1"))
        }.configurationDisplayName("Weather sounds").description("Tap to open weather sounds and optional haptics in Atmora.").supportedFamilies([.systemSmall, .systemMedium])
    }
}
@main struct AtmoraWidgetBundle: WidgetBundle {
    var body: some Widget { WeatherHomeWidget(); ReminderWidget(); SoundWidget() }
}
