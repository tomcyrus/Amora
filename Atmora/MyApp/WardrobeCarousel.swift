import SwiftUI

struct WardrobeCarousel: View {
    let store: WardrobeStore
    var suggestedItems: [WardrobeGarment]? = nil
    private var items: [WardrobeGarment] { suggestedItems ?? store.garments }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var focusedID = "jacket"
    @State private var drag: CGFloat = 0
    private let lime = Color(red: 0.79, green: 1, blue: 0.34)

    private var focusedIndex: Int {
        items.firstIndex(where: { $0.id == focusedID }) ?? 0
    }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geometry in
                let spacing = max(80, geometry.size.width * 0.28)
                let cardWidth = min(150, geometry.size.width * 0.38)
                ZStack {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        let distance = wrappedDistance(index) + drag / spacing
                        let depth = min(abs(distance), 3)
                        let visible = abs(distance) < 2.8
                        Button { select(index) } label: {
                            VStack(spacing: 6) {
                                if let image = store.images[item.id] {
                                    Image(uiImage: image)
                                        .resizable().scaledToFit()
                                        .frame(height: 126)
                                        .shadow(color: .black.opacity(0.35), radius: 7, y: 7)
                                }
                                Text(item.name)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                                    .frame(height: 30)
                                Circle()
                                    .fill(store.selection[item.category.rawValue] == item.id ? lime : .clear)
                                    .frame(width: 5, height: 5)
                            }
                            .padding(10)
                            .frame(width: cardWidth, height: 192)
                            .background {
                                FrostedSurface(shape: RoundedRectangle(cornerRadius: 22))
                                    .padding(.top, 24)
                            }
                            .contentShape(RoundedRectangle(cornerRadius: 22))
                        }
                        .buttonStyle(.plain)
                        .rotation3DEffect(.degrees(reduceMotion ? 0 : Double(max(-1, min(1, distance))) * -48),
                                          axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                        .scaleEffect(reduceMotion ? 1 : 1 - depth * 0.12)
                        .offset(x: distance * spacing, y: reduceMotion ? 0 : depth * 7)
                        .opacity(visible ? max(0.25, 1 - depth * 0.22) : 0)
                        .zIndex(10 - depth)
                        .allowsHitTesting(visible)
                        .accessibilityHidden(!visible)
                        .accessibilityLabel("Wear \(item.name)")
                        .accessibilityAddTraits(item.id == focusedID ? .isSelected : [])
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
                .contentShape(Rectangle())
                .simultaneousGesture(
                    DragGesture(minimumDistance: 12)
                        .onChanged { value in
                            guard abs(value.translation.width) > abs(value.translation.height) else { return }
                            drag = max(-spacing * 1.8, min(spacing * 1.8, value.translation.width))
                        }
                        .onEnded { value in
                            guard abs(value.translation.width) > abs(value.translation.height) else {
                                withAnimation(.easeOut(duration: 0.2)) { drag = 0 }
                                return
                            }
                            let travel = value.predictedEndTranslation.width / spacing
                            let step = max(-2, min(2, Int((-travel).rounded())))
                            select(focusedIndex + step)
                        }
                )
                .clipped()
            }
            .frame(height: 222)

            HStack(spacing: 22) {
                Button { select(focusedIndex - 1) } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Previous clothing item")
                Text("\(focusedIndex + 1) / \(items.count)")
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                Button { select(focusedIndex + 1) } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Next clothing item")
            }
            .buttonStyle(.plain)
        }
        .onChange(of: items.map(\.id), initial: true) { _, ids in
            if !ids.contains(focusedID) {
                focusedID = ids.first ?? ""
                drag = 0
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Clothing carousel")
        .sensoryFeedback(.selection, trigger: focusedID)
        .accessibilityAdjustableAction { direction in
            select(focusedIndex + (direction == .increment ? 1 : -1))
        }
    }

    // Wrap at the back of the carousel, where cards are hidden.
    private func wrappedDistance(_ index: Int) -> CGFloat {
        let count = items.count
        guard count > 0 else { return 0 }
        var delta = index - focusedIndex
        if delta > count / 2 { delta -= count }
        if delta < -(count / 2) { delta += count }
        return CGFloat(delta)
    }

    private func select(_ index: Int) {
        let count = items.count
        guard count > 0 else { return }
        let wrapped = (index % count + count) % count
        let item = items[wrapped]
        withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.82)) {
            focusedID = item.id
            drag = 0
        }
        store.wear(item)
    }
}

#Preview {
    WardrobeCarousel(store: WardrobeStore())
        .background { GlassBackdrop() }
        .preferredColorScheme(.dark)
}
