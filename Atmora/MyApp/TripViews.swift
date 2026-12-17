import SwiftUI

struct TripsView: View {
    let store: TripStore
    let weather: LiveWeatherStore
    let wardrobe: WardrobeStore
    let preferences: OutfitPreferences
    @State private var creating = false
    @State private var selected: TripPlan?
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Eyebrow(text: "Atmora / Trips")
            HStack { Text("Go prepared.").pageTitle(); Spacer(); RoundButton(symbol: "plus", label: "Plan a trip") { creating = true } }
            Text("A forecast, an outfit, and a little less to pack.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            if store.trips.isEmpty {
                VStack(alignment: .leading, spacing: 20) {
                    ZStack {
                        AtmoraStyle.lavender
                        IsobarLines()
                        Image(systemName: "suitcase.rolling").font(.system(size: 78, weight: .ultraLight)).foregroundStyle(AtmoraStyle.purple)
                    }.frame(height: 220).clipShape(RoundedRectangle(cornerRadius: 24))
                    Text("Where are you heading?").font(.title2.bold())
                    Text("Tell us about your destination, dates, and plans. We’ll bring your forecast and wardrobe together.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
                    Button { creating = true } label: { Label("Plan a trip", systemImage: "plus") }.buttonStyle(PillButtonStyle())
                }.atmoraCard()
            }
            ForEach(store.trips) { trip in
                Button { selected = trip } label: {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Image(systemName: "suitcase").foregroundStyle(AtmoraStyle.purple)
                            Text(trip.place.name).font(.title2.bold())
                            Spacer(); Image(systemName: "arrow.up.right").font(.caption)
                        }
                        Text("\(trip.days.first.map { TripStore.displayDay($0.day) } ?? trip.start.formatted(date: .abbreviated, time: .omitted)) – \(trip.days.last.map { TripStore.displayDay($0.day) } ?? trip.end.formatted(date: .abbreviated, time: .omitted))").font(.subheadline)
                        Text("\(trip.days.count) days · \(trip.luggage)").font(.caption).foregroundStyle(AtmoraStyle.muted)
                        HStack(spacing: 10) {
                            ForEach(trip.days.prefix(7)) { day in
                                Image(systemName: day.kind.map { WeatherCondition.samples[$0].forecastSymbol } ?? "calendar.badge.clock").foregroundStyle(AtmoraStyle.purple)
                            }
                            Spacer()
                        }
                    }.atmoraCard()
                }.buttonStyle(.plain)
            }
            if let message = store.message { Text(message).font(.caption).foregroundStyle(AtmoraStyle.muted) }
        }
        .sheet(isPresented: $creating) { TripFormView(store: store, weather: weather, wardrobe: wardrobe, preferences: preferences) }
        .sheet(item: $selected) { trip in TripDetailView(plan: trip, store: store, weather: weather, wardrobe: wardrobe, preferences: preferences) }
    }
}

struct TripFormView: View {
    let store: TripStore
    let weather: LiveWeatherStore
    let wardrobe: WardrobeStore
    let preferences: OutfitPreferences
    @State private var destination: WeatherPlace?
    @State private var start = Calendar.current.startOfDay(for: .now)
    @State private var end = Calendar.current.date(byAdding: .day, value: 2, to: .now)!
    @State private var activities: Set<String> = ["City walks"]
    @State private var luggage = "Carry-on only"
    @State private var searching = false
    @State private var loading = false
    @State private var message: String?
    @State private var result: TripPlan?
    var body: some View {
        SheetPage(title: "New trip") {
            Eyebrow(text: "A little planning / A better trip")
            Text("Plan a trip").pageTitle()
            Text("Tell Atmora what you’ll be doing and where.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            VStack(alignment: .leading, spacing: 18) {
                settingsRow("Where are you going?", subtitle: destination.map { "\($0.name), \($0.country)" } ?? "Choose a destination", symbol: "mappin.and.ellipse") { searching = true }
                Divider()
                Text("When are you going?").font(.headline)
                DatePicker("Departure", selection: $start, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date)
                DatePicker("Return", selection: $end, in: start...(Calendar.current.date(byAdding: .day, value: 29, to: start)!), displayedComponents: .date)
                Divider()
                Eyebrow(text: "What will you do?")
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 8) {
                    ForEach(["City walks", "Dining out", "Hiking", "Beach"], id: \.self) { activity in
                        Button { if activities.contains(activity) { activities.remove(activity) } else { activities.insert(activity) } } label: {
                            TagChip(text: activity, highlighted: activities.contains(activity)).frame(maxWidth: .infinity, alignment: .leading)
                        }.buttonStyle(.plain).accessibilityAddTraits(activities.contains(activity) ? .isSelected : [])
                    }
                }
                Eyebrow(text: "How do you pack?")
                selectionChips(["Carry-on only", "Checked bag"], selection: $luggage)
            }.atmoraCard()
            HStack(spacing: 12) {
                Image(systemName: "calendar.badge.checkmark").foregroundStyle(AtmoraStyle.purple)
                Text("Daily outfits use available forecast dates. Longer-range days stay marked as awaiting forecast.").font(.caption).foregroundStyle(AtmoraStyle.muted)
            }.atmoraCard(AtmoraStyle.lavender)
            if loading { ProgressView("Checking the destination forecast…").padding() }
            if let message { Text(message).font(.caption).foregroundStyle(AtmoraStyle.muted) }
            Button { Task { await generate() } } label: { Label("See forecast & packing", systemImage: "arrow.right") }.buttonStyle(PillButtonStyle()).disabled(destination == nil || activities.isEmpty || loading || end < start)
        }
        .onChange(of: start) { _, value in if end < value { end = value }; let maximum = Calendar.current.date(byAdding: .day, value: 29, to: value)!; if end > maximum { end = maximum } }
        .sheet(isPresented: $searching) { CitySearchView(service: weather) { destination = $0; searching = false } }
        .sheet(item: $result) { plan in TripDetailView(plan: plan, store: store, weather: weather, wardrobe: wardrobe, preferences: preferences) }
    }
    private func generate() async {
        guard let destination else { return }
        loading = true; message = nil
        defer { loading = false }
        do {
            let (snapshot, _) = try await weather.client.weather(for: destination)
            result = TripStore.make(place: destination, start: start, end: end, activities: activities.sorted(), luggage: luggage, snapshot: snapshot, wardrobe: wardrobe, preferences: preferences)
        } catch { message = "The trip forecast could not be loaded. Check your connection and try again." }
    }
}

struct TripDetailView: View {
    @State var plan: TripPlan
    let store: TripStore
    let weather: LiveWeatherStore
    let wardrobe: WardrobeStore
    let preferences: OutfitPreferences
    @State private var saved = false
    @State private var refreshing = false
    @State private var message: String?
    @State private var confirmDelete = false
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        SheetPage(title: "Trip forecast & packing") {
            Eyebrow(text: "\(plan.days.count) days / \(plan.luggage)")
            Text("\(plan.place.name) packing").pageTitle()
            Text(plan.activities.joined(separator: " · ")).font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            VStack(alignment: .leading, spacing: 16) {
                Label("Forecast & daily outfits", systemImage: "cloud.sun").font(.headline)
                ForEach(plan.days) { day in
                    Divider()
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: day.kind.map { WeatherCondition.samples[$0].forecastSymbol } ?? "calendar.badge.clock").font(.title3).foregroundStyle(AtmoraStyle.purple)
                            Text(TripStore.displayDay(day.day)).font(.subheadline.bold())
                            Spacer()
                            if let high = day.high, let low = day.low { Text("\(preferences.temperature(high)) / \(preferences.temperature(low))").font(.subheadline.bold()) }
                        }
                        Text(day.guidance).font(.caption).foregroundStyle(AtmoraStyle.muted)
                        let pieces = day.garmentIDs.compactMap { id in wardrobe.visibleGarments.first { $0.id == id } }
                        if !pieces.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) { ForEach(pieces) { item in GarmentTile(item: item, store: wardrobe, compact: true).frame(width: 92) } }
                            }
                        } else if day.kind != nil { Text("Add weather-tagged clothing to build this day’s outfit.").font(.caption).foregroundStyle(AtmoraStyle.purple) }
                    }
                }
            }.atmoraCard()
            VStack(alignment: .leading, spacing: 14) {
                Label("Packing checklist", systemImage: "suitcase").font(.headline)
                ForEach(plan.packingIDs, id: \.self) { id in
                    if let item = wardrobe.visibleGarments.first(where: { $0.id == id }) {
                        packingRow(id: id, title: item.name, subtitle: plan.luggage == "Carry-on only" ? "Reuse across your daily looks" : item.category.rawValue)
                    }
                }
                ForEach(plan.extras, id: \.self) { extra in packingRow(id: "extra:" + extra, title: extra, subtitle: "Suggested for your plans") }
                if plan.packingIDs.isEmpty && plan.extras.isEmpty { Text("Your packing list will fill in as forecasts and wardrobe pieces become available.").font(.subheadline).foregroundStyle(AtmoraStyle.muted) }
            }.atmoraCard()
            Text("Forecast checked \(plan.updated.formatted(date: .abbreviated, time: .shortened)). Refresh before you leave.").font(.caption).foregroundStyle(AtmoraStyle.muted)
            if let message { Text(message).font(.caption).foregroundStyle(AtmoraStyle.muted) }
            if let message = store.message { Text(message).font(.caption).foregroundStyle(AtmoraStyle.muted) }
            Button { saved = store.save(plan) } label: { Label(saved || store.trips.contains(where: { $0.id == plan.id }) ? "Save changes" : "Save trip", systemImage: "checkmark") }.buttonStyle(PillButtonStyle())
            Button { Task { await refresh() } } label: { Label(refreshing ? "Refreshing…" : "Refresh trip forecast", systemImage: "arrow.clockwise") }.buttonStyle(PillButtonStyle(primary: false)).disabled(refreshing)
            if store.trips.contains(where: { $0.id == plan.id }) { Button("Delete trip", role: .destructive) { confirmDelete = true }.frame(maxWidth: .infinity).padding() }
        }
        .confirmationDialog("Delete this saved trip?", isPresented: $confirmDelete, titleVisibility: .visible) { Button("Delete trip", role: .destructive) { store.remove(plan); dismiss() } }
    }
    private func packingRow(id: String, title: String, subtitle: String) -> some View {
        Button {
            if plan.packed.contains(id) { plan.packed.remove(id) } else { plan.packed.insert(id) }
            if store.trips.contains(where: { $0.id == plan.id }) { store.save(plan) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: plan.packed.contains(id) ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(AtmoraStyle.purple)
                VStack(alignment: .leading, spacing: 4) { Text(title).font(.subheadline.weight(.semibold)); Text(subtitle).font(.caption).foregroundStyle(AtmoraStyle.muted) }
                Spacer()
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(plan.packed.contains(id) ? .isSelected : [])
    }
    private func refresh() async {
        refreshing = true; defer { refreshing = false }
        do {
            let (snapshot, _) = try await weather.client.weather(for: plan.place)
            let revised = TripStore.make(place: plan.place, start: plan.start, end: plan.end, activities: plan.activities, luggage: plan.luggage, snapshot: snapshot, wardrobe: wardrobe, preferences: preferences, dayKeys: plan.days.map(\.day))
            plan = TripPlan(id: plan.id, place: plan.place, start: plan.start, end: plan.end, activities: plan.activities, luggage: plan.luggage, days: revised.days, packed: plan.packed, updated: .now)
            if store.trips.contains(where: { $0.id == plan.id }) { store.save(plan) }
        } catch { message = "Could not refresh the trip forecast. Your saved plan is still available." }
    }
}
