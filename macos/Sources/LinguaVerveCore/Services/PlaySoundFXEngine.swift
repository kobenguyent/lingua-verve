import Foundation
import AVFoundation
#if os(iOS)
import UIKit
#endif

/// Synthesized, zero-dependency, offline UI sound effects engine for lively learning feedback.
/// Uses cached in-memory 16-bit PCM WAV buffers with warm bell/marimba envelopes so playback
/// is instantaneous, never pops, and coexists cleanly with AVSpeechSynthesizer.
public enum PlaySoundEffect: String, CaseIterable, Sendable {
    case correct
    case wrong
    case tileTap
    case celebrate
}

@MainActor
public final class PlaySoundFXEngine {
    public static let shared = PlaySoundFXEngine()

    private var cachedWAVData: [PlaySoundEffect: Data] = [:]
    private var playerPools: [PlaySoundEffect: [AVAudioPlayer]] = [:]
    private let maxConcurrentPlayersPerEffect = 3

    private init() {}

    /// Plays a sound effect if `enabled` is true (wired to `store.playProfile.soundEffectsEnabled`).
    public func play(_ effect: PlaySoundEffect, enabled: Bool = true) {
        guard enabled else { return }

        #if os(iOS)
        triggerHaptic(for: effect)
        #endif

        if let idle = playerPools[effect]?.first(where: { !$0.isPlaying }) {
            idle.currentTime = 0
            idle.play()
            return
        }

        let data = wavData(for: effect)
        do {
            let player = try AVAudioPlayer(data: data)
            player.volume = volume(for: effect)
            player.play()

            var pool = playerPools[effect] ?? []
            if pool.count < maxConcurrentPlayersPerEffect {
                pool.append(player)
                playerPools[effect] = pool
            } else {
                pool[0].stop()
                pool[0] = player
                playerPools[effect] = pool
            }
        } catch {
            // Silently ignore audio device unavailability (e.g., headless CI)
        }
    }

    /// Generates (and caches) valid 44.1 kHz 16-bit mono PCM WAV data for a sound effect.
    public func wavData(for effect: PlaySoundEffect) -> Data {
        if let existing = cachedWAVData[effect] {
            return existing
        }
        let generated = Self.synthesizeWAV(for: effect)
        cachedWAVData[effect] = generated
        return generated
    }

    private func volume(for effect: PlaySoundEffect) -> Float {
        switch effect {
        case .tileTap:   return 0.28
        case .correct:   return 0.62
        case .wrong:     return 0.52
        case .celebrate: return 0.68
        }
    }

    #if os(iOS)
    private func triggerHaptic(for effect: PlaySoundEffect) {
        switch effect {
        case .correct, .celebrate:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .wrong:
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case .tileTap:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
    #endif

    // MARK: - Pure PCM WAV Synthesizer (Warm Marimba / Bell Harmonics)

    private struct ToneNote {
        let startSeconds: Double
        let durationSeconds: Double
        let frequencyHz: Double
        let amplitude: Double
        let harmonicMix: Double
        let decayRate: Double
    }

    public nonisolated static func synthesizeWAV(for effect: PlaySoundEffect) -> Data {
        let sampleRate = 44_100
        let notes: [ToneNote]
        let totalDuration: Double

        switch effect {
        case .correct:
            // Bright, joyful rising C-major sparkle chime (C5 -> E5 -> G5)
            notes = [
                ToneNote(startSeconds: 0.00, durationSeconds: 0.16, frequencyHz: 523.25, amplitude: 0.55, harmonicMix: 0.24, decayRate: 14.0),
                ToneNote(startSeconds: 0.065, durationSeconds: 0.20, frequencyHz: 659.25, amplitude: 0.60, harmonicMix: 0.26, decayRate: 12.0),
                ToneNote(startSeconds: 0.13, durationSeconds: 0.28, frequencyHz: 783.99, amplitude: 0.65, harmonicMix: 0.22, decayRate: 9.5)
            ]
            totalDuration = 0.42

        case .wrong:
            // Soft, warm descending woodblock/marimba nudge (E4 -> C4)
            notes = [
                ToneNote(startSeconds: 0.00, durationSeconds: 0.14, frequencyHz: 329.63, amplitude: 0.55, harmonicMix: 0.14, decayRate: 16.0),
                ToneNote(startSeconds: 0.10, durationSeconds: 0.22, frequencyHz: 261.63, amplitude: 0.58, harmonicMix: 0.12, decayRate: 12.0)
            ]
            totalDuration = 0.34

        case .tileTap:
            // Crisp, light marimba tap
            notes = [
                ToneNote(startSeconds: 0.00, durationSeconds: 0.055, frequencyHz: 784.0, amplitude: 0.42, harmonicMix: 0.18, decayRate: 48.0)
            ]
            totalDuration = 0.065

        case .celebrate:
            // Uplifting 4-note fanfare bloom (C5 -> E5 -> G5 -> C6)
            notes = [
                ToneNote(startSeconds: 0.00, durationSeconds: 0.22, frequencyHz: 523.25, amplitude: 0.50, harmonicMix: 0.22, decayRate: 10.0),
                ToneNote(startSeconds: 0.075, durationSeconds: 0.24, frequencyHz: 659.25, amplitude: 0.54, harmonicMix: 0.24, decayRate: 9.5),
                ToneNote(startSeconds: 0.15, durationSeconds: 0.28, frequencyHz: 783.99, amplitude: 0.58, harmonicMix: 0.25, decayRate: 8.5),
                ToneNote(startSeconds: 0.23, durationSeconds: 0.42, frequencyHz: 1046.50, amplitude: 0.66, harmonicMix: 0.22, decayRate: 6.5)
            ]
            totalDuration = 0.66
        }

        let totalSamples = Int(Double(sampleRate) * totalDuration)
        var pcm = [Int16](repeating: 0, count: totalSamples)
        let twoPi = 2.0 * Double.pi

        for i in 0..<totalSamples {
            let t = Double(i) / Double(sampleRate)
            var mixed = 0.0

            for note in notes {
                let localT = t - note.startSeconds
                guard localT >= 0 && localT <= note.durationSeconds else { continue }

                // Soft 5ms attack to guarantee zero clicks + warm exponential decay
                let attack = min(1.0, localT / 0.005)
                let release = max(0.0, 1.0 - max(0.0, (localT - (note.durationSeconds - 0.02)) / 0.02))
                let envelope = attack * release * exp(-note.decayRate * localT)

                let fundamental = sin(twoPi * note.frequencyHz * localT)
                let secondHarmonic = sin(twoPi * note.frequencyHz * 2.0 * localT)
                let sample = (fundamental + note.harmonicMix * secondHarmonic) * note.amplitude * envelope
                mixed += sample
            }

            // Soft limiter to keep output clean & distortion-free
            let clamped = max(-0.95, min(0.95, mixed * 0.72))
            pcm[i] = Int16(clamped * Double(Int16.max))
        }

        return encodeMono16BitWAV(samples: pcm, sampleRate: sampleRate)
    }

    private nonisolated static func encodeMono16BitWAV(samples: [Int16], sampleRate: Int) -> Data {
        let dataByteCount = samples.count * MemoryLayout<Int16>.size
        let riffChunkSize = 36 + dataByteCount
        var data = Data(capacity: 44 + dataByteCount)

        func appendASCII(_ s: String) { data.append(contentsOf: s.utf8) }
        func appendLE32(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendLE16(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        appendASCII("RIFF")
        appendLE32(UInt32(riffChunkSize))
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendLE32(16)                         // PCM fmt chunk size
        appendLE16(1)                          // AudioFormat = 1 (PCM)
        appendLE16(1)                          // NumChannels = 1 (Mono)
        appendLE32(UInt32(sampleRate))         // SampleRate
        appendLE32(UInt32(sampleRate * 2))     // ByteRate
        appendLE16(2)                          // BlockAlign
        appendLE16(16)                         // BitsPerSample
        appendASCII("data")
        appendLE32(UInt32(dataByteCount))

        samples.withUnsafeBufferPointer { ptr in
            if let base = ptr.baseAddress {
                data.append(UnsafeBufferPointer(start: UnsafeRawPointer(base).assumingMemoryBound(to: UInt8.self), count: dataByteCount))
            }
        }
        return data
    }
}
