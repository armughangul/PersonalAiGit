import Charts
import PhotosUI
import SwiftUI

private struct Input: View {
    let title: String
    @Binding var value: String
    var signed = false
    init(_ title: String, _ value: Binding<String>, signed: Bool = false) {
        self.title = title
        _value = value
        self.signed = signed
    }
    var body: some View {
        HStack {
            Text(title)
            TextField("0", text: $value).multilineTextAlignment(.trailing).keyboardType(
                signed ? .numbersAndPunctuation : .decimalPad
            )
            .accessibilityLabel(title)
        }
    }
}

struct AffordabilityView: View {
    @Environment(Store.self) private var store
    @State private var price = ""
    @State private var cost = ""
    @State private var ongoing = ""
    @State private var expected = ""
    @State private var alternative = ""
    @State private var title = ""
    @State private var priority = "Medium"
    @State private var payment = "Cash"
    @State private var months = 6
    @State private var date = Date.now
    @State private var reminder = Date.now.addingTimeInterval(86_400)
    @State private var draft: Entry?
    @State private var photo: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var compare = false
    private var amount: Decimal { Decimal.read(price) ?? 0 }
    private var installment: Bool { payment == "Installments" }
    private var firstPayment: Decimal {
        installment
            ? ((amount + (Decimal.read(cost) ?? 0)) / Decimal(months)).quantized(
                store.ledger.precision, mode: .up) : amount
    }
    var body: some View {
        Form {
            Section("Purchase") {
                TextField("Item or experience", text: $title)
                Input("Price in " + store.currency, $price)
                Picker("Payment", selection: $payment) {
                    ForEach(["Cash", "Card", "Installments"], id: \.self) { Text($0) }
                }
                if installment {
                    Stepper("\(months) months", value: $months, in: 2...120)
                    Input("Total financing charges", $cost)
                }
                DatePicker(
                    "Purchase date", selection: $date, in: store.calendar.startOfDay(for: .now)...,
                    displayedComponents: .date)
                Input("Extra monthly costs", $ongoing)
                Input("Other spending before pay", $expected)
                Picker("Priority", selection: $priority) {
                    ForEach(["Low", "Medium", "High"], id: \.self) { Text($0) }
                }
                PhotosPicker(selection: $photo, matching: .images) {
                    Label("Reference image", systemImage: "photo")
                }
                .onChange(of: photo) {
                    Task {
                        if let data = try? await photo?.loadTransferable(type: Data.self) {
                            image = UIImage(data: data)
                        }
                    }
                }
                if let image { Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 140) }
            }
            if amount > 0
                && [ongoing, expected, cost].allSatisfy({ $0.isEmpty || (Decimal.read($0) ?? -1) >= 0 })
            {
                assessment(store.ledger)
                Section("Next steps") {
                    Button("Record purchase", systemImage: "cart") {
                        let record = Entry(
                            "transactions", title: title, amount: amount, date: min(date, .now),
                            type: "expense",
                            category: "Shopping")
                        draft = record
                    }.disabled(date > .now || installment)
                    if installment {
                        Button("Review loan schedule") {
                            let rate = ((Decimal.read(cost) ?? 0) * 1200 / amount / Decimal(months))
                                .quantized(8)
                            draft = Entry(
                                "debts", title: title, amount: amount, date: date, type: "Personal loan",
                                extra: [
                                    "installment": firstPayment.description, "frequency": "monthly",
                                    "payPlan": rate <= 100 ? "flat finance charge" : "manual",
                                    "term": String(months),
                                    "apr": rate <= 100 ? rate.description : "",
                                ])
                        }
                        Text(
                            "Confirm fees and monthly finance charges before saving. If the nominal rate exceeds 100%, enter a manual schedule."
                        ).font(
                            .caption)
                    }
                    Button("Create savings goal", systemImage: "target") {
                        draft = Entry(
                            "savings-goals", title: title, amount: amount, date: date,
                            extra: ["priority": priority.lowercased()])
                    }
                    Toggle("Compare alternatives", isOn: $compare)
                    if compare {
                        Input("Alternative cash price", $alternative)
                        if let other = Decimal.read(alternative), other > 0 {
                            LabeledContent("Upfront difference", value: store.money(other - firstPayment))
                            LabeledContent(
                                "Funds at horizon after alternative",
                                value: store.money(
                                    PurchaseAssessment(
                                        ledger: store.ledger, date: date, price: other,
                                        ongoing: Decimal.read(ongoing) ?? 0,
                                        expected: Decimal.read(expected) ?? 0
                                    ).minimum))
                        }
                    }
                    DatePicker("Remind me", selection: $reminder, in: Date.now...)
                    Button("Schedule reminder") {
                        Task {
                            do {
                                try await FinanceReminder.set(
                                    UUID().uuidString, for: reminder, calendar: store.calendar)
                                store.toast = "Reminder scheduled"
                            } catch { store.error = "Check notification permissions." }
                        }
                    }.disabled(store.demo)
                }
            } else {
                Text("Enter a positive price and nonnegative costs to compare.")
            }
        }.navigationTitle("Can I afford this?")
            .sheet(item: $draft) { EntryEditor($0) }
            .modifier(FinancialPrivacy())
    }
    private func assessment(_ ledger: Ledger) -> some View {
        let extra = Decimal.read(ongoing) ?? 0
        let expected = Decimal.read(expected) ?? 0
        let plan = PurchaseAssessment(
            ledger: ledger, date: date, price: amount, terms: installment ? months : 1,
            fees: installment ? (Decimal.read(cost) ?? 0) : 0, ongoing: extra, expected: expected)
        let due = plan.upfront
        let after = ledger.days > 0 ? max(0, plan.after) / Decimal(ledger.days) : 0
        return Section {
            Text(plan.verdict).font(.headline).accessibilityIdentifier("purchaseAssessment")
            LabeledContent("Before purchase on chosen date", value: store.money(plan.availableOnDate))
            LabeledContent("Safe now", value: store.money(ledger.safe))
            LabeledContent("Bills and debt due", value: store.money(ledger.bills + ledger.installments))
            LabeledContent("Virtual reserves", value: store.money(ledger.reserved))
            LabeledContent("First outlay", value: store.money(due))
            if installment { LabeledContent("Monthly outlay for \(months) months", value: store.money(due)) }
            LabeledContent("Left in this cycle", value: store.money(plan.after))
            LabeledContent("Lowest projected balance", value: store.money(plan.minimum))
            if let day = plan.firstShortfall {
                Label(
                    "First shortfall on " + day.formatted(date: .abbreviated, time: .omitted),
                    systemImage: "exclamationmark.triangle"
                ).foregroundStyle(.orange)
            }
            DisclosureGroup(
                "Cash flow through "
                    + ledger.calendar.day(-1, from: plan.end).formatted(date: .abbreviated, time: .omitted)
            ) {
                ForEach(plan.events) { event in
                    VStack(alignment: .leading) {
                        LabeledContent(event.title, value: store.money(event.cost))
                        Text(
                            event.date.formatted(date: .abbreviated, time: .omitted) + " • Left "
                                + store.money(event.left)
                        ).font(.caption)
                    }.accessibilityElement(children: .combine)
                }
            }
            if ledger.days > 0 {
                LabeledContent("Daily before", value: store.money(ledger.daily))
                LabeledContent("Daily after", value: store.money(after))
            }
            LabeledContent("Shortfall to protect goals", value: store.money(plan.protectedGap))
            if let payday = ledger.nextSalary {
                LabeledContent(
                    "Review on payday", value: payday.formatted(date: .abbreviated, time: .omitted))
            }
            Text(
                "Alternative plan • Save \(store.money((amount / 6).quantized(ledger.precision, mode: .up))) monthly for six months."
            ).font(.subheadline)
        } footer: {
            Text(
                "The timeline runs through the later of this cycle and the final installment. Bills are paid before purchases on the same day. Other spending is reserved today. Extra costs recur monthly. A comfortable result keeps at least half of current safe funds. No expected salary is added, so longer plans may appear more restrictive."
            )
        }
    }
}

struct ScenarioView: View {
    @Environment(Store.self) private var store
    @State private var name = "Salary change"
    @State private var income = ""
    @State private var spending = ""
    @State private var newIncome = ""
    @State private var newCost = ""
    @State private var initial = ""
    @State private var monthly = ""
    @State private var inflation = ""
    @State private var annual = ""
    @State private var growth = ""
    @State private var months = 60
    @State private var goalShare = 100
    @State private var selectedGoal = ""
    @State private var proposedDeletion: Entry?
    private func restore(_ entry: Entry) {
        name = entry.title
        income = entry["baseIncome"]
        spending = entry["baseCosts"]
        initial = entry["initial"]
        newIncome = entry["newIncome"]
        newCost = entry["newCost"]
        monthly = entry["monthly"]
        inflation = entry["inflation"]
        annual = entry["annual"]
        growth = entry["growth"]
        months = min(600, max(1, Int(entry["horizon"]) ?? 60))
        selectedGoal = entry["goal"]
        goalShare = min(100, max(0, Int(entry["share"]) ?? 100))
    }
    private func persist() {
        func canonical(_ text: String) -> String { Decimal.read(text)?.description ?? "" }
        let fields = [
            "horizon": String(months), "baseIncome": canonical(income), "baseCosts": canonical(spending),
            "newIncome": canonical(newIncome), "newCost": canonical(newCost), "initial": canonical(initial),
            "monthly": canonical(monthly), "inflation": canonical(inflation), "annual": canonical(annual),
            "growth": canonical(growth), "goal": selectedGoal, "share": String(goalShare),
        ]
        let item = Entry(
            "financial-scenarios", title: name, amount: Decimal.read(monthly) ?? 0, currency: store.currency,
            extra: fields)
        store.save(item)
        if store.entries.contains(item) { store.toast = "Scenario saved" }
    }
    private let names = [
        "Salary change", "Job loss", "New job", "Marriage", "Moving house", "Car purchase", "Car installment",
        "Starting a business", "Travel", "Extra expenses", "Emergency", "Increased savings", "Debt payoff",
        "Retirement",
    ]
    var body: some View {
        Form {
            let scenarios = store.ledger.items("financial-scenarios").sorted { $0.date > $1.date }
            if !scenarios.isEmpty {
                Section("Saved assumptions") {
                    ForEach(scenarios) { record in
                        Button {
                            restore(record)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(record.title + " • " + record.date.formatted())
                                Text(
                                    "Monthly income " + store.money(record.number("newIncome")) + " • "
                                        + record["horizon"] + " months"
                                ).font(.caption)
                            }
                        }.swipeActions { Button("Delete", role: .destructive) { proposedDeletion = record } }
                    }
                }
            }
            Section("Current monthly assumptions") {
                Input("Income", $income)
                Input("Spending", $spending)
                Text("Starts from your previous period when available. Adjust for your monthly situation.")
                    .font(
                        .caption)
            }
            Section("What if…") {
                Picker(
                    "Scenario",
                    selection: Binding(
                        get: { name },
                        set: {
                            name = $0
                            newIncome = $0 == "Job loss" ? "0" : income
                        })
                ) { ForEach(names, id: \.self) { Text($0) } }

                Input("New monthly income", $newIncome)
                Input("Extra monthly costs", $newCost)
                Input("One-time cost", $initial)
                Input("Planned monthly saving", $monthly)
                Stepper("\(months) months", value: $months, in: 1...600)
                DisclosureGroup("Annual assumptions") {
                    Input("Inflation %", $inflation, signed: true)
                    Input("Return %", $annual, signed: true)
                    Input("Contribution growth %", $growth, signed: true)
                }
            }
            let rates = [annual, growth, inflation]
            if [income, spending, newIncome, newCost, initial, monthly].allSatisfy({
                $0.isEmpty || (Decimal.read($0) ?? -1) >= 0
            }) && rates.allSatisfy({ $0.isEmpty || (-50...50).contains(Decimal.read($0) ?? 51) }) {
                results(store.ledger)
                Button("Save this scenario", systemImage: "bookmark") { persist() }
            } else {
                Text("Use nonnegative amounts and annual rates between −50% and 50%.")
            }
        }.navigationTitle("Simulate a change")
            .confirmationDialog(
                "Delete this scenario?",
                isPresented: Binding(
                    get: { proposedDeletion != nil }, set: { if !$0 { proposedDeletion = nil } }),
                presenting: proposedDeletion
            ) { record in
                Button("Delete", role: .destructive) { store.remove(record) }
            }
            .onAppear {
                guard income.isEmpty else { return }
                let ledger = store.ledger
                let report = ledger.report(ledger.interval(.previous))
                income = (report.income > 0 ? report.income : ledger.income).description
                spending = max(0, report.spent > 0 ? report.spent : ledger.spent).description
                newIncome = income
            }
            .modifier(FinancialPrivacy())
    }
    private func results(_ ledger: Ledger) -> some View {
        let old = (Decimal.read(income) ?? 0) - (Decimal.read(spending) ?? 0)
        let updated =
            (Decimal.read(newIncome) ?? 0) - (Decimal.read(spending) ?? 0) - (Decimal.read(newCost) ?? 0)
        let contribution = monthly.isEmpty ? max(0, updated) : Decimal.read(monthly) ?? 0
        let available = ledger.safe - (Decimal.read(initial) ?? 0)
        let rate = Decimal.read(annual) ?? 0
        let raise = Decimal.read(growth) ?? 0
        let prices = Decimal.read(inflation) ?? 0
        let base = Projection.savings(
            contribution, months: months, annual: rate, growth: raise, inflation: prices)
        return Section {
            LabeledContent("Monthly surplus now", value: store.money(old))
            LabeledContent("Proposed monthly surplus", value: store.money(updated))
            LabeledContent("Monthly change", value: store.money(updated - old))
            LabeledContent("After one-time cost", value: store.money(available))
            LabeledContent(
                "Runway",
                value: store.masked
                    ? "••••"
                    : updated < 0
                        ? "\((max(0,available) / -updated).quantized(1)) months" : "No monthly deficit")
            if contribution > updated {
                Text("Planned saving exceeds your new surplus.").foregroundStyle(.orange)
            }
            Divider()
            LabeledContent(
                "Conservative • −2 points",
                value: store.money(
                    Projection.savings(
                        contribution, months: months, annual: rate - 2, growth: raise, inflation: prices)))
            LabeledContent("Base • \(months) months", value: store.money(base))
            LabeledContent(
                "Optimistic • +2 points",
                value: store.money(
                    Projection.savings(
                        contribution, months: months, annual: rate + 2, growth: raise, inflation: prices)))
            LabeledContent(
                "Change vs current saving",
                value: store.money(
                    base
                        - Projection.savings(
                            max(0, old), months: months, annual: rate, growth: raise, inflation: prices)))
            let goals = ledger.items("savings-goals")
            if !goals.isEmpty {
                Picker("Goal", selection: $selectedGoal) {
                    Text("Choose a goal").tag("")
                    ForEach(goals) { Text($0.title).tag($0.id) }
                }
                if let goal = goals.first(where: { $0.id == selectedGoal }) {
                    Stepper(
                        "Allocate " + String(goalShare) + "% of savings", value: $goalShare, in: 0...100,
                        step: 5)
                    goalComparison(goal, ledger, monthly: contribution)
                }
            }
        } header: {
            Text("Hypothetical outcome")
        } footer: {
            Text(
                "Month-end deposits with nominal monthly compounding and annual contribution changes. Values use today’s purchasing power. The selected share goes to one goal. Contributions stop at its target. Results exclude tax and fees. Returns are hypothetical."
            )
        }
    }

    private func goalComparison(_ goal: Entry, _ ledger: Ledger, monthly: Decimal) -> some View {
        let gap = max(0, goal.amount - ledger.saved(goal))
        let planned = Projection.goal(gap: gap, monthly: goal.number("monthly"), share: 100, months: months)
        let revised = Projection.goal(
            gap: gap, monthly: monthly, share: Decimal(goalShare), months: months,
            annual: Decimal.read(annual) ?? 0, growth: Decimal.read(growth) ?? 0,
            inflation: Decimal.read(inflation) ?? 0)
        func summary(_ result: Projection.GoalResult) -> String {
            guard let count = result.monthsToGoal,
                let date = ledger.calendar.date(byAdding: .month, value: count, to: ledger.now)
            else {
                return store.money(result.remaining) + " short"
            }
            return date.formatted(date: .abbreviated, time: .omitted)
        }
        return VStack(alignment: .leading, spacing: 10) {
            LabeledContent("Current plan • no returns", value: summary(planned))
            LabeledContent("New plan", value: summary(revised))
            LabeledContent("Planned deposits", value: store.money(revised.paidIn))
            if let a = planned.monthsToGoal, let b = revised.monthsToGoal {
                Text(
                    a == b
                        ? "Same completion month"
                        : String(abs(a - b)) + (a > b ? " months sooner" : " months later"))
            }
        }
    }
}
