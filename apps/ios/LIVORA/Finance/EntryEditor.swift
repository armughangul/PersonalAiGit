import PhotosUI
import SwiftUI
import UserNotifications

/// Sheets can be presented above the main privacy curtain.
struct FinancialPrivacy: ViewModifier {
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    var editing = false
    func body(content: Content) -> some View {
        Group {
            if store.locked {
                Color.black.ignoresSafeArea()
            } else if store.masked {
                ContentUnavailableView {
                    Label("Financial details hidden", systemImage: "eye.slash")
                } description: {
                    Text("Turn off privacy mode to see amounts and make changes.")
                } actions: {
                    Button("Show amounts") {
                        store.masked = false
                        store.prefer("masked", "false")
                    }
                    if editing { Button("Cancel") { dismiss() } }
                }
            } else {
                content
            }
        }.overlay { if phase != .active { Color.black.ignoresSafeArea() } }
    }
}

enum FinanceCatalog {
    static let categories = [
        "Housing", "Rent", "Groceries", "Utilities", "Fuel", "Transport", "Restaurants", "Coffee",
        "Shopping", "Entertainment", "Family", "Education", "Healthcare", "Insurance", "Subscriptions",
        "Travel",
        "Charity", "Personal Care", "Mobile", "Internet", "Gifts", "Household", "Business", "Other",
    ]
    static let wallets = ["cash", "bank", "credit", "debit", "wallet", "savings", "investment", "custom"]
    static let income = ["Freelance", "Bonus", "Commission", "Reimbursement", "Salary advance", "Other"]
    static let goals = [
        "Emergency fund", "Car", "House", "Wedding", "Vacation", "Education", "New phone", "Laptop",
        "Business investment", "Retirement", "Custom",
    ]
    static let titles = [
        "accounts": "Account", "savings-goals": "Savings goal", "debts": "Loan", "receivables": "Money lent",
        "subscriptions": "Subscription", "recurring-bills": "Bill", "budgets": "Budget",
        "investment-watchlists": "Watch item",
    ]
}

enum FinanceReminder {
    static func clear(_ id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
    static func set(_ id: String, for date: Date, calendar: Calendar, repeats: Bool = false) async throws {
        let center = UNUserNotificationCenter.current()
        guard try await center.requestAuthorization(options: [.alert, .sound]) else {
            throw CocoaError(.userCancelled)
        }
        let content = UNMutableNotificationContent()
        content.title = "LIVORA"
        content.body = "Your financial reminder is ready to review."
        content.sound = .default
        let fields: Set<Calendar.Component> =
            repeats ? [.day, .hour, .minute] : [.year, .month, .day, .hour, .minute]
        var components = calendar.dateComponents(fields, from: date)
        components.timeZone = calendar.timeZone
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: repeats)
        try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

struct EntryEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Entry
    @State private var message: String?
    @State private var confirmDuplicate = false
    @State private var next = Date.now
    @State private var end = Date.now
    @State private var attached: Data?
    @State private var photo: PhotosPickerItem?
    @State private var configured = false
    @State private var categories = FinanceCatalog.categories
    @State private var recurring = false
    @State private var scheduled = false
    @State private var accounts: [Entry] = []
    @State private var editing = false
    @FocusState private var amountFocused: Bool

    init(_ record: Entry, receiptImage: Data? = nil) {
        _attached = State(initialValue: receiptImage)
        var record = record
        if record.amount == 0 { record["amount"] = "" }
        _draft = State(initialValue: record)
    }
    private var title: String {
        FinanceCatalog.titles[draft.kind]
            ?? (draft.type == "salary" ? "Salary received" : draft.type.capitalized)
    }
    private var salary: Bool { draft.kind == "transactions" && draft.type == "salary" }
    private var goal: Bool { draft.kind == "savings-goals" }
    private var debt: Bool { ["debts", "receivables"].contains(draft.kind) }
    private var budget: Bool { draft.kind == "budgets" }
    private var watch: Bool { draft.kind == "investment-watchlists" }
    private var account: Bool { draft.kind == "accounts" }
    private var amountLabel: String {
        if account { return draft.type == "credit" ? "Balance (use − for debt)" : "Opening balance" }
        if debt { return "Principal" }
        if salary { return "Pay before adjustments" }
        if goal { return "Target" }
        if watch { return "Price threshold" }
        if budget { return draft.type == "reserve" ? "Earmarked" : "Limit" }
        return "Amount"
    }
    private var dateLabel: String {
        if goal { return "Target date" }
        if salary { return "Received" }
        if draft.isSchedule { return "First due date" }
        if budget { return "Starts" }
        return "Date"
    }

    var body: some View {
        NavigationStack {
            Form {
                if draft["imported"] == "true" {
                    Picker("Confirm direction", selection: $draft.type) {
                        ForEach(["expense", "income", "refund"], id: \.self) { Text($0.capitalized).tag($0) }
                    }
                }
                primary
                if !draft["localItems"].isEmpty
                    || ["tax", "subtotal", "discount"].contains(where: { !draft[$0].isEmpty })
                {
                    Section("Receipt details") {
                        decimalField("Subtotal", key: "subtotal")
                        decimalField("Tax", key: "tax")
                        decimalField("Discount", key: "discount")
                        TextField(
                            "Items and quantities · device only", text: field("localItems"), axis: .vertical)
                        Text("Confirm the final amount above. Details do not create separate expenses.").font(
                            .caption)
                    }
                }
                if salary { salaryOptions }
                if draft.kind == "transactions" { transactionOptions }
                if draft.isSchedule { scheduleOptions }
                if goal { goalOptions }
                if budget { budgetOptions }
                if watch { watchOptions }
                if goal || draft.type == "expense" { attachment }
                Section {
                    TextField("Notes", text: $draft.notes, axis: .vertical).lineLimit(2...5)
                    if account {
                        Toggle("Archived", isOn: flag("archived"))
                        Text("Archived balances remain in your totals and history.").font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .environment(\.timeZone, store.calendar.timeZone)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.bold() }
            }
            .onAppear { configure() }
            .alert(
                "Check this entry",
                isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })
            ) {
                Button("OK") {}
            } message: {
                Text(message ?? "")
            }
            .confirmationDialog(
                "A similar entry exists for this day.", isPresented: $confirmDuplicate,
                titleVisibility: .visible
            ) {
                Button("Save separate entry") { save(confirmed: true) }
            }
        }.modifier(FinancialPrivacy(editing: true))
    }

    @ViewBuilder private var primary: some View {
        Section {
            if account { selection("Account type", key: "type", options: FinanceCatalog.wallets) }
            if budget { selection("Allocation", key: "type", options: ["flexible", "fixed", "reserve"]) }
            if !budget || draft["strategy"] != "percentage" || draft.type == "reserve" {
                HStack {
                    Text(store.currency).font(.caption.bold()).foregroundStyle(.secondary)
                    TextField(amountLabel, text: field("amount")).keyboardType(
                        account || draft.type == "adjustment" ? .numbersAndPunctuation : .decimalPad
                    )
                    .font(.title2.weight(.semibold)).focused($amountFocused).accessibilityLabel(amountLabel)
                }
                if salary || account || debt || goal {
                    Text(amountLabel).font(.caption).foregroundStyle(.secondary)
                }
            }
            TextField(
                draft.type == "expense" ? "Merchant (optional)" : debt ? "Person or lender" : "Name",
                text: $draft.title)
            if !watch && !account {
                if draft.kind == "transactions" {
                    if !draft.currency.isEmpty && draft.currency != store.currency {
                        Text(
                            "This entry uses \(draft.currency). Switch to that currency in your profile before recording it."
                        ).foregroundStyle(.orange)
                    }
                    DatePicker(dateLabel, selection: $draft.date, in: ...Date.now)
                } else {
                    DatePicker(dateLabel, selection: $draft.date, displayedComponents: .date)
                }
                if !budget {
                    accountPicker(
                        goal ? "Linked account" : "Account", key: "account",
                        blank: goal ? "Virtual reserve" : "Unassigned cash")
                }
            }
        }
    }

    @ViewBuilder private var salaryOptions: some View {
        Section("Pay cycle") {
            Toggle("Part of the current cycle", isOn: flag("partial"))
            if draft["partial"] != "true" {
                frequency(["monthly", "weekly", "biweekly", "custom", "irregular"])
                if draft["frequency"] != "irregular" {
                    DatePicker("Next expected pay", selection: $next, displayedComponents: .date)
                    Toggle("Remind me to confirm", isOn: flag("remind"))
                }
            }
            Toggle("Already in opening balance", isOn: flag("included"))
            decimalField("Deductions", key: "deduction")
            decimalField("Additional income", key: "bonus")
            LabeledContent("Net deposit", value: store.money(draft.netPay))
            Text(
                "Only actual deposits start a cycle. Use the partial option for a top-up. Pay already in the opening balance counts towards income only."
            ).font(.caption).foregroundStyle(.secondary)
        }
        .onChange(of: draft.date) { advance() }
        .onChange(of: draft["frequency"]) { advance() }
        .onChange(of: draft["days"]) { advance() }
    }

    @ViewBuilder private var transactionOptions: some View {
        if draft.type == "transfer" {
            Section {
                accountPicker("Destination", key: "destination", blank: "Unassigned cash")
                Text(
                    "Transfer to a credit card to settle its balance. Transfers do not change income or spending."
                ).font(.caption).foregroundStyle(.secondary)
            }
        }
        if ["expense", "refund"].contains(draft.type) {
            Section {
                category
                TextField("Subcategory", text: field("subcategory"))
                TextField("Tags separated by commas", text: field("tags"))
                Toggle("Fixed expense", isOn: flag("fixed"))
                if draft.type == "expense" && draft["link"].isEmpty && !editing {
                    Toggle("Schedule future payments", isOn: $recurring)
                    if recurring { frequency(["monthly", "weekly", "biweekly", "annual", "custom"]) }
                }
            }
        }
        if draft.type == "income" { selection("Source", key: "category", options: FinanceCatalog.income) }
        if ["collection", "repayment"].contains(draft.type) {
            Section {
                decimalField("Interest included", key: "interest")
                LabeledContent("Changes principal by", value: store.money(draft.principal))
            }
        }
        if salary || draft.type == "income" {
            TextField("Deposit reference (optional)", text: field("reference"))
        }
    }

    @ViewBuilder private var scheduleOptions: some View {
        Section("Schedule") {
            if debt {
                if draft.kind == "debts" {
                    selection(
                        "Financing", key: "type",
                        options: ["Personal loan", "Car", "Mortgage", "Borrowed", "Other"])
                }
                selection(
                    "Repayment plan", key: "payPlan",
                    options: ["manual", "fixed payment", "equal principal", "flat finance charge"])
                if draft["payPlan"] == "manual" {
                    decimalField("Installment", key: "installment")
                } else {
                    TextField("Months, 1–600", text: field("term")).keyboardType(.numberPad)
                    decimalField("Annual rate %", key: "apr")
                    if let plan = Amortization(draft, calendar: store.calendar), let first = plan.rows.first {
                        LabeledContent("First monthly payment", value: store.money(first.total))
                        LabeledContent("Total projected interest", value: store.money(plan.interest))
                    }
                    Text(
                        "Monthly, fixed nominal rate. Flat charges use original principal. Other plans use the outstanding balance. Check the lender’s statement for fees, timing and rounding."
                    ).font(.caption)
                }
                if !editing {
                    Toggle(
                        draft.kind == "debts" ? "Add loan proceeds to account" : "Deduct loan from account",
                        isOn: flag("originate"))
                    Text(
                        "Leave off for a balance already accounted for. Track card balances in a credit card account."
                    ).font(.caption).foregroundStyle(.secondary)
                }
            } else {
                category
            }
            if !debt || draft["payPlan"] == "manual" {
                frequency(["once", "monthly", "weekly", "biweekly", "annual", "custom"])
            }
            Toggle("Remind me on the due day", isOn: flag("remind"))
            if draft.kind == "subscriptions" { Toggle("Flag for review", isOn: flag("review")) }
        }
    }
    @ViewBuilder private var goalOptions: some View {
        Section("Plan") {
            selection("Goal", key: "category", options: FinanceCatalog.goals)
            selection("Priority", key: "priority", options: ["low", "medium", "high"])
            decimalField("Already saved", key: "saved")
            decimalField("Monthly contribution", key: "monthly")
            Toggle("Monthly reminder", isOn: flag("remind"))
            if draft["remind"] == "true" { DatePicker("Reminder day and time", selection: $next) }
            Text(
                "Savings and investment accounts already sit outside your spending balance. Goals linked to them use transfers. Other goals reserve money virtually."
            ).font(.caption).foregroundStyle(.secondary)
        }
    }
    @ViewBuilder private var budgetOptions: some View {
        Section {
            if draft.type != "reserve" {
                category
                selection("Method", key: "strategy", options: ["amount", "percentage", "zero-based"])
                if draft["strategy"] == "percentage" { decimalField("Income share (%)", key: "percent") }
                Toggle("Carry unspent funds forward", isOn: flag("rollover"))
                frequency(["cycle", "monthly", "weekly", "daily", "custom", "once"])
            }
            Toggle("End date", isOn: $scheduled)
            if scheduled { DatePicker("Last day", selection: $end, displayedComponents: .date) }
            Text(
                draft.type == "reserve"
                    ? "Only reserve cash still held in spending accounts."
                    : "Category limits guide spending. Only reserve allocations reduce safe-to-spend funds."
            ).font(.caption).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var watchOptions: some View {
        Section {
            TextField("Symbol or category", text: $draft.category)
            selection("Alert when", key: "type", options: ["above", "below"])
            Text(
                "Leave the threshold blank for a watch-only item. Alerts appear when a new observation is entered on this device."
            ).font(.caption).foregroundStyle(.secondary)
        }
    }
    @ViewBuilder private var attachment: some View {
        let photoLabel = goal ? "Reference photo" : "Receipt photo"
        Section {
            if let attached, let image = UIImage(data: attached) {
                Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 180)
                Button("Detach photo", role: .destructive) {
                    self.attached = nil
                    draft["receipt"] = ""
                    photo = nil
                }
            }
            PhotosPicker(selection: $photo, matching: .images) {
                Label(photoLabel, systemImage: "photo")
            }.onChange(of: photo) {
                Task {
                    guard let photo else { return }
                    guard let data = try? await photo.loadTransferable(type: Data.self),
                        let image = UIImage(data: data),
                        let preview = await image.byPreparingThumbnail(
                            ofSize: CGSize(width: 1800, height: 1800)),
                        let jpeg = preview.jpegData(compressionQuality: 0.9)
                    else {
                        message = "Couldn’t open this photo."
                        return
                    }
                    attached = jpeg
                }
            }
        } footer: {
            Text("Photos stay on this device.")
        }
    }

    private var category: some View {
        HStack {
            TextField("Category", text: $draft.category)
            Menu("Choose") {
                ForEach(categories, id: \.self) { name in Button(name) { draft.category = name } }
            }
        }
    }
    private func accountPicker(_ label: String, key: String, blank: String) -> some View {
        Picker(label, selection: field(key)) {
            Text(blank).tag("")
            ForEach(accounts.filter { $0["archived"] != "true" || $0.id == draft[key] }) { account in
                Text(account.displayName).tag(account.id)
            }
        }
    }
    private func frequency(_ options: [String]) -> some View {
        Group {
            selection("Repeat", key: "frequency", options: options)
            if draft["frequency"] == "custom" {
                TextField("Every how many days?", text: field("days")).keyboardType(.numberPad)
            }
        }
    }
    private func selection(_ label: String, key: String, options: [String]) -> some View {
        Picker(label, selection: field(key)) {
            ForEach(options, id: \.self) { value in Text(value.capitalized).tag(value) }
            if !options.contains(draft[key]) {
                Text(draft[key].isEmpty ? "Choose" : draft[key]).tag(draft[key])
            }
        }
    }
    private func decimalField(_ label: String, key: String) -> some View {
        HStack {
            Text(label)
            TextField("0", text: field(key)).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
        }
    }
    private func field(_ key: String) -> Binding<String> {
        Binding(get: { draft[key] }, set: { draft[key] = $0 })
    }
    private func flag(_ key: String) -> Binding<Bool> {
        Binding(get: { draft[key] == "true" }, set: { draft[key] = $0 ? "true" : "" })
    }
    private func advance() {
        if salary && draft["frequency"] == "monthly" && store.profile["frequency"] == "monthly" {
            next =
                store.profile.expectedPay(after: draft.date, calendar: store.calendar, includeToday: false)
                ?? draft.date
        } else {
            next = draft.occurrence(1, calendar: store.calendar) ?? draft.date
        }
    }
    private func configure() {
        guard !configured else { return }
        configured = true
        let ledger = store.ledger
        editing = store.entries.contains { $0.id == draft.id }
        accounts = ledger.accounts
        categories = Set(
            FinanceCatalog.categories + store.items("categories").map(\.title)
                + ledger.transactions.map(\.category).filter { !$0.isEmpty }
        )
        .sorted()
        if draft.type.isEmpty {
            draft.type =
                account ? "bank" : budget ? "flexible" : watch ? "above" : debt ? "Personal loan" : ""
        }
        if draft.category.isEmpty && (draft.type == "expense" || draft.type == "refund") {
            draft.category = "Other"
        }
        if debt && draft["payPlan"].isEmpty { draft["payPlan"] = "manual" }
        if goal && draft["priority"].isEmpty { draft["priority"] = "medium" }
        if draft["frequency"].isEmpty && (salary || budget || draft.isSchedule || draft.type == "expense") {
            draft["frequency"] =
                salary && !store.profile["frequency"].isEmpty
                ? store.profile["frequency"] : budget ? "cycle" : debt ? "once" : "monthly"
        }
        if draft["days"].isEmpty && salary { draft["days"] = store.profile["days"] }
        if draft["strategy"].isEmpty && budget { draft["strategy"] = "amount" }
        if !editing && draft.account.isEmpty && !goal && !account && !watch && !budget {
            draft.account =
                accounts.first { $0["archived"] != "true" && !$0.isProtected && $0.type != "credit" }?.id
                ?? ""
        }
        advance()
        if let preset = draft.instant("next") { next = preset }
        if let preset = draft.instant("end") {
            scheduled = true
            end = store.calendar.day(-1, from: preset)
        }
        if !draft["receipt"].isEmpty && draft["receipt"] == (draft["receipt"] as NSString).lastPathComponent {
            attached = try? Data(contentsOf: store.directory.appending(path: draft["receipt"]))
        }
        if !editing && draft["amount"].isEmpty {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                if !Task.isCancelled && draft["amount"].isEmpty { amountFocused = true }
            }
        }
    }

    private func save(confirmed: Bool = false) {
        var entry = draft
        let ledger = store.ledger
        guard !store.locked, !store.masked, store.signedIn else { return }
        guard entry.currency.isEmpty || entry.currency == store.currency else {
            message =
                "This entry is in \(entry.currency). Switch currencies before saving. Currency conversion is unavailable."
            return
        }
        let availableIDs = Set(ledger.accounts.map(\.id))
        guard [entry.account, entry.destination].allSatisfy({ $0.isEmpty || availableIDs.contains($0) })
        else {
            message = "Choose an account in \(store.currency)."
            return
        }
        entry.currency = store.currency
        let percentage = budget && entry.type != "reserve" && entry["strategy"] == "percentage"
        if percentage { entry["amount"] = "0" } else { entry["percent"] = "" }
        if (watch || account) && entry["amount"].isEmpty { entry["amount"] = "0" }
        for key in [
            "amount", "deduction", "bonus", "interest", "saved", "monthly", "installment", "percent", "tax",
            "subtotal", "discount",
        ]
        where !entry[key].isEmpty {
            guard let number = Decimal.read(entry[key]), number.quantized(ledger.precision) == number,
                number >= 0 || (key == "amount" && (account || entry.type == "adjustment"))
            else {
                message = "Use a valid number with up to \(ledger.precision) decimal places for \(key)."
                return
            }
            entry[key] = number.description
        }
        if debt && entry["payPlan"] != "manual" {
            guard let apr = Decimal.read(entry["apr"].isEmpty ? "0" : entry["apr"]), (0...100).contains(apr)
            else {
                message = "Enter a nominal annual rate from 0 to 100%."
                return
            }
            entry["apr"] = apr.description
            entry["frequency"] = "monthly"
            guard let plan = Amortization(entry, calendar: store.calendar), let first = plan.rows.first else {
                message = "Enter a positive principal and a term from 1 to 600 months."
                return
            }
            entry["installment"] = first.total.description
            if editing, let old = ledger.records.first(where: { $0.id == entry.id }),
                !ledger.linked(entry).filter({ ["repayment", "collection"].contains($0.type) }).isEmpty,
                old.date != entry.date || old.amount != entry.amount || old["payPlan"] != entry["payPlan"]
                    || old["term"] != entry["term"] || old["apr"] != entry["apr"]
            {
                message =
                    "This schedule has recorded payments. Keep its original contract terms to preserve them."
                return
            }
        }
        if !watch && !account && entry.amount == 0 && !percentage {
            message = "Enter the amount first."
            return
        }
        if entry["frequency"] == "custom" && !(1...3660).contains(Int(entry["days"]) ?? 0) {
            message = "Choose a frequency from 1 to 3,660 days."
            return
        }
        if salary {
            entry["payDayKey"] = store.calendar.payDayKey(entry.date)
            entry["reference"] = entry["reference"].trimmingCharacters(in: .whitespacesAndNewlines)
            guard entry.netPay > 0 else {
                message = "Net pay must be positive."
                return
            }
            if entry["partial"] != "true" && entry["frequency"] != "irregular" {
                guard store.calendar.distance(entry.date, next) > 0 else {
                    message = "Choose a later expected pay date."
                    return
                }
                entry["next"] = String(next.timeIntervalSince1970)
            } else {
                entry["next"] = ""
                entry["remind"] = ""
            }
        }
        if entry.type == "transfer" && entry.account == entry.destination {
            message = "Choose two different accounts."
            return
        }
        if entry.type == "transfer" && !entry["link"].isEmpty,
            let goal = ledger.items("savings-goals").first(where: { $0.id == entry["link"] }),
            entry.destination != goal.account
        {
            message = "Choose the destination linked to this goal."
            return
        }
        if debt && entry["payPlan"] == "manual" {
            entry["term"] = ""
            entry["apr"] = ""
        }
        if debt && editing {
            let payments = ledger.linked(entry).filter { ["repayment", "collection"].contains($0.type) }
            if payments.reduce(0, { $0 + $1.principal }) > entry.amount {
                message = "Principal cannot be lower than payments already made."
                return
            }
        }
        if entry.type == "expense" && !entry["link"].isEmpty && entry["billed"].isEmpty,
            let schedule = ledger.records.first(where: { $0.id == entry["link"] })
        {
            entry["billed"] = schedule.amount.description
        }
        if entry.kind == "transactions" && entry.date > Date.now {
            message = "Only record confirmed payments."
            return
        }
        if entry.kind == "transactions", ledger.duplicate(entry) != nil {
            if salary {
                message =
                    "This salary appears to be recorded. Edit it or enter a unique deposit reference for a separate deposit."
                return
            }
            if !confirmed && !salary {
                confirmDuplicate = true
                return
            }
        }
        if entry.type == "collection" || entry.type == "repayment" {
            let without = Ledger(
                store.entries.filter { $0.id != entry.id }, calendar: store.calendar, currency: store.currency
            )
            guard let parent = without.records.first(where: { $0.id == entry["link"] }), entry.principal >= 0,
                entry.principal <= without.outstanding(parent)
            else {
                message = "Check the principal and interest against the outstanding loan."
                return
            }
        }
        if budget {
            if percentage && !(1...100).contains(entry.number("percent")) {
                message = "Set a percentage from 1 to 100."
                return
            }
            if scheduled && end < store.calendar.startOfDay(for: entry.date) {
                message = "Choose an end date after the start."
                return
            }
            entry["end"] = scheduled ? String(store.calendar.day(1, from: end).timeIntervalSince1970) : ""
            entry.date = store.calendar.startOfDay(for: entry.date)
            if entry.title.isEmpty { entry.title = entry.category }
        }
        if goal && entry["remind"] == "true" { entry["next"] = String(next.timeIntervalSince1970) }
        entry.title = entry.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if entry.title.isEmpty && entry.kind != "transactions" {
            message = "Give this item a name."
            return
        }
        guard entry["reference"].utf16.count <= 256, entry.category.utf16.count <= 400 else {
            message = "Keep deposit references within 256 characters and categories within 400."
            return
        }
        guard entry.title.utf16.count <= 400, entry.data.values.allSatisfy({ $0.utf16.count <= 4096 }) else {
            message = "Keep names under 400 characters and other fields under 4,096."
            return
        }
        if let attached {
            let file = entry.id + ".jpg"
            guard UUID(uuidString: entry.id) != nil else {
                message = "Invalid photo identifier."
                return
            }
            do {
                try attached.write(
                    to: store.directory.appending(path: file), options: [.atomic, .completeFileProtection])
                entry["receipt"] = file
            } catch {
                message = error.localizedDescription
                return
            }
        }
        var changes = [entry]
        if recurring, let due = entry.occurrence(1, calendar: store.calendar) {
            changes.append(
                Entry(
                    "recurring-bills", title: entry.displayName, amount: entry.amount, date: due,
                    category: entry.category, account: entry.account, currency: store.currency,
                    extra: ["frequency": entry["frequency"], "days": entry["days"]]))
        }
        if !editing && debt && entry["originate"] == "true" {
            changes.append(
                Entry(
                    "transactions", title: entry.title, amount: entry.amount,
                    type: entry.kind == "debts" ? "borrow" : "lend", account: entry.account,
                    currency: store.currency, extra: ["link": entry.id]))
        }
        store.saveAll(changes)
        guard store.entries.contains(entry) else {
            message = store.error ?? "Couldn’t save your changes."
            return
        }
        let current = store.ledger
        if let parent = current.items("savings-goals").first(where: { $0.id == entry["link"] }),
            current.saved(parent) >= parent.amount && ledger.saved(parent) < parent.amount
        {
            store.feedback(.goal)
            store.toast = "Goal reached • " + parent.title
        } else {
            store.feedback(salary ? .salary : entry.type == "expense" ? .expense : .tap)
        }
        if entry.isSchedule || salary || goal { updateReminder(entry, ledger: current) }
        if let parent = current.records.first(where: { $0.id == entry["link"] && $0.isSchedule }) {
            updateReminder(parent, ledger: current)
        }
        dismiss()
    }

    private func updateReminder(_ entry: Entry, ledger: Ledger) {
        FinanceReminder.clear(entry.id)
        guard entry["remind"] == "true" && !store.demo else { return }
        let monthly = entry.kind == "savings-goals"
        let scheduled = entry.isSchedule ? ledger.nextDue(entry)?.date : entry.instant("next")
        guard let due = scheduled else { return }
        let date = monthly ? due : store.calendar.date(bySettingHour: 9, minute: 0, second: 0, of: due) ?? due
        guard date > .now || monthly else { return }
        Task {
            do {
                try await FinanceReminder.set(entry.id, for: date, calendar: store.calendar, repeats: monthly)
            } catch { store.toast = "Saved. Enable notifications to receive reminders." }
        }
    }
}
