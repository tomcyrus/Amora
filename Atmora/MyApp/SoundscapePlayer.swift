import SwiftUI
import AVFoundation
import MediaPlayer
import UIKit

nonisolated enum Soundscape: String, CaseIterable, Identifiable, Codable, Sendable {
    case rain, snow, wind, thunder, clear, ocean
    var id: String { rawValue }
    var title: String {
        switch self { case .rain: "Rain on glass"; case .snow: "Quiet snowfall"; case .wind: "Coastal wind"; case .thunder: "Distant thunder"; case .clear: "A quiet morning"; case .ocean: "Slow ocean" }
    }
    var subtitle: String {
        switch self { case .rain: "Soft, steady rain"; case .snow: "A soft-air soundscape for sleep"; case .wind: "Slow gusts for focus"; case .thunder: "Low rumbles for unwinding"; case .clear: "Gentle air and birdsong tones"; case .ocean: "Waves that come and go" }
    }
    var symbol: String {
        switch self { case .rain: "cloud.rain"; case .snow: "snowflake"; case .wind: "wind"; case .thunder: "cloud.bolt"; case .clear: "sun.max"; case .ocean: "water.waves" }
    }
    var kind: Int { switch self { case .rain: 1; case .snow: 3; case .wind: 13; case .thunder: 5; case .clear: 0; case .ocean: 7 } }
    static func matched(to kind: Int) -> Self {
        switch kind { case 1, 9, 20...23: .rain; case 3, 11, 18, 28...33: .snow; case 5, 10, 17, 24...27: .thunder; case 4, 13, 14, 34...36: .wind; default: .clear }
    }
}

actor WeatherSoundSynthesizer {
    func file(for sound: Soundscape) throws -> URL {
        let folder = URL.cachesDirectory.appendingPathComponent("Soundscapes", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent(sound.rawValue + "-v1.wav")
        if FileManager.default.fileExists(atPath: file.path) { return file }
        let rate = 22050
        let count = rate * 12
        var samples = [Float](repeating: 0, count: count)
        var seed: UInt64 = 99173
        var low = 0.0
        var mid = 0.0
        for index in 0..<count {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let noise = Double((seed >> 33) & 0x7fffffff) / Double(0x7fffffff) * 2 - 1
            let t = Double(index) / Double(rate)
            low = low * 0.987 + noise * 0.013
            mid = mid * 0.66 + noise * 0.34
            let wave = 0.5 + 0.5 * sin(t * .pi / 3)
            let value: Double
            switch sound {
            case .rain: value = mid * 0.47 + noise * 0.13 + low * 0.4
            case .snow: value = low * 0.7 + mid * 0.04
            case .wind: value = low * (0.55 + wave * 2.0) + mid * 0.03
            case .thunder: value = low * (0.3 + pow(wave, 6) * 3.2) + mid * 0.05
            case .clear:
                let birds = pow(max(0, sin(t * .pi / 2)), 18) * sin(t * 2 * .pi * (1600 + 300 * sin(t * 2 * .pi))) * 0.045
                value = low * 0.4 + mid * 0.025 + birds
            case .ocean: value = mid * (0.03 + pow(wave, 2) * 0.4) + low * 0.8
            }
            samples[index] = Float(max(-0.9, min(0.9, value)))
        }
        let blend = rate / 5
        for index in 0..<blend {
            let progress = Float(index) / Float(blend)
            samples[count - blend + index] = samples[count - blend + index] * (1 - progress) + samples[index] * progress
        }
        var data = Data()
        func ascii(_ text: String) { data.append(contentsOf: text.utf8) }
        func word<T: FixedWidthInteger>(_ number: T) { var n = number.littleEndian; withUnsafeBytes(of: &n) { data.append(contentsOf: $0) } }
        ascii("RIFF"); word(UInt32(36 + count * 2)); ascii("WAVEfmt "); word(UInt32(16)); word(UInt16(1)); word(UInt16(1)); word(UInt32(rate)); word(UInt32(rate * 2)); word(UInt16(2)); word(UInt16(16)); ascii("data"); word(UInt32(count * 2))
        for sample in samples { word(Int16(sample * 32767)) }
        try data.write(to: file, options: .atomic)
        return file
    }
}

@MainActor @Observable
final class SoundscapePlayer {
    private(set) var selected: Soundscape = .rain
    private(set) var isPlaying = false
    private(set) var isLoading = false
    private(set) var sleepDeadline: Date?
    var volume: Double = 0.55 { didSet { player?.volume = Float(volume) } }
    var matchWeather = true
    var hapticsEnabled = false
    var message: String?
    private let synthesizer = WeatherSoundSynthesizer()
    private var startedAt: Date?
    private var accumulated: TimeInterval = 0
    private var player: AVAudioPlayer?
    private var playTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?
    private var pulseTask: Task<Void, Never>?
    private var requestID = UUID()
    private var interruptionObserver: NSObjectProtocol?
    private var routeObserver: NSObjectProtocol?

    init() {
        interruptionObserver = NotificationCenter.default.addObserver(forName: AVAudioSession.didBecomeInactiveNotification, object: nil, queue: .main) { [weak self] notification in
            if let owner = self { Task { @MainActor in owner.pause() } }
        }
        routeObserver = NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] notification in
            if notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue, let owner = self { Task { @MainActor in owner.pause() } }
        }
        MPRemoteCommandCenter.shared().playCommand.addTarget { [weak self] _ in Task { @MainActor in self?.resume() }; return .success }
        MPRemoteCommandCenter.shared().pauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.pause() }; return .success }
    }
    func play(_ sound: Soundscape) {
        requestID = UUID(); let token = requestID
        playTask?.cancel(); player?.stop(); player = nil; accumulated = 0; startedAt = nil; pulseTask?.cancel()
        selected = sound; isPlaying = false; isLoading = true; message = nil
        playTask = Task {
            do {
                let file = try await synthesizer.file(for: sound)
                guard !Task.isCancelled, token == requestID else { return }
                try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
                try AVAudioSession.sharedInstance().setActive(true)
                let audio = try AVAudioPlayer(contentsOf: file)
                audio.numberOfLoops = -1; audio.volume = Float(volume); audio.prepareToPlay()
                guard audio.play() else { throw CocoaError(.fileReadUnknown) }
                player = audio; accumulated = 0; startedAt = .now; isPlaying = true; isLoading = false
                updateNowPlaying(); startHaptics()
            } catch {
                guard token == requestID, !Task.isCancelled else { return }
                isLoading = false; message = "This sound could not start. Please try again."
            }
        }
    }
    func elapsed(at date: Date) -> TimeInterval { accumulated + (isPlaying ? startedAt.map { max(0, date.timeIntervalSince($0)) } ?? 0 : 0) }
    func toggle() { if isPlaying { pause() } else { resume() } }
    func resume() {
        guard let player else { play(selected); return }
        do { try AVAudioSession.sharedInstance().setActive(true); isPlaying = player.play(); if isPlaying { startedAt = .now }; updateNowPlaying(); startHaptics() }
        catch { message = "Playback could not resume. Try the sound again." }
    }
    func pause() { if isLoading { requestID = UUID(); playTask?.cancel(); isLoading = false }; accumulated = elapsed(at: .now); startedAt = nil; player?.pause(); isPlaying = false; pulseTask?.cancel(); updateNowPlaying() }
    func stop() {
        requestID = UUID(); playTask?.cancel(); timerTask?.cancel(); pulseTask?.cancel()
        player?.stop(); player = nil; startedAt = nil; accumulated = 0; isPlaying = false; isLoading = false; sleepDeadline = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    func match(kind: Int) {
        guard matchWeather else { return }
        let sound = Soundscape.matched(to: kind)
        if isPlaying && selected != sound { play(sound) }
        else if !isPlaying && player == nil { selected = sound }
    }
    func setSleepTimer(minutes: Int?) {
        timerTask?.cancel(); sleepDeadline = nil
        guard let minutes, minutes > 0 else { return }
        sleepDeadline = Date().addingTimeInterval(Double(minutes) * 60)
        timerTask = Task {
            try? await Task.sleep(for: .seconds(max(0, minutes * 60 - 5)))
            guard !Task.isCancelled else { return }
            player?.setVolume(0, fadeDuration: 5)
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            stop()
        }
    }
    func refreshHaptics() { pulseTask?.cancel(); if isPlaying { startHaptics() } }
    private func startHaptics() {
        pulseTask?.cancel()
        guard hapticsEnabled else { return }
        pulseTask = Task {
            while !Task.isCancelled && isPlaying && hapticsEnabled {
                if UIApplication.shared.applicationState == .active {
                    UIImpactFeedbackGenerator(style: selected == .thunder ? .soft : .light).impactOccurred(intensity: selected == .snow ? 0.15 : 0.35)
                }
                try? await Task.sleep(for: .seconds(selected == .rain ? 4 : selected == .thunder ? 9 : 7))
            }
        }
    }
    private func updateNowPlaying() {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [MPMediaItemPropertyTitle: selected.title, MPMediaItemPropertyArtist: "Atmora Soundscapes", MPNowPlayingInfoPropertyIsLiveStream: true, MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0]
    }
}
