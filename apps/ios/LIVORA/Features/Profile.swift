import LocalAuthentication
import SwiftUI

struct ProfileSetup: View {
    @Environment(Store.self) var store
    @Environment(\.dismiss) var dismiss
    @State var entry = Entry("profiles")
    @State var page = 0
    @State var opening = ""
    @State var savings = ""
    @State var wellness = ""
    @State var lock = false
    @State var feedback = ""
    let titles = ["Your region", "Your pay cycle", "Starting point", "What matters to you"]
    func field(_ key: String) -> Binding<String> { Binding(get: { entry[key] }, set: { entry[key] = $0 }) }
    var body: some View {
        NavigationStack {
            Form {
                ProgressView(value: Double(page + 1), total: 4)
                switch page {
                case 0:
                    Section("About you") {
                        TextField("Preferred name", text: $entry.title)
                        Picker("Country", selection: field("country")) {
                            ForEach(Locale.Region.isoRegions.map(\.identifier).sorted(), id: \.self) { code in
                                Text(Locale.current.localizedString(forRegionCode: code) ?? code).tag(code)
                            }
                        }
                        Picker("Currency", selection: $entry.currency) {
                            ForEach(Locale.Currency.isoCurrencies.map(\.identifier).sorted(), id: \.self) {
                                Text($0)
                            }
                        }
                        Picker("Time zone", selection: field("timezone")) {
                            ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { Text($0) }
                        }
                        Picker("ELIO", selection: field("language")) {
                            Text("English").tag("English")
                            Text("Roman Urdu").tag("Roman Urdu")
                        }
                        TextField("Age range (optional)", text: field("ageRange"))
                        Picker("Units", selection: field("units")) {
                            Text("Metric").tag("")
                            Text("Imperial").tag("imperial")
                        }
                    }
                    Text(
                        "Balances are separate for each currency. Changing currency does not convert amounts. Dates use your time zone."
                    ).font(.footnote)
                case 1:
                    Section("Estimates only · no deposits") {
                        TextField("Employment type", text: field("employment"))
                        TextField("Monthly income", text: field("income")).keyboardType(.decimalPad)
                        Picker("Frequency", selection: field("frequency")) {
                            ForEach(["monthly", "weekly", "biweekly", "custom", "irregular"], id: \.self) {
                                Text($0.capitalized).tag($0)
                            }
                        }
                        if entry["frequency"] == "custom" {
                            TextField("Days per cycle", text: field("days")).keyboardType(.numberPad)
                        }
                        if entry["frequency"] == "monthly" {
                            TextField("Payday (1–31)", text: field("payday")).keyboardType(.numberPad)
                        }
                        Toggle(
                            "Last payday known",
                            isOn: Binding(
                                get: { !entry["last"].isEmpty },
                                set: { entry["last"] = $0 ? String(Date.now.timeIntervalSince1970) : "" }))
                        if !entry["last"].isEmpty {
                            DatePicker(
                                "Last received",
                                selection: Binding(
                                    get: { entry.instant("last") ?? .now },
                                    set: { entry["last"] = String($0.timeIntervalSince1970) }), in: ...Date.now,
                                displayedComponents: .date)
                        }
                        TextField("Monthly savings target", text: field("target")).keyboardType(.decimalPad)
                        TextField("Fixed expenses", text: field("fixedEstimate")).keyboardType(.decimalPad)
                    }
                    Text("We use these preferences for planning. Confirm each deposit in Finance.").font(
                        .footnote)
                case 2:
                    if store.ledger.accounts.isEmpty {
                        Section("Opening balances") {
                            TextField("Available cash", text: $opening).keyboardType(.decimalPad)
                            TextField("Separate savings", text: $savings).keyboardType(.decimalPad)
                            Text(
                                "Include money already received once. Don’t log the same salary as a new deposit."
                            ).font(.footnote)
                        }
                    }
                    Section("Optional planning context") {
                        TextField("Dependents", text: field("dependents")).keyboardType(.numberPad)
                        TextField("Outstanding loans", text: field("loans")).keyboardType(.decimalPad)
                        TextField("Installments", text: field("payments")).keyboardType(.decimalPad)
                        Text(
                            "These estimates describe your situation. Add actual debt schedules in Finance for the spending calculation."
                        ).font(.footnote)
                    }
                default:
                    Section("Optional personal preferences") {
                        TextField("Priorities", text: field("priorities"))
                        TextField("Risk preference", text: field("risk"))
                        Toggle(
                            "Prefer Shariah-compliant research",
                            isOn: Binding(
                                get: { entry["shariah"] == "true" }, set: { entry["shariah"] = String($0) }))
                        TextField("Daily routine", text: field("routine"))
                        TextField("Wellness goals · this device only", text: $wellness)
                        TextField("ELIO communication style", text: field("style"))
                    }
                    if store.lockTimeout < 0 { Toggle("Protect with Face ID or passcode", isOn: $lock) }
                }
                if !feedback.isEmpty { Text(feedback).foregroundStyle(.red) }
                Button(page == 3 ? "Save profile" : "Continue") {
                    if page < 3 { page += 1 } else { Task { await finish() } }
                }.bold()
                if page > 0 { Button("Previous") { page -= 1 } }
                if page < 3 { Button("Save and skip remaining questions") { Task { await finish() } } }
            }.navigationTitle(titles[page]).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
                .onAppear {
                    entry = store.profile
                    wellness = Life.settings(store)["wellnessGoal"]
                }
        }
    }
    func finish() async {
        let values = [
            opening, savings, entry["income"], entry["target"], entry["fixedEstimate"], entry["loans"],
            entry["payments"],
        ]
        guard !entry.title.trimmingCharacters(in: .whitespaces).isEmpty,
            values.allSatisfy({ $0.isEmpty || (Decimal.read($0) ?? -1) >= 0 }),
            entry["frequency"] != "monthly" || (1...31).contains(Int(entry["payday"]) ?? 0),
            entry["frequency"] != "custom" || (1...3660).contains(Int(entry["days"]) ?? 0)
        else {
            feedback = "Check name, amounts and pay cycle. Use nonnegative numbers."
            return
        }
        if lock {
            guard
                (try? await LAContext().evaluatePolicy(
                    .deviceOwnerAuthentication, localizedReason: "Enable LIVORA lock")) == true
            else {
                feedback = "Device authentication unavailable."
                return
            }
            store.prefer("lock", "0")
        }
        for key in ["income", "target", "fixedEstimate", "loans", "payments"] {
            if let n = Decimal.read(entry[key]) { entry[key] = n.description }
        }
        var rows = [entry]
        if store.ledger.accounts.isEmpty {
            rows.append(
                Entry(
                    "accounts", title: "Everyday", amount: Decimal.read(opening) ?? 0, type: "cash",
                    currency: entry.currency))
            if let amount = Decimal.read(savings) {
                rows.append(
                    Entry("accounts", title: "Savings", amount: amount, type: "savings", currency: entry.currency)
                )
            }
        }
        store.saveAll(rows)
        Life.set("wellnessGoal", wellness, in: store)
        dismiss()
    }
}
