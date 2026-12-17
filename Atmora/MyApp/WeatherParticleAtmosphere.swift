import SwiftUI

/// Stable particle seeds keep the weather continuous between frames.
struct WeatherParticleAtmosphere: View {
    let kind: Int
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.atmoraMotionDisabled) private var appReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || appReduceMotion }
    @Environment(\.scenePhase) private var scenePhase
    @State private var startedAt = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30,
                                paused: reduceMotion || scenePhase != .active)) { timeline in
            let time = reduceMotion ? 0 : timeline.date.timeIntervalSince(startedAt)
            Canvas { context, size in
                guard size.width > 0, size.height > 0 else { return }
                drawAtmosphere(context: context, size: size, time: time)
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func seed(_ index: Int, _ salt: Int) -> Double {
        let value = sin(Double(index * 127 + salt * 311)) * 43758.5453
        return value - floor(value)
    }

    private func wrap(_ value: Double, _ span: Double) -> Double {
        value - floor(value / span) * span
    }

    private func drawAtmosphere(context: GraphicsContext, size: CGSize, time: Double) {
        let snow = [3, 11, 18, 28, 29, 30, 31, 33].contains(kind)
        let rain = [1, 9, 17, 20, 21, 22, 23, 26, 27, 32, 33].contains(kind)
        let wind = [4, 13, 15, 17, 27, 30, 31, 36].contains(kind)
        let dust = [15, 36].contains(kind)
        let fog = [14, 34, 35].contains(kind)
        let storm = [17, 26, 27, 31].contains(kind)
        // Integrated gust displacement: speed changes smoothly without particle jumps.
        let gustTravel = time * 54 - cos(time * 0.73) * 24 - cos(time * 1.31) * 8
        let gustSpeed = 54 + sin(time * 0.73) * 17.52 + sin(time * 1.31) * 10.48

        if fog || wind || kind == 20 {
            let tint: Color = dust ? Color(red: 0.66, green: 0.48, blue: 0.29)
                : kind == 35 ? .gray : .white
            for index in 0..<(fog ? 16 : 9) {
                let depth = seed(index, 1)
                let width = size.width * (0.7 + depth)
                let x = wrap(seed(index, 2) * (size.width + width)
                             + (wind ? gustTravel : time * 9) * (0.3 + depth),
                             size.width + width) - width
                let y = seed(index, 3) * size.height + sin(time * 0.15 + Double(index)) * 20
                var haze = context
                haze.translateBy(x: x + width / 2, y: y)
                haze.scaleBy(x: 1, y: fog ? 0.32 : 0.14)
                let opacity = fog ? (kind == 34 ? 0.055 : 0.1) : dust ? 0.12 : 0.035
                haze.fill(Path(ellipseIn: CGRect(x: -width / 2, y: -width / 2, width: width, height: width)),
                          with: .radialGradient(Gradient(colors: [tint.opacity(opacity), .clear]),
                                                center: .zero, startRadius: 0, endRadius: width / 2))
            }
        }

        if snow || rain || kind == 12 || wind {
            let count = kind == 28 || kind == 18 ? 65 : storm || kind == 11 || kind == 20 ? 260 : 150
            for index in 0..<count {
                let depth = seed(index, 4)
                let phase = seed(index, 5) * .pi * 2
                let isSnow = snow && (kind != 33 || index % 3 != 0)
                let isRain = rain && !isSnow
                let hail = kind == 12 || kind == 32
                let speed = isSnow ? 18 + depth * 48 : hail ? 290 + depth * 230
                    : isRain ? (kind == 9 || kind == 22 ? 180 : 420) + depth * 370 : 12.0
                let horizontal = wind ? gustTravel * (storm ? 4 : 2) * (0.35 + depth)
                    : time * (isRain ? -28 : 9) * (0.3 + depth)
                let sway = isSnow || wind ? sin(time * (0.55 + depth) + phase) * (9 + depth * 23) : 0
                let x = wrap(seed(index, 6) * (size.width + 140) + horizontal + sway,
                             size.width + 140) - 70
                let y = wrap(seed(index, 7) * (size.height + 100) + time * speed
                             + (wind ? sin(time * 0.9 + phase) * 24 : 0),
                             size.height + 100) - 50
                let point = CGPoint(x: x, y: y)
                let alpha = 0.18 + depth * 0.58
                if isSnow {
                    let radius = 0.65 + depth * depth * 3.2
                    var flake = context
                    if depth > 0.8 { flake.addFilter(.blur(radius: 0.8)) }
                    flake.fill(Path(ellipseIn: CGRect(x: x, y: y, width: radius * 2, height: radius * 1.7)),
                               with: .radialGradient(
                                Gradient(colors: [.white.opacity(alpha), .white.opacity(alpha * 0.55), .clear]),
                                center: CGPoint(x: x + radius, y: y + radius * 0.85),
                                startRadius: radius * 0.2, endRadius: radius))
                } else if hail {
                    let radius = 1.2 + depth * 2
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: radius * 2, height: radius * 2)),
                                 with: .radialGradient(Gradient(colors: [.white.opacity(alpha), .cyan.opacity(0.15)]),
                                                       center: point, startRadius: 0, endRadius: radius * 2))
                } else if isRain {
                    let length = (kind == 9 || kind == 22 ? 7 : 18) + depth * 24
                    let slant = wind ? gustSpeed * 0.18 : -length * 0.13
                    let end = CGPoint(x: x + slant, y: y + length)
                    var drop = Path()
                    drop.move(to: point)
                    drop.addLine(to: end)
                    context.stroke(drop, with: .linearGradient(
                        Gradient(colors: [.clear, .white.opacity(alpha * 0.7)]),
                        startPoint: point, endPoint: end),
                                   style: StrokeStyle(lineWidth: 0.5 + depth, lineCap: .round))
                } else {
                    // Wind is visible through airborne dust and tumbling leaf fragments.
                    var debris = context
                    debris.translateBy(x: x, y: y)
                    debris.rotate(by: .radians(time * (1 + depth * 3) + phase))
                    let leaf = !dust && index % 7 == 0
                    let radius = leaf ? 2 + depth * 3 : 0.6 + depth
                    debris.scaleBy(x: 1, y: leaf ? 0.25 + abs(sin(time * 2 + phase)) * 0.4 : 1)
                    debris.fill(Path(ellipseIn: CGRect(x: -radius, y: -radius / 2, width: radius * 2, height: radius)),
                                with: .color((leaf ? Color(red: 0.66, green: 0.57, blue: 0.36) : dust ? .brown : .white)
                                    .opacity(alpha * (kind == 4 ? 0.35 : 0.65))))
                }
            }
        }

        if kind == 8 {
            for index in 0..<65 {
                let radius = 0.5 + seed(index, 8)
                let x = seed(index, 9) * size.width
                let y = seed(index, 10) * size.height
                let alpha = 0.2 + (sin(time * 0.5 + Double(index)) + 1) * 0.16
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: radius * 2, height: radius * 2)),
                             with: .color(.white.opacity(alpha)))
            }
        }
        if kind == 16 {
            // Slowly rising, translucent heat veils above the warm horizon.
            for index in 0..<8 {
                let x = size.width * seed(index, 11) + sin(time * 0.35 + Double(index)) * 18
                let y = size.height - wrap(time * 12 + Double(index) * 97, size.height + 160)
                let rect = CGRect(x: x - 100, y: y, width: 200, height: 240)
                context.fill(Path(ellipseIn: rect), with: .radialGradient(
                    Gradient(colors: [.orange.opacity(0.045), .clear]),
                    center: CGPoint(x: rect.midX, y: rect.midY), startRadius: 0, endRadius: 120))
            }
        }
    }
}
