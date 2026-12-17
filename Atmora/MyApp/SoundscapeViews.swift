import SwiftUI

struct SoundscapesView: View {
    @Bindable var player: SoundscapePlayer
    let weatherKind: Int?
    let place: String
    @State private var filter = "For you"
    @State private var showingPlayer = false
    private var matched: Soundscape { weatherKind.map { Soundscape.matched(to: $0) } ?? .rain }
    private var sounds: [Soundscape] {
        switch filter { case "Sleep": [.snow, .rain, .ocean]; case "Focus": [.wind, .clear, .ocean]; default: Soundscape.allCases }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Eyebrow(text: "Atmora / Listen")
            Text("A little room to breathe.").pageTitle()
            Text("Let the weather set a slower pace.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            selectionChips(["For you", "Focus", "Sleep"], selection: $filter)
            Button {
                player.play(matched); showingPlayer = true
            } label: {
                ZStack(alignment: .bottomLeading) {
                    LinearGradient(colors: WeatherPalette.colors(matched.kind), startPoint: .topLeading, endPoint: .bottomTrailing)
                    ConditionAtmosphere(kind: matched.kind).opacity(0.7)
                    IsobarLines(color: .white.opacity(0.16))
                    VStack(alignment: .leading, spacing: 12) {
                        Eyebrow(text: weatherKind == nil ? "Your quiet moment" : "Matches your sky", color: .white.opacity(0.75))
                        Text(matched.title).font(.system(size: 32, weight: .semibold)).tracking(-1)
                        Text(matched.subtitle).font(.subheadline)
                        Label("Listen", systemImage: "play.fill").font(.subheadline.bold()).padding(.horizontal, 18).padding(.vertical, 12).background(.white.opacity(0.2), in: Capsule())
                    }.padding(24).foregroundStyle(.white)
                }.frame(height: 240).clipShape(RoundedRectangle(cornerRadius: 28))
            }.buttonStyle(.plain)
            HStack { Text("Find your sound").font(.title3.bold()); Spacer(); Text("Offline sound library").font(.caption).foregroundStyle(AtmoraStyle.muted) }
            VStack(spacing: 0) {
                ForEach(sounds) { sound in
                    Button { player.play(sound); showingPlayer = true } label: {
                        HStack(spacing: 14) {
                            Image(systemName: sound.symbol).font(.system(size: 23)).frame(width: 48, height: 48).background(AtmoraStyle.lavender, in: RoundedRectangle(cornerRadius: 16))
                            VStack(alignment: .leading, spacing: 5) { Text(sound.title).font(.subheadline.weight(.semibold)); Text(sound.subtitle).font(.caption).foregroundStyle(AtmoraStyle.muted) }
                            Spacer()
                            Image(systemName: player.isPlaying && player.selected == sound ? "waveform" : "play").foregroundStyle(AtmoraStyle.purple)
                        }.padding(.vertical, 14).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    if sound != sounds.last { Divider() }
                }
            }.atmoraCard()
            if let message = player.message { Text(message).font(.caption).foregroundStyle(AtmoraStyle.muted) }
            if player.isPlaying {
                Button("Open now playing") { showingPlayer = true }.buttonStyle(PillButtonStyle())
            }
        }
        .sheet(isPresented: $showingPlayer) { NowPlayingView(player: player, place: place) }
    }
}

struct NowPlayingView: View {
    @Bindable var player: SoundscapePlayer
    let place: String
    @Environment(\.dismiss) private var dismiss
    private let glow = Color(red: 0.62, green: 0.51, blue: 0.93)
    var body: some View {
        ZStack {
            Color(red: 0.025, green: 0.03, blue: 0.045).ignoresSafeArea()
            GeometryReader { geo in
                Ellipse().fill(Color.indigo.opacity(0.35)).frame(width: geo.size.width * 0.9, height: 330).blur(radius: 100).offset(x: -90, y: 70)
                Ellipse().fill(Color.purple.opacity(0.20)).frame(width: 240, height: 300).blur(radius: 95).offset(x: geo.size.width * 0.5, y: 340)
            }.allowsHitTesting(false)
            ScrollView(showsIndicators: false) {
                renderedContent
            }
        }.foregroundStyle(.white).preferredColorScheme(.dark).presentationDetents([.large]).presentationDragIndicator(.hidden)
    }
    var renderedContent: some View {
                VStack(spacing: 28) {
                    HStack {
                        Button { dismiss() } label: { Image(systemName: "chevron.down").frame(width: 44, height: 44).background(.white.opacity(0.07), in: Circle()) }.accessibilityLabel("Close player")
                        Spacer()
                        Text("ATMORA / SOUND").font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(2).foregroundStyle(.white.opacity(0.5))
                        Spacer()
                        Menu {
                            ForEach(Soundscape.allCases) { sound in Button(sound.title) { player.play(sound) } }
                            Button("Stop sound") { player.stop() }
                        } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44).background(.white.opacity(0.07), in: Circle()) }.accessibilityLabel("Sound options")
                    }
                    VStack(spacing: 10) {
                        Text(player.selected.title).font(.system(size: 29, weight: .medium)).tracking(-1)
                        Text(player.matchWeather ? "\(place) · A moment to slow down" : "A space of your own").font(.system(size: 13)).foregroundStyle(.white.opacity(0.45)).multilineTextAlignment(.center)
                    }
                    playerCard
                    VStack(spacing: 24) {
                        HStack(spacing: 14) {
                            Image(systemName: "speaker.fill").font(.caption)
                            Slider(value: $player.volume, in: 0...1).tint(glow).accessibilityLabel("Soundscape volume")
                            Image(systemName: "speaker.wave.3.fill").font(.caption)
                        }.foregroundStyle(.white.opacity(0.45)).padding(.horizontal, 12)
                        HStack(spacing: 12) {
                            Menu {
                                Button("No sleep timer") { player.setSleepTimer(minutes: nil) }
                                ForEach([15, 30, 45, 60, 90], id: \.self) { minutes in Button("\(minutes) minutes") { player.setSleepTimer(minutes: minutes) } }
                            } label: {
                                VStack(spacing: 8) { Image(systemName: "moon.zzz").font(.title3); Text(player.sleepDeadline == nil ? "Sleep timer" : "Timer is on").font(.caption) }
                                    .frame(maxWidth: .infinity).padding(.vertical, 18).background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 22))
                            }.accessibilityLabel("Sleep timer")
                            Button { player.hapticsEnabled.toggle(); player.refreshHaptics() } label: {
                                VStack(spacing: 8) { Image(systemName: player.hapticsEnabled ? "waveform.path" : "waveform.path.ecg").font(.title3); Text(player.hapticsEnabled ? "Haptics on" : "Haptics off").font(.caption) }
                                    .frame(maxWidth: .infinity).padding(.vertical, 18).background(.white.opacity(player.hapticsEnabled ? 0.12 : 0.045), in: RoundedRectangle(cornerRadius: 22))
                            }.accessibilityLabel(player.hapticsEnabled ? "Disable weather haptics" : "Enable weather haptics")
                        }.foregroundStyle(.white.opacity(0.7))
                        Toggle("Follow my weather", isOn: $player.matchWeather).font(.system(size: 13)).tint(glow).padding(.horizontal, 8)
                        if let message = player.message { Text(message).font(.caption).foregroundStyle(.white.opacity(0.6)) }
                    }
                    Text("Let the outside in.").font(.system(size: 11)).tracking(1).foregroundStyle(.white.opacity(0.25)).padding(.bottom, 12)
                }.padding(.horizontal, 28).padding(.top, 24).frame(maxWidth: 450).frame(maxWidth: .infinity)
    }
    private var playerCard: some View {
        VStack(spacing: 22) {
            HStack {
                Image(systemName: player.selected.symbol).font(.system(size: 19, weight: .light))
                Spacer()
                Text("\(String(format: "%02d", (Soundscape.allCases.firstIndex(of: player.selected) ?? 0) + 1)) / \(player.selected.rawValue.uppercased())").font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(1.3)
            }.foregroundStyle(.white.opacity(0.75))
            VStack(spacing: 9) {
                if let deadline = player.sleepDeadline {
                    Text(deadline, style: .timer).font(.system(size: 60, weight: .ultraLight, design: .rounded)).monospacedDigit()
                    Text("UNTIL REST").font(.system(size: 8, weight: .medium, design: .monospaced)).tracking(3).foregroundStyle(.white.opacity(0.45))
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { clock in
                        let seconds = Int(player.elapsed(at: clock.date))
                        Text(String(format: "%02d:%02d", seconds / 60, seconds % 60)).font(.system(size: 60, weight: .ultraLight, design: .rounded)).monospacedDigit()
                    }
                    Text(player.isLoading ? "PREPARING" : player.isPlaying ? "TIME TO UNWIND" : "TAKE YOUR TIME").font(.system(size: 8, weight: .medium, design: .monospaced)).tracking(2.6).foregroundStyle(.white.opacity(0.45))
                }
            }.padding(.vertical, 10)
            SoundWaveform(active: player.isPlaying).frame(height: 32).tint(.white)
            HStack(spacing: 30) {
                Button { changeSound(-1) } label: { Image(systemName: "backward.end.fill").font(.system(size: 17)).frame(width: 44, height: 44) }.accessibilityLabel("Previous sound")
                Button { player.toggle() } label: {
                    Group { if player.isLoading { ProgressView().tint(.black) } else { Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.system(size: 21)) } }
                        .frame(width: 64, height: 64).foregroundStyle(Color(red: 0.13, green: 0.10, blue: 0.24)).background(.white.opacity(0.94), in: Circle())
                }.disabled(player.isLoading).accessibilityLabel(player.isPlaying ? "Pause" : "Play")
                Button { changeSound(1) } label: { Image(systemName: "forward.end.fill").font(.system(size: 17)).frame(width: 44, height: 44) }.accessibilityLabel("Next sound")
            }.foregroundStyle(.white.opacity(0.85))
            HStack { Label("Looping", systemImage: "repeat"); Spacer(); Text(player.matchWeather ? "Weather matched" : "Your selection") }.font(.system(size: 9)).foregroundStyle(.white.opacity(0.4))
        }
        .padding(26).background {
            RoundedRectangle(cornerRadius: 38).fill(LinearGradient(stops: [.init(color: Color(red: 0.35, green: 0.22, blue: 0.58), location: 0), .init(color: Color(red: 0.13, green: 0.10, blue: 0.25), location: 0.44), .init(color: Color(red: 0.08, green: 0.12, blue: 0.27), location: 1)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay { RoundedRectangle(cornerRadius: 38).stroke(LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0.035), glow.opacity(0.15)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.8) }
                .shadow(color: glow.opacity(0.15), radius: 32, y: 5)
                .shadow(color: .black.opacity(0.7), radius: 28, y: 18)
        }.padding(.horizontal, 8)
    }
    private func changeSound(_ direction: Int) {
        let all = Soundscape.allCases
        let index = all.firstIndex(of: player.selected) ?? 0
        player.play(all[(index + direction + all.count) % all.count])
    }
}

struct SoundWaveform: View {
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.atmoraMotionDisabled) private var appReduceMotion
    var body: some View {
        TimelineView(.animation(minimumInterval: 0.12, paused: !active || reduceMotion || appReduceMotion)) { clock in
            HStack(spacing: 4) {
                ForEach(0..<36) { index in
                    let phase = active && !reduceMotion && !appReduceMotion ? clock.date.timeIntervalSinceReferenceDate * 2 : 0
                    Capsule().fill(AtmoraStyle.purple.opacity(index < 18 ? 0.85 : 0.25))
                        .frame(maxWidth: .infinity).frame(height: 5 + abs(sin(Double(index) * 1.7 + phase)) * 29)
                }
            }
        }.accessibilityHidden(true)
    }
}
