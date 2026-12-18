import SwiftUI
import WidgetKit

struct MoreView: View {
    @Bindable var customization: AppCustomization
    @Bindable var preferences: OutfitPreferences
    @Bindable var player: SoundscapePlayer
    let wardrobe: WardrobeStore
    let onListen: () -> Void
    let onPreferences: () -> Void
    let onSaved: () -> Void
    let onWidgets: () -> Void
    let onReminders: () -> Void
    let onAppearance: () -> Void
    let onRemoved: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Eyebrow(text: "Atmora / More")
            Text("Make it yours.").pageTitle()
            Text("Small details for the way you move through the day.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            VStack(alignment: .leading, spacing: 2) {
                Text("At a glance").font(.headline)
                settingsRow("Widgets", subtitle: "Weather, reminders, and a sound shortcut", symbol: "square.grid.2x2", action: onWidgets)
                Divider()
                settingsRow("Reminders", subtitle: "A heads-up before you head out", symbol: "bell", action: onReminders)
            }.atmoraCard()
            VStack(alignment: .leading, spacing: 12) {
                Text("Your atmosphere").font(.headline)
                Picker("Appearance", selection: $customization.appearance) {
                    ForEach(["Atmospheric", "System", "Light", "Dark"], id: \.self) { Text($0).tag($0) }
                }.pickerStyle(.menu)
                Divider()
                settingsRow("Weather appearances", subtitle: "Scenes that follow your forecast", symbol: "sparkles", action: onAppearance)
                Divider()
                Toggle("Reduce animation", isOn: $customization.reducedMotion).font(.subheadline)
            }.atmoraCard()
            VStack(alignment: .leading, spacing: 16) {
                Text("Sound & touch").font(.headline)
                settingsRow("Listen", subtitle: "Weather sounds for rest and focus", symbol: "headphones", action: onListen)
                Toggle("Show Listen in navigation", isOn: $customization.showListenTab).font(.subheadline)
                Divider()
                Toggle("Match sounds to the weather", isOn: $customization.matchWeather).font(.subheadline)
                Toggle("Weather haptics", isOn: $customization.haptics).font(.subheadline)
                Text("Sound starts when you choose Play. Gentle haptics run while the app is open.").font(.caption).foregroundStyle(AtmoraStyle.muted)
            }.atmoraCard()
            VStack(alignment: .leading, spacing: 2) {
                Text("Your closet").font(.headline)
                settingsRow("Outfit preferences", subtitle: "Warmth, activity, and style", symbol: "slider.horizontal.3", action: onPreferences)
                Divider()
                settingsRow("Saved outfits", subtitle: "The combinations worth keeping", symbol: "heart", action: onSaved)
                Divider()
                settingsRow("Recently removed", subtitle: "\(wardrobe.removed.count) pieces available to restore", symbol: "arrow.uturn.backward", action: onRemoved)
                Divider()
                Toggle("Include sample wardrobe", isOn: Binding(get: { wardrobe.includesSamples }, set: { wardrobe.setSampleWardrobe($0) })).font(.subheadline).padding(.vertical, 12)
            }.atmoraCard()
            VStack(alignment: .leading, spacing: 12) {
                Text("Weather preferences").font(.headline)
                Picker("Temperature units", selection: $preferences.fahrenheit) { Text("Celsius").tag(false); Text("Fahrenheit").tag(true) }.pickerStyle(.menu)
                Text("Live weather, forecasts, and nearby places are powered by OpenWeather.").font(.caption).foregroundStyle(AtmoraStyle.muted)
                Link("OpenWeather data & attribution", destination: URL(string: "https://openweathermap.org/")!).font(.caption)
            }.atmoraCard()
        }
    }
}

struct AppearanceView: View {
    @Bindable var customization: AppCustomization
    @State private var preview: Int?
    private let kinds = [1, 3, 0, 14, 13, 2]
    var body: some View {
        SheetPage(title: "Weather appearances") {
            Eyebrow(text: "Your sky / In motion")
            Text("A mood for every sky.").pageTitle()
            Text("Your app follows the real forecast. Tap a scene to preview its atmosphere.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(kinds, id: \.self) { kind in
                    Button { preview = kind } label: {
                        ZStack(alignment: .bottomLeading) {
                            LinearGradient(colors: WeatherPalette.colors(kind), startPoint: .topLeading, endPoint: .bottomTrailing)
                            ConditionAtmosphere(kind: kind)
                            VStack(alignment: .leading, spacing: 8) { Image(systemName: WeatherCondition.samples[kind].forecastSymbol).font(.title2); Text(WeatherCondition.samples[kind].title.components(separatedBy: " / ").first ?? "Weather").font(.subheadline.bold()) }.foregroundStyle(.white).padding(18)
                        }.frame(height: 150).clipShape(RoundedRectangle(cornerRadius: 22))
                    }.buttonStyle(.plain)
                }
            }
            VStack(spacing: 16) {
                Picker("Theme", selection: $customization.appearance) { ForEach(["Atmospheric", "System", "Light", "Dark"], id: \.self) { Text($0).tag($0) } }
                Toggle("Reduce animation", isOn: $customization.reducedMotion)
            }.atmoraCard()
            if let preview {
                VStack(alignment: .leading, spacing: 12) {
                    Eyebrow(text: "Sample appearance / \(WeatherCondition.samples[preview].title)")
                    ZStack {
                        LinearGradient(colors: WeatherPalette.colors(preview), startPoint: .top, endPoint: .bottom)
                        ConditionAtmosphere(kind: preview)
                        Image(WeatherCondition.samples[preview].asset).resizable().scaledToFit().padding(35)
                    }.frame(height: 240).clipShape(RoundedRectangle(cornerRadius: 26))
                }
            }
        }
    }
}

struct RecentlyRemovedView: View {
    let wardrobe: WardrobeStore
    var body: some View {
        SheetPage(title: "Recently removed") {
            Text("A second chance.").pageTitle()
            Text("Restoring a piece brings it back to your wardrobe. You can add it to new outfits and packing lists.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            if wardrobe.removed.isEmpty { ContentUnavailableView("No removed pieces", systemImage: "tshirt", description: Text("Clothing you delete will appear here.")) }
            ForEach(wardrobe.removed) { item in
                HStack(spacing: 14) {
                    if let image = item.image() { Image(uiImage: image).resizable().scaledToFit().frame(width: 55, height: 65) }
                    VStack(alignment: .leading, spacing: 4) { Text(item.name).font(.subheadline.bold()); Text(item.category.rawValue).font(.caption).foregroundStyle(AtmoraStyle.muted) }
                    Spacer()
                    Button("Restore") { wardrobe.restore(item) }.font(.subheadline.bold())
                }.atmoraCard()
            }
        }
    }
}

struct RemindersView: View {
    let store: ReminderStore
    let suggestedTitle: String
    @State private var title = ""
    @State private var date = Date().addingTimeInterval(3600)
    @State private var repeats = false
    @State private var saving = false
    var body: some View {
        SheetPage(title: "Reminders") {
            Eyebrow(text: "Before you go")
            Text("A little heads-up.").pageTitle()
            Text("A rain layer, a packing check, or a moment to step outside.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            VStack(alignment: .leading, spacing: 18) {
                TextField("What would you like to remember?", text: $title).textFieldStyle(.roundedBorder)
                DatePicker("Remind me", selection: $date, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                Toggle("Repeat every day", isOn: $repeats)
                Button {
                    saving = true
                    Task { if await store.add(title: title, date: date, repeats: repeats) { title = "" }; saving = false }
                } label: { Label(saving ? "Saving…" : "Set reminder", systemImage: "bell.badge") }.buttonStyle(PillButtonStyle()).disabled(saving || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }.atmoraCard()
            if let message = store.message { Text(message).font(.caption).foregroundStyle(AtmoraStyle.muted) }
            ForEach(store.reminders) { reminder in
                HStack(spacing: 12) {
                    Image(systemName: "bell").foregroundStyle(AtmoraStyle.purple)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(reminder.title).font(.subheadline.bold())
                        Text(reminder.repeats ? "Every day · \(reminder.date.formatted(date: .omitted, time: .shortened))" : reminder.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(AtmoraStyle.muted)
                    }
                    Spacer()
                    Button(role: .destructive) { store.remove(reminder) } label: { Image(systemName: "trash").frame(width: 44, height: 44) }.accessibilityLabel("Delete reminder: \(reminder.title)")
                }.atmoraCard()
            }
            Text("iOS controls notification delivery and sound based on your notification and Focus settings.").font(.caption).foregroundStyle(AtmoraStyle.muted)
        }.onAppear { if title.isEmpty { title = suggestedTitle } }
    }
}

struct WidgetGalleryView: View {
    let weather: LiveWeatherStore
    let preferences: OutfitPreferences
    let onReminders: () -> Void
    let onListen: () -> Void
    @State private var instructions = false
    var body: some View {
        SheetPage(title: "Widgets") {
            Eyebrow(text: "At a glance / Atmora")
            Text("Your day, a glance away.").pageTitle()
            Text("Three useful companions for your Home Screen.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            ZStack(alignment: .leading) {
                LinearGradient(colors: WeatherPalette.colors(weather.snapshot?.forecast.first?.kind ?? 7), startPoint: .bottomLeading, endPoint: .topTrailing)
                VStack(alignment: .leading, spacing: 12) {
                    Eyebrow(text: "Atmora / Weather", color: .white.opacity(0.75))
                    Text(weather.snapshot?.city ?? "Your city").font(.title2.bold())
                    HStack { Text(weather.snapshot?.forecast.first.map { preferences.temperature($0.temperature) } ?? "—").font(.system(size: 48, weight: .light)); Spacer(); Image(systemName: "cloud.sun").font(.largeTitle) }
                    if weather.isDemo { Text("Sample weather").font(.caption) }
                }.padding(24).foregroundStyle(.white)
            }.frame(height: 190).clipShape(RoundedRectangle(cornerRadius: 28))
            settingsRow("Before you go", subtitle: "Your next clothing or packing reminder", symbol: "bell", action: onReminders).atmoraCard()
            VStack(alignment: .leading, spacing: 12) {
                settingsRow("Listen to your sky", subtitle: "Tap the widget to open your soundscape", symbol: "waveform", action: onListen)
                Text("Playback and optional haptics start in the app after you tap the shortcut.").font(.caption).foregroundStyle(AtmoraStyle.muted)
            }.atmoraCard()
            Button { instructions.toggle(); WidgetCenter.shared.reloadAllTimelines() } label: { Label("Widget setup", systemImage: "plus") }.buttonStyle(PillButtonStyle())
            if instructions {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Add Atmora to your Home Screen").font(.headline)
                    Text("1. Touch and hold an empty area of your Home Screen.\n2. Tap Edit, then Add Widget.\n3. Search for Atmora.\n4. Choose Your sky, Before you go, or Weather sounds and tap Add Widget.").font(.subheadline).lineSpacing(6)
                    Text("Widgets update on iOS’s schedule and show their last weather update. Open Atmora for a fresh forecast.").font(.caption).foregroundStyle(AtmoraStyle.muted)
                }.atmoraCard()
            }
        }
    }
}
