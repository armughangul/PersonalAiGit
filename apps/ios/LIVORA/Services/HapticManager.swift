import CoreHaptics
import UIKit

@MainActor final class HapticManager {
    static let shared = HapticManager()
    private var engine: CHHapticEngine?
    func play(_ event: Feedback, intensity: Float) {
        guard intensity > 0, CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            if engine == nil {
                engine = try CHHapticEngine()
                engine?.isAutoShutdownEnabled = true
            }
            try engine?.start()
            let clicks = [.goal, .salary, .habit, .focus].contains(event) ? [0.0, 0.11] : [0.0]
            let pulses = clicks.map { t in
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        .init(parameterID: .hapticIntensity, value: intensity * (t == 0 ? 0.8 : 1)),
                        .init(parameterID: .hapticSharpness, value: event == .warning ? 0.7 : 0.32),
                    ], relativeTime: t)
            }
            let pattern = try CHHapticPattern(events: pulses, parameters: [])
            try engine?.makePlayer(with: pattern).start(atTime: 0)
        } catch { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: CGFloat(intensity)) }
    }
}
