import AVFoundation
import SudokuKit
import UIKit

/// Short sounds made in code, so there are no audio files to license. Mixes with the player's own
/// music and respects the silent switch.
final class Feedback {
    static let shared = Feedback()

    enum Event: CaseIterable { case place, note, erase, wrong, unit, win, badge }

    private var players: [Event: AVAudioPlayer] = [:]
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let notice = UINotificationFeedbackGenerator()

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
    }

    func play(_ event: Event, _ settings: Settings) {
        if settings.haptics {
            switch event {
            case .place, .note, .erase: light.impactOccurred(intensity: event == .place ? 0.8 : 0.5)
            case .wrong: notice.notificationOccurred(.error)
            case .unit, .win, .badge: notice.notificationOccurred(.success)
            }
        }
        guard settings.sound else { return }
        if players[event] == nil {
            players[event] = try? AVAudioPlayer(data: Self.wav(Self.tones(event)))
        }
        players[event]?.currentTime = 0
        players[event]?.play()
    }

    private struct Tone { var hz: Double, start: Double, length: Double, volume: Double }

    private static func tones(_ e: Event) -> [Tone] {
        func run(_ notes: [Double], every gap: Double, length: Double, volume: Double) -> [Tone] {
            notes.enumerated().map { Tone(hz: $1, start: Double($0) * gap, length: length, volume: volume) }
        }
        return switch e {
        case .place: [Tone(hz: 587, start: 0, length: 0.09, volume: 0.22)]
        case .note: [Tone(hz: 880, start: 0, length: 0.05, volume: 0.12)]
        case .erase: [Tone(hz: 392, start: 0, length: 0.07, volume: 0.16)]
        case .wrong: [Tone(hz: 196, start: 0, length: 0.18, volume: 0.26), Tone(hz: 185, start: 0.07, length: 0.2, volume: 0.22)]
        case .unit: run([659, 880], every: 0.08, length: 0.25, volume: 0.2)
        case .win: run([523, 659, 784, 1047], every: 0.12, length: 0.55, volume: 0.22)
        case .badge: run([784, 1175], every: 0.1, length: 0.5, volume: 0.2)
        }
    }

    private static func wav(_ tones: [Tone]) -> Data {
        let rate = 44_100.0
        let total = tones.map { $0.start + $0.length }.max() ?? 0
        var samples = [Double](repeating: 0, count: Int(total * rate))
        for t in tones {
            let from = Int(t.start * rate), n = Int(t.length * rate)
            for i in 0..<n where from + i < samples.count {
                let s = Double(i) / rate
                let envelope = min(1, s / 0.004) * exp(-5 * s / t.length) * min(1, Double(n - i) / 200)
                let wave = sin(2 * .pi * t.hz * s) + 0.25 * sin(4 * .pi * t.hz * s)
                samples[from + i] += wave * envelope * t.volume
            }
        }
        var data = Data()
        func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = UInt32(samples.count * 2)
        data.append(contentsOf: "RIFF".utf8); put(36 + bytes); data.append(contentsOf: "WAVEfmt ".utf8)
        put(UInt32(16)); put(UInt16(1)); put(UInt16(1)); put(UInt32(rate)); put(UInt32(rate) * 2); put(UInt16(2)); put(UInt16(16))
        data.append(contentsOf: "data".utf8); put(bytes)
        for s in samples { put(Int16(max(-1, min(1, s)) * 32_767)) }
        return data
    }
}
