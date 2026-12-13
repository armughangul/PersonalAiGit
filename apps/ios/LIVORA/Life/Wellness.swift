import Charts
import SwiftUI

struct LifeRing: View {
    let value: Double?
    let goal: Double
    let icon: String
    let tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.12), lineWidth: 8)
            if let value {
                Circle().trim(from: 0, to: min(max(0, value / max(goal, 1)), 1))
                    .stroke(tint.gradient, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            } else {
                Circle().stroke(tint.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [2, 5]))
            }
            Image(systemName: icon).font(.title3).foregroundStyle(tint)
        }
        .animation(reduce ? nil : .smooth(duration: 0.42), value: value)
        .accessibilityHidden(true)
    }
}

extension HealthMetric {
    @MainActor func chartUnit(_ store: Store) -> String {
        guard store.profile["units"] == "imperial" else { return unit }
        switch self {
        case .distance: return "mi"
        case .weight: return "lb"
        default: return unit
        }
    }
    @MainActor func displayValue(_ value: Double?, _ store: Store) -> Double? {
        guard let value, store.profile["units"] == "imperial" else { return value }
        switch self {
        case .distance: return value / 1.609344
        case .weight: return value / 0.45359237
        default: return value
        }
    }

    var tint: Color {
        switch self {
        case .sleep, .mindfulness: .indigo
        case .water, .distance: .blue
        case .energy: .orange
        case .heart, .resting: .pink
        default: .pine
        }
    }

    @MainActor func goal(_ store: Store) -> Int {
        Int(Life.settings(store)["goal." + rawValue]) ?? defaultGoal ?? 1
    }
    @MainActor func value(_ store: Store, day: Date = .now) -> Double? {
        let manual = store.items("wellness").filter { $0.category == rawValue }
        let series = HealthReader.shared.readings[self] ?? HealthSeries()
        return series.value(day: day, calendar: store.calendar, manual: manual)
    }
    func formatted(_ value: Double?) -> String {
        value?.formatted(.number.precision(.fractionLength(0...2))) ?? "—"
    }
}

struct WellnessView: View {
    @Environment(Store.self) private var store
    @State private var edit: Entry?
    private var mood: Entry? { store.items("moods").first { store.calendar.isDateInToday($0.date) } }
    private var activeMetrics: [HealthMetric] {
        let values = HealthMetric.allCases.filter {
            $0.defaultGoal != nil && (Life.settings(store)[$0.key] == "1" || $0.value(store) != nil)
        }
        return values.isEmpty ? [.steps, .energy, .sleep] : Array(values.prefix(3))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Your day").font(.largeTitle.bold()).foregroundStyle(.white).shadow(radius: 6)
                let goal = Life.settings(store)["wellnessGoal"]
                if !goal.isEmpty {
                    Label(goal, systemImage: "target").font(.headline).foregroundStyle(.white).shadow(
                        radius: 4)
                }
                activity
                HydrationCard(edit: $edit)
                VStack(alignment: .leading, spacing: 14) {
                    NavigationLink {
                        HabitsView()
                    } label: {
                        HStack {
                            Text("Habits").font(.title3.bold())
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                    }.buttonStyle(.plain)
                    let habits = Life.habits(store)
                    if habits.isEmpty {
                        Button("Start a habit", systemImage: "plus") { edit = Entry("habits") }
                    } else {
                        HabitMatrix(habits: Array(habits.prefix(4)))
                    }
                }.panel()
                VStack(alignment: .leading, spacing: 12) {
                    Text("How are you feeling?").font(.headline)
                    if let mood {
                        Button {
                            edit = mood
                        } label: {
                            HStack {
                                Label(mood.title, systemImage: "sun.max.fill")
                                Spacer()
                                Text("Energy \(mood["energy"])/5")
                            }
                        }
                    } else {
                        Button("Check in", systemImage: "heart.text.square") { edit = Entry("moods") }
                    }
                    Divider()
                    NavigationLink {
                        JournalView()
                    } label: {
                        Label("Private journal", systemImage: "book.closed.fill")
                    }
                }.panel()
                VStack(alignment: .leading, spacing: 14) {
                    Text("Plan & recharge").font(.headline)
                    NavigationLink {
                        LifestyleInsightsView()
                    } label: {
                        Label("Lifestyle & spending", systemImage: "chart.xyaxis.line")
                    }
                    Divider()
                    NavigationLink {
                        PlannerView()
                    } label: {
                        Label("Daily planner", systemImage: "calendar")
                    }
                    Divider()
                    NavigationLink {
                        FocusView()
                    } label: {
                        Label("Focus timer", systemImage: "timer")
                    }
                    Divider()
                    NavigationLink {
                        WellnessReminders()
                    } label: {
                        Label("Sleep schedule & reminders", systemImage: "bell.fill")
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).panel()
            }.padding()
        }
        .navigationTitle("Wellness")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            NavigationLink {
                HealthSettingsView()
            } label: {
                Image(systemName: "heart.text.clipboard").accessibilityLabel("Apple Health access")
            }
        }
        .sheet(item: $edit) { LifeEditor($0) }
        .refreshable {
            HealthReader.shared.connect(store)
            store.feedback(.refresh)
        }
        .environment(\.timeZone, store.calendar.timeZone)
    }

    private var activity: some View {
        VStack(alignment: .leading, spacing: 14) {
            NavigationLink {
                HealthTrendsView()
            } label: {
                HStack {
                    Text("Activity & trends").font(.title3.bold())
                    Spacer()
                    if HealthReader.shared.loading { ProgressView() }
                    Image(systemName: "chevron.right")
                }
            }.buttonStyle(.plain)
            HStack(alignment: .top, spacing: 10) {
                ForEach(activeMetrics) { metric in
                    NavigationLink {
                        HealthTrendsView(metric: metric)
                    } label: {
                        VStack(spacing: 6) {
                            let value = metric.value(store)
                            LifeRing(
                                value: value, goal: Double(metric.goal(store)), icon: metric.icon,
                                tint: metric.tint
                            )
                            .frame(width: 60, height: 60).padding(.vertical, 4)
                            Text(metric.formatted(metric.displayValue(value, store))).font(
                                .headline.monospacedDigit())
                            Text(metric.label).font(.caption).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity)
                    }.buttonStyle(.plain)
                }
            }
            if activeMetrics.allSatisfy({ $0.value(store) == nil }) {
                Text("No readings for today. Log a measurement or choose what to read from Apple Health.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            HStack {
                Button("Log", systemImage: "plus") { edit = Entry("wellness") }.buttonStyle(.bordered)
                Spacer()
                NavigationLink {
                    HealthSettingsView()
                } label: {
                    Label("Apple Health", systemImage: "heart.fill")
                }
            }
        }.panel()
    }
}

struct HealthSettingsView: View {
    @Environment(Store.self) private var store
    @State private var requesting = false
    private let health = HealthReader.shared
    var body: some View {
        Form {
            if !health.available || store.demo {
                Text(
                    store.demo
                        ? "Apple Health is disconnected in the demo workspace."
                        : "Apple Health is unavailable on this device. You can still log measurements manually."
                )
            }
            Section {
                ForEach(HealthMetric.allCases) { metric in
                    Toggle(isOn: access(metric)) { Label(metric.label, systemImage: metric.icon) }
                }
            } header: {
                Text("Read from Apple Health")
            } footer: {
                Text(
                    "These switches control which metrics LIVORA requests and displays. Review permissions in Apple Health. Missing readings may reflect limited access or an unavailable source. Sleep requires a compatible source or manual entries."
                )
            }
            .disabled(requesting || !health.available || store.demo)
            Section {
                Toggle("Export new drinks", isOn: access(.water, write: true))
            } footer: {
                Text(
                    "Send each new drink to Apple Health once. Existing drinks stay unchanged. Health readings and your LIVORA log are shown separately."
                )
            }
            .disabled(requesting || !health.available || store.demo)
            Section("Daily goals") {
                ForEach(HealthMetric.allCases.filter { $0.defaultGoal != nil }) { metric in
                    let step = metric == .steps ? 500 : metric == .energy ? 50 : 1
                    Stepper(
                        "\(metric.label) · \(metric.goal(store)) \(metric.unit)",
                        value: Binding(
                            get: { metric.goal(store) },
                            set: { Life.set("goal." + metric.rawValue, String($0), in: store) }
                        ), in: step...(metric == .sleep ? 24 : 100000), step: step)
                }
            }
        }.navigationTitle("Apple Health").navigationBarTitleDisplayMode(.inline)
    }
    private func access(_ metric: HealthMetric, write: Bool = false) -> Binding<Bool> {
        Binding(
            get: { Life.settings(store)[write ? "exportWater" : metric.key] == "1" },
            set: { value in
                requesting = true
                Task {
                    defer { requesting = false }
                    await health.authorize(metric, enabled: value, write: write, in: store)
                }
            })
    }
}

struct HealthTrendsView: View {
    @Environment(Store.self) private var store
    @State var metric: HealthMetric = .steps
    #if DEBUG
        var previewReadings: [HealthMetric: HealthSeries]?
    #endif
    private var series: HealthSeries {
        #if DEBUG
            if let previewReadings { return previewReadings[metric] ?? HealthSeries() }
        #endif
        return HealthReader.shared.readings[metric] ?? HealthSeries()
    }
    @State private var period = 7
    @State private var edit: Entry?

    private var days: [Date] { store.calendar.lifeDays(ending: .now, count: period) }
    private var manual: [Entry] {
        store.items("wellness").filter { $0.category == metric.rawValue }.sorted { $0.date > $1.date }
    }

    var body: some View {
        List {
            Picker("Metric", selection: $metric) {
                ForEach(HealthMetric.allCases) { Label($0.label, systemImage: $0.icon).tag($0) }
            }
            Picker("History", selection: $period) {
                Text("Week").tag(7)
                Text("Month").tag(30)
            }.pickerStyle(.segmented)
            Section {
                let values = series.dailyValues(days, calendar: store.calendar, manual: manual)
                let recorded = days.compactMap { metric.displayValue(values[$0], store) }
                if !recorded.isEmpty {
                    Text(
                        "\(metric.formatted(metric.displayValue(values[store.calendar.startOfDay(for: .now)],store))) \(metric.chartUnit(store)) today"
                    ).font(.title2.bold())
                    Chart(days, id: \.self) { day in
                        if let value = metric.displayValue(values[day], store) {
                            BarMark(
                                x: .value("Day", day, unit: .day), y: .value(metric.chartUnit(store), value)
                            )
                            .foregroundStyle(metric.tint.gradient).cornerRadius(4)
                            .accessibilityLabel(day.formatted(date: .long, time: .omitted))
                            .accessibilityValue(metric.formatted(value) + " " + metric.chartUnit(store))
                        }
                    }
                    .chartXScale(domain: (days.first ?? Date.now)...Date.now)
                    .chartXAxis { AxisMarks(values: .automatic(desiredCount: 5)) }
                    .frame(height: 192)
                    let average = recorded.reduce(0, +) / Double(recorded.count)
                    Text(
                        "Average \(metric.formatted(average)) \(metric.chartUnit(store)) across \(recorded.count) recorded days"
                    )
                    .font(.subheadline).foregroundStyle(.secondary)
                } else if HealthReader.shared.loading {
                    ProgressView("Reading Apple Health…")
                } else {
                    ContentUnavailableView(
                        "No readings", systemImage: metric.icon,
                        description: Text("Check your data sources and access, or add a measurement."))
                }
                if HealthReader.shared.failures.contains(metric) {
                    Button("Retry Apple Health") { HealthReader.shared.connect(store) }
                }
                if metric != .water {
                    Button("Log \(metric.label.lowercased())", systemImage: "plus") {
                        edit = Entry("wellness", category: metric.rawValue)
                    }
                }
                NavigationLink("Health access & goals") { HealthSettingsView() }
            } footer: {
                if metric == .sleep {
                    Text(
                        "Each night includes sleep stages from noon to noon, grouped by the following morning."
                    )
                }
                if metric == .water {
                    Text(
                        "Apple Health totals can include drinks exported from LIVORA. View local drinks under Water."
                    )
                }
            }
            if metric == .workouts, !series.workouts.isEmpty {
                let recent = series.workouts
                Section("Recent workouts") {
                    ForEach(recent.prefix(10)) { workout in
                        LabeledContent(
                            workout.title + " · "
                                + workout.date.formatted(date: .abbreviated, time: .omitted),
                            value: "\(Int(workout.minutes.rounded())) min")
                    }
                }
            }
            if !manual.isEmpty {
                Section("Manual readings") {
                    ForEach(manual) { row in
                        Button {
                            edit = row
                        } label: {
                            LabeledContent(
                                row.date.formatted(date: .abbreviated, time: .shortened),
                                value:
                                    "\(metric.formatted(metric.displayValue(row.lifeValue,store))) \(metric.chartUnit(store))"
                            )
                        }
                    }
                }
            }
        }.navigationTitle("Health trends").navigationBarTitleDisplayMode(.inline)
            .sheet(item: $edit) { LifeEditor($0) }
    }
}

private struct HydrationCard: View {
    @Environment(Store.self) private var store
    @Binding var edit: Entry?
    var body: some View {
        let settings = Life.settings(store)
        let glass = Int(settings["glass"]) ?? 250
        let bottle = Int(settings["bottle"]) ?? 500
        let ml = Life.water(store)
        let goal = Life.waterGoal(store)
        VStack(alignment: .leading, spacing: 14) {
            NavigationLink {
                WaterHistory()
            } label: {
                HStack {
                    LifeRing(value: Double(ml), goal: Double(goal), icon: "drop.fill", tint: .blue)
                        .frame(width: 60, height: 60).padding(4)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Water").font(.title3.bold())
                        Text("\(ml) / \(goal) mL").monospacedDigit().foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                }
            }.buttonStyle(.plain)
            HStack {
                Button("\(glass) mL", systemImage: "mug.fill") { Life.addWater(store, ml: glass) }
                Button("\(bottle) mL", systemImage: "waterbottle.fill") { Life.addWater(store, ml: bottle) }
                Spacer()
                Button("Other size", systemImage: "plus") { edit = Entry("water") }.labelStyle(.iconOnly)
            }.font(.subheadline).buttonStyle(.bordered).tint(.blue)
        }.panel()
    }
}

private struct WaterHistory: View {
    @Environment(Store.self) private var store
    @State private var edit: Entry?
    private var drinks: [Entry] { store.items("water").sorted { $0.date > $1.date } }
    var body: some View {
        List {
            let week = store.calendar.lifeDays(ending: .now, count: 7)
            let hits = week.filter { Life.water(store, on: $0) >= Life.waterGoal(store) }.count
            Section("Goal reached on \(hits) of the last 7 days") {
                Chart(week, id: \.self) { day in
                    BarMark(x: .value("Date", day, unit: .day), y: .value("mL", Life.water(store, on: day)))
                        .foregroundStyle(.blue.gradient).cornerRadius(5)
                    RuleMark(y: .value("Goal", Life.waterGoal(store))).foregroundStyle(Color.secondary)
                        .lineStyle(StrokeStyle(dash: [4, 4]))
                }.frame(height: 150)
                Button("Log water", systemImage: "plus") { edit = Entry("water") }
            }
            Section("Quick amounts") {
                setting("Target", key: "waterGoal", initial: 2000, step: 100)
                setting("Glass", key: "glass", initial: 250, step: 10)
                setting("Bottle", key: "bottle", initial: 500, step: 10)
                Button("Schedule reminder", systemImage: "bell") {
                    edit = Entry("reminders", category: "Water")
                }
                NavigationLink("Apple Health export") { HealthSettingsView() }
            }
            Section {
                if drinks.isEmpty { Text("Your first drink will appear here.") }
                ForEach(drinks) { drink in
                    VStack(alignment: .leading) {
                        LabeledContent(
                            drink.date.formatted(date: .abbreviated, time: .shortened),
                            value: "\(drink.amount) mL")
                        if HealthReader.shared.exporting.contains(drink.id) {
                            ProgressView("Exporting…")
                        } else if drink["healthExport"] == "saved" {
                            Label("Saved to Apple Health", systemImage: "checkmark.circle").font(.caption)
                                .foregroundStyle(.secondary)
                        } else if ["pending", "failed"].contains(drink["healthExport"]) {
                            if Life.settings(store)["exportWater"] == "1" {
                                Button("Retry Apple Health export", systemImage: "arrow.clockwise") {
                                    Task { await HealthReader.shared.export(drink, in: store) }
                                }.buttonStyle(.borderless).font(.caption)
                            } else {
                                Text("Unconfirmed export").font(.caption)
                            }
                        }
                    }
                    .swipeActions { Button("Delete", role: .destructive) { store.remove(drink) } }
                }
            } header: {
                Text("Intake history")
            } footer: {
                Text("Deleting a local entry leaves any exported Apple Health copy in place.")
            }
        }
        .navigationTitle("Water").sheet(item: $edit) { LifeEditor($0) }
    }
    private func setting(_ title: String, key: String, initial: Int, step: Int) -> some View {
        let value = Int(Life.settings(store)[key]) ?? initial
        return Stepper(
            "\(title) · \(value) mL",
            value: Binding(
                get: { value },
                set: {
                    Life.set(key, String($0), in: store)
                }), in: step...10000, step: step)
    }
}

private struct WellnessReminders: View {
    @Environment(Store.self) private var store
    @State private var edit: Entry?
    var body: some View {
        Form {
            Section("Sleep schedule") {
                DatePicker(
                    "Bedtime", selection: schedule("bedtime", fallback: 22),
                    displayedComponents: .hourAndMinute)
                DatePicker(
                    "Wake up", selection: schedule("wake", fallback: 7), displayedComponents: .hourAndMinute)
                Button("Add bedtime reminder") {
                    edit = Entry(
                        "reminders", title: "Get ready for bed",
                        date: schedule("bedtime", fallback: 22).wrappedValue, category: "Sleep")
                }
            }
            Section("Reminders") {
                NavigationLink("Delivery preferences") { LifeNotificationSettings() }
                ForEach(store.items("reminders").sorted { $0.date < $1.date }) { item in
                    Button {
                        edit = item
                    } label: {
                        VStack(alignment: .leading) {
                            Text(item.title)
                            if item["disabled"] == "1" { Text("Paused").font(.caption.bold()) }
                            Text(
                                item.category + " · " + item.type + " · "
                                    + item.date.formatted(
                                        date: item.type == "Once" ? .abbreviated : .omitted, time: .shortened)
                            )
                            .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Button("Add reminder", systemImage: "plus") { edit = Entry("reminders") }
            }
        }.navigationTitle("Schedule").sheet(item: $edit) { LifeEditor($0) }
    }
    private func schedule(_ key: String, fallback: Int) -> Binding<Date> {
        Binding(
            get: {
                let minutes = Int(Life.settings(store)[key]) ?? fallback * 60
                return store.calendar.date(
                    bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now)
                    ?? .now
            },
            set: {
                let minutes =
                    store.calendar.component(.hour, from: $0) * 60
                    + store.calendar.component(.minute, from: $0)
                Life.set(key, String(minutes), in: store)
            })
    }
}

#if DEBUG
    /// Chart-only sample series. These values never become Entry or HKSample objects.
    enum WellnessFixtures {
        static func month(ending today: Date, calendar: Calendar) -> [HealthMetric: HealthSeries] {
            let dates = calendar.lifeDays(ending: today, count: 31)
            var result = [HealthMetric: HealthSeries]()
            for (index, date) in dates.enumerated() {
                let variation = Double(index * 7 % 13)
                let active = index.isMultiple(of: 3)
                let steps = 4050 + variation * 430
                let values: [(HealthMetric, Double)] = [
                    (.steps, steps), (.distance, steps * 0.00074), (.energy, 200 + variation * 18),
                    (.sleep, 6.2 + variation * 0.21), (.weight, 73.5 + variation * 0.05),
                    (.heart, 72 + variation), (.resting, 60 + variation / 2),
                    (.mindfulness, active ? 15 : 5), (.water, 1350 + variation * 80),
                ]
                for (metric, value) in values {
                    if metric == .sleep && index.isMultiple(of: 8) { continue }
                    result[metric, default: HealthSeries()].totals[date] = value
                }
                if active {
                    let minutes = 25 + variation
                    result[.workouts, default: HealthSeries()].totals[date] = minutes
                    let workout = WorkoutSummary(
                        id: UUID(), title: index.isMultiple(of: 2) ? "Walk" : "Yoga",
                        date: date, minutes: minutes)
                    result[.workouts, default: HealthSeries()].workouts.insert(workout, at: 0)
                }
            }
            return result
        }
    }

    #Preview("Sleep gaps · preview only") {
        NavigationStack {
            HealthTrendsView(
                metric: .sleep, previewReadings: WellnessFixtures.month(ending: .now, calendar: .current))
        }.environment(Store())
    }

    #Preview("Workouts · preview only") {
        NavigationStack {
            HealthTrendsView(
                metric: .workouts, previewReadings: WellnessFixtures.month(ending: .now, calendar: .current))
        }.environment(Store())
    }

    #Preview("Wellness") {
        NavigationStack { WellnessView().background { Atmosphere() } }
            .environment(Store())
    }

    #Preview("Activity goals · illustrative values") {
        HStack(spacing: 28) {
            LifeRing(value: 5700, goal: 8000, icon: "figure.walk", tint: .pine)
            LifeRing(value: 220, goal: 400, icon: "flame.fill", tint: .orange)
            LifeRing(value: 7.3, goal: 8, icon: "bed.double.fill", tint: .indigo)
        }.padding(28).panel().padding()
    }

    #Preview("Habits") {
        NavigationStack {
            HabitMatrix(habits: Life.demoEntries(.current).filter { $0.kind == "habits" }).panel().padding()
        }.environment(Store())
    }

    #Preview("Focus") {
        NavigationStack { FocusView() }.environment(Store())
    }

    #Preview("Planner") {
        NavigationStack { PlannerView() }.environment(Store())
    }
#endif
