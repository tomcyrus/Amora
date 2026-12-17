import SwiftUI

struct SheetPage<Content: View>: View {
    let title: String
    let content: Content
    @Environment(\.dismiss) private var dismiss
    init(title: String, @ViewBuilder content: () -> Content) { self.title = title; self.content = content() }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                RoundButton(symbol: "chevron.left", label: "Back") { dismiss() }
                Text(title).font(.system(size: 19, weight: .bold))
                Spacer()
            }.padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 12)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) { content }
                    .padding(.horizontal, 20).padding(.bottom, 24)
                    .frame(maxWidth: 600).frame(maxWidth: .infinity)
            }
        }.foregroundStyle(AtmoraStyle.ink).background { GlassBackdrop() }
            .presentationDetents([.large]).presentationDragIndicator(.visible)
    }
}

struct WeatherDetailsView: View {
    let snapshot: LiveWeatherSnapshot
    let preferences: OutfitPreferences
    let isDemo: Bool
    let onOutfit: () -> Void
    @State private var selected = 0
    var body: some View {
        SheetPage(title: "Weather") {
            Eyebrow(text: "\(snapshot.city) / \(isDemo ? "Sample weather" : "Right now")")
            Text("Weather details").pageTitle()
            Text("What the conditions mean for getting dressed.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            WeatherHeroCard(snapshot: snapshot, preferences: preferences, selection: $selected, isDemo: isDemo)
            VStack(spacing: 0) {
                reading("Rain chance", value: snapshot.rainChance.map { "\($0)%" } ?? "Unavailable", symbol: "drop")
                Divider()
                reading("Humidity", value: "\(snapshot.humidity)%", symbol: "humidity")
                Divider()
                reading("Wind", value: "\(snapshot.wind) m/s", symbol: "wind")
                Divider()
                reading("Visibility", value: snapshot.visibility.map { String(format: "%.1f km", Double($0) / 1000) } ?? "Unavailable", symbol: "eye")
                Divider()
                reading("Pressure", value: snapshot.pressure.map { "\($0) hPa" } ?? "Unavailable", symbol: "gauge.with.dots.needle.67percent")
                Divider()
                reading("Sunrise", value: snapshot.sunrise.map { dateText($0, format: "HH:mm", timezone: snapshot.timezone) } ?? "Unavailable", symbol: "sunrise")
                Divider()
                reading("Sunset", value: snapshot.sunset.map { dateText($0, format: "HH:mm", timezone: snapshot.timezone) } ?? "Unavailable", symbol: "sunset")
            }.atmoraCard()
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "tshirt").foregroundStyle(AtmoraStyle.purple)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Dress for how it feels").font(.subheadline.bold())
                    Text(preferences.recommendation(kind: snapshot.forecast[0].kind, temperature: snapshot.feelsLike).explanation)
                        .font(.caption).foregroundStyle(AtmoraStyle.muted)
                }
            }.atmoraCard(AtmoraStyle.lavender)
            if snapshot.forecast.count > 1 {
                Text("3-hour forecast").font(.title3.bold()).padding(.top, 8)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(snapshot.forecast.dropFirst().prefix(12)) { moment in
                            VStack(spacing: 10) {
                                Text(dateText(moment.date, format: "EEE HH:mm", timezone: snapshot.timezone)).font(.caption2)
                                Image(systemName: WeatherCondition.samples[moment.kind].forecastSymbol).foregroundStyle(AtmoraStyle.purple)
                                Text(preferences.temperature(moment.temperature)).font(.headline)
                            }.padding(14).background(.white, in: RoundedRectangle(cornerRadius: 18))
                        }
                    }
                }
            }
            Button(action: onOutfit) { Label("See the outfit", systemImage: "tshirt") }.buttonStyle(PillButtonStyle()).padding(.top, 12)
            if !isDemo { Link("Weather data by OpenWeather", destination: URL(string: "https://openweathermap.org/")!).font(.caption) }
        }
    }
    private func reading(_ title: String, value: String, symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).frame(width: 20).foregroundStyle(AtmoraStyle.purple)
            Text(title).font(.subheadline)
            Spacer()
            Text(value).font(.subheadline.weight(.medium)).foregroundStyle(AtmoraStyle.purple)
        }.padding(.vertical, 13)
    }
}

struct ForecastDetailView: View {
    let snapshot: LiveWeatherSnapshot
    let preferences: OutfitPreferences
    let isDemo: Bool
    @State private var selected = 0
    var body: some View {
        SheetPage(title: "atmora") {
            Text("\(snapshot.days.count)-day forecast").pageTitle()
            Eyebrow(text: "\(snapshot.city) / \(isDemo ? "Sample forecast" : "Daily outlook")")
            WeatherHeroCard(snapshot: snapshot, preferences: preferences, selection: $selected, isDemo: isDemo)
            HStack {
                Eyebrow(text: "Today's range")
                Spacer()
                Text("H \(preferences.temperature(snapshot.high)) / L \(preferences.temperature(snapshot.low))").font(.subheadline.bold())
            }.atmoraCard()
            VStack(alignment: .leading, spacing: 12) {
                Text("Daily outlook").font(.system(size: 22, weight: .bold)).tracking(-0.7)
                ForEach(snapshot.days) { day in
                    Divider()
                    HStack(spacing: 12) {
                        Text(dateText(day.date, format: "EEEE", timezone: snapshot.timezone)).font(.subheadline.weight(.semibold)).frame(width: 94, alignment: .leading)
                        Image(systemName: WeatherCondition.samples[day.kind].forecastSymbol).foregroundStyle(AtmoraStyle.purple)
                        Text(WeatherCondition.samples[day.kind].title.components(separatedBy: " / ").first ?? "Weather")
                            .font(.caption).foregroundStyle(AtmoraStyle.muted).lineLimit(2)
                        Spacer(minLength: 0)
                        VStack(alignment: .trailing, spacing: 4) {
                            Text(preferences.temperature(day.high)).font(.headline)
                            Text(preferences.temperature(day.low)).font(.caption).foregroundStyle(AtmoraStyle.muted)
                        }
                    }.padding(.vertical, 8)
                }
            }.atmoraCard()
            if !isDemo {
                Text("Daily ranges use the available 3-hour forecast readings. The first and last days may cover part of a day.")
                    .font(.caption).foregroundStyle(AtmoraStyle.muted)
                Link("Weather data by OpenWeather", destination: URL(string: "https://openweathermap.org/")!).font(.caption)
            }
        }
    }
}

struct PlacesView: View {
    let service: LiveWeatherStore
    let preferences: OutfitPreferences
    let onSearch: () -> Void
    let onSelect: (WeatherPlace) -> Void
    let onSettings: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Eyebrow(text: "Close by / Anywhere")
            Text("Find weather").pageTitle()
            Button(action: onSearch) {
                HStack(spacing: 12) { Image(systemName: "magnifyingglass"); Text("Search for a city"); Spacer() }
                    .foregroundStyle(AtmoraStyle.muted).padding(18).background(AtmoraStyle.surface, in: RoundedRectangle(cornerRadius: 22))
            }.buttonStyle(.plain)
            if let snapshot = service.snapshot, let moment = snapshot.forecast.first {
                VStack(alignment: .leading, spacing: 12) {
                    Eyebrow(text: service.isDemo ? "Sample place" : "Selected place")
                    HStack {
                        Image(systemName: WeatherCondition.samples[moment.kind].forecastSymbol).font(.title2).foregroundStyle(AtmoraStyle.purple)
                        VStack(alignment: .leading, spacing: 5) { Text(snapshot.city).font(.headline); Text(WeatherCondition.samples[moment.kind].title).font(.caption).foregroundStyle(AtmoraStyle.muted) }
                        Spacer(); Text(preferences.temperature(moment.temperature)).font(.system(size: 32, weight: .light))
                    }
                }.atmoraCard()
            }
            Button { service.useCurrentLocation() } label: { Label(service.isLoading ? "Finding your location…" : "Use my current location", systemImage: "location") }.buttonStyle(PillButtonStyle(primary: false)).disabled(service.isLoading)
            if let message = service.message { Text(message).font(.caption).foregroundStyle(AtmoraStyle.muted) }
            VStack(alignment: .leading, spacing: 12) {
                HStack { Text("Nearby cities").font(.title3.bold()); Spacer(); if service.nearbyLoading { ProgressView() } }
                Text("Around \(service.selectedPlace.name)").font(.caption).foregroundStyle(AtmoraStyle.muted)
                ForEach(service.nearby.prefix(6)) { item in
                    Divider()
                    Button { onSelect(item.place) } label: {
                        HStack(spacing: 14) {
                            Image(systemName: WeatherCondition.samples[item.kind].forecastSymbol).font(.title3).foregroundStyle(AtmoraStyle.purple).frame(width: 28)
                            VStack(alignment: .leading, spacing: 5) { Text(item.place.name).font(.subheadline.bold()); Text("\(Int(item.distance.rounded())) km away · \(WeatherCondition.samples[item.kind].title)").font(.caption).foregroundStyle(AtmoraStyle.muted) }
                            Spacer(); Text(preferences.temperature(item.temperature)).font(.title3.weight(.semibold))
                        }.padding(.vertical, 7).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                if let message = service.nearbyMessage { Text(message).font(.caption).foregroundStyle(AtmoraStyle.muted) }
                if service.nearby.isEmpty && !service.nearbyLoading && service.nearbyMessage == nil { Text("No nearby city readings were returned for this area.").font(.caption).foregroundStyle(AtmoraStyle.muted) }
                Button("Refresh nearby cities") { Task { await service.loadNearby(force: true) } }.font(.caption.weight(.semibold)).disabled(service.nearbyLoading)
            }.atmoraCard()
            VStack(alignment: .leading, spacing: 12) {
                HStack { Text("Saved places").font(.title3.bold()); Spacer(); Eyebrow(text: "\(service.savedPlaces.count) cities") }
                ForEach(service.savedPlaces) { place in
                    Divider()
                    HStack(spacing: 10) {
                        Button { onSelect(place) } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "mappin.and.ellipse").foregroundStyle(AtmoraStyle.purple).frame(width: 24)
                                VStack(alignment: .leading, spacing: 4) { Text(place.name).font(.subheadline.bold()); Text(place.country).font(.caption).foregroundStyle(AtmoraStyle.muted) }
                                Spacer()
                                if let first = service.cached[place.id]?.forecast.first { Text(preferences.temperature(first.temperature)).font(.title3.weight(.semibold)) }
                                else { Image(systemName: "arrow.right").font(.caption) }
                            }.padding(.vertical, 8).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Menu { Button("Remove saved place", role: .destructive) { service.remove(place) } } label: { Image(systemName: "ellipsis").frame(width: 28, height: 44) }.accessibilityLabel("Options for \(place.name)")
                    }
                }
                if service.savedPlaces.isEmpty { Text("Search for a city to keep its forecast close.").font(.subheadline).foregroundStyle(AtmoraStyle.muted) }
            }.atmoraCard()
        }
        .task(id: service.selectedPlace.id) { await service.loadNearby(); await service.loadSavedPlaces() }
        .task(id: service.savedPlaces) { await service.loadSavedPlaces() }
    }
}

struct CitySearchView: View {
    let service: LiveWeatherStore
    let onSelect: (WeatherPlace) -> Void
    @State private var query = ""
    @State private var results: [WeatherPlace] = []
    @State private var searching = false
    @State private var error: String?
    var body: some View {
        SheetPage(title: "Places") {
            Eyebrow(text: "Find your forecast")
            Text("Search for a city").pageTitle()
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass").foregroundStyle(AtmoraStyle.purple)
                TextField("City name", text: $query).autocorrectionDisabled().textInputAutocapitalization(.words)
                    .accessibilityLabel("City name")
                if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }.accessibilityLabel("Clear search") }
            }.padding(18).background(AtmoraStyle.surface, in: RoundedRectangle(cornerRadius: 24))
            if searching { ProgressView("Searching cities…").font(.subheadline).padding() }
            if let error { Text(error).font(.subheadline).foregroundStyle(AtmoraStyle.muted).padding(.vertical) }
            Eyebrow(text: query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Popular cities" : "Search results")
            VStack(spacing: 0) {
                ForEach(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? WeatherPlace.suggestions : results) { place in
                    Button { onSelect(place) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "mappin.and.ellipse").foregroundStyle(AtmoraStyle.purple)
                            VStack(alignment: .leading, spacing: 5) { Text(place.name).font(.subheadline.bold()); Text(place.country).font(.caption).foregroundStyle(AtmoraStyle.muted) }
                            Spacer()
                            Image(systemName: "plus").foregroundStyle(AtmoraStyle.purple)
                        }.padding(.vertical, 16).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Divider()
                }
                if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !searching && error == nil && results.isEmpty {
                    Text("No cities found. Try a city and country, such as Rome, IT.").font(.subheadline).padding(.vertical, 20)
                }
            }.atmoraCard()
        }
        .task(id: query) {
            let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
            results = []; error = nil; searching = false
            guard !term.isEmpty else { return }
            searching = true
            do {
                try await Task.sleep(for: .milliseconds(350))
                let found = try await service.client.search(term)
                try Task.checkCancellation()
                results = found; searching = false
            } catch {
                guard !Task.isCancelled else { return }
                searching = false
                self.error = (error as? OpenWeatherError)?.localizedDescription ?? "City search is unavailable. Try again or choose a popular city."
            }
        }
    }
}

struct HourlyForecastRow: View {
    let snapshot: LiveWeatherSnapshot
    let preferences: OutfitPreferences
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Next 24 hours", systemImage: "clock").font(.subheadline.weight(.semibold))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 23) {
                    ForEach(snapshot.forecast.prefix(9)) { moment in
                        VStack(spacing: 12) {
                            Text(moment.id == 0 ? "Now" : dateText(moment.date, format: "HH:mm", timezone: snapshot.timezone)).font(.caption)
                            Image(systemName: WeatherCondition.samples[moment.kind].forecastSymbol).font(.title3).foregroundStyle(AtmoraStyle.purple)
                            Text(preferences.temperature(moment.temperature)).font(.subheadline.weight(.semibold))
                        }
                    }
                }
            }
            Eyebrow(text: "3-hour forecast intervals")
        }.atmoraCard()
    }
}
