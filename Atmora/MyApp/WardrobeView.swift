import SwiftUI

/// Each garment occupies its own region; a dress replaces both the top and bottom.
struct WardrobeOutfit: View {
    let store: WardrobeStore
    private let pedestal = WardrobeGarment(id: "pedestal", name: "Platform", category: .shoes,
        asset: "WardrobePlatform", crop: CGRect(x: 0.12, y: 0.30, width: 0.76, height: 0.56))

    var body: some View {
        GeometryReader { geometry in
            let height = min(geometry.size.height, geometry.size.width * 1776 / 880)
            let width = height * 880 / 1776
            ZStack(alignment: .topLeading) {
                if let image = pedestal.image() {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(width: width, height: height * 0.12)
                        .position(x: width / 2, y: height * 0.94)
                        .accessibilityHidden(true)
                }
                ForEach(GarmentCategory.allCases) { category in
                    if let garment = store.selected(category), let image = store.images[garment.id] {
                        let region = garment.id == "coat"
                            ? CGRect(x: 0.15, y: 0.155, width: 0.7, height: 0.53)
                            : category.region
                        Image(uiImage: image)
                            .resizable().scaledToFit()
                            .frame(width: width * region.width, height: height * region.height)
                            .shadow(color: .black.opacity(garment.png == nil ? 0 : 0.35), radius: 5, x: 3, y: 5)
                            .position(x: width * region.midX, y: height * region.midY)
                            .zIndex(category == .head ? 3 : category == .top ? 2 : 1)
                            .accessibilityLabel(garment.name)
                    }
                }
            }
            .frame(width: width, height: height)
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}


struct WardrobeView: View {
    let store: WardrobeStore
    let onSample: () -> Void
    let onAdd: () -> Void
    let onSelect: (WardrobeGarment) -> Void
    @State private var filter = "All"
    private let filters = ["All", "Outerwear", "Bottoms", "Shoes", "Headwear"]
    private var items: [WardrobeGarment] {
        store.visibleGarments.filter { item in
            switch filter {
            case "Outerwear": item.category == .top || item.category == .dress
            case "Bottoms": item.category == .bottom
            case "Shoes": item.category == .shoes
            case "Headwear": item.category == .head
            default: true
            }
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AppHeader(actionSymbol: "plus", actionLabel: "Add an item", action: onAdd)
            Eyebrow(text: "\(store.visibleGarments.count.formatted(.number.precision(.integerLength(2)))) pieces")
            Text("Wardrobe").pageTitle()
            Text("The clothes behind your recommendations.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            if store.visibleGarments.isEmpty {
                ZStack {
                    AtmoraStyle.cardGradient
                    IsobarLines()
                    Image("WardrobeJacket").resizable().scaledToFit().padding(40)
                }.frame(height: 320).clipShape(RoundedRectangle(cornerRadius: 26))
                HStack(spacing: 12) {
                    Image(systemName: "sparkles").foregroundStyle(AtmoraStyle.purple)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("A clean cutout, automatically").font(.subheadline.bold())
                        Text("Atmora removes the background. Add weather tags before saving.").font(.caption).foregroundStyle(AtmoraStyle.muted)
                    }
                }.atmoraCard(AtmoraStyle.lavender)
                Button(action: onAdd) { Label("Add my first item", systemImage: "plus") }.buttonStyle(PillButtonStyle())
                Button("Explore the sample wardrobe", action: onSample).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding()
            } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(filters, id: \.self) { value in
                        Button { filter = value } label: { TagChip(text: value, highlighted: filter == value) }.buttonStyle(.plain)
                            .accessibilityAddTraits(filter == value ? .isSelected : [])
                    }
                }
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(items) { item in
                    Button { onSelect(item) } label: { GarmentTile(item: item, store: store) }.buttonStyle(.plain)
                }
                Button(action: onAdd) {
                    VStack(spacing: 12) { Image(systemName: "plus").font(.title2); Text("Add an item").font(.subheadline.weight(.semibold)) }
                        .foregroundStyle(AtmoraStyle.purple).frame(maxWidth: .infinity).frame(height: 180)
                        .background(.white, in: RoundedRectangle(cornerRadius: 22))
                }.buttonStyle(.plain)
            }
            }
        }
    }
}

struct GarmentTile: View {
    let item: WardrobeGarment
    let store: WardrobeStore
    var compact = false
    var body: some View {
        VStack(spacing: 4) {
            if let image = store.images[item.id] {
                Image(uiImage: image).resizable().scaledToFit().frame(height: compact ? 78 : 134).padding(.horizontal, compact ? 6 : 12)
            } else { Image(systemName: "tshirt").frame(height: compact ? 78 : 134) }
            Text(item.name).font(.system(size: compact ? 10 : 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
        }.padding(.vertical, 12).frame(maxWidth: .infinity)
            .background(item.id == "knit" || item.id == "sweater" ? AtmoraStyle.warmSurface : AtmoraStyle.lavender, in: RoundedRectangle(cornerRadius: 20))
    }
}

struct OutfitCollage: View {
    let store: WardrobeStore
    let onPreview: () -> Void
    private var pieces: [WardrobeGarment] { store.outfitItems.filter { $0.category != .head } }
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottomTrailing) {
                AtmoraStyle.cardGradient
                IsobarLines()
                Eyebrow(text: "01 / Look preview").frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(18)
                HStack(spacing: 12) {
                    if let top = pieces.first(where: { $0.category == .top || $0.category == .dress }) {
                        VStack(alignment: .leading, spacing: 6) {
                            Eyebrow(text: "01 / Layer")
                            Spacer(minLength: 0)
                            garmentImage(top).frame(maxWidth: .infinity, maxHeight: .infinity)
                            Spacer(minLength: 0)
                        }.padding(12).frame(width: geo.size.width * 0.46, height: geo.size.height * 0.72)
                            .background(AtmoraStyle.warmSurface, in: RoundedRectangle(cornerRadius: 24))
                    }
                    VStack(spacing: 10) {
                        if let bottom = pieces.first(where: { $0.category == .bottom }) {
                            garmentImage(bottom).frame(height: geo.size.height * 0.40)
                            Eyebrow(text: "02 / Trousers")
                        }
                        if let shoes = pieces.first(where: { $0.category == .shoes }) {
                            garmentImage(shoes).frame(height: geo.size.height * 0.18)
                            Eyebrow(text: "03 / Shoes")
                        }
                    }.frame(maxWidth: .infinity)
                }.padding(18).padding(.top, 30).frame(width: geo.size.width, height: geo.size.height)
                RoundButton(symbol: "arrow.up.left.and.arrow.down.right", label: "Look preview", action: onPreview).padding(14)
            }.clipShape(RoundedRectangle(cornerRadius: 26))
        }
    }
    private func garmentImage(_ item: WardrobeGarment) -> some View {
        Group {
            if let image = store.images[item.id] { Image(uiImage: image).resizable().scaledToFit() }
            else { Image(systemName: "tshirt").resizable().scaledToFit() }
        }.accessibilityLabel(item.name)
    }
}

struct OutfitPreviewView: View {
    let store: WardrobeStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        SheetPage(title: "Look preview") {
            Eyebrow(text: "Today / \(store.outfitItems.count) pieces")
            Text("A closer look").pageTitle()
            ZStack {
                AtmoraStyle.cardGradient
                IsobarLines()
                WardrobeOutfit(store: store).padding(16)
            }.frame(height: 450).clipShape(RoundedRectangle(cornerRadius: 26))
            VStack(spacing: 0) {
                ForEach(store.outfitItems) { item in
                    HStack(spacing: 12) {
                        Image(systemName: "tshirt").foregroundStyle(AtmoraStyle.purple)
                        VStack(alignment: .leading, spacing: 4) { Text(item.name).font(.subheadline.weight(.semibold)); Text(item.category.rawValue).font(.caption).foregroundStyle(AtmoraStyle.muted) }
                        Spacer()
                    }.padding(.vertical, 12)
                    if item.id != store.outfitItems.last?.id { Divider() }
                }
            }.atmoraCard()
            Button("Back to outfit") { dismiss() }.buttonStyle(PillButtonStyle())
        }
    }
}

struct GarmentDetailView: View {
    @State var item: WardrobeGarment
    let store: WardrobeStore
    let onOutfit: () -> Void
    let onRemove: (WardrobeGarment) -> Void
    @State private var showing3D = false
    @State private var confirmingRemoval = false
    @State private var editing = false
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        SheetPage(title: editing ? "Edit item tags" : "Item details") {
            Eyebrow(text: "Wardrobe / \(item.category.rawValue)")
            HStack {
                Text(item.name).pageTitle()
                Spacer()
                RoundButton(symbol: "slider.horizontal.3", label: "Edit item tags") { editing.toggle() }
            }
            ZStack(alignment: .topLeading) {
                AtmoraStyle.cardGradient
                IsobarLines()
                Eyebrow(text: "01 / View / Front").padding(18)
                if let image = store.images[item.id] {
                    Image(uiImage: image).resizable().scaledToFit().padding(42).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }.frame(height: 370).clipShape(RoundedRectangle(cornerRadius: 26))
            if editing {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Make it yours").font(.headline)
                    TextField("Item name", text: $item.name).textFieldStyle(.roundedBorder)
                    Picker("Weather tag", selection: Binding(get: { item.suitableWeather ?? .mild }, set: { item.suitableWeather = $0 })) {
                        ForEach(ClothingWeather.allCases) { tag in Text(tag.rawValue).tag(tag) }
                    }.pickerStyle(.menu)
                    Text("Weather tags help Atmora include your items in recommendations.").font(.caption).foregroundStyle(AtmoraStyle.muted)
                }.atmoraCard()
                Button { store.update(item); editing = false } label: { Label("Save changes", systemImage: "checkmark") }
                    .buttonStyle(PillButtonStyle()).disabled(item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Weather tags").font(.title3.bold())
                    TagChip(text: item.suitableWeather?.rawValue ?? "All conditions", highlighted: true)
                    Text("Category").font(.subheadline.bold())
                    Text(item.category.rawValue).font(.caption).foregroundStyle(AtmoraStyle.muted)
                }.atmoraCard()
                Button { showing3D = true } label: { Label(item.modelFilename == nil ? "Interactive photo preview" : "Explore 3D model", systemImage: "cube.transparent") }.buttonStyle(PillButtonStyle(primary: false))
                Button { store.wear(item); onOutfit(); dismiss() } label: { Label("Wear this piece", systemImage: "tshirt") }.buttonStyle(PillButtonStyle())
            }
            Button(role: .destructive) { confirmingRemoval = true } label: { Label("Delete garment", systemImage: "trash") }.frame(maxWidth: .infinity).padding()
        }
        .sheet(isPresented: $showing3D) { Garment3DView(item: item, store: store) }
        .confirmationDialog("Delete \(item.name)?", isPresented: $confirmingRemoval, titleVisibility: .visible) {
            Button("Delete garment", role: .destructive) { onRemove(item); dismiss() }
            Button("Keep garment", role: .cancel) {}
        } message: { Text("It will be removed from your wardrobe, saved looks, and packing lists. You can restore it from Recently removed.") }
    }
}

struct SavedOutfitsView: View {
    let saved: SavedOutfitStore
    let wardrobe: WardrobeStore
    let onSelect: (SavedOutfit) -> Void
    var body: some View {
        SheetPage(title: "Outfits") {
            Eyebrow(text: "\(saved.outfits.count) saved")
            Text("Saved outfits").pageTitle()
            Text("The combinations you want to wear again.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            if saved.outfits.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "heart").font(.system(size: 44, weight: .ultraLight)).foregroundStyle(AtmoraStyle.purple)
                    Text("A little inspiration, kept").font(.title3.bold())
                    Text("Tap Save outfit on a recommendation to find it here.").font(.subheadline).multilineTextAlignment(.center).foregroundStyle(AtmoraStyle.muted)
                }.padding(30).frame(maxWidth: .infinity).frame(height: 280).background(AtmoraStyle.lavender, in: RoundedRectangle(cornerRadius: 26))
            }
            ForEach(saved.outfits) { outfit in
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        ForEach(outfit.garmentIDs, id: \.self) { id in
                            if let item = wardrobe.visibleGarments.first(where: { $0.id == id }) {
                                GarmentTile(item: item, store: wardrobe, compact: true)
                            }
                        }
                    }
                    HStack {
                        Button { onSelect(outfit) } label: {
                            VStack(alignment: .leading, spacing: 5) { Text(outfit.title).font(.headline); Text("\(outfit.garmentIDs.count) wardrobe pieces").font(.caption).foregroundStyle(AtmoraStyle.muted) }.frame(maxWidth: .infinity, alignment: .leading)
                        }.buttonStyle(.plain)
                        Button { saved.toggle(title: outfit.title, ids: outfit.garmentIDs) } label: { Image(systemName: "heart.fill").frame(width: 44, height: 44) }.accessibilityLabel("Unsave \(outfit.title)")
                    }
                }.atmoraCard()
            }
        }
    }
}
