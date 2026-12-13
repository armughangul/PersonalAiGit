import Foundation

enum PlannerQuery {
    static func visible(
        _ tasks: [Entry], period: String, day: Date, now: Date, calendar: Calendar,
        query: String, project: String, prioritiesOnly: Bool
    ) -> [Entry] {
        let interval = calendar.dateInterval(
            of: period == "Month" ? .month : period == "Week" ? .weekOfYear : .day, for: day)
        let start = calendar.startOfDay(for: now)
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        // Parse each deadline and rank once rather than during every sort comparison.
        var ordered: [(Entry, Date, Int)] = []
        for task in tasks where task.kind == "tasks" {
            if !project.isEmpty && project != task["project"] { continue }
            if prioritiesOnly && task["priority"] != "High" { continue }
            let date = task.date
            if !search.isEmpty {
                let text = [task.title, task.category, task.notes]
                if !text.contains(where: { $0.localizedCaseInsensitiveContains(search) })
                    && !task.subtasks.contains(where: { $0.title.localizedCaseInsensitiveContains(search) })
                {
                    continue
                }
            } else if period == "Upcoming" {
                if date < start || task.isComplete { continue }
            } else {
                guard let interval, date >= interval.start && date < interval.end else { continue }
            }
            ordered.append((task, date, Int(task["rank"]) ?? Int.max))
        }
        ordered.sort { lhs, rhs in lhs.2 == rhs.2 ? lhs.1 < rhs.1 : lhs.2 < rhs.2 }
        return ordered.map { $0.0 }
    }
}
