import Foundation

enum ReportPeriod: String, CaseIterable, Identifiable {
    case cycle = "Salary cycle"
    case previous = "Previous cycle"
    case today = "Today"
    case yesterday = "Yesterday"
    case seven = "Last 7 days"
    case week = "This week"
    case month = "Calendar month"
    case three = "Last 3 months"
    case six = "Last 6 months"
    case year = "Last 12 months"
    case custom = "Custom dates"
    case lifetime = "Lifetime"
    var id: Self { self }
}

struct FinancialReport {
    let range: Range<Date>
    let entries: [Entry]
    let count: Int
    var income: Decimal { entries.reduce(0) { $0 + $1.recognizedIncome } }
    var spent: Decimal { entries.reduce(0) { $0 + $1.cost } }
    var surplus: Decimal { income - spent }
    var savingsRate: Decimal? { income > 0 ? (surplus / income * 100).quantized(1) : nil }
    var average: Decimal { count > 0 ? spent / Decimal(count) : 0 }
    var fixed: Decimal {
        entries.filter { $0["fixed"] == "true" || $0.type == "repayment" }.reduce(0) { $0 + $1.cost }
    }
    var purchases: [Entry] { entries.filter { $0.cost > 0 } }
    var highest: Entry? { purchases.max { $0.cost < $1.cost } }
    var categories: [(key: String, value: Decimal)] {
        Dictionary(
            grouping: entries.filter { $0.cost != 0 }, by: { $0.category.isEmpty ? "Other" : $0.category }
        )
        .mapValues { $0.reduce(0) { $0 + $1.cost } }.sorted { $0.value > $1.value }
    }
}

struct ScorePart: Identifiable {
    let id: String
    let weight: Int
    let fraction: Decimal?
    let rule: String
    var points: Decimal? { fraction.map { Decimal(weight) * max(0, min(1, $0)) } }
}

struct BudgetUsage {
    let start: Date
    let limit: Decimal
    let used: Decimal
    let carry: Decimal
    var left: Decimal { limit + carry - used }
}

extension Ledger {
    func interval(_ period: ReportPeriod, from: Date? = nil, through: Date? = nil) -> Range<Date> {
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.day(1, from: now)
        let month = calendar.dateInterval(of: .month, for: now)?.start ?? today
        switch period {
        case .today: return today..<tomorrow
        case .yesterday: return calendar.day(-1, from: now)..<today
        case .seven: return calendar.day(-6, from: now)..<tomorrow
        case .week: return (calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? today)..<tomorrow
        case .month: return month..<tomorrow
        case .three, .six, .year:
            let months = period == .three ? -3 : (period == .six ? -6 : -12)
            return (calendar.date(byAdding: .month, value: months, to: tomorrow) ?? today)..<tomorrow
        case .cycle: return start..<tomorrow
        case .previous:
            let prior =
                starts.dropLast().last ?? calendar.date(byAdding: .month, value: -1, to: start) ?? start
            return prior..<start
        case .custom:
            let low = calendar.startOfDay(for: from ?? today)
            return low..<max(low, min(tomorrow, calendar.day(1, from: through ?? now)))
        case .lifetime: return calendar.startOfDay(for: transactions.first?.date ?? now)..<tomorrow
        }
    }
    func report(_ range: Range<Date>) -> FinancialReport {
        FinancialReport(
            range: range, entries: transactions.filter { range.contains($0.date) },
            count: calendar.distance(range.lowerBound, range.upperBound))
    }
    func previousRange(_ period: ReportPeriod, range: Range<Date>) -> Range<Date> {
        if period == .cycle { return interval(.previous) }
        let end = range.lowerBound
        if period == .previous, let prior = starts.dropLast(2).last { return prior..<end }
        if period == .month || period == .previous {
            return (calendar.date(byAdding: .month, value: -1, to: end) ?? end)..<end
        }
        return calendar.day(-calendar.distance(end, range.upperBound), from: end)..<end
    }
    func usage(_ budget: Entry) -> BudgetUsage {
        let first = calendar.startOfDay(for: budget.date)
        let dates: [Date]
        if budget["frequency"] == "cycle" {
            dates = [first] + starts.filter { $0 > first }
        } else {
            var windows: [Date] = []
            for n in 0..<36_600 {
                guard let date = budget.occurrence(n, calendar: calendar), date <= now else { break }
                windows.append(calendar.startOfDay(for: date))
            }
            dates = windows
        }
        guard let last = dates.last else { return BudgetUsage(start: first, limit: 0, used: 0, carry: 0) }
        let windows = budget["rollover"] == "true" ? dates : [last]
        var costs = Array(repeating: Decimal.zero, count: windows.count)
        var incomes = costs
        var index = 0
        let percentage = budget.number("percent")
        for tx in transactions
        where percentage > 0 || budget.category.isEmpty || tx.category == budget.category {
            let date = tx.date
            guard date >= windows[0] else { continue }
            while index + 1 < windows.count && date >= windows[index + 1] { index += 1 }
            if tx.category == budget.category || budget.category.isEmpty { costs[index] += tx.cost }
            if percentage > 0 { incomes[index] += tx.recognizedIncome }
        }
        var carry = Decimal.zero
        var limit = budget.amount
        for index in windows.indices {
            if percentage > 0 { limit = (incomes[index] * percentage / 100).quantized(precision) }
            if index + 1 < windows.count { carry = max(0, carry + limit - costs[index]) }
        }
        return BudgetUsage(start: last, limit: limit, used: costs.last ?? 0, carry: carry)
    }
    var scoreParts: [ScorePart] {
        let recent = report(interval(.cycle))
        let prior = report(interval(.previous))
        let ratios = [recent, prior].compactMap { $0.savingsRate.map { max(0, min(1, $0 / 20)) } }
        let budgets = activeBudgets.filter { $0.type != "reserve" }
        let covered = budgets.filter { usage($0).left >= 0 }
        let goals = items("savings-goals").filter { $0.amount > 0 }
        let progress = goals.reduce(Decimal.zero) { $0 + min(1, saved($1) / $1.amount) }
        let due = records.filter { $0.kind == "recurring-bills" || $0.kind == "subscriptions" }
        let unpaid = obligations.filter { $0.kind != "debts" && calendar.distance($0.date, now) > 0 }
        let payments = transactions.filter {
            $0.type == "expense" && ($0.instant("due").map { $0 <= now } ?? false)
        }
        let punctual = payments.filter { calendar.distance($0.date, $0.instant("due") ?? now) >= 0 }
        let reserves = accounts.filter { $0.type == "savings" }.reduce(reserved) { $0 + balance($1) }
        let average = prior.average > 0 ? prior.average : recent.average
        let service =
            installments + cardDebt + cycle.filter { $0.type == "repayment" }.reduce(0) { $0 + $1.amount }
        func ratio(_ n: Decimal, _ d: Int) -> Decimal? { d > 0 ? n / Decimal(d) : nil }
        return [
            ScorePart(
                id: "Saving consistently", weight: 25, fraction: ratio(ratios.reduce(0, +), ratios.count),
                rule: "Aim for a 20% surplus in each of the last two periods with income."),
            ScorePart(
                id: "Budget management", weight: 20, fraction: ratio(Decimal(covered.count), budgets.count),
                rule: "Keep more spending limits in balance."),
            ScorePart(
                id: "Emergency savings", weight: 20,
                fraction: average > 0 && (reserves > 0 || !goals.isEmpty) ? reserves / (average * 90) : nil,
                rule: "Build 90 days of average spending in savings and reserves."),
            ScorePart(
                id: "Debt management", weight: 15,
                fraction: debt > 0 && income > 0 ? 1 - service / income : nil,
                rule: "Reduce card balances and cycle repayments relative to income."),
            ScorePart(
                id: "Bills paid on time", weight: 10,
                fraction: due.isEmpty ? nil : ratio(Decimal(punctual.count), payments.count + unpaid.count),
                rule: "Pay scheduled bills by the due day. Overdue bills count as late."),
            ScorePart(
                id: "Goal progress", weight: 10, fraction: ratio(progress, goals.count),
                rule: "Grow the average share funded across active goals."),
        ]
    }
    var score: Int? { WellnessScore(scoreParts).total }
    func repeatedExpenses() -> [Entry] {
        let bills = records.filter { $0.isSchedule }
        let historical = transactions.filter {
            $0.type == "expense" && !$0.title.isEmpty && $0["link"].isEmpty
        }
        return Dictionary(grouping: historical, by: { $0.account + "|" + $0.title.lowercased() }).compactMap {
            key, entries in
            guard entries.count >= 3,
                !bills.contains(where: { $0.account + "|" + $0.title.lowercased() == key }),
                let last = entries.last
            else { return nil }
            let dates = entries.suffix(3).map(\.date)
            let gaps = zip(dates, dates.dropFirst()).map { calendar.distance($0, $1) }
            let candidates = [
                ("weekly", 6...8), ("biweekly", 13...15), ("monthly", 25...35), ("annual", 350...380),
            ]
            guard
                let frequency = candidates.first(where: { rule in gaps.allSatisfy { rule.1.contains($0) } })?
                    .0
            else { return nil }
            var item = Entry(
                "recurring-bills", title: last.title, amount: last.amount, date: last.date,
                category: last.category, account: last.account, extra: ["frequency": frequency])
            item.date = item.occurrence(1, calendar: calendar) ?? now
            return item
        }
    }
}

enum Projection {
    /// Contributions arrive at each month end. Inputs are nominal annual percentages.
    static func savings(
        _ monthly: Decimal, months: Int, annual: Decimal = 0, growth: Decimal = 0, inflation: Decimal = 0
    ) -> Decimal {
        var value: Decimal = 0
        var contribution = monthly
        var deflator: Decimal = 1
        for month in 0..<max(0, min(months, 600)) {
            if month > 0 && month.isMultiple(of: 12) { contribution *= 1 + growth / 100 }
            value = value * (1 + annual / 1200) + contribution
            deflator *= 1 + inflation / 1200
        }
        return deflator > 0 ? (value / deflator).quantized() : 0
    }
}

/// Protocol shared with the analytics endpoint. Missing components are JSON null.
struct WellnessScore: Encodable {
    static let version = "wellness-v1"
    static let keys = ["saving", "budgets", "emergency", "debt", "bills", "goals"]
    static let weights = [25, 20, 20, 15, 10, 10]
    let components: [String: String?]
    init(_ parts: [ScorePart]) {
        components = Dictionary(
            uniqueKeysWithValues: zip(Self.keys, parts).map { key, part in
                (key, part.fraction.map { min(1, max(0, $0)).quantized(8).description })
            })
    }
    var total: Int? {
        var points = Decimal.zero
        var measured = 0
        for (key, weight) in zip(Self.keys, Self.weights) {
            guard let raw = components[key] ?? nil, let fraction = Decimal.read(raw) else { continue }
            points += fraction * Decimal(weight)
            measured += weight
        }
        guard measured > 0 else { return nil }
        return (100 * points / Decimal(measured)).quantized(0).whole
    }
    struct Result: Decodable {
        let version: String
        let score: Int?
    }
}

extension Ledger {
    var snapshots: [Entry] {
        items("financial-score-history").filter { $0["version"] == WellnessScore.version && $0.date <= now }
            .sorted { $0.date > $1.date }
    }
    /// Keep the first changed observation per day. Never rewrite past data.
    func newSnapshot() -> Entry? {
        let last = snapshots.first
        if let last, calendar.isDate(last.date, inSameDayAs: now) { return nil }
        let result = WellnessScore(scoreParts)
        guard let score = result.total, Decimal(score) != last?.amount else { return nil }
        var fields = result.components.compactMapValues { $0 }
        fields["version"] = WellnessScore.version
        return Entry(
            "financial-score-history", title: "Financial health", amount: Decimal(score), date: now,
            currency: currency, extra: fields)
    }
}

extension Calendar {
    func payDayKey(_ date: Date) -> String {
        String(
            format: "%04d-%02d-%02d", component(.year, from: date), component(.month, from: date),
            component(.day, from: date))
    }
}

struct AlertSample {
    static let source = "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml"
    let unit: String
    let price: Decimal
    let market, retrieved: Date
    func fresh(at now: Date) -> Bool {
        market <= retrieved && retrieved <= now && now.timeIntervalSince(market) < 86_400
            && now.timeIntervalSince(retrieved) <= 3_600 && price > 0
    }
    func fires(_ rule: Entry, previous: Entry?, now: Date) -> Bool {
        guard fresh(at: now), rule.amount > 0, rule["unit"] == unit,
            rule.type == "above" || rule.type == "below"
        else { return false }
        func condition(_ value: Decimal) -> Bool {
            rule.type == "above" ? value >= rule.amount : value <= rule.amount
        }
        if let previous, previous.date >= market || condition(previous.amount) { return false }
        return condition(price)
    }
}

struct PurchaseAssessment {
    struct Event: Identifiable {
        let id: Int
        let date: Date
        let title: String
        let cost, left: Decimal
    }
    let events: [Event]
    let upfront, after, minimum, protectedGap, availableOnDate, firstPeriodOutlay: Decimal
    let end: Date, firstShortfall: Date?
    let beyond: Bool
    let verdict: String
    init(
        ledger: Ledger, date: Date, price: Decimal, terms: Int = 1, fees: Decimal = 0, ongoing: Decimal = 0,
        expected: Decimal = 0
    ) {
        let calendar = ledger.calendar
        let today = calendar.startOfDay(for: ledger.now)
        let buy = max(today, calendar.startOfDay(for: date))
        let count = max(1, min(120, terms))
        let total = max(0, price + fees)
        let installment = min(total, (total / Decimal(count)).quantized(ledger.precision, mode: .up))
        upfront = installment + ongoing
        let tomorrow = calendar.day(1, from: today)
        let cycleEnd = max(
            tomorrow,
            ledger.nextSalary.map { calendar.startOfDay(for: $0) } ?? calendar.dateInterval(
                of: .month, for: today)?.end ?? tomorrow)
        let last = calendar.date(byAdding: .month, value: count - 1, to: buy) ?? buy
        let horizon = max(cycleEnd, calendar.day(1, from: last))
        end = horizon
        beyond = ledger.nextSalary == nil || buy >= cycleEnd || ledger.days == 0
        var scheduled = [(date: Date, title: String, cost: Decimal, purchase: Bool)]()
        for bill in ledger.records where bill.isSchedule && bill.kind != "receivables" {
            for due in Ledger.pending(
                bill, payments: ledger.linked(bill), before: horizon, calendar: calendar)
            {
                scheduled.append(
                    (max(today, calendar.startOfDay(for: due.date)), due.displayName, due.amount, false))
            }
        }
        if expected > 0 { scheduled.append((today, "Other planned spending", expected, false)) }
        let initial = ledger.available - ledger.reserved
        availableOnDate = initial - scheduled.filter { $0.date <= buy }.reduce(0) { $0 + $1.cost }
        var outstanding = total
        for index in 0..<max(120, count) {
            guard let date = calendar.date(byAdding: .month, value: index, to: buy), date < horizon else {
                break
            }
            let payment = min(outstanding, installment)
            outstanding -= payment
            guard payment + ongoing > 0 else { break }
            scheduled.append(
                (
                    date,
                    payment > 0
                        ? (count == 1 ? "Purchase and costs" : "Installment and costs") : "Recurring cost",
                    payment + ongoing, true
                ))
        }
        scheduled.sort { $0.date == $1.date ? (!$0.purchase && $1.purchase) : $0.date < $1.date }
        var balance = initial
        var list = [Event]()
        for (index, item) in scheduled.enumerated() {
            balance -= item.cost
            list.append(Event(id: index, date: item.date, title: item.title, cost: item.cost, left: balance))
        }
        events = list
        minimum = balance
        firstShortfall = initial < 0 ? today : list.first(where: { $0.left < 0 })?.date
        firstPeriodOutlay = scheduled.filter { $0.date < cycleEnd && $0.purchase }.reduce(0) { $0 + $1.cost }
        after = ledger.safe - firstPeriodOutlay - expected
        protectedGap = max(0, -balance)
        verdict =
            ledger.available < upfront
            ? "Insufficient available funds"
            : beyond || balance < 0
                ? "Consider delaying"
                : after >= ledger.safe / 2 ? "Comfortably affordable" : "Affordable with adjustments"
    }
}

extension Projection {
    struct GoalResult {
        var monthsToGoal: Int?
        let remaining: Decimal
        let paidIn: Decimal
    }
    /// At each month-end a fixed share of new deposits is applied to the goal.
    static func goal(
        gap: Decimal, monthly: Decimal, share: Decimal, months: Int, annual: Decimal = 0,
        growth: Decimal = 0, inflation: Decimal = 0
    ) -> GoalResult {
        var value = Decimal.zero
        var deflator: Decimal = 1
        var total = Decimal.zero
        var installment = max(0, monthly) * max(0, min(100, share)) / 100
        for month in 0..<max(0, min(months, 600)) {
            if gap <= 0 { return GoalResult(monthsToGoal: 0, remaining: 0, paidIn: 0) }
            if month > 0 && month.isMultiple(of: 12) { installment *= 1 + growth / 100 }
            value = value * (1 + annual / 1200) + installment
            total += installment
            deflator *= 1 + inflation / 1200
            if value >= gap * deflator {
                return GoalResult(monthsToGoal: month + 1, remaining: 0, paidIn: total.quantized())
            }
        }
        return GoalResult(
            monthsToGoal: nil, remaining: max(0, gap - value / deflator).quantized(),
            paidIn: total.quantized())
    }
}

struct BudgetProposal {
    enum Method: String, CaseIterable {
        case history = "Spending mix"
        case equal = "Equal shares"
        case percent = "Income percentages"
    }
    let entries: [Entry]
    let distributable: Decimal
    let blocked: String?
    init(ledger: Ledger, categories: [String], method: Method, retain: Decimal) {
        let limits = ledger.activeBudgets.filter { $0.type != "reserve" }
        let existing = Set(limits.map { $0.category.lowercased() })
        let reserved = limits.reduce(Decimal.zero) { $0 + max(0, ledger.usage($1).left) }
        let room = max(0, ledger.safe - reserved - max(0, retain)).quantized(ledger.precision, mode: .down)
        distributable = room
        let names = Array(Set(categories.filter { !$0.isEmpty && !existing.contains($0.lowercased()) }))
            .sorted()
        let failure: String?
        if limits.contains(where: { $0.category.isEmpty }) {
            failure = "An all-category limit is active. Edit it before adding a split."
        } else if names.isEmpty {
            failure = "Select at least one category without an active limit."
        } else if room <= 0 {
            failure = "Existing limits, reserves or the new buffer use all available funds."
        } else if method == .percent && ledger.income <= 0 {
            failure = "A percentage split needs confirmed cycle income."
        } else {
            failure = nil
        }
        if let failure {
            entries = []
            blocked = failure
            return
        }
        let current = Dictionary(
            uniqueKeysWithValues: ledger.report(ledger.interval(.cycle)).categories.map {
                ($0.key, max(0, $0.value))
            })
        let previous = Dictionary(
            uniqueKeysWithValues: ledger.report(ledger.interval(.previous)).categories.map {
                ($0.key, max(0, $0.value))
            })
        let costs = names.map { (current[$0] ?? 0) + (previous[$0] ?? 0) }
        let weights: [Decimal] = method == .history && costs.reduce(0, +) > 0 ? costs : names.map { _ in 1 }
        let total = weights.reduce(0, +)
        var proposals = [Entry]()
        var remaining = room
        let final = weights.lastIndex(where: { $0 > 0 }) ?? 0
        for (index, category) in names.enumerated() {
            let share =
                index == final
                ? remaining : (room * weights[index] / total).quantized(ledger.precision, mode: .down)
            remaining -= share
            let limit = (current[category] ?? 0) + share
            guard limit > 0 else { continue }
            var extra = ["strategy": "zero-based", "frequency": "cycle"]
            if method == .percent {
                let percentage = (limit * 100 / ledger.income).quantized(ledger.precision, mode: .down)
                if percentage < 1 || percentage > 100 {
                    entries = []
                    blocked = "A category would be outside 1–100% of confirmed income. Try a fixed split."
                    return
                }
                extra["strategy"] = "percentage"
                extra["percent"] = percentage.description
            }
            proposals.append(
                Entry(
                    "budgets", title: category, amount: method == .percent ? 0 : limit, date: ledger.start,
                    type: "flexible", category: category, currency: ledger.currency, extra: extra))
        }
        entries = proposals
        blocked = nil
    }
}

extension Ledger {
    /// Profile defaults are editable drafts. A linked record suppresses a repeated suggestion.
    func onboardingDrafts(_ profile: Entry) -> [Entry] {
        guard profile.currency == currency else { return [] }
        var output = [Entry]()
        let next = calendar.date(byAdding: .month, value: 1, to: now) ?? now
        if profile.number("fixedEstimate") > 0 && items("recurring-bills").isEmpty {
            output.append(
                Entry(
                    "recurring-bills", title: "Fixed expenses", amount: profile.number("fixedEstimate"),
                    date: next, category: "Household", currency: currency, extra: ["frequency": "monthly"]))
        }
        if profile.number("loans") > 0 && items("debts").isEmpty {
            output.append(
                Entry(
                    "debts", title: "Opening loan", amount: profile.number("loans"), date: next,
                    type: "Personal loan", currency: currency,
                    extra: [
                        "installment": profile["payments"],
                        "frequency": profile.number("payments") > 0 ? "monthly" : "once",
                    ]))
        }
        if profile.number("target") > 0 && items("savings-goals").isEmpty {
            output.append(
                Entry(
                    "savings-goals", title: "One month of savings", amount: profile.number("target"),
                    date: next, currency: currency, extra: ["monthly": profile["target"]]))
        }
        return output
    }
    func recurringEvidence(for item: Entry) -> [Entry] {
        transactions.filter {
            $0.type == "expense" && $0.account == item.account
                && $0.title.compare(item.title, options: [.caseInsensitive, .diacriticInsensitive])
                    == .orderedSame
        }
    }
    func overlap(_ subscription: Entry) -> [Entry] {
        func normalized(_ name: String) -> String { name.lowercased().filter { $0.isLetter || $0.isNumber } }
        return items("subscriptions").filter {
            $0.id != subscription.id && normalized($0.title) == normalized(subscription.title)
        }
    }
}

struct BusinessCase {
    let revenue: Decimal, perUnit: Decimal, units: Int, monthlyFixed: Decimal, opening: Decimal
    var unitMargin: Decimal { revenue - perUnit }
    var monthly: Decimal { Decimal(units) * unitMargin - monthlyFixed }
    var breakEvenUnits: Decimal? {
        unitMargin > 0 ? (monthlyFixed / unitMargin).quantized(0, mode: .up) : nil
    }
    var paybackMonths: Decimal? {
        monthly > 0 ? (opening / monthly).quantized(1, mode: .up) : nil
    }
    func outcome(months: Int, volumePercent: Decimal = 100) -> Decimal {
        let volume = (Decimal(units) * volumePercent / 100).quantized(0, mode: .down)
        return Decimal(max(0, months)) * (volume * unitMargin - monthlyFixed) - opening
    }
}
