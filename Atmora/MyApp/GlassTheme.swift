import SwiftUI

enum AtmoraStyle {
    static let ink = Color(uiColor: .label)
    static let muted = Color(uiColor: .secondaryLabel)
    static let purple = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.79, green: 0.75, blue: 1, alpha: 1) : UIColor(red: 0.31, green: 0.25, blue: 0.52, alpha: 1) })
    static let lime = Color(red: 0.81, green: 0.77, blue: 1)
    static let lavender = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.16, green: 0.17, blue: 0.27, alpha: 1) : UIColor(red: 0.90, green: 0.88, blue: 0.95, alpha: 1) })
    static let background = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.065, green: 0.08, blue: 0.14, alpha: 1) : UIColor(red: 0.96, green: 0.95, blue: 0.93, alpha: 1) })
    static let warmSurface = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.22, green: 0.20, blue: 0.24, alpha: 1) : UIColor(red: 0.91, green: 0.89, blue: 0.84, alpha: 1) })
    static let surface = Color(uiColor: .secondarySystemGroupedBackground)
    static let cardGradient = LinearGradient(colors: [Color(red: 0.90, green: 0.87, blue: 0.97), Color(red: 0.77, green: 0.74, blue: 0.90)], startPoint: .top, endPoint: .bottom)
}

struct GlassBackdrop: View {
    var body: some View {
        LinearGradient(colors: [AtmoraStyle.background, AtmoraStyle.background], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct FrostedSurface<S: Shape>: View {
    let shape: S
    var tint: Color = .white
    var body: some View { shape.fill(AtmoraStyle.surface).allowsHitTesting(false).accessibilityHidden(true) }
}

extension View {
    func frostedSurface<S: Shape>(in shape: S, tint: Color = .white) -> some View {
        background { FrostedSurface(shape: shape, tint: tint) }
    }
    func atmoraCard(_ color: Color = AtmoraStyle.surface) -> some View {
        padding(18).background(color, in: RoundedRectangle(cornerRadius: 26))
    }
    func pageTitle() -> some View {
        font(.system(size: 36, weight: .bold)).tracking(-1.5).foregroundStyle(AtmoraStyle.ink)
    }
}

struct Eyebrow: View {
    let text: String
    var color: Color = AtmoraStyle.purple
    var body: some View {
        Text(text.uppercased()).font(.system(size: 9, weight: .medium, design: .monospaced))
            .tracking(0.7).foregroundStyle(color)
    }
}

struct IsobarLines: View {
    var color = AtmoraStyle.purple.opacity(0.22)
    var body: some View {
        Canvas { context, size in
            for index in 0..<24 {
                let offset = Double(index) * 13
                var line = Path()
                line.move(to: CGPoint(x: size.width * 0.10 + offset, y: -30))
                line.addCurve(to: CGPoint(x: size.width * 0.45 + offset, y: size.height + 30),
                              control1: CGPoint(x: size.width * 1.03 + offset, y: size.height * 0.23),
                              control2: CGPoint(x: -size.width * 0.45 + offset, y: size.height * 0.70))
                context.stroke(line, with: .color(color), lineWidth: 0.55)
            }
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct PillButtonStyle: ButtonStyle {
    var primary = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 14, weight: .semibold))
            .foregroundStyle(primary ? Color.white : AtmoraStyle.ink).frame(maxWidth: .infinity).padding(.vertical, 16)
            .background(primary ? Color(red: 0.31, green: 0.25, blue: 0.52) : AtmoraStyle.surface, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct RoundButton: View {
    let symbol: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 17)).frame(width: 46, height: 46)
                .background(AtmoraStyle.surface, in: Circle())
        }.buttonStyle(.plain).accessibilityLabel(label)
    }
}
