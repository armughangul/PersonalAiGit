import StoreKit
import SwiftUI
import UserNotifications

struct AISettings: View {
    @Environment(Store.self) var store
    @State var memory = ""
    @State var editing: Entry?
    @State var clear = false
    var body: some View {
        Form {
            Section("Processing") {
                if store.demo {
                    Text("Cloud AI is disabled in demo.")
                } else {
                    Toggle("Allow cloud AI", isOn: store.flag("cloud"))
                    Text(
                        "After local rules, questions may be sent through LIVORA to Google Gemini. Don’t enter health information or secrets."
                    ).font(.caption)
                    if store.preference("cloud") == "true" {
                        Toggle("Include financial summary", isOn: store.flag("summary"))
                        Toggle("Use last five synced memories", isOn: store.flag("useMemory"))
                    }
                }
            }
            Section("History") {
                Toggle(
                    "Keep conversations",
                    isOn: Binding(
                        get: { store.preference("chat") != "off" },
                        set: { store.prefer("chat", $0 ? "on" : "off") }))
                if !store.demo && store.preference("chat") != "off" {
                    Toggle("Sync new conversations", isOn: store.flag("syncChat"))
                }
                Button("Clear all conversations", role: .destructive) { clear = true }
            }
            Section("Memory") {
                if !store.demo { Toggle("Sync new memories", isOn: store.flag("syncMemory")) }
                TextField("What should ELIO remember?", text: $memory, axis: .vertical)
                Button(editing == nil ? "Remember" : "Update") {
                    var value = editing ?? Entry("ai-memories")
                    value.notes = memory
                    if store.preference("syncMemory") == "true" { value["consent"] = "true" }
                    store.save(value)
                    memory = ""
                    editing = nil
                }.disabled(memory.isEmpty || memory.count > 240)
                ForEach(store.items("ai-memories")) { entry in
                    Button {
                        editing = entry
                        memory = entry.notes
                    } label: {
                        VStack(alignment: .leading) {
                            Text(entry.notes)
                            Text(entry["consent"] == "true" ? "Sync enabled" : "Only on this device").font(
                                .caption)
                        }
                    }.swipeActions { Button("Forget", role: .destructive) { store.remove(entry) } }
                }
                Button("Forget all memories", role: .destructive) {
                    store.items("ai-memories").forEach { store.remove($0) }
                }
            }
            Text(
                "Disabling sync affects new records. Delete an existing record and sync to remove it from your account."
            )
        }.navigationTitle("ELIO")
            .confirmationDialog("Erase saved conversations?", isPresented: $clear) {
                Button("Erase", role: .destructive) { store.items("ai-messages").forEach { store.remove($0) } }
            }
    }
}
struct BriefingSettings: View {
    @Environment(Store.self) var store
    @State var time = Date.now
    @State var evening = Date.now
    @State var failure = ""
    var body: some View {
        Form {
            Section("On this device") {
                briefing("Morning", selection: $time)
                briefing("Evening", selection: $evening)
                Text(
                    "Notifications invite you to open ELIO. Briefings are calculated on demand. Delivery time depends on iOS."
                ).font(.footnote)
            }
            NavigationLink("Planner & wellness reminders") { LifeNotificationSettings() }
            Section("Preview") {
                ForEach(["Morning", "Evening"], id: \.self) { name in
                    DisclosureGroup(name) {
                        Text(store.masked ? "Hidden in privacy mode" : store.briefing(evening: name == "Evening"))
                    }
                }
            }
            Button("Create a reminder") { store.route = .life(Entry("reminders")) }
            if !failure.isEmpty { Text(failure) }
        }.navigationTitle("Briefings")
            .onAppear {
                time = initial("Morning", 8)
                evening = initial("Evening", 20)
            }
    }
    func initial(_ name: String, _ hour: Int) -> Date {
        if let stamp = Double(store.preference(name)) { return Date(timeIntervalSince1970: stamp) }
        return store.calendar.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
    }
    func briefing(_ name: String, selection: Binding<Date>) -> some View {
        VStack(alignment: .leading) {
            DatePicker(name, selection: selection, displayedComponents: .hourAndMinute)
            HStack {
                Button("Schedule") { Task { await schedule(name, selection.wrappedValue) } }.buttonStyle(
                    .bordered)
                if !store.preference(name).isEmpty {
                    Button("Disable") {
                        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [
                            name
                        ])
                        store.prefer(name, "")
                    }.buttonStyle(.bordered)
                }
            }
        }
    }
    func schedule(_ name: String, _ time: Date) async {
        let center = UNUserNotificationCenter.current()
        do {
            guard try await center.requestAuthorization(options: [.alert]) else {
                throw Failure("Enable notifications in Settings.")
            }
            let content = UNMutableNotificationContent()
            content.title = "LIVORA"
            content.body = "Your \(name.lowercased()) briefing is ready."
            content.userInfo = ["route": name.lowercased()]
            var components = store.calendar.dateComponents([.hour, .minute], from: time)
            components.timeZone = store.calendar.timeZone
            try await center.add(
                UNNotificationRequest(
                    identifier: name, content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: true)))
            store.prefer(name, String(time.timeIntervalSince1970))
            store.toast = "Scheduled"
        } catch { failure = error.localizedDescription }
    }
}

@MainActor @Observable final class Entitlements {
    var products = [Product]()
    var active = Set<String>()
    var state = "Checking availability…"
    var billing = [String: String]()
    var busy = false
    var ids: [String] { Bundle.main.object(forInfoDictionaryKey: "SubscriptionProducts") as? [String] ?? [] }
    func refresh() async {
        var valid = Set<String>()
        for await result in Transaction.currentEntitlements {
            if case .verified(let item) = result, item.revocationDate == nil, !item.isUpgraded,
                ids.contains(item.productID)
            {
                valid.insert(item.productID)
            }
        }
        var details = [String: String]()
        for product in products {
            guard let statuses = try? await product.subscription?.status else { continue }
            var verifiedAccess: Bool?
            for status in statuses {
                guard case .verified(let item) = status.transaction, item.productID == product.id,
                    case .verified(let renewal) = status.renewalInfo
                else { continue }
                if status.state == .subscribed || status.state == .inGracePeriod {
                    if !item.isUpgraded && item.revocationDate == nil { verifiedAccess = true }
                } else if verifiedAccess == nil {
                    verifiedAccess = false
                }
                let date = item.expirationDate?.formatted(date: .abbreviated, time: .omitted) ?? "—"
                switch status.state {
                case .subscribed: details[product.id] = (renewal.willAutoRenew ? "Renews " : "Expires ") + date
                case .inGracePeriod:
                    details[product.id] =
                        "Grace period through "
                        + (renewal.gracePeriodExpirationDate?.formatted(date: .abbreviated, time: .omitted) ?? "—")
                case .inBillingRetryPeriod: details[product.id] = "Billing retry in progress"
                case .expired: details[product.id] = "Expired " + date
                case .revoked: details[product.id] = "Revoked"
                default: break
                }
            }
            if verifiedAccess == false { valid.remove(product.id) }
            if verifiedAccess == true { valid.insert(product.id) }
        }
        billing = details
        active = valid
    }
    func observe() async {
        do {
            products = try await Product.products(for: ids)
            state = products.isEmpty ? "Products are unavailable in this storefront." : ""
        } catch { state = error.localizedDescription }
        await refresh()
        for await result in Transaction.updates {
            guard case .verified(let item) = result, ids.contains(item.productID) else { continue }
            await refresh()
            await item.finish()
        }
    }
    func buy(_ product: Product?) async {
        busy = true
        defer { busy = false }
        do {
            if let product {
                switch try await product.purchase() {
                case .success(.verified(let t)):
                    await refresh()
                    await t.finish()
                    state = "Membership updated."
                case .success(.unverified): state = "Unable to verify this purchase."
                case .pending: state = "Awaiting approval."
                case .userCancelled: state = "Purchase canceled."
                @unknown default: state = "Purchase unavailable."
                }
            } else {
                try await AppStore.sync()
                await refresh()
                state = "Purchases checked."
            }
        } catch { state = error.localizedDescription }
    }
}
struct Membership: View {
    @State var model = Entitlements()
    var body: some View {
        List {
            #if DEBUG
                Text("Development access · all features enabled")
            #endif
            Text(model.active.isEmpty ? "Free" : model.active.sorted().joined(separator: ", "))
            Text("Family membership never shares personal records.")
            ForEach(model.products, id: \.id) { product in
                if let status = model.billing[product.id] { Text(status).font(.caption) }
                Button("\(product.displayName) · \(product.displayPrice)") { Task { await model.buy(product) } }
                    .disabled(model.active.contains(product.id))
            }
            if !model.state.isEmpty { Text(model.state) }
            Button("Restore purchases") { Task { await model.buy(nil) } }
        }.disabled(model.busy).navigationTitle("Membership").task { await model.observe() }
    }
}
