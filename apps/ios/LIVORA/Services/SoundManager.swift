import AVFAudio

actor SoundManager {
    static let shared = SoundManager()
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private var samples: [Feedback: AVAudioPCMBuffer] = [:]
    init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }
    func play(_ event: Feedback, volume: Float) {
        guard volume > 0 else { return }
        let session = AVAudioSession.sharedInstance()
        guard !session.isOtherAudioPlaying, session.category != .record, session.category != .playAndRecord else {
            return
        }
        do {
            if !engine.isRunning {
                try session.setCategory(.ambient)
                try session.setActive(true)
                try engine.start()
            }
            if samples[event] == nil { samples[event] = render(event) }
            guard let audio = samples[event] else { return }
            player.volume = volume
            player.scheduleBuffer(audio, at: nil, options: .interrupts)
            if !player.isPlaying { player.play() }
        } catch { engine.stop() }
    }
    private func render(_ event: Feedback) -> AVAudioPCMBuffer? {
        let notes: [Double] =
            switch event {
            case .tap: [390]
            case .toggle: [490]
            case .task: [620, 880]
            case .habit: [659, 988]
            case .expense: [554, 830]
            case .salary: [440, 659, 880]
            case .goal: [523, 659, 784, 1046]
            case .warning: [442, 369]
            case .activate: [392, 587]
            case .response: [784]
            case .calendar: [520]
            case .drag: [290]
            case .drop: [432]
            case .focus: [659, 988, 1318]
            case .refresh: [740]
            }
        let duration = event == .focus ? 1.4 : notes.count == 1 ? 0.075 : 0.46
        let n = UInt32(duration * 44100)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n),
            let out = buffer.floatChannelData?[0]
        else { return nil }
        buffer.frameLength = n
        for i in 0..<Int(n) {
            var sample = 0.0
            for (j, f) in notes.enumerated() {
                let t = Double(i) / 44100 - Double(j) * duration * 0.13
                if t >= 0 { sample += sin(t * f * 2 * Double.pi) * min(1, t * 470) * exp(-t * 8 / duration) }
            }
            out[i] = Float(sample * 0.22)
        }
        return buffer
    }
}
