import SwiftUI

/// The same vector master produces the Home Screen icons and launch emblem.
enum BrandAppearance: String, CaseIterable {
    case standard, dark, tinted
}

struct AtmoraCloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: point(0.28, 0.69))
        path.addCurve(to: point(0.13, 0.53), control1: point(0.19, 0.69), control2: point(0.13, 0.62))
        path.addCurve(to: point(0.28, 0.37), control1: point(0.13, 0.44), control2: point(0.19, 0.37))
        path.addCurve(to: point(0.47, 0.25), control1: point(0.30, 0.29), control2: point(0.38, 0.25))
        path.addCurve(to: point(0.68, 0.41), control1: point(0.58, 0.25), control2: point(0.66, 0.31))
        path.addCurve(to: point(0.87, 0.55), control1: point(0.78, 0.38), control2: point(0.87, 0.45))
        path.addCurve(to: point(0.72, 0.69), control1: point(0.87, 0.63), control2: point(0.80, 0.69))
        path.closeSubpath()
        return path
    }
}

struct AtmoraOrbitFront: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.width * 0.17, y: rect.height * 0.76))
        path.addCurve(to: CGPoint(x: rect.width * 0.91, y: rect.height * 0.38),
                      control1: CGPoint(x: rect.width * 0.45, y: rect.height * 0.87),
                      control2: CGPoint(x: rect.width * 1.01, y: rect.height * 0.56))
        return path
    }
}

struct AtmoraBrandSymbol: View {
    var appearance: BrandAppearance = .standard
    private var monochrome: Bool { appearance == .tinted }
    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            ZStack {
                Ellipse()
                    .trim(from: 0.08, to: 0.88)
                    .stroke(LinearGradient(colors: monochrome ? [.white.opacity(0.3), .white.opacity(0.7)] : [Color(red: 0.73, green: 0.61, blue: 1).opacity(0.32), Color(red: 0.60, green: 0.65, blue: 1).opacity(0.76)], startPoint: .topLeading, endPoint: .bottomTrailing), style: StrokeStyle(lineWidth: size * 0.032, lineCap: .round))
                    .frame(width: size * 0.93, height: size * 0.43)
                    .rotationEffect(.degrees(-30))
                    .offset(y: size * 0.035)
                Circle()
                    .fill(LinearGradient(colors: monochrome ? [.white, .white.opacity(0.65)] : [Color(red: 1, green: 0.87, blue: 0.70), Color(red: 0.98, green: 0.63, blue: 0.58)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: size * 0.21, height: size * 0.21)
                    .shadow(color: monochrome ? .clear : Color(red: 1, green: 0.64, blue: 0.60).opacity(0.25), radius: size * 0.045)
                    .position(x: size * 0.68, y: size * 0.30)
                AtmoraCloudShape()
                    .fill(LinearGradient(stops: monochrome ? [.init(color: .white, location: 0), .init(color: .white, location: 1)] : [.init(color: .white, location: 0.24), .init(color: Color(red: 0.91, green: 0.89, blue: 1), location: 0.53), .init(color: Color(red: 0.65, green: 0.62, blue: 0.88), location: 0.90)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: .black.opacity(monochrome ? 0 : 0.17), radius: size * 0.035, x: 0, y: size * 0.035)
                AtmoraOrbitFront()
                    .stroke(LinearGradient(colors: monochrome ? [.white.opacity(0.60), .white] : [Color(red: 0.62, green: 0.56, blue: 0.99), Color(red: 0.83, green: 0.82, blue: 1), .white.opacity(0.9)], startPoint: .bottomLeading, endPoint: .topTrailing), style: StrokeStyle(lineWidth: size * 0.037, lineCap: .round))
                    .shadow(color: .black.opacity(monochrome ? 0 : 0.12), radius: size * 0.01, y: size * 0.014)
            }.frame(width: size, height: size).frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}

struct AtmoraAppIconArtwork: View {
    var appearance: BrandAppearance = .standard
    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            ZStack {
                switch appearance {
                case .standard:
                    LinearGradient(colors: [Color(red: 0.32, green: 0.23, blue: 0.54), Color(red: 0.14, green: 0.13, blue: 0.28), Color(red: 0.09, green: 0.14, blue: 0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    RadialGradient(colors: [Color(red: 0.66, green: 0.49, blue: 1).opacity(0.22), .clear], center: .init(x: 0.30, y: 0.18), startRadius: 0, endRadius: size * 0.8)
                case .dark:
                    LinearGradient(colors: [Color(red: 0.09, green: 0.08, blue: 0.17), Color(red: 0.025, green: 0.035, blue: 0.07)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    RadialGradient(colors: [Color(red: 0.42, green: 0.31, blue: 0.70).opacity(0.4), .clear], center: .center, startRadius: 0, endRadius: size * 0.66)
                case .tinted:
                    LinearGradient(colors: [Color(white: 0.14), Color(white: 0.04)], startPoint: .topLeading, endPoint: .bottomTrailing)
                }
                AtmoraBrandSymbol(appearance: appearance)
                    .frame(width: size * 0.82, height: size * 0.82)
                    .offset(y: size * 0.01)
            }
        }
    }
}
