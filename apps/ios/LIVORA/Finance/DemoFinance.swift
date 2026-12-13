import Foundation

enum DemoFinance {
    static func entries(now: Date = .now, calendar: Calendar = .current) -> [Entry] {
        let month = calendar.dateInterval(of: .month, for: now)?.start ?? now
        let anchor = calendar.day(27, from: month)
        func cycle(_ index: Int) -> Date {
            calendar.date(byAdding: .month, value: index - (anchor > now ? 1 : 0), to: anchor) ?? anchor
        }
        let bank = Entry("accounts", title: "Everyday", amount: 12_500, date: cycle(-6), type: "bank")
        let wallet = Entry("accounts", title: "Pocket cash", amount: 5_000, date: cycle(-6), type: "cash")
        let savings = Entry("accounts", title: "Rainy day", date: cycle(-6), type: "savings")
        let rent = Entry(
            "recurring-bills", title: "Apartment", amount: 45_000, date: calendar.day(3, from: cycle(-6)),
            category: "Rent", account: bank.id)
        let power = Entry(
            "recurring-bills", title: "Electricity", amount: 12_000, date: calendar.day(21, from: cycle(-6)),
            category: "Utilities", account: bank.id)
        let phone = Entry(
            "subscriptions", title: "Mobile plan", amount: 3_000, date: calendar.day(24, from: cycle(-6)),
            category: "Mobile", account: bank.id)
        let loan = Entry(
            "debts", title: "Car financing", amount: 280_000, date: calendar.day(7, from: cycle(-6)),
            type: "Car",
            account: bank.id, extra: ["installment": "20000"])
        let goal = Entry(
            "savings-goals", title: "Emergency fund", amount: 400_000, date: cycle(4), account: savings.id,
            extra: ["monthly": "40000"])
        let trip = Entry(
            "savings-goals", title: "Northern valleys", amount: 75_000, date: cycle(8), account: bank.id,
            extra: ["monthly": "10000"])
        var entries = [bank, wallet, savings, rent, power, phone, loan, goal, trip]
        for (category, limit) in [
            ("Groceries", 25_000), ("Restaurants", 10_000), ("Fuel", 16_000), ("Coffee", 4_500),
        ] {
            entries.append(
                Entry(
                    "budgets", title: category, amount: Decimal(limit), date: cycle(-6), type: "flexible",
                    category: category, extra: ["frequency": "cycle"]))
        }
        for i in -6...0 {
            let start = cycle(i)
            func post(_ day: Int, _ entry: Entry) {
                var record = entry
                record.date = calendar.day(day, from: start)
                if record.date <= now { entries.append(record) }
            }
            post(
                0,
                Entry(
                    "transactions", title: "Monthly salary", amount: 200_000, type: "salary",
                    account: bank.id,
                    extra: ["next": String(cycle(i + 1).timeIntervalSince1970), "frequency": "monthly"]))
            post(
                0,
                Entry(
                    "transactions", title: "Emergency fund", amount: 40_000, type: "transfer",
                    account: bank.id,
                    destination: savings.id, extra: ["link": goal.id]))
            post(
                1,
                Entry(
                    "transactions", title: "Trip savings", amount: 8_000, type: "contribution",
                    account: bank.id,
                    extra: ["link": trip.id]))
            post(
                1,
                Entry(
                    "transactions", title: "ATM withdrawal", amount: 10_000, type: "transfer",
                    account: bank.id,
                    destination: wallet.id))
            for (day, bill) in [(3, rent), (7, loan), (21, power), (24, phone)] {
                let due = bill.occurrence(i + 6, calendar: calendar) ?? start
                post(
                    calendar.distance(start, due),
                    Entry(
                        "transactions", title: bill.title, amount: day == 7 ? 20_000 : bill.amount,
                        type: day == 7 ? "repayment" : "expense",
                        category: day == 7 ? "Financing" : bill.category, account: bank.id,
                        extra: [
                            "link": bill.id, "due": String(Int(due.timeIntervalSince1970)), "fixed": "true",
                            "interest": day == 7 ? "1200" : "0", "billed": bill.amount.description,
                        ]))
            }
            let purchases: [(Int, String, String, Int)] = [
                (0, "Market basket", "Groceries", 8_100), (2, "Fuel stop", "Fuel", 6_500),
                (4, "Coffee with friends", "Coffee", 850), (5, "Family dinner", "Restaurants", 4_000),
                (6, "Gym", "Personal Care", 3_000), (8, "Clinic", "Healthcare", 4_500),
                (10, "Corner shop", "Groceries", 6_400), (11, "Flat white", "Coffee", 700),
                (12, "Weekend drive", "Fuel", 7_500), (13, "New notebooks", "Education", 3_500),
                (14, "Lunch", "Restaurants", 1_200), (16, "Gifts", "Gifts", 4_500),
                (18, "Fresh fruit", "Groceries", 1_500), (19, "Cinema", "Entertainment", 2_700),
                (20, "Family visit", "Family", 5_000), (22, "Takeaway", "Restaurants", 3_800),
                (23, "Cappuccino", "Coffee", 650), (25, "Pantry", "Groceries", 5_000),
                (26, "Train tickets", "Transport", 2_100), (27, "Bookshop", "Shopping", 3_400),
            ]
            for (day, name, category, price) in purchases {
                let cost = Decimal(price + ((day + i + 6) % 5 - 2) * 100)
                post(
                    day,
                    Entry(
                        "transactions", title: name, amount: cost, type: "expense", category: category,
                        account: price < 2_500 ? wallet.id : bank.id))
            }
        }
        return entries.map {
            var entry = $0
            entry.currency = "PKR"
            return entry
        }
    }
}
