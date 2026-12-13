import Foundation
import SwiftUI
import UserNotifications

@MainActor
enum LifeAlerts {
    private static let center = UNUserNotificationCenter.current()
    private static let prefix = "livora.life."
    private static var generation = UUID()
    private static var active = [String: UUID]()

    static func reset() {
        generation = UUID()
        active.removeAll()
        clearStale(keeping: [])
    }

    private static func clearStale(keeping ids: Set<String>) {
        let current = generation
        Task {
            let waiting = await center.pendingNotificationRequests()
            let shown = await center.deliveredNotifications()
            guard current == generation else { return }
            let prefix = Self.prefix
            let active = Self.active
            func stale(_ id: String) -> Bool {
                id.hasPrefix(prefix) && !ids.contains(id)
                    && !active.keys.contains { id.hasPrefix(prefix + $0 + ".") }
            }
            center.removePendingNotificationRequests(withIdentifiers: waiting.map(\.identifier).filter(stale))
            center.removeDeliveredNotifications(
                withIdentifiers: shown.map(\.request.identifier).filter(stale))
        }
    }

    static func restore(_ store: Store) {
        var ids = Set<String>()
        let preferences = Life.settings(store)
        let calendar = store.calendar
        let now = Date.now
        for kind in ["tasks", "reminders", "habits", "focus-sessions"] {
            for item in store.items(kind) {
                let plans = LifeAlertPlan.make(item, preferences: preferences, calendar: calendar, now: now)
                guard !plans.isEmpty && !store.demo else {
                    if active[item.id] != nil { cancel(item) }
                    continue
                }
                ids.formUnion(plans.map { identifiers(item)[$0.weekday] })
                sync(item, store, prompt: false)
            }
        }
        clearStale(keeping: ids)
    }

    private static func identifiers(_ row: Entry) -> [String] {
        (0...7).map { prefix + row.id + "." + String($0) }
    }

    static func cancel(_ row: Entry) {
        active[row.id] = nil
        center.removePendingNotificationRequests(withIdentifiers: identifiers(row))
        center.removeDeliveredNotifications(withIdentifiers: identifiers(row))
    }

    static func sync(_ row: Entry, _ store: Store, prompt: Bool = true) {
        let plans = LifeAlertPlan.make(
            row, preferences: Life.settings(store), calendar: store.calendar, now: .now)
        guard !store.demo, !plans.isEmpty else {
            cancel(row)
            return
        }
        let account = store.owner
        let run = UUID()
        active[row.id] = run
        Task {
            defer { if active[row.id] == run { active[row.id] = nil } }
            do {
                if prompt {
                    guard
                        try await center.requestAuthorization(
                            options: plans.contains(where: \.audible) ? [.alert, .sound] : [.alert])
                    else {
                        if account == store.owner {
                            store.toast = "Allow notifications in Settings for reminders."
                        }
                        return
                    }
                } else {
                    let permission = await center.notificationSettings()
                    guard [.authorized, .provisional, .ephemeral].contains(permission.authorizationStatus)
                    else {
                        return
                    }
                }
                guard active[row.id] == run, account == store.owner else { return }
                let ids = identifiers(row)
                center.removePendingNotificationRequests(withIdentifiers: ids)
                for plan in plans {
                    guard active[row.id] == run, account == store.owner else { return }
                    let content = UNMutableNotificationContent()
                    content.title = plan.title
                    content.body = plan.body
                    content.userInfo = ["route": plan.route]
                    if plan.audible { content.sound = .default }
                    let trigger = UNCalendarNotificationTrigger(
                        dateMatching: plan.time, repeats: plan.repeats)
                    let id = ids[plan.weekday]
                    try await center.add(
                        UNNotificationRequest(identifier: id, content: content, trigger: trigger))
                    if active[row.id] == nil || account != store.owner {
                        center.removePendingNotificationRequests(withIdentifiers: [id])
                    }
                }
            } catch {
                if prompt, account == store.owner {
                    store.error = "Saved locally. The reminder could not be scheduled."
                }
            }
        }
    }
}

struct LifeNotificationSettings: View {
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @State private var status = "Checking…"
    @State private var scheduled: [Date] = []
    var body: some View {
        Form {
            Section {
                LabeledContent("Notifications", value: status)
                if !store.demo {
                    Button("Review iPhone settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                            openURL(url)
                        }
                    }
                }
            } footer: {
                Text(
                    "Reminders use the time zone in your profile. Task names, habit names and personal instructions stay off the Lock Screen."
                )
            }
            Section("Delivery") {
                Toggle("Tasks", isOn: flag("mute.tasks", inverted: true))
                Toggle("Habits", isOn: flag("mute.habits", inverted: true))
                Toggle("Focus completion", isOn: flag("mute.focus-sessions", inverted: true))
                Toggle("Wellness reminders", isOn: flag("mute.reminders", inverted: true))
                if Life.settings(store)["mute.reminders"] != "1" {
                    ForEach(["Water", "Exercise", "Sleep", "Medication", "Other"], id: \.self) { category in
                        Toggle(category, isOn: flag("mute.category." + category, inverted: true))
                    }.padding(.leading)
                }
            }.disabled(store.demo)
            Section {
                Toggle("Notification sound", isOn: flag("alertSound"))
                if Life.settings(store)["alertSound"] == "1" {
                    Toggle("Quiet hours", isOn: flag("quiet"))
                    if Life.settings(store)["quiet"] == "1" {
                        hour("From", key: "quietStart", fallback: 22)
                        hour("Until", key: "quietEnd", fallback: 7)
                    }
                }
            } footer: {
                Text(
                    "Quiet hours silence the notification sound for every category, including medication. Alerts still appear. Matching start and end hours silence the whole day."
                )
            }.disabled(store.demo)
            if !store.demo {
                Section("Next scheduled times") {
                    if scheduled.isEmpty { Text("No pending alerts").foregroundStyle(.secondary) }
                    ForEach(Array(scheduled.prefix(5).enumerated()), id: \.offset) { _, date in
                        Text(date, format: .dateTime.weekday().month().day().hour().minute())
                    }
                }
            }
        }.navigationTitle("Reminder delivery").navigationBarTitleDisplayMode(.inline)
            .task(id: phase) { if phase == .active { await refresh() } }
            .refreshable { await refresh() }
    }

    private func flag(_ key: String, inverted: Bool = false) -> Binding<Bool> {
        Binding(
            get: { (Life.settings(store)[key] == "1") != inverted },
            set: { value in
                update(key, (value != inverted) ? "1" : "")
            })
    }
    private func hour(_ label: String, key: String, fallback: Int) -> some View {
        Picker(
            label,
            selection: Binding(
                get: { Int(Life.settings(store)[key]) ?? fallback },
                set: { update(key, String($0)) })
        ) {
            ForEach(0...23, id: \.self) { hour in Text(String(format: "%02d:00", hour)).tag(hour) }
        }
    }
    private func update(_ key: String, _ value: String) {
        Life.set(key, value, in: store)
        store.feedback(.toggle)
        let token = store.generation
        Task {
            if key == "alertSound", value == "1" {
                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [
                    .sound, .alert,
                ])
            }
            guard store.generation == token else { return }
            LifeAlerts.restore(store)
            try? await Task.sleep(for: .milliseconds(350))
            await refresh()
        }
    }

    private func refresh() async {
        if store.demo {
            status = "Off in demo"
            return
        }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        status =
            switch settings.authorizationStatus {
            case .authorized: settings.soundSetting == .enabled ? "Allowed" : "Silent"
            case .provisional, .ephemeral: "Quiet delivery"
            case .denied: "Off"
            default: "Not requested"
            }
        scheduled = await center.pendingNotificationRequests().filter {
            $0.identifier.hasPrefix("livora.life.")
        }
        .compactMap { ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() }.sorted()
    }
}
