import EventKitUI
import SwiftUI

private struct CalendarEventSheet: UIViewControllerRepresentable {
    let task: Entry
    @Environment(\.dismiss) private var dismiss

    @MainActor final class Delegate: NSObject, @preconcurrency EKEventEditViewDelegate {
        let close: DismissAction
        init(close: DismissAction) { self.close = close }
        func eventEditViewController(
            _ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction
        ) {
            close()
        }
    }
    func makeCoordinator() -> Delegate { Delegate(close: dismiss) }
    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let controller = EKEventEditViewController()
        let events = EKEventStore()
        let event = EKEvent(eventStore: events)
        event.title = task.title
        event.startDate = task.date
        event.endDate = task.date.addingTimeInterval(1800)
        controller.eventStore = events
        controller.event = event
        controller.editViewDelegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}
}

struct PlannerView: View {
    @Environment(Store.self) private var store
    @State private var day = Date.now
    @State private var range = "Day"
    @State private var search = ""
    @State private var project = ""
    @State private var quick = ""
    @State private var edit: Entry?
    @State private var calendarItem: Entry?
    @State private var showCalendar = false
    @State private var prioritiesOnly = false
    private var calendar: Calendar { store.calendar }
    private var projects: [Entry] { store.items("task-lists") }
    private var overdue: [Entry] {
        store.items("tasks").filter { !$0.isComplete && $0.date < calendar.startOfDay(for: .now) }
    }
    private var visibleTasks: [Entry] {
        PlannerQuery.visible(
            store.items("tasks"), period: range, day: day, now: .now, calendar: calendar,
            query: search, project: project, prioritiesOnly: prioritiesOnly)
    }

    var body: some View {
        let tasks = visibleTasks
        List {
            Section {
                Picker("Period", selection: $range) {
                    ForEach(["Day", "Week", "Month", "Upcoming"], id: \.self) { Text($0) }
                }.pickerStyle(.segmented)
                if range != "Upcoming" && search.isEmpty {
                    calendarControls
                }
                if !projects.isEmpty {
                    Picker("Project", selection: $project) {
                        Text("All").tag("")
                        ForEach(projects) { Text($0.title).tag($0.id) }
                    }
                }
                Toggle("High priority only", isOn: $prioritiesOnly)
            }
            Section {
                HStack {
                    TextField("Quick add a task", text: $quick).onSubmit(quickAdd)
                    Button("Add task", systemImage: "plus.circle.fill", action: quickAdd)
                        .buttonStyle(.borderless).labelStyle(.iconOnly).font(.title2)
                }
                if !overdue.isEmpty {
                    Button(
                        "Move \(overdue.count) overdue tasks to today", systemImage: "arrow.turn.up.right",
                        action: carryForward
                    )
                    .font(.subheadline)
                }
            }
            Section {
                if tasks.isEmpty {
                    ContentUnavailableView(
                        "No matching tasks", systemImage: "checkmark.circle",
                        description: Text(
                            search.isEmpty
                                ? "Use quick add to plan your next step." : "Try a different name or project."
                        ))
                } else {
                    let count = tasks.filter(\.isComplete).count
                    ProgressView(value: Double(count), total: Double(tasks.count)) {
                        Text("\(count) of \(tasks.count) complete").font(.subheadline.bold())
                    }.tint(Color.pine)
                }
                ForEach(tasks) { task in
                    taskRow(task)
                }.onMove { source, destination in
                    var ordered = tasks
                    ordered.move(fromOffsets: source, toOffset: destination)
                    for index in ordered.indices { ordered[index]["rank"] = String(index) }
                    store.saveAll(ordered)
                    store.feedback(.drop)
                }
            } header: {
                HStack {
                    Text(search.isEmpty ? "Tasks" : "Results across all dates")
                    Spacer()
                    if tasks.count > 1 { EditButton() }
                }
            }
            Section("Projects") {
                ForEach(projects) { item in
                    Button {
                        edit = item
                    } label: {
                        Label(item.title, systemImage: "folder")
                    }
                }
                Button("Add project", systemImage: "folder.badge.plus") { edit = Entry("task-lists") }
            }
            Section {
                NavigationLink {
                    JournalView()
                } label: {
                    Label("Private journal", systemImage: "book.closed")
                }
                NavigationLink {
                    FocusView()
                } label: {
                    Label("Focus timer", systemImage: "timer")
                }
            }
        }
        .searchable(text: $search, prompt: "Search all tasks")
        .navigationTitle("Planner").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("New task", systemImage: "plus") { edit = newTask() }
        }
        .sheet(item: $edit) { LifeEditor($0) }
        .sheet(item: $calendarItem) { CalendarEventSheet(task: $0) }
        .onChange(of: projects) { _, items in
            if !items.contains(where: { $0.id == project }) { project = "" }
        }
        .environment(\.timeZone, calendar.timeZone)
    }

    @ViewBuilder private var calendarControls: some View {
        HStack {
            Button("Previous", systemImage: "chevron.left") { shift(-1) }.labelStyle(.iconOnly)
            Spacer()
            Button {
                showCalendar.toggle()
            } label: {
                Label(day.formatted(.dateTime.day().month(.wide).year()), systemImage: "calendar")
            }
            Spacer()
            Button("Next", systemImage: "chevron.right") { shift(1) }.labelStyle(.iconOnly)
        }.buttonStyle(.borderless)
        if showCalendar || range == "Month" {
            DatePicker("Plan date", selection: $day, displayedComponents: .date).datePickerStyle(.graphical)
        } else if let start = calendar.dateInterval(of: .weekOfYear, for: day)?.start {
            HStack(spacing: 4) {
                ForEach(0..<7, id: \.self) { index in
                    let date = calendar.date(byAdding: .day, value: index, to: start) ?? day
                    let selected = calendar.isDate(date, inSameDayAs: day)
                    Button {
                        day = date
                        store.feedback(.calendar)
                    } label: {
                        VStack(spacing: 5) {
                            Text(date, format: .dateTime.weekday(.narrow)).font(.caption)
                            Text(date, format: .dateTime.day()).font(.headline.monospacedDigit())
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 7)
                        .background(selected ? Color.pine.opacity(0.16) : .clear, in: Capsule())
                    }.buttonStyle(.plain).foregroundStyle(selected ? Color.pine : .primary)
                }
            }
        }
        if !calendar.isDateInToday(day) { Button("Today") { day = .now } }
    }

    private func shift(_ offset: Int) {
        let component: Calendar.Component = range == "Day" ? .day : range == "Week" ? .weekOfYear : .month
        day = calendar.date(byAdding: component, value: offset, to: day) ?? day
        store.feedback(.calendar)
    }

    private func taskRow(_ task: Entry) -> some View {
        HStack(spacing: 12) {
            Button {
                Life.complete(task, store)
            } label: {
                Image(systemName: task.isComplete ? "checkmark.circle.fill" : "circle")
                    .font(.title2).foregroundStyle(Color.pine)
                    .contentTransition(.symbolEffect(.replace))
            }
            .accessibilityLabel(task.isComplete ? "Reopen task" : "Complete task")
            Button {
                edit = task
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        if task["priority"] == "High" {
                            Image(systemName: "flag.fill").foregroundStyle(.orange)
                        }
                        Text(task.title).strikethrough(task.isComplete)
                    }
                    if !task.notes.isEmpty {
                        Text(task.notes).lineLimit(2).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Text(task.date, format: .dateTime.day().month().hour().minute()).font(.caption)
                        .foregroundStyle(.secondary)
                    let details = [projects.first { $0.id == task["project"] }?.title ?? "", task.category]
                        .filter { !$0.isEmpty }
                    if !details.isEmpty {
                        Text(details.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                    }
                    if !task.subtasks.isEmpty {
                        Text("\(task.subtasks.filter(\.done).count) of \(task.subtasks.count) subtasks")
                            .font(.caption.bold()).foregroundStyle(Color.pine)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.foregroundStyle(.primary)
            Menu {
                Button("Add to Apple Calendar", systemImage: "calendar.badge.plus") { calendarItem = task }
                Button("Start 25 min focus", systemImage: "timer") {
                    Life.startFocus(store, category: task.category, task: task)
                }.disabled(task.isComplete || Life.currentFocus(store) != nil)
                Button("Edit task", systemImage: "pencil") { edit = task }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
        }
        .buttonStyle(.borderless)
        .swipeActions(edge: .trailing) {
            Button(task.isComplete ? "Reopen" : "Complete", systemImage: "checkmark") {
                Life.complete(task, store)
            }.tint(.pine)
        }
    }

    private func newTask() -> Entry {
        let date = range == "Upcoming" ? Date.now : day
        let time =
            calendar.isDateInToday(date)
            ? Date.now : calendar.date(bySettingHour: 9, minute: 0, second: 0, of: date) ?? date
        return Entry(
            "tasks", title: quick.trimmingCharacters(in: .whitespacesAndNewlines), date: time,
            extra: ["project": project, "priority": prioritiesOnly ? "High" : "Normal"])
    }
    private func quickAdd() {
        let task = newTask()
        guard !task.title.isEmpty else {
            edit = task
            return
        }
        store.save(task)
        if store.error == nil {
            quick = ""
            search = ""
            store.feedback(.tap)
        }
    }
    private func carryForward() {
        var rows = overdue
        for index in rows.indices {
            let time = calendar.dateComponents([.hour, .minute], from: rows[index].date)
            rows[index].date =
                calendar.date(bySettingHour: time.hour ?? 9, minute: time.minute ?? 0, second: 0, of: .now)
                ?? .now
        }
        store.saveAll(rows)
        for row in rows { LifeAlerts.sync(row, store) }
        day = .now
        range = "Day"
    }
}

struct JournalView: View {
    @Environment(Store.self) private var store
    @State private var edit: Entry?
    @State private var query = ""
    private var groups: [Date: [Entry]] {
        let rows = (store.items("journal") + store.items("moods")).filter {
            query.isEmpty
                || [$0.title, $0.notes, $0["mood"]].joined(separator: " ").localizedCaseInsensitiveContains(
                    query)
        }.sorted { $0.date > $1.date }
        return Dictionary(grouping: rows) { store.calendar.startOfDay(for: $0.date) }
    }
    var body: some View {
        let byDay = groups
        List {
            if byDay.isEmpty {
                ContentUnavailableView(
                    "Private journal", systemImage: "book.closed",
                    description: Text(
                        query.isEmpty
                            ? "Add a reflection or check in with your mood. Entries stay on this device."
                            : "No entries match this search."))
            }
            ForEach(byDay.keys.sorted(by: >), id: \.self) { date in
                Section(date.formatted(date: .long, time: .omitted)) {
                    ForEach(byDay[date] ?? []) { row in
                        Button {
                            edit = row
                        } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                HStack {
                                    Text(row.title.isEmpty ? "Reflection" : row.title).font(.headline)
                                    Spacer()
                                    if !row["photo"].isEmpty { Image(systemName: "photo") }
                                    Text(row.date, style: .time).font(.caption).foregroundStyle(.secondary)
                                }
                                if !row.notes.isEmpty { Text(row.notes).lineLimit(4) }
                                let detail = row.kind == "moods" ? "Energy \(row["energy"]) / 5" : row["mood"]
                                if !detail.isEmpty { Text(detail).font(.caption).foregroundStyle(Color.pine) }
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
        .searchable(text: $query, prompt: "Search journal")
        .navigationTitle("Journal")
        .toolbar {
            Button("New reflection", systemImage: "square.and.pencil") { edit = Entry("journal") }
        }
        .sheet(item: $edit) { LifeEditor($0) }
        .environment(\.timeZone, store.calendar.timeZone)
    }
}
