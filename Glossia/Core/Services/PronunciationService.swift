import AVFoundation
import Foundation
import Observation

public enum PronunciationAccent: String, Codable, CaseIterable, Sendable, Identifiable {
    case us = "US"
    case uk = "UK"

    public var id: String { rawValue }

    public var localeIdentifier: String {
        switch self {
        case .us: return "en-US"
        case .uk: return "en-GB"
        }
    }

    public var displayName: String {
        switch self {
        case .us: return "American (US)"
        case .uk: return "British (UK)"
        }
    }
}

/// Plays native audio URLs when provided and falls back to `AVSpeechSynthesizer` offline.
@MainActor
@Observable
public final class PronunciationService: NSObject {
    public private(set) var isSpeaking = false
    public private(set) var activeAccent: PronunciationAccent?

    private let synthesizer = AVSpeechSynthesizer()
    private var player: AVPlayer?

    public override init() {
        super.init()
        synthesizer.delegate = self
    }

    public func speak(
        text: String,
        accent: PronunciationAccent,
        audioURLString: String? = nil,
        rate: Float = AVSpeechUtteranceDefaultSpeechRate * 0.92
    ) {
        stop()
        activeAccent = accent
        isSpeaking = true

        configureAudioSession()

        if let audioURLString,
           let url = URL(string: audioURLString),
           url.scheme == "https" {
            let item = AVPlayerItem(url: url)
            let avPlayer = AVPlayer(playerItem: item)
            player = avPlayer
            NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: item,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.isSpeaking = false
                    self?.activeAccent = nil
                }
            }
            avPlayer.play()
            return
        }

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: accent.localeIdentifier)
        utterance.rate = rate
        utterance.pitchMultiplier = 1.0
        synthesizer.speak(utterance)
    }

    public func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        player?.pause()
        player = nil
        isSpeaking = false
        activeAccent = nil
    }

    private func configureAudioSession() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
        #endif
    }
}

extension PronunciationService: AVSpeechSynthesizerDelegate {
    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
            self.activeAccent = nil
        }
    }

    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
            self.activeAccent = nil
        }
    }
}
