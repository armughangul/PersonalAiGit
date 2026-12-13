import SwiftUI

struct RecordDetail: View {
    @Environment(Store.self) private var store
    let original: Entry
    @State private var draft: Entry?
    @State private var extra = ""
    @State private var destination = ""
    @State private var statement = ""
    @State private var closing = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let ledger = store.ledger
        let item = ledger.records.first(where: { $0.id == original.id }) ?? original
        let history =
            item.kind == "accounts"
            ? ledger.transactions.filter { $0.account == item.id || $0.destination == item.id }
            : ledger.linked(item)
        Form {
            switch item.kind {
            case "accounts": account(item, ledger)
            case "savings-goals": goal(item, ledger)
            case "budgets": budget(item, ledger)
            default: schedule(item, ledger)
            }
            if !item.notes.isEmpty { Section("Notes") { Text(item.notes) } }
            Section("History") {
                if history.isEmpty { Text("No activity yet").foregroundStyle(.secondary) }
                ForEach(history.reversed()) { entry in
                    Button {
                        draft = entry
                    } label: {
                        MovementRow(item: entry)
                    }.buttonStyle(.plain)
                }
            }
        }.navigationTitle(item.displayName)
            .toolbar { Button("Edit") { draft = item } }
            .sheet(item: $draft) { EntryEditor($0) }
            .modifier(FinancialPrivacy())
    }
    @ViewBuilder private func account(_ item: Entry, _ ledger: Ledger) -> some View {
        Section {
            LabeledContent("Opening balance", value: store.money(item.amount))
            LabeledContent("Current balance", value: store.money(ledger.balance(item)))
            Button("Transfer") { draft = Entry("transactions", type: "transfer", account: item.id) }
            if item.type == "credit" && ledger.balance(item) < 0 {
                Button("Pay card") {
                    draft = Entry(
                        "transactions", title: "Card payment", amount: -ledger.balance(item),
                        type: "transfer",
                        destination: item.id)
                }
            }
        }
        Section("Reconcile") {
            DatePicker(
                "Statement closing date", selection: $closing, in: ...Date.now, displayedComponents: .date)
            let balance = ledger.balance(item, through: closing)
            LabeledContent("Ledger at close", value: store.money(balance))
            TextField("Statement balance", text: $statement).keyboardType(.numbersAndPunctuation)
            if let total = Decimal.read(statement) {
                let delta = total - balance
                if delta == 0 {
                    Label("Balances agree", systemImage: "checkmark.circle")
                } else {
                    Button("Review adjustment • " + store.money(delta)) {
                        draft = Entry(
                            "transactions", title: "Reconciliation", amount: delta,
                            date: min(ledger.calendar.day(1, from: closing).addingTimeInterval(-1), Date.now),
                            type: "adjustment",
                            account: item.id)
                    }
                }
            }
        }
    }
    @ViewBuilder private func goal(_ item: Entry, _ ledger: Ledger) -> some View {
        let current = ledger.saved(item)
        let remaining = max(0, item.amount - current)
        let months = max(
            1, ledger.calendar.dateComponents([.month], from: ledger.now, to: item.date).month ?? 1)
        let needed = (remaining / Decimal(months)).quantized(ledger.precision, mode: .up)
        let monthly = item.number("monthly") + max(0, Decimal.read(extra) ?? 0)
        let linked = ledger.accounts.first { $0.id == item.account && $0.isProtected }
        Section {
            HStack {
                Gauge(value: min(1, max(0, current.chartValue / max(1, item.amount.chartValue)))) {
                    Image(systemName: remaining == 0 ? "checkmark" : "target")
                }.gaugeStyle(.accessoryCircular).tint(Color.pine).animation(
                    reduceMotion ? nil : .smooth, value: current)
                VStack(alignment: .leading) {
                    Text(
                        remaining == 0
                            ? "Goal reached"
                            : monthly >= needed && item.date >= ledger.now ? "On track" : "Behind schedule"
                    ).font(.headline)
                    Text("\(store.money(current)) of \(store.money(item.amount))").font(.caption)
                }
            }
            LabeledContent("Remaining", value: store.money(remaining))
            LabeledContent("Target", value: item.date.formatted(date: .abbreviated, time: .omitted))
            LabeledContent("Required each month", value: store.money(needed))
            Button(linked == nil ? "Earmark money" : "Transfer to savings") {
                draft = Entry(
                    "transactions", title: item.title, amount: min(remaining, item.number("monthly")),
                    type: linked == nil ? "contribution" : "transfer",
                    account: linked == nil ? item.account : "",
                    destination: linked?.id ?? "", extra: ["link": item.id])
            }.disabled(remaining == 0)
            Text(
                linked == nil
                    ? "An earmark leaves cash in the account and reduces safe spending."
                    : "Linked transfers move cash into \(linked?.title ?? "savings")."
            ).font(.caption)
        }
        if remaining > 0 {
            Section("Simulate extra savings") {
                TextField("Extra each month", text: $extra).keyboardType(.decimalPad)
                LabeledContent("Monthly plan", value: store.money(monthly))
                if monthly > 0,
                    let date = ledger.calendar.date(
                        byAdding: .month,
                        value: min(12_000, (remaining / monthly).quantized(0, mode: .up)).whole,
                        to: ledger.now)
                {
                    LabeledContent(
                        "Estimated completion", value: date.formatted(date: .abbreviated, time: .omitted))
                }
            }
        }
    }
    @ViewBuilder private func schedule(_ item: Entry, _ ledger: Ledger) -> some View {
        let due = ledger.nextDue(item)
        let principal = ledger.outstanding(item)
        let debt = item.kind == "debts" || item.kind == "receivables"
        Section {
            if debt {
                LabeledContent("Original principal", value: store.money(item.amount))
                LabeledContent("Remaining principal", value: store.money(principal))
            } else {
                LabeledContent("Monthly equivalent", value: store.money(item.monthlyCost))
                if item.kind == "subscriptions" {
                    LabeledContent("Annual equivalent", value: store.money(item.monthlyCost * 12))
                    let matches = ledger.overlap(item)
                    if !matches.isEmpty {
                        DisclosureGroup("Potential duplicate subscriptions") {
                            Text(
                                "Names match after ignoring spaces and punctuation. Check dates and accounts before changing anything."
                            ).font(.caption)
                            ForEach(matches) { match in
                                LabeledContent(match.title, value: store.money(match.amount))
                            }
                        }
                    }
                    let previous = ledger.linked(item).filter { $0.type == "expense" }
                    if previous.count >= 2, let first = previous.first, let last = previous.last {
                        LabeledContent(
                            "Change since first payment", value: store.money(last.amount - first.amount))
                    }
                }
                if let last = ledger.linked(item).last, item.amount > last.amount {
                    LabeledContent(
                        "Increase since last payment", value: store.money(item.amount - last.amount))
                }
            }
            if let due {
                LabeledContent("Due", value: due.date.formatted(date: .abbreviated, time: .omitted))
                LabeledContent("Payment", value: store.money(due.amount))
                Button(item.kind == "receivables" ? "Record collection" : "Record payment") {
                    let type = debt ? (item.kind == "debts" ? "repayment" : "collection") : "expense"
                    draft = Entry(
                        "transactions", title: item.title, amount: due.amount, type: type,
                        category: debt ? "Financing" : item.category, account: item.account,
                        extra: [
                            "link": item.id, "due": due["due"], "fixed": "true", "interest": due["interest"],
                        ])
                }
            } else {
                Label("Paid", systemImage: "checkmark.circle")
            }
        }
        if debt && principal > 0 {
            Section("Simulate payoff") {
                TextField("Extra principal per payment", text: $extra).keyboardType(.decimalPad)
                let pay = item.number("installment") + max(0, Decimal.read(extra) ?? 0)
                if let plan = Amortization(
                    item, calendar: ledger.calendar, posted: ledger.linked(item),
                    extra: max(0, Decimal.read(extra) ?? 0))
                {
                    LabeledContent("Remaining payments", value: String(plan.rows.count))
                    LabeledContent("Projected interest", value: store.money(plan.interest))
                    if let last = plan.rows.last {
                        LabeledContent(
                            "Payoff", value: last.date.formatted(date: .abbreviated, time: .omitted))
                    }
                    DisclosureGroup("Monthly schedule") {
                        ForEach(plan.rows) { row in
                            VStack(alignment: .leading) {
                                LabeledContent(
                                    row.date.formatted(date: .abbreviated, time: .omitted),
                                    value: store.money(row.total))
                                Text(
                                    "Principal " + store.money(row.principal) + " • Interest "
                                        + store.money(row.interest)
                                ).font(.caption)
                                Text("Balance " + store.money(row.balance)).font(.caption)
                            }.accessibilityElement(children: .combine)
                        }
                    }
                    Text(
                        "Extra payments reduce principal immediately. Assumes no prepayment fee and no future flat fees after payoff. Verify the contract before relying on this estimate."
                    ).font(.caption)
                } else if pay > 0 {
                    LabeledContent(
                        "Payments left", value: (principal / pay).quantized(0, mode: .up).description)
                    Text(
                        "Assumes the whole payment reduces principal. Financing charges can extend the term."
                    )
                    .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
    @ViewBuilder private func budget(_ item: Entry, _ ledger: Ledger) -> some View {
        let usage = ledger.usage(item)
        let others = ledger.activeBudgets.filter { $0.id != item.id && $0.number("percent") == 0 }
        Section {
            LabeledContent("Allocation", value: store.money(usage.limit))
            if item.type != "reserve" {
                LabeledContent("Rollover", value: store.money(usage.carry))
                LabeledContent("Used", value: store.money(usage.used))
                LabeledContent("Remaining", value: store.money(usage.left))
            }
        }
        if item.number("percent") == 0 && !others.isEmpty {
            Section("Move part of this allocation") {
                Picker("Destination", selection: $destination) {
                    Text("Select").tag("")
                    ForEach(others) { Text($0.displayName).tag($0.id) }
                }
                TextField("Amount", text: $extra).keyboardType(.decimalPad)
                Button("Reallocate") {
                    guard var other = others.first(where: { $0.id == destination }),
                        let amount = Decimal.read(extra),
                        amount > 0, amount.quantized(ledger.precision) == amount, amount < item.amount
                    else {
                        store.error = "Select a budget and enter less than the current allocation."
                        return
                    }
                    var edited = item
                    other.amount += amount
                    edited.amount -= amount
                    store.saveAll([edited, other])
                    extra = ""
                }
            }
        }
    }
}
