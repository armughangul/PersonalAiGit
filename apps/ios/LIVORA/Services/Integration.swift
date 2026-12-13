import AppIntents
import UIKit
import WatchConnectivity
import WidgetKit

enum LinkRoute {
    static func web(_ url: URL, origin: String?) -> String? {
        guard let origin, let expected = URL(string: origin), expected.scheme == "https",
            url.scheme == "https", url.host == expected.host, url.port == expected.port,
            url.user == nil, url.password == nil, url.pathComponents.count == 3,
            url.pathComponents[1] == "open", let name = url.pathComponents.last,
            [
                "finance", "today", "goals", "expense", "task", "water", "habit", "focus", "planner", "wellness",
                "elio", "insights", "budgets", "transactions", "research",
            ].contains(name)
        else { return nil }
        return name
    }
}

struct SpendingIntent: AppIntent {
    static var title: LocalizedStringResource { "Check daily spending allowance" }
    static var supportedModes: IntentModes { .foreground }
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = Store.live
        store.checkLock()
        guard store.signedIn, !store.locked, !store.masked, store.preference("voiceMoney") == "true" else {
            store.navigate("today")
            return .result(dialog: "Open LIVORA to view your private spending plan.")
        }
        let value = store.ledger
        guard value.days > 0 else { return .result(dialog: "Confirm your next payday in LIVORA.") }
        let message = "Your current daily allowance is " + store.money(value.daily)
        return .result(dialog: "\(message)")
    }
}

struct ExpenseIntent: AppIntent {
    static var title: LocalizedStringResource { "Dictate an expense for review" }
    static var supportedModes: IntentModes { .foreground }
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }
    @Parameter(title: "Expense", requestValueDialog: "What did you spend?") var expense: String
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = Store.live
        store.checkLock()
        guard store.signedIn, !store.locked, !store.masked, !store.loading else {
            return .result(dialog: "Open LIVORA and unlock your spending plan first.")
        }
        let drafts = ExpenseExtractionService.parse(expense)
        if drafts.count == 1, var draft = drafts.first {
            draft.currency = store.currency
            draft.account = store.transaction("expense").account
            store.route = .editor(draft)
        } else {
            store.draft = String(expense.prefix(2000))
            store.navigate("elio")
        }
        return .result(dialog: "Review the details in LIVORA before saving.")
    }
}

enum Command: String, AppEnum {
    case expense, income, focus, finance, water, habit, task, goals, elio
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "LIVORA action" }
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] {
        [
            .expense: "Add expense", .income: "Add income", .focus: "Focus timer", .finance: "Check allowance",
            .water: "Log water", .habit: "Complete a habit", .task: "Add task", .goals: "Savings goals",
            .elio: "Ask ELIO",
        ]
    }
}
struct LivoraIntent: AppIntent {
    static var title: LocalizedStringResource { "Open LIVORA action" }
    static var supportedModes: IntentModes { .foreground }
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }
    @Parameter(title: "Action") var action: Command
    @MainActor func perform() async throws -> some IntentResult {
        Store.live.navigate(action.rawValue)
        return .result()
    }
}
struct Shortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LivoraIntent(), phrases: ["\(\.$action) in \(.applicationName)"], shortTitle: "LIVORA action",
            systemImageName: "leaf")
        AppShortcut(
            intent: SpendingIntent(), phrases: ["Check my allowance in \(.applicationName)"],
            shortTitle: "Daily allowance", systemImageName: "wallet.bifold")
        AppShortcut(
            intent: ExpenseIntent(), phrases: ["Dictate expense in \(.applicationName)"],
            shortTitle: "Dictate expense", systemImageName: "mic")
    }
}
extension Store {
    static let live = Store()
    func publish() {
        var state = WidgetState()
        if signedIn && !locked {
            state.generation = generation.uuidString
            let moneyEnabled = preference("widgetMoney") == "true" && !masked && lockTimeout < 0
            let l = ledger
            if moneyEnabled {
                state.allowance = l.days == 0 ? "No date" : money(l.daily)
                state.salary = money(l.salary - l.spent)
            }
            state.countdown = l.nextSalary == nil ? "No date" : "\(l.days) days"
            let goals = items("savings-goals")
            state.goals = "\(goals.filter{l.saved($0)>=$0.amount}.count) / \(goals.count)"
            state.tasks = "\(items("tasks").filter{!$0.isComplete}.count) open"
            let habits = Life.habits(self)
            if preference("widgetLife") == "true" {
                state.habits = "\(habits.filter{Life.isDone($0,self)}.count) / \(habits.count)"
            }
            Life.populateWidget(&state, from: self)
            state.focus = Life.currentFocus(self)?["status"].capitalized ?? "Start"
            if preference("widgetLife") == "true" {
                state.habitOptions = Dictionary(
                    uniqueKeysWithValues: habits.filter { !Life.isDone($0, self) }.prefix(10).map {
                        ($0.id, $0.title)
                    })
                state.water = "\(Life.water(self)) ml"
                if let steps = HealthMetric.steps.value(self) {
                    state.activity = HealthMetric.steps.formatted(steps)
                }
            }
        }
        var glance = state
        glance.habitOptions = [:]
        SharedSnapshot.write(glance)
        WidgetCenter.shared.reloadAllTimelines()
        WatchBridge.shared.send(state)
    }
}
@MainActor final class WatchBridge: NSObject, WCSessionDelegate {
    static let shared = WatchBridge()
    func start() {
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }
    func send(_ state: WidgetState) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated,
            WCSession.default.isWatchAppInstalled, let data = try? JSONEncoder().encode(state)
        else { return }
        try? WCSession.default.updateApplicationContext(["today": data])
    }
    nonisolated func session(
        _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?
    ) {
        if state == .activated { Task { @MainActor in Store.live.publish() } }
    }
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let generation = message["generation"] as? String, let command = message["command"] as? String,
            let value = message["value"] as? String
        else { return }
        Task { @MainActor in
            let store = Store.live
            guard generation == store.generation.uuidString, store.signedIn, !store.locked,
                UIApplication.shared.applicationState == .active
            else { return }
            if command == "expense", let amount = Decimal.read(value), amount > 0 {
                var row = store.transaction("expense")
                row.amount = amount
                store.route = .editor(row)
            } else if command == "water" {
                Life.addWater(store)
            } else if command == "complete", store.preference("widgetLife") == "true",
                let habit = Life.habits(store).first(where: { $0.id == value }), !Life.isDone(habit, store)
            {
                Life.toggle(habit, store)
            } else if command == "start" {
                Life.startFocus(store)
            } else if command == "pause", Life.currentFocus(store)?.id == value {
                Life.pauseFocus(store)
            } else if command == "resume", Life.currentFocus(store)?.id == value {
                Life.resumeFocus(store)
            } else if command == "cancel", Life.currentFocus(store)?.id == value {
                Life.cancelFocus(store)
            } else if command == "habit" {
                store.route = .habits
            } else if command == "focus" {
                store.route = .focus
            }
        }
    }
}
