import Foundation

enum WidgetRequest: Equatable {
    case open(String)
    case water(Int)
    case start, pause, resume

    static func resolve(
        _ command: String, generation: String, reference: String, current: String,
        unlocked: Bool, focus: Entry?, glass: Int?
    ) -> WidgetRequest {
        let fallback: String
        switch command {
        case "water": fallback = "water"
        case "start", "pause", "resume": fallback = "focus"
        case "habit", "task", "income", "expense", "quick", "finance", "goals", "elio": return .open(command)
        default: return .open("wellness")
        }
        guard unlocked, !generation.isEmpty, generation == current else { return .open(fallback) }
        switch command {
        case "water":
            if let glass, (1...10000).contains(glass), reference == String(glass) { return .water(glass) }
        case "start" where focus == nil: return .start
        case "pause" where focus?.id == reference && focus?["status"] == "running": return .pause
        case "resume" where focus?.id == reference && focus?["status"] == "paused": return .resume
        default: break
        }
        return .open(fallback)
    }
}

extension Life {
    static func bindWidgetActions() {
        LifeWidgetAction.dispatch = { command, generation, reference in
            let store = Store.live
            store.checkLock()
            let glass = store.preference("widgetLife") == "true" ? Int(settings(store)["glass"]) ?? 250 : nil
            let request = WidgetRequest.resolve(
                command, generation: generation, reference: reference, current: store.generation.uuidString,
                unlocked: store.signedIn && !store.locked && !store.loading,
                focus: currentFocus(store), glass: glass)
            switch request {
            case .open(let route): store.navigate(route)
            case .water(let amount): addWater(store, ml: amount)
            case .start:
                startFocus(store)
                store.navigate("focus")
            case .pause:
                pauseFocus(store)
                store.navigate("focus")
            case .resume:
                resumeFocus(store)
                store.navigate("focus")
            }
        }
    }

    static func populateWidget(_ state: inout WidgetState, from store: Store) {
        guard store.signedIn, !store.locked else { return }
        state.validUntil = store.calendar.dateInterval(of: .day, for: .now)?.end
        if let session = currentFocus(store) {
            state.focusID = session.id
            if session["status"] == "running" {
                state.focusStart = session.date
                state.focusEnd = session.focusEnd
            } else {
                state.pausedSeconds = Int(ceil(session.remaining(at: .now)))
            }
        }
        guard store.preference("widgetLife") == "true" else { return }
        state.glassML = Int(settings(store)["glass"]) ?? 250
        state.waterFraction = min(1, Double(water(store)) / Double(waterGoal(store)))
        let due = habits(store)
        if !due.isEmpty {
            state.habitFraction = Double(due.filter { isDone($0, store) }.count) / Double(due.count)
        }
        if let steps = HealthMetric.steps.value(store) {
            state.stepFraction = min(1, steps / Double(max(1, HealthMetric.steps.goal(store))))
        }
    }
}
