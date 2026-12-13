import Foundation

@MainActor final class InteractionFeedbackManager {
    static let shared = InteractionFeedbackManager()
    static func defaults() {
        UserDefaults.standard.register(defaults: [
            "sound": true, "volume": 0.35, "haptics": true, "strength": 0.48, "ambient": 0.2,
        ])
    }
    func play(_ event: Feedback) {
        let d = UserDefaults.standard
        guard !d.bool(forKey: "mute." + event.rawValue) else { return }
        if d.bool(forKey: "sound") {
            let volume = d.float(forKey: "volume")
            Task { await SoundManager.shared.play(event, volume: volume) }
        }
        if d.bool(forKey: "haptics") { HapticManager.shared.play(event, intensity: d.float(forKey: "strength")) }
    }
}
