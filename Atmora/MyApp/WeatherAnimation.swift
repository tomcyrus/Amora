import SwiftUI

struct WeatherCondition: Identifiable {
    let id: Int
    let title: String
    let asset: String

    var symbol: String? {
        switch id {
        case 3, 11, 18: "snowflake"
        case 8: "moon.stars.fill"
        case 12: "cloud.hail.fill"
        case 4, 13: "wind"
        case 14: "cloud.fog.fill"
        case 15: "sun.dust.fill"
        case 16: "thermometer.sun.fill"
        case 17: "hurricane"
        default: nil
        }
    }

    var clothing: String {
        switch id {
        case 0, 6, 7, 21, 34: "T-shirt, shorts & sunglasses"
        case 4: "Casual shirt & trousers"
        case 2, 19: "Cardigan & jeans"
        case 1, 9, 20, 22, 23: "Raincoat & waterproof shoes"
        case 13: "Windbreaker & trousers"
        case 3, 11, 28, 29, 30, 31, 32, 33: "Puffer jacket, gloves & boots"
        case 14: "Jacket & reflective clothing"
        case 18: "Thermal layers & winter coat"
        case 16: "Breathable linen & cap"
        case 5, 10, 12, 17, 24, 25, 26, 27: "Stay indoors if possible"
        case 15, 35, 36: "Covered clothing; stay sheltered"
        default: "Light jacket & trousers"
        }
    }

    static let samples = [
        WeatherCondition(id: 0, title: "Sunny / Clear", asset: "Weather3D00"),
        WeatherCondition(id: 1, title: "Rain", asset: "Weather3D07"),
        WeatherCondition(id: 2, title: "Cloudy / Overcast", asset: "Weather3D04"),
        WeatherCondition(id: 3, title: "Snow", asset: "Weather3D18"),
        WeatherCondition(id: 4, title: "Breezy", asset: "Weather3D27"),
        WeatherCondition(id: 5, title: "Thunderstorm", asset: "Weather3D12"),
        WeatherCondition(id: 6, title: "Mostly Clear", asset: "Weather3D01"),
        WeatherCondition(id: 7, title: "Partly Cloudy", asset: "Weather3D02"),
        WeatherCondition(id: 8, title: "Clear Night", asset: "Weather3D05"),
        WeatherCondition(id: 9, title: "Drizzle", asset: "Weather3D06"),
        WeatherCondition(id: 10, title: "Lightning", asset: "Weather3D12"),
        WeatherCondition(id: 11, title: "Heavy Snow", asset: "Weather3D19"),
        WeatherCondition(id: 12, title: "Hail", asset: "Weather3D26"),
        WeatherCondition(id: 13, title: "Windy", asset: "Weather3D28"),
        WeatherCondition(id: 14, title: "Foggy", asset: "Weather3D29"),
        WeatherCondition(id: 15, title: "Dust Storm", asset: "Weather3D33"),
        WeatherCondition(id: 16, title: "Extreme Heat", asset: "Weather3D34"),
        WeatherCondition(id: 17, title: "Hurricane", asset: "Weather3D16"),
        WeatherCondition(id: 18, title: "Extreme Cold", asset: "Weather3D35"),
        WeatherCondition(id: 19, title: "Mostly Cloudy", asset: "Weather3D03"),
        WeatherCondition(id: 20, title: "Heavy Rain", asset: "Weather3D08"),
        WeatherCondition(id: 21, title: "Sun Showers", asset: "Weather3D09"),
        WeatherCondition(id: 22, title: "Freezing Drizzle", asset: "Weather3D10"),
        WeatherCondition(id: 23, title: "Freezing Rain", asset: "Weather3D11"),
        WeatherCondition(id: 24, title: "Isolated Thunderstorms", asset: "Weather3D13"),
        WeatherCondition(id: 25, title: "Scattered Thunderstorms", asset: "Weather3D14"),
        WeatherCondition(id: 26, title: "Strong Storms", asset: "Weather3D15"),
        WeatherCondition(id: 27, title: "Tropical Storm", asset: "Weather3D17"),
        WeatherCondition(id: 28, title: "Flurries", asset: "Weather3D20"),
        WeatherCondition(id: 29, title: "Sun Flurries", asset: "Weather3D21"),
        WeatherCondition(id: 30, title: "Blowing Snow", asset: "Weather3D22"),
        WeatherCondition(id: 31, title: "Blizzard", asset: "Weather3D23"),
        WeatherCondition(id: 32, title: "Sleet", asset: "Weather3D24"),
        WeatherCondition(id: 33, title: "Wintry Mix", asset: "Weather3D25"),
        WeatherCondition(id: 34, title: "Haze", asset: "Weather3D30"),
        WeatherCondition(id: 35, title: "Smoky", asset: "Weather3D31"),
        WeatherCondition(id: 36, title: "Blowing Dust", asset: "Weather3D32")
    ]
}

private struct WeatherCarousel: View {
    @Binding var selection: Int
    let forecast: [ForecastMoment]
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.atmoraMotionDisabled) private var appReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || appReduceMotion }
    @Environment(\.scenePhase) private var scenePhase
    @State private var drag: CGFloat = 0

    var body: some View {
        GeometryReader { geometry in
            let spacing = max(1, geometry.size.width * 0.61)
            TimelineView(.animation(minimumInterval: 1.0 / 60, paused: reduceMotion || scenePhase != .active)) { timeline in
                let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(forecast.filter { abs($0.id - selection) <= 2 }) { moment in
                        let condition = WeatherCondition.samples[moment.kind]
                        let distance = CGFloat(moment.id - selection) + drag / spacing
                        WeatherCarouselArtwork(condition: condition, distance: distance,
                                               time: time, reduceMotion: reduceMotion)
                            .frame(width: geometry.size.width * 0.80, height: geometry.size.height)
                            .offset(x: distance * spacing)
                            .zIndex(3 - Double(abs(distance)))
                            .onTapGesture { select(moment.id) }
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 15)
                        .onChanged { value in
                            if abs(value.translation.width) > abs(value.translation.height) {
                                let proposed = value.translation.width
                                let atEdge = (selection == 0 && proposed > 0) || (selection == forecast.count - 1 && proposed < 0)
                                drag = proposed * (atEdge ? 0.25 : 1)
                            }
                        }
                        .onEnded { value in
                            guard abs(value.translation.width) > abs(value.translation.height) else {
                                withAnimation(.spring(response: 0.55, dampingFraction: 0.86)) { drag = 0 }
                                return
                            }
                            let projected = value.predictedEndTranslation.width / spacing
                            let step = projected > 0.2 ? -1 : projected < -0.2 ? 1 : 0
                            select(selection + step)
                        }
                )
                .animation(reduceMotion ? nil : .spring(response: 0.65, dampingFraction: 0.88), value: selection)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Weather conditions")
        .accessibilityValue("\(WeatherCondition.samples[forecast[selection].kind].title), \(forecast[selection].date.formatted(date: .omitted, time: .shortened))")
        .accessibilityHint("Swipe up or down to change the weather condition")
        .accessibilityAdjustableAction { direction in
            select(selection + (direction == .increment ? 1 : -1))
        }
    }

    private func select(_ index: Int) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.65, dampingFraction: 0.88)) {
            drag = 0
            selection = min(forecast.count - 1, max(0, index))
        }
    }
}

struct WeatherCarouselArtwork: View {
    let condition: WeatherCondition
    let distance: CGFloat
    let time: Double
    let reduceMotion: Bool
    @Environment(\.accessibilityDimFlashingLights) private var dimFlashingLights

    var body: some View {
        let depth = min(abs(distance), 1.5)
        let phase = time * 0.7 + Double(condition.id)
        let float = reduceMotion ? 0 : sin(phase) * 3
        let light = condition.id == 0 ? Color.orange : condition.id == 5 ? Color.indigo : Color(red: 0.55, green: 0.7, blue: 0.9)
        let lightning = [5, 10, 24, 25, 26].contains(condition.id) && !reduceMotion && !dimFlashingLights ? stormGlow(at: time) : 0
        ZStack {
            Ellipse()
                .fill(light.opacity(0.10))
                .blur(radius: 24)
                .scaleEffect(x: 0.85, y: 0.5)
                .offset(y: 12)
            Image(condition.asset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .overlay {
                    LinearGradient(colors: [.white.opacity(0.08 + sin(phase) * 0.025), .clear, .black.opacity(0.08)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                        .mask(Image(condition.asset).resizable().scaledToFit())
                        .blendMode(.softLight)
                }
                .overlay(alignment: .bottom) {
                    if let symbol = condition.symbol, !condition.asset.hasPrefix("Weather3D") {
                        Image(systemName: symbol)
                            .font(.system(size: 30, weight: .ultraLight))
                            .foregroundStyle(.white.opacity(0.9))
                            .shadow(color: light.opacity(0.5), radius: 12)
                            .offset(x: reduceMotion ? 0 : sin(phase * 0.8) * 4, y: -16)
                    }
                }
                .overlay {
                    if [5, 10, 24, 25, 26].contains(condition.id) {
                        LightningStrike(time: time, subdued: reduceMotion || dimFlashingLights)
                    }
                }
                .brightness(lightning * 0.12)
                .shadow(color: .indigo.opacity(lightning * 0.65), radius: 18)
                .shadow(color: .black.opacity(0.28), radius: 12, x: -distance * 6, y: 16)
                .shadow(color: light.opacity(0.12), radius: 5, x: -3, y: -3)
        }
        // Keep the illustrated volume facing the viewer instead of exposing a flat card edge.
        .scaleEffect(1 - depth * 0.18)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : Double(max(-1, min(1, distance))) * -12),
                          axis: (x: 0, y: 1, z: 0), perspective: 0.25)
        .rotationEffect(.degrees(reduceMotion ? 0 : sin(phase * 0.6) * 0.8))
        .offset(y: float + depth * 9)
        .blur(radius: depth * 0.35)
        .opacity(max(0, 1 - Double(depth) * 0.22))
    }
}

private struct AnimatedWeatherRain: View {
    var body: some View {
        WeatherParticleAtmosphere(kind: 1)
    }
}

private struct WeatherAtmosphere: View {
    let isSunny: Bool
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.atmoraMotionDisabled) private var appReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || appReduceMotion }
    @Environment(\.scenePhase) private var scenePhase
    @State private var startedAt = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30,
                                paused: reduceMotion || scenePhase != .active)) { timeline in
            let time = reduceMotion ? 0 : timeline.date.timeIntervalSince(startedAt)
            if isSunny {
                SunnyAtmosphere(time: time)
            } else {
                CloudyAtmosphere(time: time)
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

private struct SunnyAtmosphere: View {
    let time: Double

    var body: some View {
        GeometryReader { geometry in
            let breath = sin(time * 0.65)
            ZStack(alignment: .topLeading) {
                // Mirror the supplied top-right source into the top-left corner.
                // Anchor motion at the source so the sunlight sweeps downward naturally.
                Image("SunlightEffect")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
                    .scaleEffect(x: -1, y: 1)
                    .scaleEffect(1.08 + breath * 0.025, anchor: .topLeading)
                    .rotationEffect(.degrees(sin(time * 0.23) * 2), anchor: .topLeading)
                    .opacity(0.52 + breath * 0.045)
                    .blendMode(.screen)

                Canvas { context, size in
                    let source = CGPoint(x: 0, y: 0)
                    let radius = hypot(size.width, size.height)
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                        Gradient(colors: [.white.opacity(0.3), .yellow.opacity(0.1), .clear]),
                        center: source, startRadius: 0, endRadius: radius * 0.45))

                    // Narrow shafts vary slowly and independently within the broad light cone.
                    for ray in 0..<7 {
                        let angle = 0.42 + Double(ray) * 0.13 + sin(time * 0.2) * 0.025
                        var beam = Path()
                        beam.move(to: source)
                        beam.addLine(to: CGPoint(x: cos(angle - 0.008) * radius,
                                                 y: sin(angle - 0.008) * radius))
                        beam.addLine(to: CGPoint(x: cos(angle + 0.008) * radius,
                                                 y: sin(angle + 0.008) * radius))
                        beam.closeSubpath()
                        let shimmer = 0.045 + sin(time * 0.8 + Double(ray)) * 0.02
                        context.fill(beam, with: .radialGradient(
                            Gradient(colors: [.white.opacity(shimmer), .yellow.opacity(shimmer), .clear]),
                            center: source, startRadius: 0, endRadius: radius))
                    }

                    // Subtle drifting motes catch the light; positions wrap beyond the visible edge.
                    for mote in 0..<22 {
                        let seed = Double(mote)
                        let travel = (seed * 0.137 + time * (0.008 + Double(mote % 3) * 0.003))
                            .truncatingRemainder(dividingBy: 1.2) - 0.1
                        let x = size.width * CGFloat(travel) + sin(time * 0.3 + seed) * 8
                        let y = size.height * CGFloat(Double((mote * 37) % 101) / 101)
                        let diameter = CGFloat(1 + mote % 3)
                        let glimmer = 0.12 + (sin(time * 0.9 + seed) + 1) * 0.08
                        context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: diameter, height: diameter)),
                                     with: .color(.yellow.opacity(glimmer)))
                    }
                }
                .blendMode(.screen)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
    }
}

private struct CloudyAtmosphere: View {
    let time: Double

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [Color.blue.opacity(0.07), Color.gray.opacity(0.14), .clear]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            let cloud = context.resolve(Image("WeatherCloud"))
            // Three independently moving planes create depth without obscuring the forecast.
            for layer in 0..<3 {
                let width = size.width * (0.65 + Double(layer) * 0.18)
                let height = width
                let span = max(1, size.width + width)
                let speed = Double(6 + layer * 5)
                let phase = CGFloat(time * speed) + span * CGFloat(layer) / 3
                let x = phase.truncatingRemainder(dividingBy: span) - width
                let y = size.height * (0.23 + Double(layer) * 0.13)
                    + sin(time * 0.3 + Double(layer)) * 6
                var plane = context
                plane.opacity = 0.09 + Double(layer) * 0.035
                plane.draw(cloud, in: CGRect(x: x, y: y - height * 0.35,
                                            width: width, height: height))
            }
        }
    }
}

// A single soft lightning pulse per seven seconds avoids rapid flashing.
private func stormGlow(at time: Double) -> Double {
    let phase = time.truncatingRemainder(dividingBy: 7)
    guard phase < 1.4 else { return 0 }
    let wave = sin(phase / 1.4 * .pi)
    return wave * wave
}

private struct ThunderstormAtmosphere: View {
    var includesRain = true
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.atmoraMotionDisabled) private var appReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || appReduceMotion }
    @Environment(\.accessibilityDimFlashingLights) private var dimFlashingLights
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            LinearGradient(colors: [.indigo.opacity(0.22), .clear],
                           startPoint: .top, endPoint: .bottom)
            if includesRain { AnimatedWeatherRain() }
            TimelineView(.animation(minimumInterval: 1.0 / 30,
                                    paused: reduceMotion || dimFlashingLights || scenePhase != .active)) { timeline in
                let glow = reduceMotion || dimFlashingLights ? 0 : stormGlow(at: timeline.date.timeIntervalSinceReferenceDate)
                ZStack {
                    LightningStrike(time: timeline.date.timeIntervalSinceReferenceDate,
                                    subdued: reduceMotion || dimFlashingLights, wide: true)
                    Canvas { context, size in
                    let center = CGPoint(x: size.width * 0.52, y: size.height * 0.43)
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                        Gradient(colors: [.indigo.opacity(glow * 0.28), .blue.opacity(glow * 0.08), .clear]),
                        center: center, startRadius: 0, endRadius: size.width * 0.9))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct LightningStrike: View {
    let time: Double
    let subdued: Bool
    var wide = false

    var body: some View {
        Canvas { context, size in
            // Reveal one branching strike, then let its bright core decay into a blue afterglow.
            let phase = time.truncatingRemainder(dividingBy: 7)
            let progress = subdued ? 1 : min(1, max(0, phase / 0.35))
            let intensity = subdued ? 0.12 : (phase < 0.35 ? phase / 0.35 : max(0, 1 - (phase - 0.35) / 1.05))
            guard intensity > 0 else { return }
            let paths: [[CGPoint]] = wide ? [
                [CGPoint(x: 0.03, y: 0.10), CGPoint(x: 0.21, y: 0.17),
                 CGPoint(x: 0.29, y: 0.12), CGPoint(x: 0.43, y: 0.26),
                 CGPoint(x: 0.59, y: 0.22), CGPoint(x: 0.73, y: 0.37),
                 CGPoint(x: 0.96, y: 0.43)],
                [CGPoint(x: 0.43, y: 0.26), CGPoint(x: 0.38, y: 0.43),
                 CGPoint(x: 0.48, y: 0.49), CGPoint(x: 0.33, y: 0.69),
                 CGPoint(x: 0.39, y: 0.73), CGPoint(x: 0.21, y: 0.94)],
                [CGPoint(x: 0.73, y: 0.37), CGPoint(x: 0.82, y: 0.24),
                 CGPoint(x: 0.77, y: 0.16), CGPoint(x: 0.94, y: 0.04)],
                [CGPoint(x: 0.59, y: 0.22), CGPoint(x: 0.66, y: 0.49),
                 CGPoint(x: 0.79, y: 0.57), CGPoint(x: 0.71, y: 0.78)]
            ] : [
                [CGPoint(x: 0.53, y: 0.28), CGPoint(x: 0.47, y: 0.40),
                 CGPoint(x: 0.54, y: 0.43), CGPoint(x: 0.40, y: 0.61),
                 CGPoint(x: 0.50, y: 0.57), CGPoint(x: 0.34, y: 0.88)],
                [CGPoint(x: 0.47, y: 0.40), CGPoint(x: 0.34, y: 0.44),
                 CGPoint(x: 0.30, y: 0.53), CGPoint(x: 0.18, y: 0.59)],
                [CGPoint(x: 0.40, y: 0.61), CGPoint(x: 0.61, y: 0.65),
                 CGPoint(x: 0.65, y: 0.75), CGPoint(x: 0.76, y: 0.83)]
            ]
            for (index, vertices) in paths.enumerated() {
                var bolt = Path()
                for (vertexIndex, vertex) in vertices.enumerated() {
                    let point = CGPoint(x: vertex.x * size.width, y: vertex.y * size.height)
                    if vertexIndex == 0 { bolt.move(to: point) } else { bolt.addLine(to: point) }
                }
                let revealed = bolt.trimmedPath(from: 0, to: progress)
                var halo = context
                halo.addFilter(.blur(radius: 7))
                halo.stroke(revealed, with: .color(.blue.opacity(intensity * 0.65)),
                            style: StrokeStyle(lineWidth: index == 0 ? 9 : 5, lineCap: .round, lineJoin: .round))
                context.stroke(revealed, with: .color(.cyan.opacity(intensity * 0.8)),
                               style: StrokeStyle(lineWidth: index == 0 ? 3 : 1.8, lineCap: .round, lineJoin: .round))
                context.stroke(revealed, with: .color(.white.opacity(intensity)),
                               style: StrokeStyle(lineWidth: index == 0 ? 1.5 : 0.8, lineCap: .round, lineJoin: .round))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct ClothingSticker: View {
    let condition: Int
    let temperature: Int
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.atmoraMotionDisabled) private var appReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || appReduceMotion }

    private var asset: String {
        if [3, 11, 18].contains(condition) || temperature <= 10 { return "ClothingCoat" }
        if [1, 5, 9, 12, 13, 14, 17].contains(condition) || temperature < 23 { return "ClothingKnit" }
        return "ClothingTShirt"
    }

    private var recommendation: String {
        switch asset {
        case "ClothingCoat": "Warm coat for cold weather"
        case "ClothingKnit": condition == 1 || condition == 5
            ? "Knit layer; add a waterproof outer layer for rain"
            : "Knit layer for cooler weather"
        default: "Light T-shirt for warm weather"
        }
    }

    var body: some View {
        ZStack {
            FrostedSurface(shape: Circle())
            Image(asset)
                .resizable()
                .scaledToFit()
                .padding(9)
                .shadow(color: .black.opacity(0.18), radius: 3, y: 3)
                .id(asset)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .scale(scale: 0.8).combined(with: .opacity),
                    removal: .opacity))
        }
        .frame(width: 79, height: 79)
        .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.8), value: asset)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(recommendation)
    }
}

struct ConditionAtmosphere: View {
    let kind: Int

    var body: some View {
        switch kind {
        case 0, 6:
            WeatherAtmosphere(isSunny: true)
        case 7:
            ZStack {
                WeatherAtmosphere(isSunny: true).opacity(0.5)
                WeatherAtmosphere(isSunny: false)
            }
        case 2, 19:
            WeatherAtmosphere(isSunny: false)
        case 21, 29:
            ZStack {
                WeatherAtmosphere(isSunny: true)
                WeatherParticleAtmosphere(kind: kind)
            }
        case 5, 24, 25, 26:
            ZStack {
                WeatherAtmosphere(isSunny: false)
                WeatherParticleAtmosphere(kind: kind == 26 ? 26 : 20)
                ThunderstormAtmosphere(includesRain: false)
            }
        case 10:
            ZStack {
                WeatherAtmosphere(isSunny: false)
                ThunderstormAtmosphere(includesRain: false)
            }
        case 16:
            ZStack {
                WeatherAtmosphere(isSunny: true)
                WeatherParticleAtmosphere(kind: kind)
            }
        default:
            WeatherParticleAtmosphere(kind: kind)
        }
    }
}
