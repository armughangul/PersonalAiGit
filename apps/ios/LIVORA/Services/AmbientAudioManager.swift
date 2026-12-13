import AVFAudio

@MainActor final class AmbientAudioManager {
    static let shared = AmbientAudioManager()
    let sounds = ["Rain", "Mountain wind", "Ocean", "Forest", "Fireplace", "Coffee shop", "Piano"]
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 24000, channels: 1)!
    init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        Task {
            for await _ in NotificationCenter.default.notifications(
                named: AVAudioSession.interruptionNotification
            ).map({ _ in true }) { stop() }
        }
    }
    func stop() {
        player.stop()
        engine.stop()
    }
    func adjust(_ value: Double) { player.volume = Float(value) }
    func play(_ name: String) {
        stop()
        let audio = AVAudioSession.sharedInstance()
        guard sounds.contains(name), !audio.isOtherAudioPlaying else { return }
        let frames = UInt32(12 * 24000)
        guard let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames), let ptr = b.floatChannelData?[0]
        else { return }
        b.frameLength = frames
        var noise = 0.0
        for i in 0..<Int(frames) {
            let t = Double(i) / 24000
            let random = Double.random(in: -1...1)
            noise = 0.974 * noise + random * 0.026
            let s: Double
            switch name {
            case "Piano":
                let f = [261.63, 392.0, 493.88, 329.63, 440, 392][Int(t / 2)]
                s = sin(2 * .pi * f * t) * exp(-t.truncatingRemainder(dividingBy: 2) * 2) * 0.21
            case "Rain": s = 0.1 * random + noise * 0.42
            case "Ocean": s = (0.08 * random + noise) * (0.51 + 0.48 * sin(t * .pi / 3))
            case "Fireplace": s = noise * 0.63 + (random > 0.999 ? 0.25 : 0)
            case "Forest": s = noise + 0.035 * sin(t * 8240 + 12 * sin(t * 17)) * pow(max(0, sin(t * 2)), 12)
            case "Coffee shop": s = noise * (0.59 + 0.2 * cos(7 * t)) + random * 0.025
            default: s = noise * (0.65 + 0.32 * sin(t))
            }
            ptr[i] = Float(s * min(1, t * 5, (12 - t) * 5))
        }
        do {
            try audio.setCategory(.ambient)
            try audio.setActive(true)
            try engine.start()
            adjust(UserDefaults.standard.double(forKey: "ambient"))
            player.scheduleBuffer(b, at: nil, options: .loops)
            player.play()
        } catch { stop() }
    }
}
