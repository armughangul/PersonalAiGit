import SwiftUI

enum Book: String, CaseIterable, Identifiable {
    case accounts
    case history = "transactions"
    case budgets
    case goals = "savings-goals"
    case bills = "recurring-bills"
    case subscriptions, debts, receivables
    var id: Self { self }
    var title: String {
        switch self {
        case .history: "All transactions"
        case .budgets: "Budgets"
        case .goals: "Savings goals"
        case .accounts: "Accounts"
        case .bills: "Recurring bills"
        case .subscriptions: "Subscriptions"
        case .debts: "Loans & installments"
        case .receivables: "Money lent"
        }
    }
    var symbol: String {
        switch self {
        case .history: "list.bullet.rectangle"
        case .budgets: "chart.pie"
        case .goals: "target"
        case .accounts: "wallet.bifold"
        case .bills: "calendar"
        case .subscriptions: "arrow.trianglehead.2.clockwise.rotate.90"
        case .debts: "creditcard"
        case .receivables: "person.2"
        }
    }
}

struct FinanceView: View {
    @Environment(Store.self) private var store
    @State private var draft: Entry?
    @State private var expanded = false

    var body: some View {
        let ledger = store.ledger
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Safe to spend").font(.headline)
                        Text(store.money(ledger.safe)).font(
                            .system(.largeTitle, design: .rounded, weight: .bold)
                        )
                        .minimumScaleFactor(0.6).lineLimit(1).monospacedDigit().contentTransition(
                            .numericText())
                        if ledger.days > 0 {
                            Text("\(store.money(ledger.daily)) a day · \(ledger.days) days left")
                        } else if ledger.nextSalary != nil {
                            Text("Pay is due. Confirm your deposit when it arrives.")
                        } else {
                            Text("Record a salary to set your next payday.")
                        }
                    }
                    Spacer()
                }.foregroundStyle(.white).padding(.vertical, 10)
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        headline("Available", ledger.available)
                        headline("Spent this cycle", ledger.spent)
                    }
                    Divider()
                    DisclosureGroup("How it’s calculated", isExpanded: $expanded) {
                        VStack(spacing: 10) {
                            row("Liquid balances", ledger.liquid)
                            row("Card debt", -ledger.cardDebt)
                            row("Unpaid bills", -ledger.bills)
                            row("Loan payments", -ledger.installments)
                            row("Virtual reserves", -ledger.reserved)
                            Divider()
                            row("Safe to spend", ledger.safe)
                            Text(
                                "Savings and investment balances (\(store.money(ledger.moved))) already sit outside available funds. Commitments include overdue payments and those before payday. Without a payday, we use the remaining calendar month. No future income is assumed."
                            )
                            .font(.caption).foregroundStyle(.secondary)
                        }.padding(.top, 10)
                    }.font(.subheadline)
                    HStack {
                        Button {
                            draft = Entry("transactions", type: "salary")
                        } label: {
                            Label("Salary received", systemImage: "arrow.down.circle").frame(
                                maxWidth: .infinity)
                        }.buttonStyle(.borderedProminent)
                        Button {
                            draft = Entry("transactions", type: "expense")
                        } label: {
                            Label("Expense", systemImage: "plus")
                        }
                        .buttonStyle(.bordered)
                    }.tint(Color.pine)
                }.panel()
                let estimates = ledger.onboardingDrafts(store.profile)
                if !estimates.isEmpty {
                    DisclosureGroup("Review profile estimates") {
                        Text("Check the amount and first due date. Nothing is scheduled until you save.")
                            .font(.caption)
                        ForEach(estimates) { item in
                            Button {
                                draft = item
                            } label: {
                                Text(item.title).financeLink(store.money(item.amount))
                            }
                        }
                    }.panel()
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Wallet").font(.headline)
                    ForEach(Book.allCases) { section in
                        NavigationLink {
                            BookView(book: section)
                        } label: {
                            Label(section.title, systemImage: section.symbol)
                                .financeLink(
                                    section == .history
                                        ? "\(ledger.transactions.count)"
                                        : "\(ledger.items(section.rawValue).count)")
                        }
                    }
                }.panel()
                VStack(alignment: .leading, spacing: 8) {
                    Text("Plan ahead").font(.headline)
                    NavigationLink {
                        AffordabilityView()
                    } label: {
                        Label("Can I afford this?", systemImage: "cart").financeLink()
                    }
                    NavigationLink {
                        ScenarioView()
                    } label: {
                        Label("Simulate a change", systemImage: "chart.xyaxis.line").financeLink()
                    }
                    NavigationLink {
                        InvestmentView()
                    } label: {
                        Label("Investment research", systemImage: "globe").financeLink()
                    }
                }.panel()
                if !ledger.upcoming.isEmpty {
                    VStack(alignment: .leading) {
                        Text("Due before payday").font(.headline)
                        ForEach(Array(ledger.upcoming.prefix(5).enumerated()), id: \.offset) { _, item in
                            NavigationLink {
                                RecordDetail(original: item)
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(item.title)
                                    Text(item.date, style: .date).font(.caption).foregroundStyle(.secondary)
                                }.financeLink(store.money(item.amount))
                            }
                        }
                    }.panel()
                }
                if !ledger.transactions.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Recent activity").font(.headline)
                        ForEach(ledger.transactions.suffix(5).reversed()) { item in
                            Button {
                                draft = item
                            } label: {
                                MovementRow(item: item)
                            }.buttonStyle(.plain)
                        }
                    }.panel()
                }
            }.padding()
        }
        .navigationTitle("Finance")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $draft) { EntryEditor($0) }
    }
    private func headline(_ title: String, _ value: Decimal) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(store.money(value)).font(.headline.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func row(_ title: String, _ value: Decimal) -> some View {
        LabeledContent(title, value: store.money(value))
    }
}

extension View {
    func financeLink(_ value: String = "") -> some View {
        HStack {
            self.foregroundStyle(Color.pine)
            Spacer()
            Text(value).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            Image(systemName: "chevron.forward").font(.caption.bold()).foregroundStyle(.tertiary)
        }.frame(minHeight: 42).contentShape(Rectangle())
    }
}

struct MovementRow: View {
    @Environment(Store.self) private var store
    let item: Entry
    var body: some View {
        HStack {
            Image(
                systemName: item.type == "transfer"
                    ? "arrow.left.arrow.right" : item.cost > 0 ? "arrow.up.right" : "arrow.down.left"
            )
            .font(.subheadline.bold()).frame(width: 34, height: 34).foregroundStyle(Color.pine).background(
                Color.pine.opacity(0.1), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(item.displayName).lineLimit(1)
                HStack(spacing: 4) {
                    Text(item.type.capitalized)
                    Text("·")
                    Text(item.date, format: .dateTime.day().month())
                }.font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(store.money(item.type == "salary" ? item.netPay : item.amount)).font(
                .subheadline.monospacedDigit().weight(.semibold))
        }.contentShape(Rectangle())
    }
}

struct BookView: View {
    @Environment(Store.self) private var store
    let book: Book
    @State private var draft: Entry?
    @State private var deleted: Entry?
    @State private var query = ""
    @State private var filter = ""
    @State private var largest = false
    @State private var proposed: Entry?
    @State private var confirm = false

    var body: some View {
        let ledger = store.ledger
        let all = ledger.items(book.rawValue)
        let matches = all.filter { item in
            (filter.isEmpty || item.type == filter)
                && (query.isEmpty
                    || [item.displayName, item.category, item.notes, item["tags"], item["subcategory"]]
                        .joined(
                            separator: " "
                        ).localizedCaseInsensitiveContains(query))
        }.sorted { largest ? $0.amount > $1.amount : $0.date > $1.date }
        List {
            summary(ledger, all)
            if let deleted {
                Button("Undo deletion of \(deleted.displayName)", systemImage: "arrow.uturn.backward") {
                    store.save(deleted)
                    self.deleted = nil
                }
            }
            if matches.isEmpty {
                ContentUnavailableView(
                    query.isEmpty ? "No entries yet" : "No matches", systemImage: book.symbol,
                    description: Text(query.isEmpty ? "Use + to add an entry." : "Try a different search."))
            }
            ForEach(matches) { item in
                Group {
                    if book == .history {
                        Button {
                            draft = item
                        } label: {
                            MovementRow(item: item)
                        }.buttonStyle(.plain)
                    } else {
                        NavigationLink {
                            RecordDetail(original: item)
                        } label: {
                            row(item, ledger)
                        }
                    }
                }.swipeActions {
                    Button("Delete", role: .destructive) {
                        proposed = item
                        confirm = true
                    }
                    Button("Edit") { draft = item }.tint(.indigo)
                }
            }
        }
        .navigationTitle(book.title)
        .searchable(text: $query)
        .toolbar {
            ToolbarItem {
                Menu("Filter", systemImage: "line.3.horizontal.decrease") {
                    Toggle("Largest first", isOn: $largest)
                    Picker("Type", selection: $filter) {
                        Text("All types").tag("")
                        ForEach(Set(all.map(\.type)).sorted().filter { !$0.isEmpty }, id: \.self) {
                            Text($0.capitalized).tag($0)
                        }
                    }
                }
            }
            ToolbarItem {
                if book == .history {
                    Menu("Add", systemImage: "plus") {
                        ForEach(
                            ["expense", "income", "salary", "refund", "transfer", "adjustment"], id: \.self
                        ) {
                            type in
                            Button(type.capitalized) { draft = Entry("transactions", type: type) }
                        }
                    }
                } else {
                    Button("Add", systemImage: "plus") { draft = Entry(book.rawValue) }
                }
            }
        }
        .confirmationDialog("Delete this entry?", isPresented: $confirm, presenting: proposed) { item in
            Button("Delete \(item.displayName)", role: .destructive) {
                if ledger.records.contains(where: {
                    $0.account == item.id || $0.destination == item.id || $0["link"] == item.id
                }) {
                    store.error =
                        "This entry has linked records. Keep it for history or move those records first."
                } else {
                    store.remove(item)
                    FinanceReminder.clear(item.id)
                    deleted = item
                }
            }
        }
        .sheet(item: $draft) { EntryEditor($0) }
    }

    @ViewBuilder private func summary(_ ledger: Ledger, _ all: [Entry]) -> some View {
        if book == .accounts {
            Section("Position today") {
                LabeledContent("Net worth", value: store.money(ledger.netWorth))
                LabeledContent("Assets held aside", value: store.money(ledger.moved))
                LabeledContent("Outstanding debt", value: store.money(ledger.debt))
                LabeledContent("Receivables", value: store.money(ledger.receivables))
                if let cash = ledger.balances[""], cash != 0 {
                    LabeledContent("Unassigned cash", value: store.money(cash))
                }
                Button("Transfer money", systemImage: "arrow.left.arrow.right") {
                    draft = Entry("transactions", type: "transfer")
                }
            }
        }
        if book == .budgets {
            let assigned = ledger.activeBudgets.reduce(Decimal.zero) { $0 + ledger.usage($1).limit }
            Section("Zero-based planning") {
                LabeledContent("Confirmed cycle income", value: store.money(ledger.income))
                LabeledContent("Unallocated", value: store.money(ledger.income - assigned))
                Text(
                    "Allocate until zero. This sums each current limit once. Use the same period and avoid overlapping categories for a cycle plan."
                ).font(.caption).foregroundStyle(.secondary)
                NavigationLink("Build a category split") { CategorySplit() }
                Button("Ask ELIO for a budget", systemImage: "sparkles") {
                    store.draft =
                        "Suggest category budgets based on this salary cycle. Explain your assumptions."
                    store.route = nil
                    store.tab = 2
                }
            }
        }
        if book == .bills || book == .subscriptions {
            let monthly = all.reduce(Decimal.zero) { $0 + $1.monthlyCost }
            Section("Recurring cost") {
                LabeledContent("Monthly equivalent", value: store.money(monthly))
                LabeledContent("Annual equivalent", value: store.money(monthly * 12))
                if book == .subscriptions && Set(all.map { $0.title.lowercased() }).count < all.count {
                    Label("Check repeated subscription names.", systemImage: "exclamationmark.triangle")
                }
            }
            let suggestions = ledger.repeatedExpenses()
            if !suggestions.isEmpty {
                Section("Possible repeats • review first") {
                    ForEach(suggestions) { item in
                        let evidence = ledger.recurringEvidence(for: item)
                        DisclosureGroup(item.title + " • " + item["frequency"]) {
                            Text("Last three payments in this account").font(.caption.bold())
                            ForEach(evidence.suffix(3)) { payment in
                                LabeledContent(
                                    payment.date.formatted(date: .abbreviated, time: .omitted),
                                    value: store.money(payment.amount))
                            }
                            if let previous = evidence.dropLast().last, previous.amount != item.amount {
                                LabeledContent(
                                    "Last price change", value: store.money(item.amount - previous.amount))
                            }
                            Button("Review schedule") {
                                var record = item
                                record.kind = book.rawValue
                                draft = record
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func row(_ item: Entry, _ ledger: Ledger) -> some View {
        VStack(alignment: .leading, spacing: 6) {

            HStack {
                Text(item.displayName).font(.headline)
                Spacer()
                if item.isSchedule && !["debts", "receivables"].contains(item.kind) {
                    Text(store.money(item.amount))
                }
                if book == .accounts { Text(store.money(ledger.balance(item))) }
                if book == .debts || book == .receivables { Text(store.money(ledger.outstanding(item))) }
            }
            if book == .goals {
                let saved = ledger.saved(item)
                if !store.masked {
                    ProgressView(value: min(1, max(0, saved.chartValue / max(1, item.amount.chartValue))))
                        .tint(
                            Color.pine)
                }
                Text("\(store.money(saved)) of \(store.money(item.amount))").font(.caption)
            }
            if book == .accounts {
                Text(item.type.capitalized + (item["archived"] == "true" ? " · Archived" : "")).font(.caption)
            }
            if book == .budgets {
                let limit = ledger.usage(item)
                if item.type == "reserve" {
                    Text("Reserved • " + store.money(item.amount))
                } else {
                    if !store.masked {
                        ProgressView(
                            value: min(
                                1,
                                max(0, limit.used.chartValue / max(1, (limit.limit + limit.carry).chartValue))
                            )
                        ).tint(limit.left < 0 ? .orange : Color.pine)
                    }
                    Text("\(store.money(limit.left)) left • \(item["frequency"])").font(.caption)
                }
            }
            if item.isSchedule {
                if let due = ledger.nextDue(item) {
                    HStack {
                        Text(ledger.calendar.distance(due.date, ledger.now) > 0 ? "Overdue" : "Due")
                        Text(due.date, style: .date)
                        if item["review"] == "true" { Text("· Review") }
                    }.font(.caption)
                } else {
                    Label("Paid", systemImage: "checkmark.circle").font(.caption)
                }
            }
        }.padding(.vertical, 4)
    }
}

extension Entry {
    var monthlyCost: Decimal {
        switch self["frequency"] {
        case "weekly": amount * 52 / 12
        case "biweekly": amount * 26 / 12
        case "annual": amount / 12
        case "once": 0
        case "custom": amount * 365 / max(1, number("days")) / 12
        default: amount
        }
    }
}

#Preview("Finance • new account") {
    NavigationStack { FinanceView().background(Color.black.gradient) }
        .environment(Store())
}

private struct CategorySplit: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var method = BudgetProposal.Method.history
    @State private var selected: Set<String> = []
    @State private var retain = ""
    @State private var confirmation = false
    var body: some View {
        let ledger = store.ledger
        let names = Set(
            FinanceCatalog.categories + ledger.transactions.map(\.category)
                + store.items("categories").map(\.title))
        let choices = names.filter { name in
            !name.isEmpty
                && !ledger.activeBudgets.contains {
                    $0.category.lowercased() == name.lowercased() && $0.type != "reserve"
                }
        }.sorted()
        let proposal = BudgetProposal(
            ledger: ledger, categories: Array(selected), method: method, retain: Decimal.read(retain) ?? 0)
        Form {
            Section {
                Picker("Strategy", selection: $method) {
                    ForEach(BudgetProposal.Method.allCases, id: \.self) { Text($0.rawValue) }
                }
                TextField("Leave unallocated", text: $retain).keyboardType(.decimalPad)
                LabeledContent("Room to distribute", value: store.money(proposal.distributable))
                Text(
                    "Start with safe funds after existing category limits. Each suggested cycle limit includes spending so far. The buffer stays available."
                ).font(.caption)
                Text(
                    method == .history
                        ? "Weights use net expenses over this and the last cycle. Categories without history get funds only when no spending is recorded."
                        : method == .equal
                            ? "Splits new funds equally, assigning leftover minor units to the last category."
                            : "Splits room equally and converts each limit to a percentage of confirmed cycle income. Rounds down to avoid over-allocation."
                ).font(.caption)
            }
            Section("Categories without limits") {
                ForEach(choices, id: \.self) { name in
                    Toggle(
                        name,
                        isOn: Binding(
                            get: { selected.contains(name) },
                            set: { on in
                                if on { selected.insert(name) } else { selected.remove(name) }
                            })
                    ).disabled(!selected.contains(name) && selected.count >= 20)
                }
            }
            Section("Review limits") {
                if let blocked = proposal.blocked { Text(blocked).font(.caption) }
                ForEach(proposal.entries) { entry in
                    let suffix = entry["percent"].isEmpty ? "" : " • " + entry["percent"] + "%"
                    LabeledContent(entry.title + suffix, value: store.money(ledger.usage(entry).limit))
                }
                Button("Save selected limits") { confirmation = true }
                    .disabled(
                        proposal.entries.isEmpty || (!retain.isEmpty && (Decimal.read(retain) ?? -1) < 0))
            }
        }.navigationTitle("Category split")
            .onAppear {
                if selected.isEmpty {
                    selected = Set(
                        ledger.report(ledger.interval(.cycle)).categories.map(\.key).filter {
                            choices.contains($0)
                        }.prefix(5))
                }
            }
            .confirmationDialog("Save these cycle budgets?", isPresented: $confirmation) {
                Button("Save budgets") {
                    let records = proposal.entries
                    store.saveAll(records)
                    if records.allSatisfy({ store.entries.contains($0) }) { dismiss() }
                }
            }
            .modifier(FinancialPrivacy())
    }
}
