import Charts
import SwiftUI

enum Tile: String, CaseIterable {
    case balance = "Spending plan"
    case agenda = "My day"
    case habits = "Habits"
    case breakTime = "Focus & water"
    case elio = "Daily briefing"
    case bills = "Upcoming bills"
    case trend = "Weekly spending"
    case savings = "Savings"
    case wellness = "Activity"
    case mood = "Check-in"
    case score = "Financial wellness"
    case stocks = "Watchlist"
    case notes = "Personal notes"
    case actual = "Spent today"
    case target = "Monthly savings"
    @MainActor static func layout(_ store: Store) -> [Tile] {
        let saved = store.preference("tiles")
        return saved.isEmpty
            ? [.balance, .agenda, .habits, .breakTime, .elio]
            : saved.split(separator: "|").compactMap { Tile(rawValue: String($0)) }
    }
}
struct LayoutEditor: View {
    @Environment(Store.self) var store
    @State var order = [Tile]()
    func persist() {
        store.prefer("tiles", order.map(\.rawValue).joined(separator: "|"))
        store.feedback(.drop)
    }
    var body: some View {
        List {
            Section("Drag to reorder") {
                ForEach(order, id: \.self) { tile in
                    Button {
                        order.removeAll { $0 == tile }
                        persist()
                    } label: {
                        Label(LocalizedStringKey(tile.rawValue), systemImage: "minus.circle.fill")
                    }.disabled(order.count <= 1)
                }.onMove { from, to in
                    store.feedback(.drag)
                    order.move(fromOffsets: from, toOffset: to)
                    persist()
                }
            }
            Section("Compact cards") {
                ForEach(order, id: \.self) { tile in
                    Toggle(LocalizedStringKey(tile.rawValue), isOn: store.flag("compact." + tile.rawValue))
                }
            }
            Section("More widgets") {
                ForEach(Tile.allCases.filter { !order.contains($0) }, id: \.self) { tile in
                    Button {
                        order.append(tile)
                        persist()
                    } label: {
                        Label(LocalizedStringKey(tile.rawValue), systemImage: "plus.circle.fill")
                    }
                }
            }
        }.environment(\.editMode, .constant(.active)).navigationTitle("Customize Today")
            .onAppear { order = Tile.layout(store) }
    }
}

extension Store {
    var greeting: String {
        switch calendar.component(.hour, from: .now) {
        case 0..<5: String(localized: "Welcome back")
        case 5..<12: String(localized: "Good morning")
        case 12..<17: String(localized: "Good afternoon")
        default: String(localized: "Good evening")
        }
    }
    var brief: String { briefing(evening: calendar.component(.hour, from: .now) >= 17) }

    func briefing(evening: Bool) -> String {
        let l = ledger
        let tasks = items("tasks").filter { calendar.isDateInToday($0.date) }.sorted { $0.date < $1.date }
        let remaining = tasks.filter { !$0.isComplete }
        let habits = Life.habits(self)
        let done = habits.filter { Life.isDone($0, self) }.count
        var lines = ["\(evening ? "Good evening" : "Good morning"), \(profile.title)."]
        if evening {
            lines.append("Spent today · \(money(l.todaySpent)).")
            if l.days > 0 {
                let difference = l.daily - l.todaySpent
                lines.append(
                    "\(money(abs(difference))) \(difference < 0 ? "above" : "below") your current daily allowance."
                )
            }
        }
        lines.append(
            l.days > 0
                ? "\(money(l.daily)) per day for \(l.days) days."
                : "Confirm your next payday to calculate a daily allowance.")
        if let next = l.upcoming.sorted(by: { $0.date < $1.date }).first {
            lines.append("\(next.title) is due \(next.date.formatted(date:.abbreviated,time:.omitted)).")
        }
        if !tasks.isEmpty { lines.append("\(remaining.count) of \(tasks.count) tasks left today.") }
        if !habits.isEmpty { lines.append("\(done) of \(habits.count) habits complete.") }
        if let goal = l.items("savings-goals").first(where: { $0.amount > l.saved($0) }) {
            lines.append("\(goal.title) · \(money(l.saved(goal))) of \(money(goal.amount)).")
        }
        if let steps = HealthMetric.steps.value(self) {
            lines.append("\(HealthMetric.steps.formatted(steps)) steps today.")
        }
        if Life.water(self) > 0 { lines.append("\(Life.water(self)) ml of water logged.") }
        if l.safe < 0 {
            lines.append("Review commitments before adding new expenses.")
        } else if let task = remaining.first {
            lines.append("Next up · \(task.title).")
        } else if let habit = habits.first(where: { !Life.isDone($0, self) }) {
            lines.append("Try \(habit.title) next.")
        } else {
            lines.append(evening ? "Take a moment to plan tomorrow." : "Set one priority for today.")
        }
        return lines.joined(separator: " ")
    }
}

struct TodayView: View {
    @Environment(Store.self) var store
    @Environment(\.accessibilityReduceMotion) var reduce
    @Environment(\.scenePhase) var phase
    @State private var day = Date.now
    @State private var expanded = false
    @Namespace private var buttons
    @State private var pastHeader = false
    @Namespace private var dateSpace
    var body: some View {
        ScrollView {
            LazyVStack(spacing: Design.gap) {
                header
                if store.offline || !store.workspace.conflicts.isEmpty {
                    Button {
                        store.route = .sync
                    } label: {
                        Label(
                            store.offline ? "Offline · Saved on device" : "Review sync conflicts",
                            systemImage: "icloud.slash")
                    }.buttonStyle(.glass)
                }
                ForEach(Tile.layout(store), id: \.self) { tile in
                    if store.preference("compact." + tile.rawValue) == "true" {
                        compact(tile)
                    } else {
                        switch tile {
                        case .balance: balance(store.ledger)
                        case .agenda: agenda
                        case .habits: habits
                        case .breakTime: breaks
                        default: accessory(tile)
                        }
                    }
                }
                Button {
                    store.route = .layout
                } label: {
                    Label("Customize Today", systemImage: "slider.horizontal.3")
                }.buttonStyle(.glass)
            }.padding(.horizontal, Design.margin).padding(.bottom, 72)
        }.scrollIndicators(.hidden).toolbar(.hidden, for: .navigationBar)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > 485
            } action: { _, past in
                withAnimation(reduce ? nil : Design.change) { pastHeader = past }
            }.overlay(alignment: .bottomTrailing) {
                if pastHeader || !Tile.layout(store).contains(.balance)
                    || store.preference("compact." + Tile.balance.rawValue) == "true"
                {
                    Button {
                        store.route = .quick
                    } label: {
                        Image(systemName: "plus").bold().frame(width: 36, height: 36)
                    }
                    .buttonStyle(.glassProminent).buttonBorderShape(.circle).tint(Color.deep)
                    .padding(.trailing, 18).padding(.bottom, 8).accessibilityLabel("Quick Add")
                }
            }
            .task(id: store.preference("weather") + String(phase == .active)) {
                guard phase == .active else { return }
                repeat {
                    await store.climate.update(store.preference("weather"))
                    try? await Task.sleep(for: .seconds(1800))
                } while !Task.isCancelled
            }
            .refreshable {
                await store.sync()
                store.feedback(.refresh)
            }
    }
    var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 6) {
                Button {
                    store.route = .settings
                } label: {
                    HStack(spacing: 5) {
                        Image("Mark").resizable().scaledToFit().frame(width: 36, height: 36)
                        Text("LIVORA").font(.subheadline.bold()).tracking(2).lineLimit(1).minimumScaleFactor(0.62)
                        if store.demo {
                            Text("DEMO").font(.caption2.bold()).lineLimit(1).fixedSize().padding(4).background(
                                .white.opacity(0.2), in: Capsule())
                        }
                    }
                }.accessibilityLabel("Settings").dynamicTypeSize(...DynamicTypeSize.xLarge)
                Spacer()
                GlassEffectContainer(spacing: 4) {
                    HStack(spacing: 6) {
                        Button {
                            store.route = .themes
                        } label: {
                            Image(systemName: "mountain.2").font(.body).frame(width: 44, height: 44)
                                .glassEffect(.regular.interactive(), in: .circle)
                                .glassEffectID("themes", in: buttons)
                                .glassEffectTransition(.matchedGeometry)
                        }.accessibilityLabel("Backgrounds")
                        Button {
                            store.route = .alerts
                        } label: {
                            Image(systemName: "bell").frame(width: 44, height: 44)
                                .glassEffect(.regular.interactive(), in: .circle)
                                .glassEffectID("alerts", in: buttons)
                                .glassEffectTransition(.matchedGeometry)
                        }.accessibilityLabel("Reminders")
                    }
                }.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                Button {
                    store.route = .settings
                } label: {
                    Text(String(store.profile.title.prefix(1)).uppercased()).bold().frame(width: 42, height: 42)
                        .background(Color.sprout, in: Circle()).foregroundStyle(Color.deep)
                }.accessibilityLabel("My profile").dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            VStack(alignment: .leading, spacing: 5) {
                TimelineView(.everyMinute) { clock in
                    HStack(spacing: 8) {
                        Text(clock.date, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                        Text("·")
                        Text(clock.date, style: .time)
                    }.font(.subheadline.weight(.medium))
                }
                if let report = store.climate.report, report.fresh(.now) {
                    let degrees =
                        store.profile["units"] == "imperial"
                        ? report.current.temperature_2m * 1.8 + 32 : report.current.temperature_2m
                    Label(
                        "\(store.climate.place)  \(Int(degrees.rounded()))°\(store.profile["units"] == "imperial" ? "F" : "C")",
                        systemImage: report.symbol
                    ).font(.caption.bold())
                }
                Text(
                    "\(store.greeting),\n\(store.profile.title.split(separator:" ").first.map(String.init) ?? "there")."
                )
                .font(Design.hero).minimumScaleFactor(0.76).shadow(
                    color: Design.titleShadow, radius: 8)
            }.padding(.leading, 6)
        }.foregroundStyle(.white).padding(.top, 6).padding(.bottom, 58)
    }
    func balance(_ l: Ledger) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Safe to spend", systemImage: "wallet.bifold").font(.headline)
                Spacer()
                Button {
                    store.masked.toggle()
                    store.prefer("masked", String(store.masked))
                    store.feedback(.toggle)
                } label: {
                    Image(systemName: store.masked ? "eye.slash" : "eye").frame(width: 40, height: 34)
                }.accessibilityLabel(store.masked ? Text("Show balances") : Text("Hide balances"))
                Button {
                    store.route = .quick
                } label: {
                    Image(systemName: "plus").bold().frame(width: 40, height: 40).background(
                        .white.opacity(0.18), in: Circle())
                }.accessibilityLabel("Quick Add")
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(store.currency).font(.headline).foregroundStyle(Color.sprout)
                Text(store.masked ? "••••" : l.safe.formatted(.number.precision(.fractionLength(0...2))))
                    .font(.system(size: 42, weight: .medium, design: .rounded)).contentTransition(.numericText())
                    .lineLimit(1).minimumScaleFactor(0.42)
            }
            HStack(spacing: 3) {
                let fraction = Double(
                    truncating: NSDecimalNumber(decimal: max(0, l.safe) / max(1, l.income, l.available)))
                ForEach(0..<36, id: \.self) { n in
                    Capsule().fill(
                        !store.masked && Double(n) / 36 < fraction ? Color.sprout : .white.opacity(0.22)
                    ).frame(height: 13)
                }
            }.accessibilityHidden(true)
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Daily allowance").font(.caption).opacity(0.8)
                    Text(l.days > 0 ? store.money(l.daily) : "No pay date").bold().minimumScaleFactor(0.55)
                }
                Spacer()
                if l.days > 0 {
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Until payday").font(.caption).opacity(0.8)
                        Text("\(l.days) days").bold()
                    }
                } else {
                    Button("Salary received") { store.route = .editor(store.transaction("salary")) }.buttonStyle(
                        .glass)
                }
                Button {
                    withAnimation(reduce ? nil : Design.change) { expanded.toggle() }
                } label: {
                    Image(systemName: "chevron.down").rotationEffect(.degrees(expanded ? 180 : 0)).frame(
                        width: 36, height: 44)
                }.accessibilityLabel("Spending breakdown")
            }
            if expanded {
                Divider()
                ForEach(
                    [
                        ("Available", l.available), ("Salary", l.salary), ("Spent", l.spent),
                        ("Due", l.bills + l.installments), ("Reserved", l.reserved),
                    ], id: \.0
                ) { name, value in
                    LabeledContent(name, value: store.money(value))
                }.font(.subheadline).environment(\.colorScheme, .dark)
                Text("Available less commitments and reserves. Expected income is excluded.").font(.footnote)
            }
        }.foregroundStyle(.white).padding(20).background(
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.29, blue: 0.245).opacity(0.94), Color.deep.opacity(0.86)],
                startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 28)
        )
        .overlay(RoundedRectangle(cornerRadius: 28).strokeBorder(.white.opacity(0.28)))
        .animation(reduce ? nil : Design.change, value: l.safe)
    }
    var agenda: some View {
        let dates = (-3...3).map { store.calendar.day($0, from: .now) }
        let tasks = store.items("tasks").filter { store.calendar.isDate($0.date, inSameDayAs: day) }.sorted {
            $0.date < $1.date
        }
        return VStack(alignment: .leading, spacing: 13) {
            HStack {
                Button {
                    store.route = .planner
                } label: {
                    Label("My day", systemImage: "calendar").font(.headline)
                }
                Spacer()
                Text(day.formatted(.dateTime.month(.wide).day())).font(.subheadline).foregroundStyle(.secondary)
                Button {
                    store.route = .life(Entry("tasks", date: day))
                } label: {
                    Image(systemName: "plus.circle.fill").font(.title2)
                }.accessibilityLabel("New task")
            }
            HStack(spacing: 2) {
                ForEach(dates, id: \.self) { date in
                    let selected = store.calendar.isDate(date, inSameDayAs: day)
                    Button {
                        withAnimation(reduce ? nil : Design.change) { day = date }
                        store.feedback(.calendar)
                    } label: {
                        VStack(spacing: 6) {
                            Text(date.formatted(.dateTime.weekday(.narrow))).font(.caption)
                            Text(date.formatted(.dateTime.day())).font(.callout.bold())
                        }.frame(maxWidth: .infinity).padding(.vertical, 9)
                            .foregroundStyle(selected ? Color.white : Color.primary)
                            .background {
                                if selected {
                                    Capsule().fill(Color.deep).matchedGeometryEffect(id: "day", in: dateSpace)
                                }
                            }
                    }.buttonStyle(.plain).accessibilityLabel(date.formatted(date: .complete, time: .omitted))
                }
            }
            if tasks.isEmpty { Button("Plan your day") { store.route = .planner }.font(.subheadline) }
            ForEach(tasks.prefix(3)) { task in
                HStack {
                    Button {
                        Life.complete(task, store)
                    } label: {
                        Image(systemName: task.isComplete ? "checkmark.circle.fill" : "circle").font(.title2)
                    }.accessibilityLabel("Toggle " + task.title)
                    Button {
                        store.route = .life(task)
                    } label: {
                        Text(task.title).strikethrough(task.isComplete).foregroundStyle(.primary)
                    }.buttonStyle(.plain)
                    Spacer()
                    Text(task.date, style: .time).font(.caption).foregroundStyle(.secondary)
                }
            }
        }.panel()
    }
    var habits: some View {
        let all = Life.habits(store)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button {
                    store.route = .habits
                } label: {
                    Label("Habits", systemImage: "leaf").font(.headline)
                }
                Spacer()
                Text("\(all.filter{Life.isDone($0,store)}.count) of \(all.count)").font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if all.isEmpty { Button("Add a habit") { store.route = .life(Entry("habits")) } }
            ForEach(all.prefix(4)) { h in
                Button {
                    Life.toggle(h, store)
                } label: {
                    HStack {
                        Text(h.title)
                        Spacer()
                        Image(systemName: Life.isDone(h, store) ? "checkmark.circle.fill" : "circle").font(
                            .title2
                        ).foregroundStyle(Color.pine)
                    }
                }.buttonStyle(.plain)
            }
        }.panel()
    }
    var breaks: some View {
        HStack(spacing: 12) {
            Button {
                store.route = .focus
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Focus", systemImage: "timer").font(.headline)
                    Text(store.items("focus-sessions").last?["status"].capitalized ?? "Start timer").font(
                        .subheadline)
                }.panel()
            }
            Button {
                Life.addWater(store)
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Water +", systemImage: "drop").font(.headline)
                    Text("\(Life.water(store)) ml").font(.subheadline)
                }.panel()
            }.accessibilityLabel("Log 250 ml")
        }.buttonStyle(.plain)
    }
    func compact(_ tile: Tile) -> some View {
        let summary: String =
            switch tile {
            case .balance: store.money(store.ledger.safe)
            case .actual: store.money(store.ledger.todaySpent)
            case .habits: "\(Life.habits(store).filter{Life.isDone($0,store)}.count) done"
            case .agenda:
                "\(store.items("tasks").filter{!$0.isComplete && store.calendar.isDateInToday($0.date)}.count) left"
            case .breakTime: "\(Life.water(store)) ml"
            case .score: store.ledger.score.map { "\($0) / 100" } ?? "—"
            case .wellness: HealthMetric.steps.formatted(HealthMetric.steps.value(store)) + " steps"
            case .target: store.money(store.profile.number("target"))
            case .savings: "\(store.ledger.items("savings-goals").count) goals"
            case .stocks: "\(store.items("investment-watchlists").count) watched"
            case .bills: store.money(store.ledger.bills)
            case .notes: "\(store.items("journal").count) entries"
            case .mood: "Log"
            case .trend: store.money(store.ledger.report(store.ledger.interval(.seven)).spent)
            case .elio: "Read"
            }
        return Button {
            store.prefer("compact." + tile.rawValue, "false")
        } label: {
            HStack {
                Text(LocalizedStringKey(tile.rawValue)).bold()
                Spacer()
                Text(summary).foregroundStyle(.secondary)
                Image(systemName: "chevron.down")
            }.panel()
        }.buttonStyle(.plain).accessibilityHint("Expand card")
    }
    func accessory(_ tile: Tile) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(LocalizedStringKey(tile.rawValue)).font(.headline)
            switch tile {
            case .elio:
                Button(store.masked ? "Open ELIO" : store.brief) { store.tab = 2 }.multilineTextAlignment(
                    .leading)
            case .notes:
                Button("New note", systemImage: "square.and.pencil") { store.route = .life(Entry("journal")) }
                Button("Open \(store.items("journal").count) private entries") { store.route = .journal }
            case .actual:
                Button(store.money(store.ledger.todaySpent)) { store.route = .book(.history) }.font(
                    .title2.bold())
            case .target:
                let report = store.ledger.report(store.ledger.interval(.month))
                let target = store.profile.number("target")
                if target <= 0 {
                    Button("Set monthly target") { store.route = .profile }
                } else {
                    HStack(spacing: 16) {
                        if !store.masked {
                            LifeRing(
                                value: report.surplus.chartValue, goal: target.chartValue, icon: "leaf",
                                tint: .pine
                            ).frame(width: 56, height: 56)
                        }
                        VStack(alignment: .leading) {
                            Text("\(store.money(report.surplus)) of \(store.money(target))").bold()
                            Text("Income less spending this month").font(.caption)
                        }
                    }
                }
            case .bills, .stocks, .savings:
                let list =
                    tile == .bills
                    ? store.ledger.upcoming
                    : store.ledger.items(tile == .stocks ? "investment-watchlists" : "savings-goals")
                if list.isEmpty { Button("Explore Finance") { store.tab = 1 } }
                ForEach(Array(list.prefix(4).enumerated()), id: \.offset) { _, row in
                    if tile == .savings {
                        LabeledContent(
                            row.title,
                            value: "\(store.money(store.ledger.saved(row))) / \(store.money(row.amount))")
                        if row.amount > 0 && !store.masked {
                            ProgressView(value: min(1, max(0, (store.ledger.saved(row) / row.amount).chartValue)))
                        }
                    } else if tile == .stocks {
                        Button(row.title) { store.route = .research }
                    } else {
                        LabeledContent(row.title, value: store.money(row.amount))
                    }
                }
            case .mood:
                HStack {
                    Button("How do you feel?") { store.route = .life(Entry("moods")) }
                    Spacer()
                    Button("Journal") { store.route = .journal }
                }
            case .score:
                Button(store.ledger.score.map { "\($0) / 100 · See factors" } ?? "Explore Insights") {
                    store.tab = 4
                }
            case .wellness:
                Button {
                    store.tab = 3
                } label: {
                    HStack {
                        Label(
                            HealthMetric.steps.formatted(HealthMetric.steps.value(store)) + " steps",
                            systemImage: "figure.walk")
                        Spacer()
                        Label(
                            HealthMetric.sleep.formatted(HealthMetric.sleep.value(store)) + " h",
                            systemImage: "moon.fill")
                    }
                }
                ForEach([HealthMetric.energy, .workouts, .distance], id: \.self) { metric in
                    if let value = metric.displayValue(metric.value(store), store) {
                        LabeledContent(
                            metric.label, value: metric.formatted(value) + " " + metric.chartUnit(store))
                    }
                }
                if HealthMetric.steps.value(store) == nil {
                    Text("Open Wellness to connect Apple Health or log an activity.").font(.footnote)
                }
            case .trend:
                if store.masked {
                    Text("••••")
                } else {
                    Chart(store.ledger.transactions.filter { $0.date >= store.calendar.day(-6, from: .now) }) {
                        e in
                        BarMark(x: .value("Day", e.date, unit: .day), y: .value("Spend", e.cost.chartValue))
                            .foregroundStyle(Color.pine)
                    }.frame(height: 105)
                }
            default: EmptyView()
            }
        }.panel()
    }
}
