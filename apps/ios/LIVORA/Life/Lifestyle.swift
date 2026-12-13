import Foundation

/// Uses only explicit signals and logged purchases. No journal, mood, weight or
/// health-store samples enter this calculation, and the report is never persisted.
struct LifestyleReport {
    struct Comparison: Identifiable {
        let id: String
        let title: String
        let firstLabel: String
        let secondLabel: String
        let first: Decimal
        let second: Decimal
        let firstCount: Int
        let secondCount: Int
        let start: Date
        let end: Date
    }

    struct Sample {
        let date: Date
        let first: Bool
        let spent: Decimal
    }

    var comparisons: [Comparison] = []
    var lunches = 0
    var lunchDays = 0
    var period: ClosedRange<Date>
    private struct Day {
        var lunch: Bool?
        var late: Bool?
        var workHours: [Int] = []
        var purchased = false
        var restaurants: Decimal = 0
        var delivery: Decimal = 0
        var leisure: Decimal = 0
        var coffees: Decimal = 0
        var completedFocus = false
    }

    init(entries: [Entry], calendar: Calendar, currency: String, ending now: Date, days: Int, enabled: Bool) {
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -min(366, max(1, days)), to: today) ?? today
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        period = start...max(start, yesterday)
        guard enabled else { return }
        var buckets: [Date: Day] = [:]
        for entry in entries where ["transactions", "wellness", "focus-sessions"].contains(entry.kind) {
            let date = entry.date
            guard date >= start, date < today else { continue }
            let day = calendar.startOfDay(for: date)
            var record = buckets[day] ?? Day()
            switch entry.kind {
            case "wellness" where entry.category == "routine":
                record.lunch = Bool(entry["homeLunch"])
                record.late = Bool(entry["lateWork"])
            case "focus-sessions" where entry.type == "Focus" && entry["status"] == "complete":
                let minutes = NSDecimalNumber(decimal: entry.amount).doubleValue
                guard (1...180).contains(minutes) else { continue }
                let finish = date.addingTimeInterval(minutes * 60)
                guard finish < today else { continue }
                record.completedFocus = true
                if entry.category.lowercased() == "work" {
                    let hour =
                        calendar.isDate(finish, inSameDayAs: day)
                        ? calendar.component(.hour, from: finish) : 24
                    record.workHours.append(hour)
                }
            case "transactions":
                guard entry.type == "expense", entry.amount > 0,
                    entry.currency == currency || entry.currency.isEmpty
                else { continue }
                record.purchased = true
                let category = entry.category.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                switch category {
                case "delivery", "food delivery": record.delivery += entry.amount
                case "restaurants", "restaurant", "dining out":
                    if entry.title.localizedCaseInsensitiveContains("delivery")
                        || entry.title.localizedCaseInsensitiveContains("foodpanda")
                    {
                        record.delivery += entry.amount
                    } else {
                        record.restaurants += entry.amount
                    }
                case "entertainment", "leisure": record.leisure += entry.amount
                case "coffee", "café", "cafe": record.coffees += entry.amount
                default: break
                }
            default: continue
            }
            buckets[day] = record
        }
        var meals = [Sample]()
        var work = [Sample]()
        var leisure = [Sample]()
        var coffee = [Sample]()
        for (day, record) in buckets {
            if let lunch = record.lunch {
                lunchDays += 1
                if lunch { lunches += 1 }
                if record.purchased {
                    meals.append(Sample(date: day, first: lunch, spent: record.restaurants))
                }
            }
            guard record.purchased else { continue }
            let weekend = calendar.isDateInWeekend(day)
            leisure.append(Sample(date: day, first: weekend, spent: record.leisure))
            if record.completedFocus {
                coffee.append(Sample(date: day, first: weekend, spent: record.coffees))
            }
            if let late = record.late ?? record.workHours.max().map({ $0 >= 20 }) {
                work.append(Sample(date: day, first: late, spent: record.delivery))
            }
        }
        append("meals", "Restaurant spending", "Lunch from home", "Other lunches", meals)
        append("late", "Food delivery", "Late work", "Earlier finish", work)
        append("leisure", "Leisure spending", "Weekends", "Weekdays", leisure)
        append("coffee", "Coffee on focus days", "Weekends", "Weekdays", coffee)
        let weeks = Dictionary(grouping: meals) {
            calendar.dateInterval(of: .weekOfYear, for: $0.date)?.start ?? $0.date
        }
        let weekly = weeks.compactMap { week, group -> Sample? in
            guard week >= start, let next = calendar.date(byAdding: .day, value: 7, to: week),
                next <= today, group.count >= 3
            else { return nil }
            let home = group.filter(\.first).count
            guard home == 0 || home >= 2 else { return nil }
            return Sample(
                date: week, first: home >= 2, spent: group.reduce(0) { $0 + $1.spent } / Decimal(group.count))
        }
        append(
            "weeks", "Restaurant spending by week", "2+ packed lunches", "No packed lunches", weekly,
            minimum: 3)
    }

    private mutating func append(
        _ id: String, _ title: String, _ label: String, _ other: String,
        _ rows: [Sample], minimum: Int = 5
    ) {
        let a = rows.filter(\.first)
        let b = rows.filter { !$0.first }
        guard a.count >= minimum, b.count >= minimum, rows.filter({ $0.spent > 0 }).count >= 3,
            let start = rows.map(\.date).min(), let end = rows.map(\.date).max()
        else { return }
        let first = a.reduce(0) { $0 + $1.spent } / Decimal(a.count)
        let second = b.reduce(0) { $0 + $1.spent } / Decimal(b.count)
        comparisons.append(
            Comparison(
                id: id, title: title, firstLabel: label, secondLabel: other, first: first,
                second: second, firstCount: a.count, secondCount: b.count, start: start, end: end))
    }
}
