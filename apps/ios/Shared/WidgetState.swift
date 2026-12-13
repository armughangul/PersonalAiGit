import Foundation

struct WidgetState: Codable, Sendable {
    var allowance = "Hidden", salary = "Hidden", countdown = "—", goals = "—", tasks = "—", habits = "—",
        water = "—", focus = "—", activity = "—"
    var habitOptions = [String: String]()
    var generation = ""
    var validUntil: Date?
    var focusID: String?
    var focusStart: Date?
    var focusEnd: Date?
    var pausedSeconds: Int?
    var glassML: Int?
    var waterFraction: Double?
    var habitFraction: Double?
    var stepFraction: Double?

    var focusInterval: ClosedRange<Date>? {
        guard let start = focusStart, let end = focusEnd, start < end, focus == "Running" else { return nil }
        return start...end
    }

    func safe(at date: Date) -> WidgetState {
        guard !generation.isEmpty, let validUntil, validUntil > date else { return WidgetState() }
        var snapshot = self
        if let end = focusEnd, focus == "Running", date >= end {
            snapshot.focus = "Finished"
            snapshot.focusStart = nil
            snapshot.focusEnd = nil
            snapshot.focusID = nil
        }
        return snapshot
    }

}
