import Foundation
import Testing

@testable import LIVORA

struct FinanceTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Karachi")!
        return calendar
    }()
    let now = Date(timeIntervalSince1970: 1_700_000_000)
    func day(_ offset: Int) -> Date { calendar.day(offset, from: now) }
    func ledger(_ records: [Entry]) -> Ledger { Ledger(records, now: now, calendar: calendar) }
    func tx(
        _ type: String, _ amount: Decimal, day offset: Int = 0, account: String = "",
        destination: String = "",
        extra: [String: String] = [:]
    ) -> Entry {
        Entry(
            "transactions", amount: amount, date: day(offset), type: type, account: account,
            destination: destination, extra: extra)
    }

    @Test func spendingPlan() {
        let salary = tx("salary", 200_000, day: -18, extra: ["next": String(day(12).timeIntervalSince1970)])
        let spending = tx("expense", 108_500)
        let bill = Entry("recurring-bills", amount: 15_000, date: day(4))
        let reserve = Entry("budgets", amount: 40_000, date: day(-1), type: "reserve")
        let book = ledger([salary, spending, bill, reserve])
        #expect(book.salary == 200_000)
        #expect(book.spent == 108_500)
        #expect(book.available == 91_500)
        #expect(book.bills == 15_000)
        #expect(book.reserved == 40_000)
        #expect(book.safe == 36_500)
        #expect(book.days == 12)
        #expect(book.daily == Decimal(string: "3041.67"))
    }

    @Test func percentageChangeAndZeroDenominator() {
        #expect(55_000 - 35_000 == 20_000)
        #expect(Decimal.change(from: 35_000, to: 55_000) == Decimal(string: "57.14"))
        #expect(Decimal.change(from: 11_000, to: 18_500) == Decimal(string: "68.18"))
        #expect(Decimal.change(from: 0, to: 100) == nil)
        #expect(Decimal.change(from: -10, to: 10) == nil)
    }

    @Test func transfersAndEarmarks() {
        let bank = Entry("accounts", amount: 100, type: "bank")
        let vault = Entry("accounts", type: "savings")
        let goal = Entry("savings-goals", amount: 100, account: vault.id)
        let transfer = tx("transfer", 40, account: bank.id, destination: vault.id, extra: ["link": goal.id])
        let virtual = Entry("savings-goals", amount: 200, extra: ["saved": "10"])
        let book = ledger([bank, vault, transfer, goal, virtual])
        #expect(book.netWorth == 100)
        #expect(book.income == 0)
        #expect(book.spent == 0)
        #expect(book.moved == 40)
        #expect(book.saved(goal) == 40)
        #expect(book.reserved == 10)
        #expect(book.safe == 50)
    }

    @Test func repayCreditCardOnce() {
        let bank = Entry("accounts", amount: 100, type: "bank")
        let card = Entry("accounts", type: "credit")
        let charge = tx("expense", 40, account: card.id)
        let transfer = tx("transfer", 40, account: bank.id, destination: card.id)
        let before = ledger([bank, card, charge])
        let after = ledger([bank, card, charge, transfer])
        #expect(before.cardDebt == 40)
        #expect(after.cardDebt == 0)
        #expect(before.safe == after.safe)
        #expect(after.netWorth == 60)
        #expect(after.spent == 40)
        #expect(after.income == 0)
    }

    @Test func expectedSalaryDoesNotPost() {
        let previous = tx("salary", 5_000, day: -40)
        let future = tx("salary", 6_000, day: 3)
        let book = ledger([previous, future])
        #expect(book.days == 0)
        #expect(book.daily == 0)
        #expect(book.income == 5_000)
        #expect(book.available == 5_000)
        #expect(book.duplicate(tx("salary", 5_000, day: -40))?.id == previous.id)
    }

    @Test func salaryCycleBoundariesTopUpAndOpening() {
        let salary = tx(
            "salary", 2_000, day: -5, extra: ["included": "true", "bonus": "100", "deduction": "25"])
        let previous = tx("salary", 1_000, day: -35, extra: ["included": "true"])
        let bank = Entry("accounts", amount: 2_000, type: "cash")
        let book = ledger([
            previous, salary, bank, tx("expense", 100, day: -6), tx("expense", 40, day: -5),
            tx("salary", 125, day: -1, extra: ["partial": "true"]),
        ])
        #expect(book.start == day(-5))
        #expect(book.salary == 2_200)
        #expect(book.available == 1_985)
        #expect(book.spent == 40)
        #expect(book.report(book.interval(.previous)).spent == 100)
    }

    @Test func leapYearAndTimeZone() throws {
        let jan = try #require(calendar.date(from: DateComponents(year: 2024, month: 1, day: 31)))
        let salary = Entry("transactions", amount: 10, date: jan, type: "salary")
        let next = try #require(salary.occurrence(1, calendar: calendar))
        #expect(calendar.component(.day, from: next) == 29)
        var other = calendar
        other.timeZone = TimeZone(secondsFromGMT: 0)!
        let a = Ledger([salary], now: jan, calendar: calendar)
        let b = Ledger([salary], now: jan, calendar: other)
        #expect(a.start != b.start)
        #expect(a.available == b.available)
        #expect(a.days == 29)
    }

    @Test func negativeBalancesRefundsAndCurrency() {
        let book = ledger([
            tx("expense", 150), tx("refund", 50), Entry("accounts", amount: 400, currency: "USD"),
        ])
        #expect(book.available == -100)
        #expect(book.spent == 100)
        #expect(book.daily == 0)
        #expect(book.safe == -100)
        #expect(Decimal.read("123abc") == nil)
        #expect(Decimal.read("0.125")?.quantized() == Decimal(string: "0.12"))
        #expect(currencyPrecision("JPY") == 0)
    }

    @Test func unassignedSpendingAffectsAvailableAndTransfersBalance() {
        let bank = Entry("accounts", amount: 1_000, type: "bank")
        let spent = tx("expense", 250)
        let initial = ledger([bank, spent])
        #expect(initial.safe == 750)
        #expect(initial.netWorth == 750)
        let moved = ledger([bank, spent, tx("transfer", 300, account: bank.id)])
        #expect(moved.balances[""] == 50)
        #expect(moved.balance(bank) == 700)
        #expect(moved.spent == 250)
        #expect(moved.available == 750)
        #expect(moved.netWorth == 750)
    }

    @Test func bankTransferCardPayoffAndReservesStaySeparate() {
        let bank = Entry("accounts", amount: 1_000, type: "bank")
        let card = Entry("accounts", amount: -250, type: "credit")
        let savings = Entry("accounts", type: "savings")
        let goal = Entry("savings-goals", amount: 500, account: savings.id)
        let reserve = Entry("budgets", amount: 60, date: day(0), type: "reserve")
        let flexible = Entry("budgets", amount: 150, date: day(0), type: "flexible")
        let book = ledger([
            bank, card, savings, goal, reserve, flexible,
            tx("transfer", 100, account: bank.id, destination: card.id),
            tx("transfer", 200, account: bank.id, destination: savings.id, extra: ["link": goal.id]),
        ])
        #expect(book.cardDebt == 150)
        #expect(book.moved == 200)
        #expect(book.reserved == 60)
        #expect(book.safe == 490)
        #expect(book.spent == 0)
        #expect(book.netWorth == 750)
    }

    @Test func decimalInputAndFutureDatedRows() {
        #expect(Decimal.read(".25") == Decimal(string: "0.25"))
        #expect(Decimal.read("-.50") == Decimal(string: "-0.5"))
        #expect(Decimal.read("١٢.٣٤") == Decimal(string: "12.34"))
        #expect(Decimal.read("1.234.56") == nil)
        #expect(Decimal.read("1e8") == nil)
        #expect(Decimal.read("1.2abc") == nil)
        let current = tx("income", 100, day: 0)
        let later = tx("expense", 90, day: 1)
        #expect(ledger([current, later]).available == 100)
        #expect(ledger([current, later]).spent == 0)
    }

    @Test func installmentSplitsInterestFromPrincipal() {
        let debt = Entry("debts", amount: 1_000, date: day(-1), extra: ["installment": "300"])
        let pay = tx(
            "repayment", 200,
            extra: ["interest": "20", "link": debt.id, "due": String(Int(debt.date.timeIntervalSince1970))])
        let book = ledger([debt, pay])
        #expect(book.outstanding(debt) == 820)
        #expect(book.spent == 20)
        #expect(book.available == -200)
        #expect(book.nextDue(debt)?.amount == 100)
        #expect(book.netWorth == -1_020)
    }

    @Test func recurringPaymentsAndRollover() {
        let rent = Entry("subscriptions", amount: 100, date: day(-7), extra: ["frequency": "weekly"])
        let paid = tx(
            "expense", 100, day: -7,
            extra: ["link": rent.id, "due": String(Int(rent.date.timeIntervalSince1970))])
        let budget = Entry(
            "budgets", amount: 120, date: day(-7), extra: ["frequency": "weekly", "rollover": "true"])
        let book = ledger([rent, paid, budget, tx("expense", 10)])
        #expect(book.nextDue(rent)?.date == day(0))
        #expect(book.usage(budget).carry == 20)
        #expect(book.usage(budget).left == 130)
    }

    @Test func subscriptionPriceChangeLeavesPaidDatesClosed() {
        let schedule = Entry("subscriptions", amount: 120, date: day(-7), extra: ["frequency": "weekly"])
        let paid = tx(
            "expense", 100, day: -7,
            extra: [
                "link": schedule.id, "due": String(Int(schedule.date.timeIntervalSince1970)), "billed": "100",
            ])
        let book = ledger([schedule, paid])
        #expect(book.nextDue(schedule)?.date == day(0))
        #expect(book.nextDue(schedule)?.amount == 120)
        #expect(book.spent == 100)
    }

    @Test func profilePayDateDoesNotCreateIncome() throws {
        let anchor = try #require(calendar.date(from: DateComponents(year: 2024, month: 2, day: 1)))
        let profile = Entry("profiles", extra: ["frequency": "monthly", "payday": "31", "income": "200000"])
        let book = Ledger([profile], now: anchor, calendar: calendar)
        #expect(book.days == 28)
        #expect(book.income == 0)
        #expect(book.starts.isEmpty)
        #expect(book.transactions.isEmpty)
    }

    @Test func savingsProjection() {
        #expect(Projection.savings(50_000, months: 60) == 3_000_000)
        #expect(Projection.savings(100, months: 2, annual: 12) == 201)
        #expect(Projection.savings(100, months: 13, growth: 10) == 1_310)
    }

    @Test func demonstrationAndMissingScore() {
        let book = ledger(DemoFinance.entries(now: now, calendar: calendar))
        #expect(book.starts.count == 7)
        #expect(book.salary == 200_000)
        #expect(book.debt >= 0)
        #expect(book.available > 0)
        #expect(ledger([]).score == nil)
        #expect((0...100).contains(book.score ?? -1))
        #expect(ledger([]).transactions.isEmpty)
    }

    @Test func historicalProviderRejectsWrongCountry() throws {
        let bytes = Data(
            #"[{"lastupdated":"2025-01-01"},[{"date":"2024","value":1.2345,"indicator":{"id":"PA.NUS.FCRF"},"country":{"id":"PK"}}]]"#
                .utf8)
        let sample = try WorldBankHistory.parse(
            bytes, series: .fx, country: "PK", currency: "PKR", fetched: now)
        #expect(sample.observations.first?.value == Decimal(string: "1.2345"))
        #expect(sample.retrieved == now)
        #expect(throws: URLError.self) {
            try WorldBankHistory.parse(bytes, series: .fx, country: "CA", currency: "CAD", fetched: now)
        }
    }
}

extension FinanceTests {
    @Test func wellnessParityFixtures() throws {
        func result(_ fractions: [Decimal?]) -> WellnessScore {
            WellnessScore(
                zip(WellnessScore.weights, fractions).map {
                    ScorePart(id: "part", weight: $0, fraction: $1, rule: "")
                })
        }
        let empty = result([nil, nil, nil, nil, nil, nil])
        #expect(empty.total == nil)
        #expect(result([Decimal(string: "0.625"), nil, nil, nil, nil, nil]).total == 62)
        #expect(result([Decimal(string: "0.635"), nil, nil, nil, nil, nil]).total == 64)
        #expect(result([2, nil, -1, nil, nil, nil]).total == 56)
        let mixed = result([
            Decimal(string: "0.875"), 1, Decimal(string: "0.6"), nil, Decimal(string: "0.25"),
            Decimal(string: "0.1"),
        ])
        #expect(mixed.total == 68)
        let payload =
            try JSONSerialization.jsonObject(with: JSONEncoder().encode(mixed)) as? [String: [String: Any]]
        #expect(payload?["components"]?["debt"] is NSNull)
        #expect(payload?["components"]?["saving"] as? String == "0.875")
    }
    @Test func immutableScoreSnapshots() throws {
        let income = tx("salary", 100, day: -1)
        let first = Ledger([income], now: day(-1), calendar: calendar)
        let past = try #require(first.newSnapshot())
        #expect(past.amount == 100)
        #expect(past["version"] == "wellness-v1")
        #expect(ledger([income, past]).newSnapshot() == nil)
        let after = ledger([income, past, tx("expense", 90)])
        let today = try #require(after.newSnapshot())
        #expect(today.amount == 50)
        #expect(today["saving"] == "0.5")
        #expect(past.amount == 100)
        #expect(ledger([income, past, today, tx("expense", 95)]).newSnapshot() == nil)
    }

    @Test func fixedAndFlatAmortization() throws {
        var contract = Entry(
            "debts", amount: 1200, date: day(0), currency: "PKR",
            extra: ["term": "12", "apr": "12", "payPlan": "fixed payment", "frequency": "monthly"])
        let schedule = try #require(Amortization(contract, calendar: calendar))
        #expect(schedule.rows.count == 12)
        #expect(schedule.rows.first?.total == Decimal(string: "106.62"))
        #expect(schedule.rows.first?.interest == 12)
        #expect(schedule.rows.last?.balance == 0)
        #expect(schedule.rows.reduce(Decimal.zero) { $0 + $1.principal } == 1200)
        let faster = try #require(Amortization(contract, calendar: calendar, extra: 50))
        #expect(faster.interest < schedule.interest)
        #expect(faster.rows.count < schedule.rows.count)
        contract["payPlan"] = "flat finance charge"
        let flat = try #require(Amortization(contract, calendar: calendar))
        #expect(flat.interest == 144)
        #expect(flat.rows.allSatisfy { $0.total == 112 })
        contract["payPlan"] = "equal principal"
        let equal = try #require(Amortization(contract, calendar: calendar))
        #expect(equal.interest == 78)
        #expect(equal.rows.last?.total == 101)
    }

    @Test func interestBearingPartialPayment() throws {
        let contract = Entry(
            "debts", amount: 1200, date: day(0), currency: "PKR",
            extra: ["term": "12", "apr": "12", "payPlan": "equal principal", "frequency": "monthly"])
        let paid = tx(
            "repayment", 62,
            extra: ["interest": "12", "due": String(Int(day(0).timeIntervalSince1970)), "link": contract.id])
        let active = ledger([contract, paid])
        #expect(active.nextDue(contract)?.amount == 50)
        #expect(active.nextDue(contract)?.number("interest") == 0)
        #expect(active.spent == 12)
        #expect(active.outstanding(contract) == 1150)
        let plan = try #require(Amortization(contract, calendar: calendar, posted: [paid]))
        #expect(plan.rows.reduce(Decimal.zero) { $0 + $1.principal } == 1150)
    }
    @Test func statementDateAndReference() {
        let account = Entry("accounts", amount: 500, type: "bank")
        let salary = tx("salary", 100, day: -2, account: account.id, extra: ["reference": "ABC"])
        let second = tx("salary", 100, day: -2, account: account.id, extra: ["reference": "XYZ"])
        let book = ledger([account, salary, second, tx("expense", 20, account: account.id)])
        #expect(book.balance(account, through: day(-1)) == 700)
        #expect(book.balance(account) == 680)
        #expect(book.duplicate(tx("salary", 150, day: -1, extra: ["reference": "XYZ"]))?.id == second.id)
        #expect(
            book.duplicate(tx("salary", 100, day: -2, account: account.id, extra: ["reference": "NEW"]))
                == nil)
        #expect(calendar.payDayKey(now) == "2023-11-15")
    }

    @Test func datedAffordabilityTimeline() {
        let salary = tx("salary", 1000, day: -1, extra: ["next": String(day(6).timeIntervalSince1970)])
        let before = Entry("recurring-bills", amount: 100, date: day(2), extra: ["frequency": "once"])
        let after = Entry("recurring-bills", amount: 350, date: day(4), extra: ["frequency": "once"])
        let book = ledger([salary, before, after])
        let plan = PurchaseAssessment(ledger: book, date: day(3), price: 600, expected: 50)
        #expect(plan.availableOnDate == 850)
        #expect(plan.after == -100)
        #expect(plan.firstShortfall == day(4))
        #expect(plan.verdict == "Consider delaying")
        #expect(book.available == 1000)
        let later = PurchaseAssessment(ledger: book, date: day(7), price: 300)
        #expect(later.beyond)
        #expect(later.after == book.safe)
        #expect(later.minimum == 250)
    }

    @Test func installmentsConservePrincipalAndIncludeRecurringCharges() {
        let salary = tx("salary", 500, day: -1, extra: ["next": String(day(5).timeIntervalSince1970)])
        let plan = PurchaseAssessment(
            ledger: ledger([salary]), date: day(1), price: 100, terms: 3, fees: 1, ongoing: 10)
        #expect(plan.events.count == 3)
        #expect(plan.upfront == Decimal(string: "43.67"))
        #expect(plan.events.last?.cost == Decimal(string: "43.66"))
        #expect(plan.minimum == 369)
    }
    @Test func goalProjectionAccountsForShareAndHorizon() {
        let original = Projection.goal(gap: 1000, monthly: 100, share: 100, months: 12)
        let revised = Projection.goal(gap: 1000, monthly: 100, share: 50, months: 12)
        #expect(original.monthsToGoal == 10)
        #expect(original.paidIn == 1000)
        #expect(revised.monthsToGoal == nil)
        #expect(revised.remaining == 400)
    }
    @Test func splitPreservesFundsAndAvoidsExistingLimits() {
        let limit = Entry("budgets", amount: 100, date: day(-1), type: "flexible", category: "Coffee")
        let book = ledger([limit, tx("salary", 1000)])
        let proposed = BudgetProposal(
            ledger: book, categories: ["Coffee", "Fuel", "Rent", "Travel"], method: .equal, retain: 101)
        #expect(proposed.entries.count == 3)
        #expect(proposed.entries.reduce(Decimal.zero) { $0 + $1.amount } == 799)
        #expect(!proposed.entries.contains { $0.category == "Coffee" })
        let pct = BudgetProposal(ledger: book, categories: ["Fuel"], method: .percent, retain: 100)
        #expect(pct.entries.first?.number("percent") == 80)
        #expect(
            BudgetProposal(ledger: book, categories: ["Coffee"], method: .history, retain: 0).entries.isEmpty)
    }
    @Test func recurringEvidenceRequiresAccountAndConsistentCadence() {
        let rows = [0, -14, -28].map { day in
            Entry(
                "transactions", title: "Stream", amount: 10, date: self.day(day), type: "expense",
                account: "abc")
        }
        let book = ledger(rows)
        #expect(book.repeatedExpenses().first?["frequency"] == "biweekly")
        var mixed = rows
        mixed[0].account = "xyz"
        #expect(ledger(mixed).repeatedExpenses().isEmpty)
        let active = Entry("subscriptions", title: "St-Ream", amount: 10)
        let other = Entry("subscriptions", title: "Stream", amount: 10)
        #expect(ledger([active, other]).overlap(active).first?.id == other.id)
    }
    @Test func freshCrossingsOnly() {
        let rule = Entry("market-rules", amount: 5, type: "above", extra: ["unit": "USD"])
        let current = AlertSample(unit: "USD", price: 6, market: now.addingTimeInterval(-900), retrieved: now)
        #expect(current.fires(rule, previous: nil, now: now))
        #expect(
            !current.fires(rule, previous: Entry("market-alert-history", amount: 7, date: day(-2)), now: now))
        #expect(
            current.fires(rule, previous: Entry("market-alert-history", amount: 4, date: day(-1)), now: now))
        #expect(!current.fires(rule, previous: Entry("market-alert-history", amount: 4, date: now), now: now))
        #expect(!current.fires(rule, previous: nil, now: now.addingTimeInterval(90000)))
        #expect(!current.fires(rule, previous: nil, now: now.addingTimeInterval(-30)))
    }
    @Test func profileDraftsNeverPost() {
        let profile = Entry(
            "profiles", currency: "PKR",
            extra: ["fixedEstimate": "500", "loans": "1000", "payments": "50", "target": "100"])
        let book = ledger([profile])
        let drafts = book.onboardingDrafts(profile)
        #expect(drafts.count == 3)
        #expect(book.debt == 0)
        #expect(book.bills == 0)
        #expect(book.reserved == 0)
        #expect(ledger(drafts + [profile]).onboardingDrafts(profile).isEmpty)
    }
}

extension FinanceTests {
    @Test func businessSensitivityAndMargin() {
        let trial = BusinessCase(revenue: 100, perUnit: 60, units: 20, monthlyFixed: 500, opening: 1200)
        #expect(trial.monthly == 300)
        #expect(trial.breakEvenUnits == 13)
        #expect(trial.paybackMonths == 4)
        #expect(trial.outcome(months: 4, volumePercent: 80) == -640)
        #expect(trial.outcome(months: 4, volumePercent: 120) == 640)
        let loss = BusinessCase(revenue: 40, perUnit: 60, units: 20, monthlyFixed: 500, opening: 1200)
        #expect(loss.paybackMonths == nil)
        #expect(loss.breakEvenUnits == nil)
    }
    @Test func pairedYearsExcludeMissingAndDifferentUnits() {
        func series(_ code: String, _ unit: String, _ years: [String: Decimal]) -> HistoricalSeries {
            let points = years.map { year, value in
                HistoricalSeries.Sample(
                    date: year, value: value, indicator: .init(id: EconomicSeries.inflation.rawValue),
                    country: .init(id: code))
            }
            return HistoricalSeries(
                country: code, unit: unit, source: "Test", series: .inflation, retrieved: now,
                observations: points)
        }
        let a = series("PK", "%", ["2022": 10, "2023": 20])
        let b = series("GB", "%", ["2023": 8, "2024": 12])
        #expect(a.matches(b).count == 1)
        #expect(a.matches(b).first?.year == "2023")
        #expect(a.matches(b).first?.first == 20)
        #expect(a.matches(b).first?.second == 8)
        #expect(a.matches(series("GB", "GBP", ["2023": 50])).isEmpty)
    }
    @Test func normalizedReferencesDoNotDuplicate() {
        let original = tx("salary", 100, day: -1, extra: ["reference": "ABC-3"])
        let repeated = tx("salary", 200, extra: ["reference": " abc-３ "])
        #expect(ledger([original]).duplicate(repeated)?.id == original.id)
    }
}

extension FinanceTests {
    @Test func ecbReferenceAuthenticityAndFreshness() throws {
        let time = try Date("2025-03-07T13:30:00Z", strategy: .iso8601)
        func fixture(
            status: String = "daily-reference", source: String = AlertSample.source,
            symbol: String = "EUR/USD"
        ) -> ReferenceResponse {
            let quote = ReferenceResponse.Quote(
                id: "fixture", value: "1.2345", marketDate: "2025-03-07T00:00:00.000Z",
                retrievedAt: "2025-03-07T13:15:00.000Z", symbol: "EUR/USD", currency: "USD",
                source: AlertSample.source, assumptions: "fixture")
            return ReferenceResponse(
                symbol: symbol, source: source, currency: "USD", assumptions: "fixture", freshness: status,
                quote: quote, history: [])
        }
        #expect(fixture().current("USD", now: time)?.price == Decimal(string: "1.2345"))
        #expect(fixture(status: "cached").current("USD", now: time) == nil)
        #expect(fixture(status: "prior-market-date").current("USD", now: time) == nil)
        #expect(fixture(source: "unknown").current("USD", now: time) == nil)
        #expect(fixture(symbol: "EUR/GBP").current("USD", now: time) == nil)
        #expect(fixture().current("USD", now: time.addingTimeInterval(3601)) == nil)
    }
    @Test func largeLedgerRetainsMinorUnitsAndRollover() {
        let rows = (0..<10_000).map { index in
            Entry(
                "transactions", amount: Decimal(1) / 100, date: day(-(index % 100)), type: "expense",
                category: "Fuel")
        }
        let budget = Entry(
            "budgets", title: "Fuel", amount: 2, date: day(-99), type: "flexible", category: "Fuel",
            extra: ["frequency": "daily", "rollover": "true"])
        let book = ledger(rows + [budget])
        #expect(book.available == -100)
        #expect(book.transactions.count == 10_000)
        #expect(book.todaySpent == 1)
        let usage = book.usage(budget)
        #expect(usage.carry == 99)
        #expect(usage.left == 100)
    }
}
