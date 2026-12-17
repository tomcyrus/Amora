import SwiftUI

struct OutfitPreferencesView: View {
    let preferences: OutfitPreferences
    @State private var activity: String
    @State private var sensitivity: String
    @State private var style: String
    @Environment(\.dismiss) private var dismiss
    init(preferences: OutfitPreferences) {
        self.preferences = preferences
        _activity = State(initialValue: preferences.activity)
        _sensitivity = State(initialValue: preferences.sensitivity)
        _style = State(initialValue: preferences.style)
    }
    var body: some View {
        SheetPage(title: "Tune outfit") {
            Eyebrow(text: "Recommendation inputs")
            Text("Make it work for you").pageTitle()
            Text("Choose what you’re doing and how warm you want to feel.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            VStack(alignment: .leading, spacing: 8) {
                Text("Plans for today").font(.system(size: 21, weight: .bold))
                activityRow("Everyday", subtitle: "Comfort for your usual day", symbol: "checkmark")
                Divider()
                activityRow("Commute", subtitle: "Time outside between stops", symbol: "mappin.and.ellipse")
                Divider()
                activityRow("Outdoors", subtitle: "Longer stretches outside", symbol: "cloud")
            }.atmoraCard()
            VStack(alignment: .leading, spacing: 14) {
                Text("How warm do you run?").font(.system(size: 21, weight: .bold))
                selectionChips(["Run cold", "In between", "Run warm"], selection: $sensitivity)
            }.atmoraCard()
            VStack(alignment: .leading, spacing: 14) {
                Text("Preferred style").font(.system(size: 21, weight: .bold))
                selectionChips(["Casual", "Sporty", "Smart"], selection: $style)
            }.atmoraCard()
            Button {
                preferences.activity = activity; preferences.sensitivity = sensitivity; preferences.style = style
                dismiss()
            } label: { Label("Apply preferences", systemImage: "checkmark") }.buttonStyle(PillButtonStyle()).padding(.top, 24)
        }
    }
    private func activityRow(_ name: String, subtitle: String, symbol: String) -> some View {
        Button { activity = name } label: {
            HStack(spacing: 14) {
                Image(systemName: activity == name ? "checkmark" : symbol).foregroundStyle(AtmoraStyle.purple).frame(width: 20)
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).font(.subheadline.weight(.semibold))
                    Text(activity == name ? "Selected" : subtitle).font(.caption).foregroundStyle(AtmoraStyle.muted)
                }
                Spacer()
            }.padding(.vertical, 12).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(activity == name ? .isSelected : [])
    }
}

func selectionChips(_ values: [String], selection: Binding<String>) -> some View {
    HStack(spacing: 6) {
        ForEach(values, id: \.self) { value in
            Button { selection.wrappedValue = value } label: { TagChip(text: value, highlighted: selection.wrappedValue == value) }.buttonStyle(.plain)
                .accessibilityAddTraits(selection.wrappedValue == value ? .isSelected : [])
        }
    }
}

func settingsRow(_ title: String, subtitle: String, symbol: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        HStack(spacing: 12) {
            Image(systemName: symbol).foregroundStyle(AtmoraStyle.purple).frame(width: 22)
            VStack(alignment: .leading, spacing: 4) { Text(title).font(.subheadline.weight(.semibold)); Text(subtitle).font(.caption).foregroundStyle(AtmoraStyle.muted) }
            Spacer()
            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(AtmoraStyle.purple)
        }.padding(.vertical, 13).contentShape(Rectangle())
    }.buttonStyle(.plain)
}

struct WelcomeView: View {
    @Binding var personalising: Bool
    @Bindable var preferences: OutfitPreferences
    let city: String
    let onSearch: () -> Void
    let onPreferences: () -> Void
    let onStart: () -> Void
    let onDemo: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    if personalising {
                        HStack(spacing: 12) {
                            RoundButton(symbol: "chevron.left", label: "Welcome") { personalising = false }
                            Text("Make it yours").font(.headline)
                        }.padding(.bottom, 8)
                        Eyebrow(text: "Your preferences")
                        Text("Find your comfort zone").pageTitle()
                        Text("Atmora combines your preferences with the forecast to suggest what to wear.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
                        VStack(alignment: .leading, spacing: 14) {
                            Text("How do you usually feel?").font(.title3.bold())
                            selectionChips(["Run cold", "In between", "Run warm"], selection: $preferences.sensitivity)
                        }.atmoraCard()
                        settingsRow("\(city)", subtitle: "Choose a city for local forecasts", symbol: "mappin.and.ellipse", action: onSearch).atmoraCard()
                        settingsRow(preferences.activity, subtitle: "Change the activity any time", symbol: "tshirt", action: onPreferences).atmoraCard()
                        HStack(spacing: 12) {
                            Image(systemName: "bag").foregroundStyle(AtmoraStyle.purple)
                            VStack(alignment: .leading, spacing: 5) { Text("Start with what you own").font(.subheadline.bold()); Text("Add a first piece now or explore with a sample wardrobe.").font(.caption).foregroundStyle(AtmoraStyle.muted) }
                        }.atmoraCard(AtmoraStyle.lavender)
                    } else {
                        ZStack(alignment: .bottomLeading) {
                            LinearGradient(colors: [AtmoraStyle.ink, Color(red: 0.26, green: 0.21, blue: 0.40)], startPoint: .top, endPoint: .bottom)
                            IsobarLines(color: .white.opacity(0.25))
                            VStack(spacing: -18) {
                                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || scenePhase != .active)) { clock in
                                    WeatherCarouselArtwork(condition: WeatherCondition.samples[1], distance: 0, time: reduceMotion ? 0 : clock.date.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion)
                                }.frame(height: 230)
                                Image("WardrobeJacket").resizable().scaledToFit().frame(height: 160)
                            }.frame(maxWidth: .infinity).padding(.bottom, 35)
                            Eyebrow(text: "Atmora / The isobar edit", color: AtmoraStyle.lime).padding(18)
                        }.frame(height: 420).clipShape(RoundedRectangle(cornerRadius: 28))
                        Eyebrow(text: "Weather × Wardrobe")
                        Text("Dress for the day.").pageTitle()
                        Text("Weather-aware outfits from the clothes you already own.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
                    }
                }.padding(20).frame(maxWidth: 600).frame(maxWidth: .infinity)
            }
            VStack(spacing: 10) {
                Button { if personalising { onStart() } else { personalising = true } } label: {
                    if personalising { Label("Add my first item", systemImage: "plus") } else { Text("Get started") }
                }.buttonStyle(PillButtonStyle())
                Button("Explore the demo", action: onDemo).font(.subheadline.weight(.semibold)).padding(12)
            }.padding(.horizontal, 20).padding(.bottom, 6)
        }
    }
}
