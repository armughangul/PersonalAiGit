import Foundation
import SwiftData
import Testing

@testable import LIVORA

struct LifeTests {
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }
    private func date(_ day: Int, hour: Int = 12) -> Date {
        utc.date(from: DateComponents(year: 2024, month: 1, day: day, hour: hour))!
    }

    @Test("Missing or inaccessible HealthKit readings remain unknown")
    func missingPermission() {
        let day = date(2)
        let empty = HealthSeries()
        #expect(empty.value(day: day, calendar: utc, manual: []) == nil)
        let otherDay = Entry("wellness", amount: 957, date: date(1))
        #expect(empty.value(day: day, calendar: utc, manual: [otherDay]) == nil)
        let source = HealthSeries(totals: [utc.startOfDay(for: day): 0])
        #expect(source.value(day: day, calendar: utc, manual: []) == 0)
    }

    @Test func manualDailyTotalOverridesWithoutDoubleCounting() {
        let source = HealthSeries(totals: [date(1, hour: 0): 2000])
        let first = Entry("wellness", amount: 2100, date: date(1, hour: 9))
        let second = Entry("wellness", amount: 2300, date: date(1, hour: 18))
        #expect(source.value(day: date(1), calendar: utc, manual: [second, first]) == 2300)
    }

    @Test func overlapAndSleepStages() {
        let sleep = [
            DateInterval(start: date(1, hour: 22), end: date(2, hour: 4)),
            DateInterval(start: date(1, hour: 23), end: date(2, hour: 5)),
            DateInterval(start: date(2, hour: 6), end: date(2, hour: 7)),
        ]
        let byNight = HealthSeries.durations(sleep, calendar: utc, isSleep: true)
        #expect(byNight == [date(2, hour: 0): 8])
        let byDay = HealthSeries.durations(sleep, calendar: utc, isSleep: false)
        #expect(byDay == [date(1, hour: 0): 120, date(2, hour: 0): 360])
    }

    @Test func dstSpringForward() {
        var california = utc
        california.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let start = california.date(from: DateComponents(year: 2024, month: 3, day: 9, hour: 23))!
        let end = california.date(from: DateComponents(year: 2024, month: 3, day: 10, hour: 7))!
        let totals = HealthSeries.durations(
            [DateInterval(start: start, end: end)], calendar: california, isSleep: true)
        #expect(totals[california.startOfDay(for: end)] == 7)
    }

    @Test func streaksRespectUnfinishedTodayAndRestDays() {
        let habit = Entry("habits", amount: 20, date: date(1), type: "Daily")
        let rows = (1...7).map { day in
            Entry(
                "habit-logs", amount: day == 5 ? 10 : 20, date: date(day),
                type: day == 2 ? "rest" : "progress",
                extra: ["habit": habit.id])
        }
        let history = HabitHistory(habit, logs: rows, calendar: utc)
        #expect(!history.done(date(2)))
        #expect(!history.done(date(5)))
        #expect(history.streaks(through: date(8)).current == 2)
        #expect(history.streaks(through: date(8)).longest == 3)
        #expect(history.streaks(through: date(9)).current == 0)
    }

    @Test func selectedWeekdaysAndWeeklyFrequency() {
        var habit = Entry("habits", date: date(1), type: "Selected days", extra: ["days": "2,4"])
        let history = HabitHistory(habit, logs: [], calendar: utc)
        #expect(history.scheduled(date(1)))
        #expect(!history.scheduled(date(2)))
        #expect(history.scheduled(date(3)))
        habit.type = "Weekly"
        habit["days"] = "2"
        let weekly = HabitHistory(habit, logs: [], calendar: utc)
        #expect(weekly.scheduled(date(8)))
        #expect(!weekly.scheduled(date(3)))
    }

    @Test func monthlyRecurrenceRestoresOriginalDeadline() throws {
        var first = Entry("tasks", date: date(31), type: "Monthly")
        first.subtasks = [ChecklistItem(title: "Send work", done: true)]
        #expect(TaskSchedule.next(first, calendar: utc) == nil)
        first["done"] = "1"
        var second = try #require(TaskSchedule.next(first, calendar: utc))
        #expect(utc.component(.day, from: second.date) == 29)
        #expect(!second.isComplete)
        #expect(second.id != first.id)
        #expect(second["previous"] == first.id)
        #expect(second.subtasks.first?.done == false)
        second["done"] = "1"
        let third = try #require(TaskSchedule.next(second, calendar: utc))
        #expect(utc.component(.day, from: third.date) == 31)
    }

    @Test func pausedFocusSurvivesRelaunch() throws {
        let start = date(1)
        var row = Entry("focus-sessions", amount: 25, date: start, extra: ["status": "running"])
        let resume = start.addingTimeInterval(5000)
        row.setPaused(true, at: start.addingTimeInterval(60))
        let serialized = try JSONEncoder().encode(row)
        var restored = try JSONDecoder().decode(Entry.self, from: serialized)
        #expect(restored.remaining(at: resume) == 1440)
        restored.setPaused(false, at: resume)
        #expect(restored.remaining(at: resume.addingTimeInterval(20)) == 1420)
        #expect(restored.remaining(at: resume.addingTimeInterval(1440)) == 0)
        #expect(restored.remaining(at: resume.addingTimeInterval(3000)) == 0)
    }

    @Test func privateDataNeverEntersQueue() {
        var workspace = Workspace()
        let kinds = [
            "wellness", "moods", "habits", "habit-logs", "life-settings", "water", "journal", "reminders",
        ]
        for kind in kinds {
            let item = Entry(kind, title: "Local only")
            workspace.apply(item)
            let collision = Remote(recordId: item.id, kind: "tasks", version: 1, deleted: true, data: [:])
            workspace.receive(collision)
            #expect(workspace.entries.contains(item))
            workspace.apply(item, delete: true)
        }
        #expect(workspace.queue.isEmpty)
        #expect(workspace.entries.isEmpty)
    }

    @Test @MainActor func separateSnapshotsRoundTripAndErase() throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        // SwiftData may retain open SQLite files. Leave the unique temporary directory for system cleanup.
        let owner = UUID().uuidString
        let a = try LocalRepository(directory: directory, owner: owner)
        var data = Workspace()
        let task = Entry("tasks", title: "Send invoice")
        let journal = Entry("journal", title: "A quiet day")
        data.apply(task)
        data.apply(journal)
        try a.write(data)
        let records = try a.container.mainContext.fetch(FetchDescriptor<Snapshot>())
        #expect(records.count == 2)
        let general = try #require(records.first { $0.owner == owner })
        let decoded = try JSONDecoder().decode(Workspace.self, from: general.payload)
        #expect(decoded.entries == [task])
        #expect(decoded.queue.map(\.recordId) == [task.id])
        #expect(try a.lifeEntries() == [journal])
        let reopened = try LocalRepository(directory: directory, owner: owner)
        #expect(try reopened.load().entries == [task, journal])
        let other = try LocalRepository(directory: directory, owner: UUID().uuidString)
        #expect(try other.load().entries.isEmpty)
        #expect(try other.lifeEntries().isEmpty)
        try a.erase()
        #expect(try a.load().entries.isEmpty)
        #expect(try a.lifeEntries().isEmpty)
    }

    @Test @MainActor func migrateLegacyMixedSnapshot() throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        // SwiftData may retain open SQLite files. Leave the unique temporary directory for system cleanup.
        let owner = UUID().uuidString
        let repository = try LocalRepository(directory: directory, owner: owner)
        let drink = Entry("water", amount: 250)
        let old = Workspace(entries: [drink])
        let snapshot = Snapshot(owner: owner, payload: try JSONEncoder().encode(old))
        repository.container.mainContext.insert(snapshot)
        try repository.container.mainContext.save()
        #expect(try repository.load().entries == [drink])
        #expect(try repository.lifeEntries() == [drink])
        #expect(try JSONDecoder().decode(Workspace.self, from: snapshot.payload).entries.isEmpty)
        #expect(try repository.load().entries == [drink])
    }
}

extension LifeTests {
    @Test func gatedLifestyleComparisonsUseMatchedDatesOnly() throws {
        var rows: [Entry] = []
        for day in 1...14 {
            let home = day <= 7
            rows.append(
                Entry("wellness", date: date(day), category: "routine", extra: ["homeLunch": String(home)]))
            rows.append(
                Entry(
                    "transactions", amount: home ? 100 : 300, date: date(day), type: "expense",
                    category: "Restaurants", currency: "PKR"))
            rows.append(
                Entry(
                    "transactions", amount: 20000, date: date(day), type: "transfer",
                    category: "Restaurants", currency: "PKR"))
            rows.append(
                Entry(
                    "transactions", amount: 40000, date: date(day), type: "expense",
                    category: "Restaurants", currency: "USD"))
        }
        rows.append(Entry("wellness", date: date(15), category: "routine", extra: ["homeLunch": "true"]))
        rows.append(
            Entry("transactions", amount: 4500, date: date(16), type: "expense", category: "Restaurants"))
        rows.append(Entry("wellness", date: date(17), category: "routine", extra: ["homeLunch": "true"]))
        let off = LifestyleReport(
            entries: rows, calendar: utc, currency: "PKR", ending: date(17), days: 30, enabled: false)
        #expect(off.comparisons.isEmpty)
        #expect(off.lunchDays == 0)
        let on = LifestyleReport(
            entries: rows, calendar: utc, currency: "PKR", ending: date(17), days: 30, enabled: true)
        #expect(on.lunchDays == 15)
        #expect(on.lunches == 8)
        let meals = try #require(on.comparisons.first { $0.id == "meals" })
        #expect(meals.first == 100)
        #expect(meals.second == 300)
        #expect(meals.firstCount == 7)
        #expect(meals.secondCount == 7)
        let sparse = LifestyleReport(
            entries: rows, calendar: utc, currency: "PKR", ending: date(10), days: 30, enabled: true)
        #expect(sparse.comparisons.isEmpty)
    }

    @Test func workDeliveryAndWeekendSamples() throws {
        var rows = [Entry]()
        for day in 1...28 {
            let late = day.isMultiple(of: 2)
            rows.append(
                Entry(
                    "focus-sessions", amount: 25, date: date(day, hour: late ? 20 : 17),
                    type: "Focus", category: "Work", extra: ["status": "complete"]))
            rows.append(
                Entry(
                    "transactions", title: "Foodpanda", amount: late ? 600 : 200,
                    date: date(day), type: "expense", category: "Restaurants"))
            rows.append(
                Entry(
                    "transactions", amount: utc.isDateInWeekend(date(day)) ? 300 : 100,
                    date: date(day), type: "expense", category: "Entertainment"))
        }
        let report = LifestyleReport(
            entries: rows, calendar: utc, currency: "PKR", ending: date(29), days: 30, enabled: true)
        let work = try #require(report.comparisons.first { $0.id == "late" })
        #expect(work.first == 600)
        #expect(work.second == 200)
        let weekend = try #require(report.comparisons.first { $0.id == "leisure" })
        #expect(weekend.firstCount == 8)
        #expect(weekend.secondCount == 20)
        #expect(weekend.first == 300)
        #expect(weekend.second == 100)
    }

    @Test func weeklyMealsNormalizeLoggedDays() throws {
        var rows = [Entry]()
        for index in 0..<70 {
            let day = utc.date(byAdding: .day, value: index, to: date(1))!
            let home = (index / 7).isMultiple(of: 2)
            rows.append(Entry("wellness", date: day, category: "routine", extra: ["homeLunch": String(home)]))
            rows.append(
                Entry(
                    "transactions", amount: home ? 80 : 180, date: day, type: "expense",
                    category: "Restaurants"))
        }
        var calendar = utc
        calendar.firstWeekday = 2
        let report = LifestyleReport(
            entries: rows, calendar: calendar, currency: "PKR", ending: date(71), days: 70, enabled: true)
        let weeks = try #require(report.comparisons.first { $0.id == "weeks" })
        #expect(weeks.firstCount == 5)
        #expect(weeks.secondCount == 5)
        #expect(weeks.first == 80)
        #expect(weeks.second == 180)
    }

    @Test func quietHoursCrossMidnightAndProtectReminderText() throws {
        let reminder = Entry(
            "reminders", title: "Private instructions", date: date(3, hour: 22),
            type: "Selected days", category: "Medication", extra: ["days": "2,4,5,4,9"])
        var prefs = Entry("life-settings", extra: ["quiet": "1", "alertSound": "1"])
        let plans = LifeAlertPlan.make(reminder, preferences: prefs, calendar: utc, now: date(2))
        #expect(plans.map(\.weekday) == [2, 4, 5])
        #expect(plans.allSatisfy { $0.repeats && !$0.audible && !$0.body.contains("Private") })
        #expect(LifeAlertPlan.quiet(hour: 6, preferences: prefs))
        #expect(!LifeAlertPlan.quiet(hour: 7, preferences: prefs))
        prefs["mute.category.Medication"] = "1"
        #expect(LifeAlertPlan.make(reminder, preferences: prefs, calendar: utc, now: date(2)).isEmpty)
    }

    @Test func taskLeadFallsBackToDeadlineAndCancels() throws {
        var task = Entry("tasks", date: date(2), extra: ["notify": "1", "lead": "30"])
        let prefs = Entry("life-settings")
        let early = try #require(
            LifeAlertPlan.make(task, preferences: prefs, calendar: utc, now: date(1)).first)
        #expect(early.time.hour == 11)
        #expect(early.time.minute == 30)
        let final = try #require(
            LifeAlertPlan.make(task, preferences: prefs, calendar: utc, now: date(2).addingTimeInterval(-100))
                .first)
        #expect(final.time.hour == 12)
        #expect(final.time.minute == 0)
        task["done"] = "1"
        #expect(LifeAlertPlan.make(task, preferences: prefs, calendar: utc, now: date(1)).isEmpty)
    }

    @Test func widgetExpiryAndSessionGuards() throws {
        var state = WidgetState()
        state.generation = "A"
        state.validUntil = date(3)
        state.allowance = "Private"
        state.focus = "Running"
        state.focusStart = date(1)
        state.focusEnd = date(2)
        let restored = try JSONDecoder().decode(WidgetState.self, from: JSONEncoder().encode(state))
        #expect(restored.safe(at: date(2)).focus == "Finished")
        #expect(restored.safe(at: date(3)).allowance == "Hidden")
        #expect(restored.safe(at: date(3)).generation.isEmpty)
        let row = Entry("focus-sessions", id: "123", amount: 25, date: date(1), extra: ["status": "running"])
        func resolve(_ name: String, _ reference: String, _ account: String, _ unlocked: Bool)
            -> WidgetRequest
        {
            WidgetRequest.resolve(
                name, generation: "A", reference: reference, current: account,
                unlocked: unlocked, focus: row, glass: 250)
        }
        #expect(resolve("pause", "123", "A", true) == .pause)
        #expect(resolve("pause", "124", "A", true) == .open("focus"))
        #expect(resolve("pause", "123", "B", true) == .open("focus"))
        #expect(resolve("water", "250", "A", false) == .open("water"))
        #expect(resolve("water", "250", "A", true) == .water(250))
        #expect(resolve("water", "1000", "A", true) == .open("water"))
    }

    @Test func focusInstantAndDuplicateReconciliation() {
        let now = date(1)
        var session = Entry("focus-sessions", amount: 25, date: now, extra: ["status": "running"])
        session.setPaused(true, at: now.addingTimeInterval(0.25))
        session.setPaused(false, at: now.addingTimeInterval(10.875))
        #expect(session.remaining(at: now.addingTimeInterval(10.875)) == 1499.75)
        let live = FocusTimeline([session], now: now.addingTimeInterval(100))
        #expect(live.matches(session: session.id, deadline: session.focusEnd))
        #expect(!live.matches(session: session.id, deadline: session.focusEnd.addingTimeInterval(2)))
        let end = FocusTimeline([session], now: session.focusEnd)
        #expect(end.running.isEmpty)
        #expect(end.expired.count == 1)
        session["status"] = "complete"
        #expect(FocusTimeline([session], now: session.focusEnd).expired.isEmpty)
    }

    @Test func tenThousandTaskHistory() {
        let rows = (0..<10000).map { index in
            Entry(
                "tasks", id: String(index), title: "Review \(index)", date: date(index % 20 + 1),
                extra: ["priority": index.isMultiple(of: 2) ? "High" : "Low"])
        }
        let day = PlannerQuery.visible(
            rows, period: "Day", day: date(1), now: date(1), calendar: utc,
            query: "", project: "", prioritiesOnly: true)
        #expect(day.count == 500)
        let found = PlannerQuery.visible(
            rows, period: "Day", day: date(1), now: date(1), calendar: utc,
            query: "review 9999", project: "", prioritiesOnly: false)
        #expect(found.map(\.id) == ["9999"])
    }
}

extension LifeTests {
    @Test func workoutsCombinePausesAndOverlappingSourcesAcrossMidnight() {
        let first = DateInterval(start: date(1, hour: 23), end: date(2, hour: 1))
        let second = DateInterval(start: date(2, hour: 0), end: date(2, hour: 2))
        let minutes = HealthSeries.workoutMinutes(
            [(first, 3600), (second, 7200), (second, 7000)], calendar: utc)
        #expect(minutes[date(1, hour: 0)] == 30)
        #expect(minutes[date(2, hour: 0)] == 120)
        #expect(HealthSeries.workoutMinutes([], calendar: utc).isEmpty)
    }

    @Test func dailyChartGapsAndManualOverrides() {
        let days = [date(1), date(2), date(3)]
        let source = HealthSeries(totals: [date(1, hour: 0): 500, date(2, hour: 0): 0])
        let readings = [
            Entry("wellness", amount: 720, date: date(1)),
            Entry("wellness", amount: 600, date: date(1, hour: 9)),
        ]
        let values = source.dailyValues(days, calendar: utc, manual: readings)
        #expect(values[date(1, hour: 0)] == 720)
        #expect(values[date(2, hour: 0)] == 0)
        #expect(values[date(3, hour: 0)] == nil)
    }
}
