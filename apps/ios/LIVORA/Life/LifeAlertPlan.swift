import Foundation

struct LifeAlertPlan {
    let time: DateComponents
    let repeats: Bool
    let weekday: Int
    let audible: Bool
    let title: String
    let body: String
    let route: String

    static func make(_ row: Entry, preferences: Entry, calendar: Calendar, now: Date) -> [Self] {
        guard preferences["mute." + row.kind] != "1", row["disabled"] != "1" else { return [] }
        let date: Date
        let repeating: Bool
        let route: String
        let body: String
        switch row.kind {
        case "tasks":
            guard row["notify"] == "1", !row.isComplete, row.date > now else { return [] }
            let advance = max(0, min(1440, Int(row["lead"]) ?? 0))
            let early = row.date.addingTimeInterval(-Double(advance * 60))
            date = early > now ? early : row.date
            repeating = false
            route = "planner"
            body = date < row.date ? "A planned task is due in \(advance) minutes." : "A planned task is due."
        case "focus-sessions":
            guard row["status"] == "running", row.focusEnd > now else { return [] }
            date = row.focusEnd
            repeating = false
            route = "focus"
            body = row.type == "Focus" ? "Make time for a short break." : "Ready for your next session?"
        case "habits":
            guard row["notify"] == "1", row["archived"] != "1" else { return [] }
            date = row.date
            repeating = true
            route = "habit"
            body = "Time for a habit check-in."
        case "reminders":
            guard preferences["mute.category." + row.category] != "1", row.type != "Once" || row.date > now
            else { return [] }
            date = row.date
            repeating = row.type != "Once"
            route = "wellness"
            body = "Open Wellness to see your reminder."
        default: return []
        }
        var components = calendar.dateComponents(
            repeating ? [.hour, .minute] : [.year, .month, .day, .hour, .minute, .second], from: date)
        components.calendar = calendar
        components.timeZone = calendar.timeZone
        let selected = repeating && ["Weekly", "Selected days"].contains(row.type)
        let weekdays =
            selected
            ? Set(row["days"].split(separator: ",").compactMap { Int($0) }.filter { (1...7).contains($0) })
                .sorted()
            : [0]
        let sound =
            preferences["alertSound"] == "1" && !quiet(hour: components.hour ?? 0, preferences: preferences)
        return weekdays.map { day in
            var at = components
            if day != 0 { at.weekday = day }
            return Self(
                time: at, repeats: repeating, weekday: day, audible: sound,
                title: row.kind == "focus-sessions" ? "Session complete" : "LIVORA reminder",
                body: body, route: route)
        }
    }

    static func quiet(hour: Int, preferences: Entry) -> Bool {
        guard preferences["quiet"] == "1" else { return false }
        let start = Int(preferences["quietStart"]) ?? 22
        let end = Int(preferences["quietEnd"]) ?? 7
        return start < end ? (start..<end).contains(hour) : hour >= start || hour < end
    }
}
