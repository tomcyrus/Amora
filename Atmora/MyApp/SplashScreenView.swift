import SwiftUI

/// The opening frame matches LaunchScreen.storyboard. The app loads underneath it.
struct SplashScreenView: View {
    var body: some View {
        ZStack {
            Color(red: 0.047, green: 0.063, blue: 0.125).ignoresSafeArea()
            GeometryReader { geometry in
                RadialGradient(colors: [Color(red: 0.44, green: 0.31, blue: 0.71).opacity(0.13), .clear], center: .init(x: 0.5, y: 0.46), startRadius: 0, endRadius: geometry.size.width * 0.72)
                    .ignoresSafeArea()
            }.allowsHitTesting(false)
            VStack(spacing: 20) {
                Image("BrandMark")
                    .resizable().scaledToFit().frame(width: 128, height: 128)
                    .accessibilityHidden(true)
                VStack(spacing: 8) {
                    Text("atmora")
                        .font(.system(size: 42, weight: .semibold))
                        .foregroundStyle(Color(red: 0.95, green: 0.94, blue: 1))
                    Text("Weather, in tune with you.")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(Color(red: 0.64, green: 0.64, blue: 0.75))
                }
            }.offset(y: -18)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Keep startup animation state separate from the app's weather and wardrobe stores.
struct AtmoraAppRoot: View {
    var body: some View {
        ContentView().overlay { StartupSplashOverlay() }
    }
}

/// One non-blocking entrance per scene, without timers or weather-request dependencies.
private struct StartupSplashOverlay: View {
    @State private var showsSplash = true
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage("atmora.reducedMotion") private var appReduceMotion = false
    var body: some View {
        Group {
            if showsSplash { SplashScreenView().transition(.opacity) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            await Task.yield()
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: systemReduceMotion || appReduceMotion ? 0.12 : 0.45)) {
                showsSplash = false
            }
        }
    }
}

#Preview("Atmora splash") { SplashScreenView() }
