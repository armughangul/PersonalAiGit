import SwiftUI

extension Entry {
    var habitColor: Color {
        switch self["color"] {
        case "Indigo": .indigo
        case "Rose": .pink
        case "Amber": .orange
        case "Ocean": .blue
        default: .pine
        }
    }
    var habitIcon: String { self["icon"].isEmpty ? "leaf.fill" : self["icon"] }
}

struct HabitMatrix: View {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduce
    let habits: [Entry]
    private var week: [Date] { store.calendar.lifeDays(ending: .now, count: 7) }

    var body: some View {
        Grid(horizontalSpacing: 3, verticalSpacing: 10) {
            GridRow {
                Color.clear.frame(width: 24, height: 1)
                ForEach(week, id: \.self) { day in
                    Text(day, format: .dateTime.weekday(.narrow))
                        .font(.caption.bold())
                        .foregroundStyle(store.calendar.isDateInToday(day) ? Color.pine : Color.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(habits) { habit in
                let history = Life.history(habit, store)
                GridRow {
                    Image(systemName: habit.habitIcon)
                        .font(.subheadline).foregroundStyle(habit.habitColor).frame(width: 24)
                        .accessibilityLabel(habit.title)
                    ForEach(week, id: \.self) { day in
                        let complete = history.done(day)
                        Button {
                            withAnimation(reduce ? nil : .spring(duration: 0.32)) {
                                Life.toggle(habit, store, on: day)
                            }
                        } label: {
                            HabitDot(day: day, history: history)
                                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!history.scheduled(day) || history.rest(day))
                        .accessibilityLabel(
                            habit.title + ", " + day.formatted(date: .abbreviated, time: .omitted)
                        )
                        .accessibilityValue(complete ? "Complete" : history.rest(day) ? "Rest day" : "Open")
                    }
                }
            }
        }
    }
}

private struct HabitDot: View {
    let day: Date
    let history: HabitHistory
    var body: some View {
        let tint = history.habit.habitColor
        let progress = (history.log(day)?.lifeValue ?? 0) / max(1, history.habit.lifeValue)
        ZStack {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(tint.opacity(history.scheduled(day) ? min(1, 0.12 + progress * 0.88) : 0.03))
            if history.rest(day) || !history.scheduled(day) {
                Image(systemName: "minus").foregroundStyle(.secondary).font(.caption2)
            } else if history.done(day) {
                Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white)
                    .transition(.scale.combined(with: .opacity))
            }
        }.frame(maxWidth: 32, maxHeight: 32).aspectRatio(1, contentMode: .fit)
    }
}

struct HabitsView: View {
    @Environment(Store.self) private var store
    @State private var edit: Entry?
    private var habits: [Entry] { store.items("habits").filter { $0["archived"] != "1" } }
    private var archived: [Entry] { store.items("habits").filter { $0["archived"] == "1" } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if habits.isEmpty {
                    ContentUnavailableView(
                        "Start a habit", systemImage: "leaf.fill",
                        description: Text("Choose a schedule and track a small step over time.")
                    ).panel()
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Last seven days").font(.title3.bold())
                        HabitMatrix(habits: habits)
                    }.panel()
                    ForEach(habits) { habit in
                        HabitCard(habit: habit, edit: $edit)
                    }
                }
                Button("New habit", systemImage: "plus") { edit = Entry("habits") }
                    .buttonStyle(.glassProminent).tint(Color.pine)
                if !archived.isEmpty {
                    DisclosureGroup("Archived") {
                        ForEach(archived) { row in
                            Button(row.title) { edit = row }.padding(6)
                        }
                    }.panel()
                }
            }.padding()
        }
        .navigationTitle("Habits")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $edit) { LifeEditor($0) }
        .environment(\.timeZone, store.calendar.timeZone)
    }
}

private struct HabitCard: View {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduce
    let habit: Entry
    @Binding var edit: Entry?
    @State private var day = Date.now
    @State private var expanded = false
    private var history: HabitHistory { Life.history(habit, store) }

    var body: some View {
        let records = history
        let streak = records.streaks(through: .now)
        let number = Int(records.log(day)?.lifeValue ?? 0)
        let goal = max(1, Int(habit.lifeValue))
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: habit.habitIcon).foregroundStyle(habit.habitColor)
                    .frame(width: 42, height: 42).background(habit.habitColor.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(habit.title).font(.headline)
                    Text("\(habit.type) · \(streak.current) in a row").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Edit", systemImage: "pencil") { edit = habit }.labelStyle(.iconOnly)
            }
            if records.scheduled(day) {
                if !records.rest(day) {
                    if goal > 1 {
                        Stepper(
                            "\(number) / \(goal) \(habit["unit"])",
                            value: Binding(
                                get: { number },
                                set: {
                                    Life.log(habit, store, on: day, amount: Decimal($0))
                                }), in: 0...max(goal, number))
                        ProgressView(value: Double(min(number, goal)), total: Double(goal)).tint(habit.habitColor)
                    }
                    Button {
                        withAnimation(reduce ? nil : .spring(duration: 0.3)) {
                            Life.toggle(habit, store, on: day)
                        }
                    } label: {
                        Label(
                            records.done(day) ? "Completed" : "Mark complete",
                            systemImage: records.done(day) ? "checkmark.circle.fill" : "circle"
                        )
                        .contentTransition(.symbolEffect(.replace))
                    }.buttonStyle(.bordered).tint(habit.habitColor)
                }
                Button(records.rest(day) ? "End rest day" : "Take a rest day") {
                    Life.log(habit, store, on: day, amount: 0, rest: !records.rest(day))
                }.font(.subheadline)
            } else {
                Text("A day off this schedule").font(.subheadline).foregroundStyle(.secondary)
            }
            DisclosureGroup(isExpanded: $expanded) {
                DatePicker("Log date", selection: $day, in: ...Date.now, displayedComponents: .date).padding(
                    .vertical, 8)
                month(records)
                LabeledContent("Longest streak", value: "\(streak.longest)")
            } label: {
                Text(
                    store.calendar.isDateInToday(day)
                        ? "Calendar & statistics" : day.formatted(date: .abbreviated, time: .omitted))
            }
        }.panel()
    }

    @ViewBuilder private func month(_ history: HabitHistory) -> some View {
        let calendar = store.calendar
        if let interval = calendar.dateInterval(of: .month, for: day),
            let count = calendar.range(of: .day, in: .month, for: day)?.count
        {
            let days = (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
            let scheduled = days.filter { $0 <= .now && history.scheduled($0) && !history.rest($0) }
            let leading = (calendar.component(.weekday, from: interval.start) - calendar.firstWeekday + 7) % 7
            LabeledContent(
                day.formatted(.dateTime.month(.wide)),
                value: "\(scheduled.filter(history.done).count) / \(scheduled.count) days")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 5) {
                ForEach(0..<leading, id: \.self) { _ in Color.clear.frame(height: 30) }
                ForEach(days, id: \.self) { date in
                    Button {
                        day = date
                    } label: {
                        ZStack {
                            HabitDot(day: date, history: history)
                            if !history.done(date) && !history.rest(date) && history.scheduled(date) {
                                Text("\(calendar.component(.day, from: date))").font(.caption2)
                            }
                        }.frame(height: 30)
                            .overlay(
                                RoundedRectangle(cornerRadius: 9).stroke(
                                    calendar.isDate(date, inSameDayAs: day) ? habit.habitColor : .clear))
                    }.buttonStyle(.plain).disabled(date > .now)
                        .accessibilityLabel(date.formatted(date: .long, time: .omitted))
                }
            }.padding(.vertical, 8)
        }
    }
}
