import SwiftUI
import WidgetKit

private enum AppSheet: String, Identifiable {
    case details, forecast, map, preferences, search, addItem, saved, preview, places, widgets, reminders, appearance, removed, listen, nowPlaying
    var id: String { rawValue }
}

struct ContentView: View {
    @State private var weather = LiveWeatherStore()
    @State private var wardrobe = WardrobeStore()
    @State private var preferences = OutfitPreferences()
    @State private var saved = SavedOutfitStore()
    @State private var customization = AppCustomization()
    @State private var player = SoundscapePlayer()
    @State private var trips = TripStore()
    @State private var reminders = ReminderStore()
    @State private var closetSection = "Outfit"
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab = 0
    @State private var sheet: AppSheet?
    @State private var garment: WardrobeGarment?
    @AppStorage("atmora.onboarded") private var onboarded = false
    @State private var personalising = false
    @State private var selectedHour = 0
    private var current: LiveWeatherSnapshot? { weather.snapshot }
    private var recommendation: WardrobeRecommendation? {
        guard let current, let first = current.forecast.first else { return nil }
        return preferences.recommendation(kind: first.kind, temperature: current.feelsLike)
    }
    private var outfitTitle: String {
        if let kind = current?.forecast.first?.kind, [1, 5, 9, 20, 21, 22, 23, 24, 25, 26, 27].contains(kind) { return "A layer for the rain" }
        return switch recommendation?.weather {
        case .rain: "A layer for the rain"
        case .cold: "Warmth for the cold"
        case .warm: "Keep it light today"
        default: "An extra layer, just right"
        }
    }

    var body: some View {
        ZStack {
            GlassBackdrop()
            if onboarded && selectedTab == 0, let kind = current?.forecast.first?.kind {
                ConditionAtmosphere(kind: kind).opacity(0.28).allowsHitTesting(false).ignoresSafeArea()
            }
            if onboarded {
                mainContent
            } else {
                WelcomeView(personalising: $personalising, preferences: preferences, city: weather.selectedPlace.name,
                    onSearch: { sheet = .search }, onPreferences: { sheet = .preferences },
                    onStart: { wardrobe.setSampleWardrobe(false); onboarded = true; selectedTab = 2; closetSection = "Wardrobe"; sheet = .addItem },
                    onDemo: { wardrobe.setSampleWardrobe(true); weather.useDemo(); onboarded = true })
            }
        }
        .foregroundStyle(AtmoraStyle.ink).tint(AtmoraStyle.purple)
        .preferredColorScheme(customization.colorScheme(tab: selectedTab))
        .environment(\.atmoraMotionDisabled, customization.reducedMotion)
        .sheet(item: $sheet) { destination in sheetContent(destination) }
        .sheet(item: $garment) { item in
            GarmentDetailView(item: item, store: wardrobe, onOutfit: { garment = nil; selectedTab = 2; closetSection = "Outfit" }, onRemove: { removed in
                if wardrobe.remove(removed) { saved.removeGarment(removed.id); trips.removeGarment(removed.id); garment = nil }
            })
        }
        .task {
            player.matchWeather = customization.matchWeather; player.hapticsEnabled = customization.haptics
            if !weather.isDemo { weather.refresh() }
        }
        .onOpenURL { url in
            guard url.scheme == "atmora" else { return }
            onboarded = true
            switch url.host {
            case "listen": selectedTab = customization.showListenTab ? 1 : 4; sheet = .nowPlaying; player.play(Soundscape.matched(to: current?.forecast.first?.kind ?? WidgetDataStore.read()?.kind ?? 1))
            case "reminders": selectedTab = 4; sheet = .reminders
            default: selectedTab = 0
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                reminders.syncWidget()
                if !weather.isDemo && (current == nil || Date().timeIntervalSince(current!.updated) > 900) { weather.refresh() }
            }
        }
        .onChange(of: customization.matchWeather) { _, value in player.matchWeather = value }
        .onChange(of: customization.showListenTab) { _, visible in
            if !visible && selectedTab == 1 { selectedTab = 4 }
        }
        .onChange(of: player.matchWeather) { _, value in customization.matchWeather = value }
        .onChange(of: customization.haptics) { _, value in player.hapticsEnabled = value; player.refreshHaptics() }
        .onChange(of: player.hapticsEnabled) { _, value in customization.haptics = value }
        .onChange(of: preferences.fahrenheit) { _, _ in syncWidget() }
        .onChange(of: weatherRevision) { _, _ in selectedHour = 0; syncWidget(); if let kind = current?.forecast.first?.kind { player.match(kind: kind) } }
        .onChange(of: recommendation, initial: true) { _, value in if let value { wardrobe.apply(value) } }
        .alert("Wardrobe", isPresented: Binding(get: { wardrobe.errorMessage != nil || saved.error != nil }, set: { if !$0 { wardrobe.errorMessage = nil; saved.error = nil } })) {
            Button("OK") { wardrobe.errorMessage = nil; saved.error = nil }
        } message: { Text(wardrobe.errorMessage ?? saved.error ?? "") }
    }

    private var mainContent: some View {
        TabView(selection: $selectedTab) {
            Tab("Weather", systemImage: "cloud.sun", value: 0) {
                page { weatherPage }.refreshable { await weather.refreshAndWait() }
            }
            if customization.showListenTab {
                Tab("Listen", systemImage: "headphones", value: 1) {
                    page { soundLibrary }
                }
            }
            Tab("Closet", systemImage: "hanger", value: 2) {
                page {
                    Picker("Closet", selection: $closetSection) { Text("Today’s outfit").tag("Outfit"); Text("Wardrobe").tag("Wardrobe") }.pickerStyle(.segmented).padding(.bottom, 10)
                    if closetSection == "Wardrobe" {
                        WardrobeView(store: wardrobe, onSample: { wardrobe.setSampleWardrobe(true); if let recommendation { wardrobe.apply(recommendation) } }, onAdd: { sheet = .addItem }, onSelect: { garment = $0 })
                    } else { outfitPage }
                }
            }
            Tab("Trips", systemImage: "suitcase", value: 3) {
                page { TripsView(store: trips, weather: weather, wardrobe: wardrobe, preferences: preferences) }
            }
            Tab("More", systemImage: "square.grid.2x2", value: 4) {
                page {
                    MoreView(customization: customization, preferences: preferences, player: player, wardrobe: wardrobe,
                        onListen: { openListen() },
                        onPreferences: { sheet = .preferences }, onSaved: { sheet = .saved }, onWidgets: { sheet = .widgets },
                        onReminders: { sheet = .reminders }, onAppearance: { sheet = .appearance }, onRemoved: { sheet = .removed })
                }
            }
        }
    }

    private var soundLibrary: some View {
        SoundscapesView(player: player, weatherKind: current?.forecast.first?.kind, place: current?.city ?? weather.selectedPlace.name)
    }

    private func openListen() {
        if customization.showListenTab {
            sheet = nil
            selectedTab = 1
        } else {
            sheet = .listen
        }
    }

    private func page<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14, content: content)
                .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 24)
                .frame(maxWidth: 600).frame(maxWidth: .infinity)
        }.background(Color.clear)
    }

    private var weatherRevision: String {
        guard let current else { return "empty" }
        return "\(current.place.id)|\(current.updated.timeIntervalSince1970)|\(current.forecast.first?.kind ?? -1)|\(weather.isDemo)"
    }

    private func syncWidget() {
        if let current { WidgetDataStore.write(.weather(current, fahrenheit: preferences.fahrenheit, isDemo: weather.isDemo, previous: WidgetDataStore.read())); WidgetCenter.shared.reloadAllTimelines() }
    }

    private var weatherPage: some View {
        Group {
            HStack {
                Text("atmora").font(.system(size: 21, weight: .semibold)).tracking(-0.7)
                Spacer()
                Button { sheet = .places } label: { Label("Places", systemImage: "mappin.and.ellipse").font(.subheadline.weight(.medium)).padding(.horizontal, 15).padding(.vertical, 12).background(AtmoraStyle.surface, in: Capsule()) }.buttonStyle(.plain)
            }
            VStack(alignment: .leading, spacing: 8) {
                Eyebrow(text: dateText(Date(), format: "EEEE, dd MMMM yyyy", timezone: current?.timezone))
                Text("Your day, in the air.").font(.system(size: 29, weight: .semibold)).tracking(-1)
            }.padding(.top, 2)
            if let current {
                WeatherHeroCard(snapshot: current, preferences: preferences, selection: $selectedHour, isDemo: weather.isDemo, onDetails: { sheet = .details })
                Button { selectedTab = 2; closetSection = "Outfit" } label: {
                    VStack(alignment: .leading, spacing: 7) {
                        Eyebrow(text: "Dress for the weather", color: AtmoraStyle.lime)
                        Text(outfitTitle).font(.system(size: 23, weight: .bold)).tracking(-0.7)
                        Label("See your outfit", systemImage: "arrow.right").font(.system(size: 14, weight: .medium))
                    }.foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(18).background(Color(red: 0.13, green: 0.15, blue: 0.26), in: RoundedRectangle(cornerRadius: 26))
                }.buttonStyle(.plain)
                if current.forecast.count > 1 { HourlyForecastRow(snapshot: current, preferences: preferences) }
                if !current.days.isEmpty {
                    ForecastStrip(snapshot: current, preferences: preferences) { sheet = .forecast }
                }
                HStack(spacing: 12) {
                    Button { sheet = .map } label: { MapPreview().frame(height: 102) }.buttonStyle(.plain)
                    VStack(spacing: 8) {
                        compactReading("Wind", "\(current.wind) m/s")
                        Divider()
                        compactReading("Humidity", "\(current.humidity)%")
                        Divider()
                        compactReading("Rain chance", current.rainChance.map { "\($0)%" } ?? "—")
                    }.padding(14).frame(maxWidth: .infinity).frame(height: 102)
                        .background(AtmoraStyle.surface, in: RoundedRectangle(cornerRadius: 24))
                }
                sourceStatus
            } else {
                unavailableWeather
            }
        }
    }

    private var sourceStatus: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                if weather.isLoading { ProgressView().controlSize(.mini) }
                if weather.isDemo {
                    Text("Sample weather").font(.caption)
                    Spacer()
                    Button("Use live weather") { weather.refresh() }.font(.caption.weight(.semibold))
                } else if let current {
                    Link("OpenWeather", destination: URL(string: "https://openweathermap.org/")!).font(.caption)
                    Spacer()
                    Text("Updated \(dateText(current.updated, format: "HH:mm", timezone: current.timezone))")
                        .font(.caption2).foregroundStyle(AtmoraStyle.muted)
                }
            }
            if let message = weather.message {
                Text(message).font(.caption).foregroundStyle(AtmoraStyle.muted)
                Button("Try again") { weather.refresh() }.font(.caption.weight(.semibold))
            }
        }.padding(.horizontal, 4).padding(.top, 3)
    }

    private var unavailableWeather: some View {
        VStack(spacing: 20) {
            if weather.isLoading {
                ProgressView().padding(.top, 50)
                Text("Finding your forecast…").font(.title3.bold())
            } else {
                Image(systemName: "cloud").font(.system(size: 52, weight: .ultraLight)).foregroundStyle(AtmoraStyle.purple)
                Text("Your forecast, in a moment").font(.title3.bold())
                Text(weather.message ?? "Choose a place to see its weather and your outfit for the day.")
                    .font(.subheadline).multilineTextAlignment(.center).foregroundStyle(AtmoraStyle.muted)
                Button("Try live weather") { weather.refresh() }.buttonStyle(PillButtonStyle())
                Button("Choose a city") { sheet = .search }.buttonStyle(PillButtonStyle(primary: false))
                Button("Explore sample weather") { weather.useDemo() }.font(.subheadline.weight(.semibold))
            }
        }.padding(28).frame(maxWidth: .infinity).frame(minHeight: 420)
            .background(AtmoraStyle.lavender, in: RoundedRectangle(cornerRadius: 28))
    }

    private var outfitPage: some View {
        Group {
            HStack {
                Text("Outfits").font(.system(size: 19, weight: .bold))
                Spacer()
                RoundButton(symbol: "heart", label: "Saved outfits") { sheet = .saved }
            }
            Eyebrow(text: "Today / \(current?.city ?? weather.selectedPlace.name)")
            if let current, !wardrobe.outfitItems.isEmpty {
                Text(outfitTitle).pageTitle()
                OutfitCollage(store: wardrobe, onPreview: { sheet = .preview }).frame(height: 350)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Why this works").font(.system(size: 21, weight: .bold)).tracking(-0.5)
                    Text(recommendation?.explanation ?? "Comfortable pieces for the day ahead.")
                        .font(.system(size: 14)).foregroundStyle(AtmoraStyle.muted)
                    HStack(spacing: 6) {
                        TagChip(text: current.rainChance.map { "Rain \($0)%" } ?? "Rain —", highlighted: true)
                        TagChip(text: "Wind \(current.wind) m/s")
                        TagChip(text: "Feels like \(preferences.temperature(current.feelsLike))")
                    }
                    if weather.isDemo { Eyebrow(text: "Based on sample weather") }
                    Eyebrow(text: "\(preferences.activity) / \(preferences.style) / \(preferences.sensitivity)")
                }.atmoraCard()
                HStack(spacing: 8) {
                    Button { sheet = .preferences } label: { Label("Tune outfit", systemImage: "slider.horizontal.3") }
                        .buttonStyle(PillButtonStyle(primary: false))
                    Button { saved.toggle(title: outfitTitle, ids: wardrobe.outfitItems.map(\.id)) } label: {
                        Label(saved.contains(wardrobe.outfitItems.map(\.id)) ? "Saved outfit" : "Save outfit", systemImage: saved.contains(wardrobe.outfitItems.map(\.id)) ? "heart.fill" : "heart")
                    }.buttonStyle(PillButtonStyle())
                }
                VStack(alignment: .leading, spacing: 12) {
                    HStack { Text("Build the outfit").font(.headline); Spacer(); Eyebrow(text: "\(wardrobe.outfitItems.count) pieces") }
                    HStack(spacing: 8) {
                        ForEach(wardrobe.outfitItems.filter { $0.category != .head }) { item in
                            Button { garment = item } label: { GarmentTile(item: item, store: wardrobe, compact: true) }.buttonStyle(.plain)
                        }
                    }
                }.atmoraCard()
            } else if current != nil {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Start with what you own").pageTitle()
                    Text("Add a few pieces to your wardrobe to build your first weather-ready outfit.").foregroundStyle(AtmoraStyle.muted)
                    Button { selectedTab = 2; closetSection = "Wardrobe" } label: { Label("Build my wardrobe", systemImage: "plus") }.buttonStyle(PillButtonStyle())
                }.atmoraCard(AtmoraStyle.lavender)
            } else {
                unavailableWeather
            }
        }
    }

    @ViewBuilder private func sheetContent(_ destination: AppSheet) -> some View {
        switch destination {
        case .search:
            CitySearchView(service: weather) { place in weather.save(place); weather.load(place: place); sheet = nil; selectedTab = 0 }
        case .addItem: GarmentImportView(store: wardrobe)
        case .preferences: OutfitPreferencesView(preferences: preferences)
        case .map: WeatherMapSheet(place: current?.place ?? weather.selectedPlace)
        case .details:
            if let current { WeatherDetailsView(snapshot: current, preferences: preferences, isDemo: weather.isDemo) { sheet = nil; selectedTab = 2; closetSection = "Outfit" } }
        case .forecast:
            if let current { ForecastDetailView(snapshot: current, preferences: preferences, isDemo: weather.isDemo) }
        case .preview: OutfitPreviewView(store: wardrobe)
        case .saved: SavedOutfitsView(saved: saved, wardrobe: wardrobe) { outfit in
            for id in outfit.garmentIDs { if let item = wardrobe.visibleGarments.first(where: { $0.id == id }) { wardrobe.wear(item) } }
            sheet = nil; selectedTab = 2; closetSection = "Outfit"
        }
        case .places:
            SheetPage(title: "Places") {
                PlacesView(service: weather, preferences: preferences, onSearch: { sheet = .search }, onSelect: { place in weather.load(place: place); sheet = nil; selectedTab = 0 }, onSettings: { sheet = nil; selectedTab = 4 })
            }
        case .widgets:
            WidgetGalleryView(weather: weather, preferences: preferences, onReminders: { sheet = .reminders }, onListen: { openListen() })
        case .reminders:
            RemindersView(store: reminders, suggestedTitle: current.map { "Check the forecast for \($0.city) before leaving" } ?? "Check my packing list")
        case .appearance: AppearanceView(customization: customization)
        case .removed: RecentlyRemovedView(wardrobe: wardrobe)
        case .listen: SheetPage(title: "Listen") { soundLibrary }
        case .nowPlaying: NowPlayingView(player: player, place: current?.city ?? weather.selectedPlace.name)
        }
    }
}

struct AppHeader: View {
    var actionSymbol = "ellipsis"
    var actionLabel = "More options"
    let action: () -> Void
    var body: some View {
        HStack {
            Text("atmora").font(.system(size: 20, weight: .bold)).tracking(-0.6)
            Spacer()
            RoundButton(symbol: actionSymbol, label: actionLabel, action: action)
        }.padding(.bottom, 4)
    }
}

struct WeatherHeroCard: View {
    let snapshot: LiveWeatherSnapshot
    let preferences: OutfitPreferences
    @Binding var selection: Int
    var isDemo = false
    var onDetails: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    private var moment: ForecastMoment { snapshot.forecast[min(selection, snapshot.forecast.count - 1)] }
    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: WeatherPalette.colors(moment.kind), startPoint: .bottomLeading, endPoint: .topTrailing)
            IsobarLines(color: .white.opacity(0.16))
            ConditionAtmosphere(kind: moment.kind).id(moment.kind).opacity(0.65)
            GeometryReader { geo in
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || scenePhase != .active)) { clock in
                    WeatherCarouselArtwork(condition: WeatherCondition.samples[moment.kind], distance: 0,
                        time: reduceMotion ? 0 : clock.date.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion)
                        .frame(width: geo.size.width * 0.63, height: 220)
                        .position(x: geo.size.width * 0.73, y: 112)
                }
            }.accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 12) {
                Eyebrow(text: selection == 0 ? (isDemo ? "Sample weather" : "Current conditions") : dateText(moment.date, format: "EEE HH:mm", timezone: snapshot.timezone), color: .white.opacity(0.8))
                Text(snapshot.city).font(.system(size: 25, weight: .semibold)).tracking(-0.8)
                VStack(alignment: .leading, spacing: 3) {
                    Text(preferences.temperature(moment.temperature)).font(.system(size: 76, weight: .light)).tracking(-4)
                    Text(WeatherCondition.samples[moment.kind].title.components(separatedBy: " / ").first ?? "Weather")
                        .font(.system(size: 21, weight: .semibold)).tracking(-0.6)
                    if selection == 0 { Text("Feels like \(preferences.temperature(snapshot.feelsLike))  ·  H \(preferences.temperature(snapshot.high))  L \(preferences.temperature(snapshot.low))").font(.system(size: 12)).foregroundStyle(.white.opacity(0.8)) }
                }
                Spacer(minLength: 0)
                HStack {
                    Eyebrow(text: snapshot.sunset.map { "Sunset \(dateText($0, format: "HH:mm", timezone: snapshot.timezone))" } ?? "Sunset unavailable", color: .white.opacity(0.7))
                    Spacer()
                    if onDetails != nil { Image(systemName: "arrow.up.right").font(.caption).accessibilityHidden(true) }
                }
            }.padding(22).foregroundStyle(.white)
        }
        .frame(height: 294).clipShape(RoundedRectangle(cornerRadius: 26))
        .contentShape(RoundedRectangle(cornerRadius: 26))
        .onTapGesture { onDetails?() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(onDetails == nil ? [] : .isButton)
        .accessibilityAction(named: "Weather details") { onDetails?() }
    }
}

struct ForecastStrip: View {
    let snapshot: LiveWeatherSnapshot
    let preferences: OutfitPreferences
    let onOpen: () -> Void
    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(snapshot.days.count)-day forecast").font(.system(size: 20, weight: .bold)).tracking(-0.8)
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(AtmoraStyle.purple)
                }
                Divider()
                HStack(spacing: 3) {
                    ForEach(Array(snapshot.days.enumerated()), id: \.element.id) { index, day in
                        VStack(spacing: 7) {
                            Text(dateText(day.date, format: "EEE", timezone: snapshot.timezone)).font(.system(size: 10))
                            Image(systemName: WeatherCondition.samples[day.kind].forecastSymbol).font(.system(size: 17)).foregroundStyle(AtmoraStyle.purple)
                            Text(preferences.temperature(day.high)).font(.system(size: 12, weight: .semibold))
                        }.frame(maxWidth: .infinity).padding(.vertical, 9)
                            .background(index == 0 ? AtmoraStyle.background : .clear, in: RoundedRectangle(cornerRadius: 16))
                    }
                }
            }.padding(16).background(AtmoraStyle.surface, in: RoundedRectangle(cornerRadius: 26))
        }.buttonStyle(.plain)
    }
}

struct TagChip: View {
    let text: String
    var highlighted = false
    var body: some View {
        Text(text).font(.system(size: 10, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
            .foregroundStyle(highlighted ? Color(red: 0.14, green: 0.11, blue: 0.24) : AtmoraStyle.ink)
            .padding(.horizontal, 11).padding(.vertical, 9)
            .background(highlighted ? AtmoraStyle.lime : AtmoraStyle.lavender, in: Capsule())
    }
}

struct MapPreview: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            AtmoraStyle.lavender
            IsobarLines(color: .white.opacity(0.8)).rotationEffect(.degrees(60))
            Ellipse().fill(AtmoraStyle.purple.opacity(0.15)).frame(width: 100, height: 46).rotationEffect(.degrees(-40)).offset(x: 70, y: 46)
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: "Location preview")
                HStack { Text("Map").font(.system(size: 21, weight: .bold)); Spacer(); Image(systemName: "arrow.up.right") }
                Spacer()
                HStack { Spacer(); Image(systemName: "mappin.circle.fill").foregroundStyle(AtmoraStyle.purple) }
            }.padding(13)
        }.clipShape(RoundedRectangle(cornerRadius: 24)).frame(maxWidth: .infinity)
    }
}

func compactReading(_ title: String, _ value: String) -> some View {
    HStack { Text(title).foregroundStyle(AtmoraStyle.muted); Spacer(); Text(value).fontWeight(.semibold) }.font(.system(size: 11))
}

func dateText(_ date: Date, format: String, timezone: TimeZone? = nil) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = format
    if let timezone { formatter.timeZone = timezone }
    return formatter.string(from: date)
}

extension WeatherCondition {
    var forecastSymbol: String {
        switch id {
        case 0, 6, 16: "sun.max"
        case 1, 9, 20...23: "cloud.rain"
        case 3, 11, 18, 28...33: "cloud.snow"
        case 5, 10, 24...27: "cloud.bolt.rain"
        case 7: "cloud.sun"
        case 8: "moon.stars"
        case 4, 13, 17: "wind"
        case 14, 34...36: "cloud.fog"
        default: "cloud"
        }
    }
}

#Preview { ContentView() }
