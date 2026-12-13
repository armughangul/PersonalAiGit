import Foundation

extension Decimal {
    func quantized(_ places: Int = 2, mode: Decimal.RoundingMode = .bankers) -> Decimal {
        var input = self
        var result = Decimal.zero
        NSDecimalRound(&result, &input, places, mode)
        return result
    }
    var chartValue: Double { NSDecimalNumber(decimal: self).doubleValue }
    var whole: Int { NSDecimalNumber(decimal: self).intValue }
    static func change(from old: Decimal, to new: Decimal) -> Decimal? {
        old > 0 ? ((new - old) * 100 / old).quantized() : nil
    }
    static func read(_ input: String) -> Decimal? {
        let localized = input.trimmingCharacters(in: .whitespacesAndNewlines)
        var text = localized.replacingOccurrences(of: Locale.current.decimalSeparator ?? ".", with: ".")
        text = String(
            text.map { character in
                guard character.isNumber, let digit = character.wholeNumberValue, (0...9).contains(digit)
                else {
                    return character
                }
                return Character(String(digit))
            })
        if text.hasPrefix(".") { text = "0" + text }
        if text.hasPrefix("-.") { text.insert("0", at: text.index(after: text.startIndex)) }
        guard text.wholeMatch(of: /-?[0-9]{1,16}(\.[0-9]{1,8})?/) != nil else { return nil }
        return Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
    }
}

extension Entry {
    func number(_ key: String) -> Decimal {
        Decimal(string: self[key], locale: Locale(identifier: "en_US_POSIX")) ?? 0
    }
    func instant(_ key: String) -> Date? {
        guard let seconds = Double(self[key]), seconds.isFinite, abs(seconds) < 253_402_300_800 else {
            return nil
        }
        return Date(timeIntervalSince1970: seconds)
    }
    var netPay: Decimal { amount + number("bonus") - number("deduction") }
    var recognizedIncome: Decimal {
        switch type {
        case "salary": netPay
        case "income": amount
        case "collection": number("interest")
        default: 0
        }
    }
    var cost: Decimal {
        switch type {
        case "expense": amount
        case "refund": -amount
        case "repayment": number("interest")
        default: 0
        }
    }
    var principal: Decimal { amount - number("interest") }
    var isProtected: Bool { ["savings", "investment"].contains(type) }
    var displayName: String { title.isEmpty ? (category.isEmpty ? type.capitalized : category) : title }
    var isSchedule: Bool { ["recurring-bills", "subscriptions", "debts", "receivables"].contains(kind) }
    func expectedPay(after date: Date, calendar: Calendar, includeToday: Bool) -> Date? {
        if self["frequency"] == "monthly", let day = Int(self["payday"]), (1...31).contains(day),
            let month = calendar.dateInterval(of: .month, for: date)?.start
        {
            for offset in 0...1 {
                guard let start = calendar.date(byAdding: .month, value: offset, to: month),
                    let monthDays = calendar.range(of: .day, in: .month, for: start)
                else { continue }
                let candidate = calendar.day(min(day, monthDays.count) - 1, from: start)
                if calendar.distance(date, candidate) >= (includeToday ? 0 : 1) { return candidate }
            }
        }
        var anchor = self
        anchor.date = date
        return anchor.occurrence(1, calendar: calendar)
    }
    func occurrence(_ n: Int, calendar: Calendar) -> Date? {
        if n == 0 { return date }
        switch self["frequency"] {
        case "daily": return calendar.date(byAdding: .day, value: n, to: date)
        case "weekly": return calendar.date(byAdding: .day, value: 7 * n, to: date)
        case "biweekly": return calendar.date(byAdding: .day, value: 14 * n, to: date)
        case "custom":
            guard let days = Int(self["days"]), (1...3660).contains(days) else { return nil }
            return calendar.date(byAdding: .day, value: days * n, to: date)
        case "annual": return calendar.date(byAdding: .year, value: n, to: date)
        case "irregular", "once": return nil
        default: return calendar.date(byAdding: .month, value: n, to: date)
        }
    }
}

extension Calendar {
    func day(_ offset: Int, from date: Date) -> Date {
        self.date(byAdding: .day, value: offset, to: startOfDay(for: date)) ?? date
    }
    func distance(_ start: Date, _ end: Date) -> Int {
        dateComponents([.day], from: startOfDay(for: start), to: startOfDay(for: end)).day ?? 0
    }
}

/// Immutable, single-currency read model. All intervals use an exclusive end.
struct Ledger {
    let now: Date, calendar: Calendar, currency: String
    let records: [Entry], transactions: [Entry], accounts: [Entry]
    let starts: [Date], start: Date, nextSalary: Date?
    let balances: [String: Decimal]
    let obligations: [Entry]
    let precision: Int

    init(_ entries: [Entry], now: Date = .now, calendar: Calendar = .current, currency: String = "PKR") {
        self.now = now
        self.calendar = calendar
        self.currency = currency
        precision = currencyPrecision(currency)
        let matching = entries.filter { $0.currency.isEmpty || $0.currency == currency }
        records = matching
        // Parse each ISO timestamp once before sorting large histories.
        let dated = matching.compactMap { entry -> (entry: Entry, date: Date)? in
            guard entry.kind == "transactions" else { return nil }
            let date = entry.date
            return date <= now ? (entry, date) : nil
        }
        let movements = dated.sorted {
            $0.date == $1.date ? $0.entry.id < $1.entry.id : $0.date < $1.date
        }.map(\.entry)
        transactions = movements
        let accounts = matching.filter { $0.kind == "accounts" }
        self.accounts = accounts
        var balance = [String: Decimal]()
        for account in accounts { balance[account.id] = account.amount }
        for entry in movements {
            balance[entry.account, default: 0] += entry.posting(to: entry.account)
            if entry.type == "transfer" && entry.account != entry.destination {
                balance[entry.destination, default: 0] += entry.posting(to: entry.destination)
            }
        }
        balances = balance
        let deposits = movements.filter { $0.type == "salary" }
        let first = deposits.first?.id
        let cycleStarts = deposits.filter { $0.id == first || $0["partial"] != "true" }
        let dates = Set(cycleStarts.map { calendar.startOfDay(for: $0.date) }).sorted()
        starts = dates
        let profile = entries.first { $0.kind == "profile" || $0.kind == "profiles" }
        start =
            dates.last ?? calendar.dateInterval(of: .month, for: now)?.start ?? calendar.startOfDay(for: now)
        if let last = cycleStarts.last {
            nextSalary = last.instant("next") ?? last.occurrence(1, calendar: calendar)
        } else if let profile, let next = profile.instant("next") {
            nextSalary = next
        } else if let profile, let last = profile.instant("last") {
            nextSalary = profile.expectedPay(after: last, calendar: calendar, includeToday: false)
        } else if let profile, profile["frequency"] == "monthly", !profile["payday"].isEmpty {
            nextSalary = profile.expectedPay(after: now, calendar: calendar, includeToday: true)
        } else {
            nextSalary = nil
        }
        let tomorrow = calendar.day(1, from: now)
        let end = max(
            tomorrow,
            nextSalary.map { calendar.startOfDay(for: $0) } ?? calendar.dateInterval(of: .month, for: now)?
                .end
                ?? tomorrow)
        let paid = Dictionary(grouping: movements.filter { !$0["link"].isEmpty }, by: { $0["link"] })
        obligations = matching.filter { $0.isSchedule && $0.kind != "receivables" }.flatMap {
            Self.pending($0, payments: paid[$0.id] ?? [], before: end, calendar: calendar)
        }.sorted { $0.date < $1.date }
    }

    static func pending(
        _ schedule: Entry, payments: [Entry], before end: Date, calendar: Calendar, includeNext: Bool = false
    ) -> [Entry] {
        let loan = ["debts", "receivables"].contains(schedule.kind)
        let paymentType = loan ? (schedule.kind == "debts" ? "repayment" : "collection") : "expense"
        let active = payments.filter { $0.type == paymentType }
        if loan, let plan = Amortization(schedule, calendar: calendar, posted: active) {
            return plan.rows.prefix(includeNext ? 1 : plan.rows.count).filter { includeNext || $0.date < end }
                .map { row in
                    var item = schedule
                    item["due"] = String(Int(row.date.timeIntervalSince1970))
                    item["interest"] = row.interest.description
                    item.amount = row.total
                    item.date = row.date
                    return item
                }
        }
        var remaining = schedule.amount - active.reduce(0) { $0 + $1.principal }
        let grouped = Dictionary(grouping: active, by: { $0["due"] })
        let settled = grouped.mapValues { $0.reduce(0) { $0 + $1.amount } }
        let installment = schedule.number("installment")
        var result = [Entry]()
        for n in 0..<36_600 {
            guard let date = schedule.occurrence(n, calendar: calendar), date < end || includeNext else {
                break
            }
            if loan && remaining <= 0 { break }
            let key = String(Int(date.timeIntervalSince1970))
            let paid = settled[key] ?? 0
            let originalPrice = grouped[key]?.first?.number("billed") ?? 0
            let bill = originalPrice > 0 ? originalPrice : schedule.amount
            let amount =
                loan ? (installment > 0 ? min(remaining, installment - paid) : remaining) : bill - paid
            if amount > 0 {
                var item = schedule
                item["due"] = key
                item.amount = amount
                item.date = date
                result.append(item)
                if loan { remaining -= amount }
                if includeNext { break }
            }
            if loan && installment <= 0 { break }
        }
        return result
    }

    func items(_ kind: String) -> [Entry] { records.filter { $0.kind == kind } }
    var cycle: [Entry] { transactions.filter { $0.date >= start } }
    var salary: Decimal { cycle.filter { $0.type == "salary" }.reduce(0) { $0 + $1.netPay } }
    var income: Decimal { cycle.reduce(0) { $0 + $1.recognizedIncome } }
    var spent: Decimal { cycle.reduce(0) { $0 + $1.cost } }
    var todaySpent: Decimal {
        transactions.filter { calendar.isDate($0.date, inSameDayAs: now) }.reduce(0) { $0 + $1.cost }
    }
    var days: Int { max(0, nextSalary.map { calendar.distance(now, $0) } ?? 0) }
    var upcoming: [Entry] { obligations }
    var bills: Decimal { obligations.filter { $0.kind != "debts" }.reduce(0) { $0 + $1.amount } }
    var installments: Decimal { obligations.filter { $0.kind == "debts" }.reduce(0) { $0 + $1.amount } }
    var cardDebt: Decimal { accounts.filter { $0.type == "credit" }.reduce(0) { $0 + max(0, -balance($1)) } }
    func balance(_ account: Entry) -> Decimal { balances[account.id] ?? 0 }
    var liquid: Decimal {
        accounts.filter { !$0.isProtected }.reduce(balances[""] ?? 0) {
            $0 + ($1.type == "credit" ? max(0, balance($1)) : balance($1))
        }
    }
    var available: Decimal { liquid - cardDebt }
    var moved: Decimal { accounts.filter(\.isProtected).reduce(0) { $0 + balance($1) } }
    var debt: Decimal { items("debts").reduce(cardDebt) { $0 + outstanding($1) } }
    var receivables: Decimal { items("receivables").reduce(0) { $0 + outstanding($1) } }
    var netWorth: Decimal { balances.values.reduce(0, +) + receivables - (debt - cardDebt) }
    func linked(_ entry: Entry) -> [Entry] { transactions.filter { $0["link"] == entry.id } }
    func outstanding(_ entry: Entry) -> Decimal {
        let type = entry.kind == "debts" ? "repayment" : "collection"
        return max(0, linked(entry).filter { $0.type == type }.reduce(entry.amount) { $0 - $1.principal })
    }
    func saved(_ goal: Entry) -> Decimal {
        linked(goal).filter { ["contribution", "transfer"].contains($0.type) }.reduce(goal.number("saved")) {
            $0 + $1.amount
        }
    }
    var reserved: Decimal {
        let protected = Set(accounts.filter(\.isProtected).map(\.id))
        let earmarked = items("savings-goals").filter { !protected.contains($0.account) }.reduce(Decimal.zero)
        {
            $0 + saved($1)
        }
        return activeBudgets.filter { $0.type == "reserve" }.reduce(earmarked) { $0 + $1.amount }
    }
    var safe: Decimal { available - bills - installments - reserved }
    var daily: Decimal { days > 0 ? (max(0, safe) / Decimal(days)).quantized(precision) : 0 }
    var activeBudgets: [Entry] {
        items("budgets").filter { $0.date <= now && ($0.instant("end").map { now < $0 } ?? true) }
    }
    func nextDue(_ entry: Entry) -> Entry? {
        Self.pending(entry, payments: linked(entry), before: now, calendar: calendar, includeNext: true).first
    }
    func duplicate(_ candidate: Entry) -> Entry? {
        func normalized(_ value: String) -> String {
            value.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCompatibilityMapping
                .uppercased()
        }
        if !candidate["reference"].isEmpty,
            let identical = transactions.first(where: {
                $0.id != candidate.id && $0.type == candidate.type
                    && normalized($0["reference"]) == normalized(candidate["reference"])
            })
        {
            return identical
        }
        return transactions.first {
            guard $0.id != candidate.id && $0.type == candidate.type else { return false }
            if candidate.type == "salary" {
                guard candidate["reference"].isEmpty && $0["reference"].isEmpty else { return false }
                let existing = $0["payDayKey"].isEmpty ? calendar.payDayKey($0.date) : $0["payDayKey"]
                let check =
                    candidate["payDayKey"].isEmpty
                    ? calendar.payDayKey(candidate.date) : candidate["payDayKey"]
                return existing == check && $0.account == candidate.account && $0.amount == candidate.amount
            }
            return $0.account == candidate.account && $0.amount == candidate.amount
                && calendar.isDate($0.date, inSameDayAs: candidate.date)
                && (candidate.type == "salary"
                    || $0.title.localizedCaseInsensitiveCompare(candidate.title) == .orderedSame)
        }
    }
}

func currencyPrecision(_ currency: String) -> Int {
    if currency == "PKR" { return 2 }
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.currencyCode = currency
    return formatter.maximumFractionDigits
}

/// Fixed-rate contracts only. Use the actual statement for fees or variable rates.
struct Amortization {
    struct Payment: Identifiable {
        let id: Int
        let date: Date
        let principal, interest, balance: Decimal
        var total: Decimal { principal + interest }
    }
    let rows: [Payment]
    var interest: Decimal { rows.reduce(.zero) { $0 + $1.interest } }
    init?(_ contract: Entry, calendar: Calendar, posted: [Entry] = [], extra: Decimal = 0) {
        guard ["fixed payment", "equal principal", "flat finance charge"].contains(contract["payPlan"]),
            let term = Int(contract["term"]), (1...600).contains(term), contract.amount > 0,
            (0...100).contains(contract.number("apr")), extra >= 0
        else { return nil }
        let precision = currencyPrecision(contract.currency.isEmpty ? "PKR" : contract.currency)
        let rate = contract.number("apr") / 1200
        let equal = (contract.amount / Decimal(term)).quantized(precision)
        var factor: Decimal = 1
        for _ in 0..<term { factor *= 1 + rate }
        let constant =
            rate == 0 ? equal : (contract.amount * rate * factor / (factor - 1)).quantized(precision)
        let actual = Dictionary(
            grouping: posted.filter { ["repayment", "collection"].contains($0.type) }, by: { $0["due"] })
        var remaining = contract.amount
        var schedule = [Payment]()
        for index in 0..<term where remaining > 0 {
            guard let date = calendar.date(byAdding: .month, value: index, to: contract.date) else {
                return nil
            }
            let key = String(Int(date.timeIntervalSince1970))
            let posted = actual[key] ?? []
            let settledPrincipal = posted.reduce(Decimal.zero) { $0 + $1.principal }
            let settledInterest = posted.reduce(Decimal.zero) { $0 + $1.number("interest") }
            let flat = contract["payPlan"] == "flat finance charge"
            let accrued = ((flat ? contract.amount : remaining) * rate).quantized(precision)
            let required = contract["payPlan"] == "fixed payment" ? max(0, constant - accrued) : equal
            let scheduled = index == term - 1 ? remaining : min(remaining, required)
            remaining -= min(remaining, settledPrincipal)
            guard remaining > 0 else { break }
            let unpaid = max(0, scheduled - settledPrincipal)
            let interest = max(0, accrued - settledInterest)
            if unpaid == 0 && interest == 0 { continue }
            let principal = min(remaining, unpaid + extra.quantized(precision))
            remaining -= principal
            schedule.append(
                Payment(id: index, date: date, principal: principal, interest: interest, balance: remaining))
        }
        rows = schedule
    }
}

extension Ledger {
    func balance(_ account: Entry, through date: Date) -> Decimal {
        let end = calendar.day(1, from: date)
        return transactions.filter { $0.date < end }.reduce(account.amount) { value, tx in
            value + tx.posting(to: account.id)
        }
    }
}
extension Entry {
    func posting(to id: String) -> Decimal {
        if type == "transfer" && destination == id { return amount }
        guard account == id else { return 0 }
        switch type {
        case "salary": return self["included"] == "true" ? 0 : netPay
        case "expense", "repayment", "lend", "transfer": return -amount
        case "refund", "income", "adjustment", "borrow", "collection": return amount
        default: return 0
        }
    }
}
