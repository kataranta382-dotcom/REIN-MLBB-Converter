import AVFoundation
import Foundation

/// Lightweight, generated UI tones. No external audio assets or network access required.
final class REINSoundEffects {
    enum Cue {
        case tap, imported, conversionStarted, completed, error
    }

    static let shared = REINSoundEffects()
    private var player: AVAudioPlayer?

    private init() {}

    func play(_ cue: Cue) {
        guard UserDefaults.standard.object(forKey: "reinSoundEffectsEnabled") as? Bool ?? true else { return }
        let notes: [(Double, Double)] = {
            switch cue {
            case .tap: return [(660, 0.045)]
            case .imported: return [(523, 0.075), (784, 0.095)]
            case .conversionStarted: return [(440, 0.08), (554, 0.08), (659, 0.12)]
            case .completed: return [(523, 0.08), (659, 0.08), (784, 0.16)]
            case .error: return [(330, 0.12), (247, 0.18)]
            }
        }()
        do {
            player = try AVAudioPlayer(data: makeWave(notes: notes))
            player?.volume = 0.55
            player?.prepareToPlay()
            player?.play()
        } catch {
            // Sound feedback is optional and must never interrupt app workflows.
        }
    }

    private func makeWave(notes: [(Double, Double)]) -> Data {
        let sampleRate = 22_050
        let samples: [Int16] = notes.flatMap { frequency, duration in
            let count = Int(Double(sampleRate) * duration)
            return (0..<count).map { index in
                let t = Double(index) / Double(sampleRate)
                let fadeIn = min(1.0, t / 0.008)
                let fadeOut = min(1.0, Double(count - index) / (Double(sampleRate) * 0.025))
                let envelope = min(fadeIn, fadeOut)
                let wave = sin(2.0 * Double.pi * frequency * t) * envelope * 0.28
                return Int16(max(-1.0, min(1.0, wave)) * Double(Int16.max))
            }
        }

        var pcm = Data()
        for sample in samples {
            var littleEndian = sample.littleEndian
            withUnsafeBytes(of: &littleEndian) { pcm.append(contentsOf: $0) }
        }

        let byteRate = sampleRate * 2
        let dataSize = UInt32(pcm.count)
        var wave = Data()
        wave.append(contentsOf: Array("RIFF".utf8))
        appendLE(dataSize + 36, to: &wave)
        wave.append(contentsOf: Array("WAVEfmt ".utf8))
        appendLE(UInt32(16), to: &wave)
        appendLE(UInt16(1), to: &wave)
        appendLE(UInt16(1), to: &wave)
        appendLE(UInt32(sampleRate), to: &wave)
        appendLE(UInt32(byteRate), to: &wave)
        appendLE(UInt16(2), to: &wave)
        appendLE(UInt16(16), to: &wave)
        wave.append(contentsOf: Array("data".utf8))
        appendLE(dataSize, to: &wave)
        wave.append(pcm)
        return wave
    }

    private func appendLE<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var littleEndian = value.littleEndian
        withUnsafeBytes(of: &littleEndian) { data.append(contentsOf: $0) }
    }
}
