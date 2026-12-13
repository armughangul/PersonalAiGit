import Charts
import SwiftUI

struct InsightsView: View {
    @Environment(Store.self) private var store
    @State private var period: ReportPeriod = .cycle
    @State private var from = Date.now
    @State private var through = Date.now
    @State private var selectedDate: Date?
    @State private var chart = "Trend"
    @State private var selectedCategory: String?
    @State private var scoreExpanded = false
    @State private var parity = ""
    @State private var checking = false

    var body: some View {
        let ledger = store.ledger
        let range = ledger.interval(period, from: from, through: through)
        let current = ledger.report(range)
        let previous = ledger.report(ledger.previousRange(period, range: range))
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading) {
                        Text("Net savings").font(.headline)
                        Text(store.money(current.surplus)).font(
                            .system(.largeTitle, design: .rounded, weight: .bold)
                        ).minimumScaleFactor(0.55).lineLimit(1)
                    }
                    Spacer()
                    Picker("Period", selection: $period) {
                        ForEach(ReportPeriod.allCases) { Text($0.rawValue).tag($0) }
                    }.tint(.white).glassEffect()
                }.foregroundStyle(.white)
                if period == .custom {
                    VStack {
                        DatePicker("From", selection: $from, in: ...through, displayedComponents: .date)
                        DatePicker(
                            "Through", selection: $through, in: from...Date.now, displayedComponents: .date)
                    }.panel()
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text(dateRange(range, ledger)).font(.headline)
                    if period == .cycle && ledger.starts.isEmpty {
                        Text("No confirmed salary yet. Showing this month.").font(.caption)
                    }
                    if period == .previous && ledger.starts.count < 2 {
                        Text("No earlier confirmed cycle. Showing the preceding month.").font(.caption)
                    }
                    HStack(spacing: 18) {
                        stat("Income", current.income, Color.pine)
                        stat("Spending", current.spent, .orange)
                    }
                    if !store.masked && !current.entries.isEmpty {
                        Picker("Chart", selection: $chart) {
                            ForEach(["Trend", "Flow", "Calendar"], id: \.self) { Text($0) }
                        }.pickerStyle(.segmented)
                        reportChart(current, ledger)
                    } else if current.entries.isEmpty {
                        Text("No recorded activity in this period.").foregroundStyle(.secondary)
                    }
                    Divider()
                    metrics(current)
                }.panel()
                if period != .lifetime && !current.entries.isEmpty && !previous.entries.isEmpty {
                    comparison(current, previous, ledger).panel()
                }
                if !current.categories.isEmpty { categories(current, previous).panel() }
                position(ledger).panel()
                wellnessScore(ledger).panel()
                if !store.masked {
                    NavigationLink {
                        LifestyleInsightsView()
                    } label: {
                        Label("Lifestyle & spending", systemImage: "figure.walk").financeLink()
                    }.panel()
                }
                if store.profile["correlations"] == "true", let insight = observation(current, ledger) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Weekend patterns", systemImage: "sun.max").font(.headline)
                        Text(insight)
                        Text(
                            "Based on days with logged expenses in \(dateRange(range, ledger)). An association alone can’t explain the reason."
                        ).font(.caption).foregroundStyle(.secondary)
                    }.panel()
                }
                Button {
                    store.draft =
                        "Explain my recent spending and savings patterns. Mention the period, missing data and any assumptions."
                    store.tab = 2
                } label: {
                    Label("Ask ELIO about my spending", systemImage: "sparkles").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(Color.pine)
            }.padding()
        }
        .navigationTitle("Insights")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: period) {
            selectedDate = nil
            selectedCategory = nil
        }
    }

    private func dateRange(_ range: Range<Date>, _ ledger: Ledger) -> String {
        let first = range.lowerBound.formatted(date: .abbreviated, time: .omitted)
        let last = ledger.calendar.day(-1, from: range.upperBound).formatted(
            date: .abbreviated, time: .omitted)
        return first == last ? first : "\(first) – \(last)"
    }

    private func stat(_ label: String, _ value: Decimal, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(label, systemImage: "circle.fill").font(.caption).foregroundStyle(color)
            Text(store.money(value)).font(.headline.monospacedDigit()).minimumScaleFactor(0.6).lineLimit(1)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func metrics(_ data: FinancialReport) -> some View {
        if let rate = data.savingsRate {
            LabeledContent("Savings rate", value: store.masked ? "••••" : "\(rate)%")
        }
        LabeledContent("Daily average", value: store.money(data.average))
        LabeledContent("Expenses", value: String(data.purchases.count))
        if let highest = data.highest {
            LabeledContent("Highest • \(highest.displayName)", value: store.money(highest.cost))
        }
        LabeledContent("Fixed expenses", value: store.money(data.fixed))
        LabeledContent("Flexible expenses", value: store.money(data.spent - data.fixed))
        Text(
            "Savings here means confirmed income less spending. Loan principal, transfers and earmarks are excluded."
        ).font(.caption).foregroundStyle(.secondary)
    }

    @ViewBuilder private func reportChart(_ report: FinancialReport, _ ledger: Ledger) -> some View {
        let calendar = ledger.calendar
        let interval: Calendar.Component = report.count > 93 ? .month : .day
        let data = buckets(report, calendar, interval)
        if chart == "Calendar" {
            let high = max(1, data.map(\.spent).max() ?? 0)
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: interval == .day ? 7 : 4),
                spacing: 4
            ) {
                if interval == .day {
                    ForEach(0..<7, id: \.self) { index in
                        Text(calendar.shortWeekdaySymbols[(calendar.firstWeekday - 1 + index) % 7]).font(
                            .caption2)
                    }
                    let offset =
                        (calendar.component(.weekday, from: report.range.lowerBound) - calendar.firstWeekday
                            + 7)
                        % 7
                    ForEach(0..<offset, id: \.self) { _ in Color.clear.frame(height: 20) }
                }
                ForEach(data) { point in
                    Button {
                        selectedDate = point.id
                    } label: {
                        Text(
                            point.id,
                            format: interval == .day ? .dateTime.day() : .dateTime.month().year(.twoDigits)
                        )
                        .font(.caption2).frame(maxWidth: .infinity, minHeight: 30)
                        .background(
                            Color.pine.opacity(0.08 + 0.65 * max(0, point.spent / high)),
                            in: RoundedRectangle(cornerRadius: 7))
                    }.buttonStyle(.plain)
                        .accessibilityLabel(Text(point.id.formatted(date: .abbreviated, time: .omitted)))
                        .accessibilityValue(
                            Text(
                                "Spending " + store.money(point.spentDecimal) + ", income "
                                    + store.money(point.incomeDecimal)))
                }
            }
        } else {
            Chart(data) { point in
                if chart == "Flow" {
                    BarMark(x: .value("Date", point.id, unit: interval), y: .value("Income", point.income))
                        .foregroundStyle(Color.pine)
                        .accessibilityLabel(
                            Text("Income " + point.id.formatted(date: .abbreviated, time: .omitted))
                        )
                        .accessibilityValue(Text(store.money(point.incomeDecimal)))
                    BarMark(x: .value("Date", point.id, unit: interval), y: .value("Spending", -point.spent))
                        .foregroundStyle(.orange)
                        .accessibilityLabel(
                            Text("Spending " + point.id.formatted(date: .abbreviated, time: .omitted))
                        )
                        .accessibilityValue(Text(store.money(point.spentDecimal)))
                } else {
                    LineMark(x: .value("Date", point.id, unit: interval), y: .value("Spent", point.spent))
                        .foregroundStyle(.orange)
                    PointMark(x: .value("Date", point.id, unit: interval), y: .value("Spent", point.spent))
                        .foregroundStyle(.orange).symbolSize(14)
                        .accessibilityLabel(
                            Text("Spending " + point.id.formatted(date: .abbreviated, time: .omitted))
                        )
                        .accessibilityValue(Text(store.money(point.spentDecimal)))
                }
                if let selectedDate, point.id == selectedDate {
                    RuleMark(x: .value("Selected", point.id)).foregroundStyle(.secondary)
                }
            }.chartXSelection(value: $selectedDate).frame(height: 175)
        }
        DisclosureGroup("Read chart values") {
            ForEach(data) { point in
                VStack(alignment: .leading) {
                    Text(point.id, style: .date)
                    Text(
                        "Income " + store.money(point.incomeDecimal) + " • Spending "
                            + store.money(point.spentDecimal)
                    ).font(.caption)
                }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
            }
        }.font(.subheadline)
        if let selectedDate,
            let point = data.min(by: {
                abs($0.id.timeIntervalSince(selectedDate)) < abs($1.id.timeIntervalSince(selectedDate))
            })
        {
            Text(
                "\(point.id.formatted(date: .abbreviated, time: .omitted)) • In \(store.money(point.incomeDecimal)) • Out \(store.money(point.spentDecimal))"
            ).font(.caption)
        } else {
            Text(interval == .month ? "Monthly totals · Select a month" : "Daily totals · Select a day").font(
                .caption
            ).foregroundStyle(.secondary)
        }
    }

    private struct Point: Identifiable {
        let id: Date
        let spentDecimal: Decimal
        let incomeDecimal: Decimal
        var spent: Double { spentDecimal.chartValue }
        var income: Double { incomeDecimal.chartValue }
    }
    private func buckets(_ report: FinancialReport, _ calendar: Calendar, _ unit: Calendar.Component)
        -> [Point]
    {
        let grouped = Dictionary(grouping: report.entries) {
            calendar.dateInterval(of: unit, for: $0.date)?.start ?? $0.date
        }
        var day =
            calendar.dateInterval(of: unit, for: report.range.lowerBound)?.start ?? report.range.lowerBound
        var points = [Point]()
        while day < report.range.upperBound && points.count < 2400 {
            let items = grouped[day] ?? []
            points.append(
                Point(
                    id: day, spentDecimal: items.reduce(0) { $0 + $1.cost },
                    incomeDecimal: items.reduce(0) { $0 + $1.recognizedIncome }))
            guard let next = calendar.date(byAdding: unit, value: 1, to: day) else { break }
            day = next
        }
        return points
    }

    private func comparison(_ data: FinancialReport, _ previous: FinancialReport, _ ledger: Ledger)
        -> some View
    {
        VStack(alignment: .leading, spacing: 10) {
            Text("Compared with").font(.headline)
            Text(dateRange(previous.range, ledger)).font(.subheadline).foregroundStyle(.secondary)
            change("Spending", data.spent, previous.spent)
            change("Net savings", data.surplus, previous.surplus)
            change("Daily spending", data.average, previous.average)
            Text(
                "\(data.count) days compared with \(previous.count). Daily averages account for unequal periods."
            ).font(.caption).foregroundStyle(.secondary)
        }
    }
    private func change(_ name: String, _ amount: Decimal, _ old: Decimal) -> some View {
        let pct = Decimal.change(from: old, to: amount)
        return LabeledContent(
            name, value: store.money(amount - old) + (store.masked ? "" : pct.map { " (\($0)%)" } ?? ""))
    }
    private func categories(_ data: FinancialReport, _ previous: FinancialReport) -> some View {
        let totals = data.categories
        return VStack(alignment: .leading, spacing: 10) {
            Text("Categories").font(.headline)
            if !store.masked {
                Chart(totals.filter { $0.value > 0 }, id: \.key) { pair in
                    SectorMark(
                        angle: .value("Spending", pair.value.chartValue), innerRadius: .ratio(0.68),
                        angularInset: 1
                    )
                    .foregroundStyle(by: .value("Category", pair.key)).opacity(
                        selectedCategory == nil || selectedCategory == pair.key ? 1 : 0.35
                    )
                    .accessibilityLabel(Text(pair.key)).accessibilityValue(Text(store.money(pair.value)))
                }.chartLegend(.hidden).frame(height: 170)
            }
            ForEach(totals, id: \.key) { pair in
                Button {
                    selectedCategory = pair.key == selectedCategory ? nil : pair.key
                } label: {
                    LabeledContent(pair.key, value: store.money(pair.value)).contentShape(Rectangle())
                }.buttonStyle(.plain)
                if selectedCategory == pair.key {
                    if let prior = previous.categories.first(where: { $0.key == pair.key }) {
                        change("Change", pair.value, prior.value)
                    } else {
                        Text("No comparison recorded.").font(.caption)
                    }
                    ForEach(data.entries.filter { $0.category == pair.key && $0.cost != 0 }) {
                        MovementRow(item: $0)
                    }
                }
            }
        }
    }
    private func position(_ ledger: Ledger) -> some View {
        let average = ledger.report(ledger.interval(.three)).average
        return VStack(alignment: .leading, spacing: 10) {
            Text("Today’s position").font(.headline)
            LabeledContent("Net worth", value: store.money(ledger.netWorth))
            LabeledContent(
                "Monthly commitments",
                value: store.money(
                    ledger.records.filter { $0.isSchedule && $0.kind != "receivables" }.reduce(0) {
                        $0
                            + ($1.kind == "debts"
                                ? min($1.number("installment"), ledger.outstanding($1)) : $1.monthlyCost)
                    }))
            if average > 0 && !store.masked {
                LabeledContent(
                    "Runway at 3-month pace",
                    value: "\((max(0, ledger.available) / average).quantized(0, mode: .down)) days")
            }
            if !ledger.items("savings-goals").isEmpty {
                ForEach(ledger.items("savings-goals")) { goal in
                    NavigationLink {
                        RecordDetail(original: goal)
                    } label: {
                        Text(goal.title).financeLink(store.money(ledger.saved(goal)))
                    }
                }
            }
            ForEach(ledger.activeBudgets.filter { $0.type != "reserve" }) { budget in
                LabeledContent("\(budget.title) remaining", value: store.money(ledger.usage(budget).left))
            }
        }
    }

    private func wellnessScore(_ ledger: Ledger) -> some View {
        let previous = Ledger(
            ledger.records.filter { $0.kind == "transactions" || $0.date < ledger.start },
            now: ledger.start.addingTimeInterval(-1), calendar: ledger.calendar, currency: ledger.currency)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Financial health").font(.headline)
            if let score = ledger.score {
                Text("\(score) / 100").font(.largeTitle.bold())
                ProgressView(value: Double(score), total: 100).tint(Color.pine)
                if let last = ledger.snapshots.first(where: { $0.date < ledger.start }) {
                    Text(
                        "Last recorded " + last.date.formatted(date: .abbreviated, time: .omitted) + " • "
                            + last.amount.description + " • Change " + String(score - last.amount.whole)
                    ).font(.caption)
                } else if let last = previous.score {
                    Text("Previous period estimate \(last) • Change \(score - last)").font(.caption)
                }
            } else {
                Text("More records are needed for a score.")
            }
            if !ledger.snapshots.isEmpty {
                DisclosureGroup("Recorded history") {
                    ForEach(ledger.snapshots.prefix(60)) { point in
                        LabeledContent(
                            point.date.formatted(date: .abbreviated, time: .omitted),
                            value: point.amount.description + " / 100")
                    }
                    Text("First changed score on each day with an eligible edit.").font(.caption)
                }
            }
            if !store.demo && !store.masked && ledger.score != nil {
                Button("Compare score with server") {
                    let score = WellnessScore(ledger.scoreParts)
                    checking = true
                    Task {
                        defer { checking = false }
                        do {
                            let data = try JSONEncoder().encode(score)
                            let result = try await store.api.get(
                                WellnessScore.Result.self, "analytics/financial-score", "POST", data)
                            parity =
                                result.version == WellnessScore.version && result.score == score.total
                                ? "Both calculations agree." : "Different results. The device score is shown."
                        } catch { parity = "Comparison unavailable. Your local score is unchanged." }
                    }
                }.disabled(checking)
                Text("Sends six component ratios only.").font(.caption)
                if !parity.isEmpty { Text(parity).font(.caption.bold()) }
            }
            DisclosureGroup("Scoring rules · v1", isExpanded: $scoreExpanded) {
                ForEach(ledger.scoreParts) { part in
                    VStack(alignment: .leading, spacing: 4) {
                        LabeledContent(
                            part.id,
                            value: part.points.map { "\($0.quantized(1)) / \(part.weight)" } ?? "Excluded")
                        Text(part.rule).font(.caption).foregroundStyle(.secondary)
                    }.padding(.vertical, 4)
                }
            }
            Text(
                "An internal wellness indicator only. Missing factors are excluded and the rest scaled to 100. It has no role in credit decisions."
            ).font(.caption).foregroundStyle(.secondary)
        }
    }
    private func observation(_ report: FinancialReport, _ ledger: Ledger) -> String? {
        let logged = Dictionary(grouping: report.purchases, by: { ledger.calendar.startOfDay(for: $0.date) })
        let weekends = logged.filter { ledger.calendar.isDateInWeekend($0.key) }
        let weekdays = logged.filter { !ledger.calendar.isDateInWeekend($0.key) }
        guard !store.masked, weekends.count >= 5, weekdays.count >= 10 else { return nil }
        let weekend = weekends.values.joined().reduce(Decimal.zero) { $0 + $1.cost } / Decimal(weekends.count)
        let weekday = weekdays.values.joined().reduce(Decimal.zero) { $0 + $1.cost } / Decimal(weekdays.count)
        return
            "You averaged \(store.money(weekend)) across \(weekends.count) weekend days and \(store.money(weekday)) across \(weekdays.count) weekdays."
    }
}

#Preview("Insights • empty period") {
    NavigationStack { InsightsView().background(Color.black.gradient) }
        .environment(Store())
}
