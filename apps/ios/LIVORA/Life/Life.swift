import Foundation

extension Entry {
    var lifeValue: Double { NSDecimalNumber(decimal: amount).doubleValue }
    var isComplete: Bool { self["done"] == "1" }
    var subtasks: [ChecklistItem] {
        get { (try? JSONDecoder().decode([ChecklistItem].self, from: Data(self["checklist"].utf8))) ?? [] }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                self["checklist"] = String(decoding: data, as: UTF8.self)
            }
        }
    }
}

struct ChecklistItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var done = false
}

extension Calendar {
    func lifeDays(ending day: Date, count: Int) -> [Date] {
        guard count > 0 else { return [] }
        let start = startOfDay(for: day)
        return (1 - count...0).compactMap { date(byAdding: .day, value: $0, to: start) }
    }
}

struct HabitHistory {
    let habit: Entry
    let calendar: Calendar
    let logs: [Date: Entry]

    init(_ habit: Entry, logs rows: [Entry], calendar: Calendar) {
        self.habit = habit
        self.calendar = calendar
        logs = Dictionary(
            rows.filter { $0["habit"] == habit.id }.map {
                (calendar.startOfDay(for: $0.date), $0)
            }, uniquingKeysWith: { old, new in old.date > new.date ? old : new })
    }

    func scheduled(_ day: Date) -> Bool {
        guard calendar.startOfDay(for: day) >= calendar.startOfDay(for: habit.date) else { return false }
        let weekday = calendar.component(.weekday, from: day)
        switch habit.type {
        case "Weekly":
            return weekday == (Int(habit["days"]) ?? calendar.component(.weekday, from: habit.date))
        case "Selected days":
            return habit["days"].split(separator: ",").compactMap { Int($0) }.contains(weekday)
        default: return true
        }
    }

    func log(_ day: Date) -> Entry? { logs[calendar.startOfDay(for: day)] }
    func rest(_ day: Date) -> Bool { log(day)?.type == "rest" }
    var goal: Decimal { max(1, habit.amount) }
    func done(_ day: Date) -> Bool { !rest(day) && (log(day)?.amount ?? 0) >= goal }

    func streaks(through date: Date) -> (current: Int, longest: Int) {
        let today = calendar.startOfDay(for: date)
        var current = 0
        var longest = 0
        // No streak can predate the first recorded completion.
        guard var day = logs.keys.min() else { return (0, 0) }
        while day <= today {
            if scheduled(day), !rest(day) {
                if done(day) {
                    current += 1
                    longest = max(longest, current)
                } else if day < today {
                    current = 0
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return (current, longest)
    }
}

enum TaskSchedule {
    static func next(_ task: Entry, calendar: Calendar) -> Entry? {
        guard task.isComplete, ["Daily", "Weekly", "Monthly"].contains(task.type) else { return nil }
        let component: Calendar.Component =
            task.type == "Daily" ? .day : task.type == "Weekly" ? .weekOfYear : .month
        var result = task
        guard var date = calendar.date(byAdding: component, value: 1, to: task.date) else { return nil }
        if component == .month, let days = calendar.range(of: .day, in: .month, for: date) {
            let originalDay = Int(task["monthlyDay"]) ?? calendar.component(.day, from: task.date)
            result["monthlyDay"] = String(originalDay)
            let offset = min(days.count, originalDay) - calendar.component(.day, from: date)
            date = calendar.date(byAdding: .day, value: offset, to: date) ?? date
        }
        result.id = UUID().uuidString.lowercased()
        result["previous"] = task.id
        result.date = date
        result["done"] = ""
        result.subtasks = task.subtasks.map { ChecklistItem(title: $0.title) }
        return result
    }
}

@MainActor
enum Life {
    static func settings(_ store: Store) -> Entry {
        store.items("life-settings").first ?? Entry("life-settings", title: "Preferences")
    }

    static func set(_ key: String, _ value: String, in store: Store) {
        var record = settings(store)
        record[key] = value
        store.save(record)
    }

    static func water(_ store: Store, on day: Date = .now) -> Int {
        store.items("water").filter { store.calendar.isDate($0.date, inSameDayAs: day) }
            .reduce(0) { $0 + NSDecimalNumber(decimal: $1.amount).intValue }
    }

    static func waterGoal(_ store: Store) -> Int { max(1, Int(settings(store)["waterGoal"]) ?? 2000) }

    static func addWater(_ store: Store, ml: Int = 250) {
        saveWater(Entry("water", title: "Water", amount: Decimal(ml)), store)
    }

    static func saveWater(_ record: Entry, _ store: Store) {
        guard record.kind == "water", record.amount >= 1, record.amount <= 10000, record.date <= Date.now,
            record.amount == Decimal(NSDecimalNumber(decimal: record.amount).intValue)
        else {
            store.error = "Enter a past or current drink between 1 and 10,000 mL."
            return
        }
        var drink = record
        let export = !store.demo && settings(store)["exportWater"] == "1"
        drink["healthExport"] = export ? "pending" : ""
        store.save(drink)
        guard store.error == nil else { return }
        store.feedback(.tap)
        store.toast = "Added \(record.amount) mL of water"
        if export {
            Task { await HealthReader.shared.export(drink, in: store) }
        }
    }

    static func history(_ habit: Entry, _ store: Store) -> HabitHistory {
        HabitHistory(habit, logs: store.items("habit-logs"), calendar: store.calendar)
    }

    static func habits(_ store: Store, on day: Date = .now) -> [Entry] {
        store.items("habits").filter {
            let history = history($0, store)
            return $0["archived"] != "1" && history.scheduled(day) && !history.rest(day)
        }
    }

    static func isDone(_ habit: Entry, _ store: Store, on day: Date = .now) -> Bool {
        history(habit, store).done(day)
    }

    static func toggle(_ habit: Entry, _ store: Store, on day: Date = .now) {
        let records = history(habit, store)
        log(habit, store, on: day, amount: records.done(day) ? 0 : records.goal)
    }

    static func log(_ habit: Entry, _ store: Store, on day: Date, amount: Decimal, rest: Bool = false) {
        let records = history(habit, store)
        guard records.scheduled(day), day <= .now, habit["archived"] != "1" else { return }
        var item = records.log(day) ?? Entry("habit-logs", date: day, extra: ["habit": habit.id])
        item.amount = amount
        item.type = rest ? "rest" : "progress"
        store.save(item)
        store.feedback(!records.done(day) && !rest && amount >= records.goal ? .habit : .toggle)
    }

    static func complete(_ task: Entry, _ store: Store) {
        var changed = task
        changed["done"] = task.isComplete ? "" : "1"
        if let next = TaskSchedule.next(changed, calendar: store.calendar),
            !store.items("tasks").contains(where: { $0["previous"] == task.id })
        {
            store.saveAll([changed, next])
            LifeAlerts.sync(next, store)
        } else {
            store.save(changed)
        }
        LifeAlerts.sync(changed, store)
        store.feedback(changed.isComplete ? .task : .toggle)
    }

    static func refresh(_ store: Store) {
        HealthReader.shared.connect(store)
        reconcileFocus(store)
        LifeAlerts.restore(store)
    }

    static func reset() {
        HealthReader.shared.disconnect()
        LifeAlerts.reset()
        stopFocusServices()
    }

    static func demoEntries(_ calendar: Calendar) -> [Entry] {
        let days = calendar.lifeDays(ending: .now, count: 25)
        let reading = Entry(
            "habits", title: "Read 20 pages", amount: 20, date: days[0], type: "Daily",
            extra: ["icon": "book.fill", "color": "Indigo", "unit": "pages"])
        let planning = Entry(
            "habits", title: "Plan tomorrow", amount: 1, date: days[0], type: "Daily",
            extra: ["icon": "sunset.fill", "color": "Amber"])
        var rows = [reading, planning]
        for (index, day) in days.enumerated() {
            if index % 5 != 1 {
                rows.append(Entry("habit-logs", amount: 20, date: day, extra: ["habit": reading.id]))
            }
            if index % 4 != 0 {
                rows.append(Entry("habit-logs", amount: 1, date: day, extra: ["habit": planning.id]))
            }
            if index % 3 != 1 {
                rows.append(
                    Entry(
                        "focus-sessions", title: "Design review", amount: 25, date: day,
                        type: "Focus", category: "Work", extra: ["status": "complete"]))
            }
        }
        rows.append(
            Entry("tasks", title: "Review the project brief", category: "Work", extra: ["priority": "High"]))
        rows.append(Entry("tasks", title: "Call the bookshop", category: "Personal", extra: ["done": "1"]))
        rows.append(
            Entry(
                "tasks", title: "Prepare weekly budget",
                date: calendar.date(byAdding: .day, value: 1, to: .now) ?? .now,
                type: "Weekly", category: "Home"))
        return rows
    }
}
