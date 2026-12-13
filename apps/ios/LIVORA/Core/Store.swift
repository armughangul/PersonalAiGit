import LocalAuthentication
import Network
import SwiftUI
import UserNotifications
import WidgetKit

enum Route: Identifiable, Hashable {
    case book(Book)
    case affordability, research, scenario, settings, profile, quick, importData, camera, voice, planner, focus,
        habits, journal, themes, sync, alerts
    case editor(Entry)
    case life(Entry)
    case layout
    var id: Self { self }
}
@MainActor @Observable final class Store {
    let api: API
    let climate = Climate()
    private var repository: (any Repository)?
    private(set) var workspace = Workspace()
    private(set) var owner = ""
    var demo: Bool { owner == "demo" }
    var signedIn: Bool { !owner.isEmpty }
    var entries: [Entry] { workspace.entries }
    var profile: Entry {
        items("profiles").first
            ?? Entry(
                "profiles", id: owner, title: api.session?.name ?? "", currency: "PKR",
                extra: [
                    "country": "PK", "timezone": TimeZone.current.identifier, "language": "English",
                    "frequency": "monthly", "payday": "28",
                ])
    }
    var currency: String { profile.currency.isEmpty ? "PKR" : profile.currency }
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: profile["timezone"]) ?? .current
        return c
    }
    var ledger: Ledger { Ledger(entries, calendar: calendar, currency: currency) }
    var directory: URL {
        URL.applicationSupportDirectory.appending(path: "LIVORA/" + owner, directoryHint: .isDirectory)
    }
    var masked = false
    var error: String?
    var toast: String?
    var route: Route?
    var tab = 0
    var offline = false
    var syncing = false
    var status = "Ready"
    var locked = false
    var unlockInProgress = false
    var lockTimeout: Int { Int(preference("lock")) ?? -1 }
    var lastInactive: Date?
    var loading = false
    var connected = true
    private let monitor = NWPathMonitor()
    private var reconnect: Task<Void, Never>?
    private var retry = 1
    private var syncAgain = false
    var draft = ""
    var requestedBriefing: String?
    var requested: String?
    var generation = UUID()
    var revision = 0
    init(api: API = API()) {
        self.api = api
        monitor.pathUpdateHandler = { [weak self] path in
            let isOnline = path.status == .satisfied
            Task { @MainActor in
                self?.connected = isOnline
                if isOnline { self?.schedule() }
            }
        }
        monitor.start(queue: .global(qos: .utility))
    }
    deinit { monitor.cancel() }
    func preference(_ key: String) -> String { items("device").first?[key] ?? "" }
    func prefer(_ key: String, _ value: String) {
        var prefs = items("device").first ?? Entry("device")
        prefs[key] = value
        save(prefs)
    }
    func items(_ kind: String) -> [Entry] { entries.filter { $0.kind == kind } }
    func money(_ amount: Decimal) -> String {
        masked
            ? "••••"
            : currency + " "
                + amount.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US")))
    }
    func feedback(_ event: Feedback) { InteractionFeedbackManager.shared.play(event) }
    func save(_ record: Entry) { saveAll([record]) }
    func remove(_ record: Entry) { change([record], delete: true) }
    func saveAll(_ records: [Entry]) { change(records, delete: false) }
    private func change(_ records: [Entry], delete: Bool) {
        guard signedIn else { return }
        var next = workspace
        for entry in records { next.apply(entry, delete: delete, local: demo) }
        if next.queue.count - workspace.queue.count > 50 {
            error = "Save at most 50 related changes at a time."
            return
        }
        next.linkOperations(since: workspace.queue.count)
        FinanceMaintenance.capture(&next, touched: records, calendar: calendar, currency: currency, demo: demo)
        do {
            try commit(next)
            if !next.queue.isEmpty { schedule() }
            publish()
        } catch { self.error = error.localizedDescription }
    }
    private func commit(_ next: Workspace) throws {
        guard let repository else { throw Failure("Workspace is closed.") }
        try repository.write(next)
        workspace = next
        revision += 1
    }
    func restore() async {
        guard !signedIn else { return }
        if let user = api.session {
            await open(user.userId)
        } else if UserDefaults.standard.bool(forKey: "demoActive") {
            await open("demo")
        }
    }
    func open(_ id: String, reset: Bool = false) async {
        guard id == "demo" || UUID(uuidString: id) != nil else {
            error = "Invalid session."
            return
        }
        loading = true
        defer { loading = false }
        do {
            owner = id
            generation = UUID()
            let local = try LocalRepository(directory: directory, owner: id)
            repository = local
            workspace = try local.load()
            if demo && (reset || workspace.entries.isEmpty) {
                var sample = Workspace()
                sample.entries = [
                    Entry(
                        "profiles", id: "demo", title: "Armughan", currency: "PKR",
                        extra: [
                            "country": "PK", "language": "English", "frequency": "monthly", "payday": "28",
                            "income": "200000", "target": "40000", "timezone": "Asia/Karachi",
                        ])
                ]
                sample.entries += DemoFinance.entries(calendar: calendar) + Life.demoEntries(calendar)
                try commit(sample)
            }
            UserDefaults.standard.set(demo, forKey: "demoActive")
            masked = preference("masked") == "true"
            locked = lockTimeout >= 0
            if !locked {
                if demo || workspace.entries.isEmpty {
                    await resume()
                } else {
                    Life.refresh(self)
                    publish()
                    schedule()
                    if let requested { navigate(requested) }
                }
            }
        } catch {
            owner = ""
            self.error = error.localizedDescription
        }
    }
    func resume() async {
        guard signedIn, !locked else { return }
        Life.refresh(self)
        if !demo { await sync() }
        if signedIn && !locked && items("profiles").isEmpty && !offline { route = .profile }
        if let requested { navigate(requested) }
        publish()
    }
    func checkLock() {
        if let date = lastInactive, lockTimeout >= 0, Date.now.timeIntervalSince(date) >= Double(lockTimeout),
            !unlockInProgress
        {
            locked = true
            route = nil
            publish()
        }
        lastInactive = nil
    }
    func unlock() async {
        guard !unlockInProgress else { return }
        unlockInProgress = true
        defer { unlockInProgress = false }
        do {
            if try await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock LIVORA")
            {
                locked = false
                await resume()
            }
        } catch { self.error = error.localizedDescription }
    }
    func close(erase: Bool = false) throws {
        if erase { try repository?.erase() }
        try api.set(nil)
        reconnect?.cancel()
        generation = UUID()
        climate.reset()
        Life.reset()
        AmbientAudioManager.shared.stop()
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        UserDefaults.standard.set(false, forKey: "demoActive")
        repository = nil
        let old = directory
        route = nil
        tab = 0
        masked = false
        locked = false
        owner = ""
        draft = ""
        requestedBriefing = nil
        requested = nil
        toast = nil
        workspace = Workspace()
        syncing = false
        syncAgain = false
        offline = false
        status = "Ready"
        retry = 1
        publish()
        if erase {
            // Leave SQLite sidecars to SwiftData after erasing both rows.
            for file in try FileManager.default.contentsOfDirectory(at: old, includingPropertiesForKeys: nil)
            where !file.lastPathComponent.hasPrefix("vault.store") {
                try FileManager.default.removeItem(at: file)
            }
        }
    }
    func navigate(_ path: String) {
        guard signedIn, !locked else {
            requested = path
            return
        }
        requested = nil
        switch path {
        case "income", "expense", "salary", "transfer": route = .editor(transaction(path))
        case "finance": tab = 1
        case "goals": route = .book(.goals)
        case "budgets": route = .book(.budgets)
        case "transactions": route = .book(.history)
        case "affordability": route = .affordability
        case "research": route = .research
        case "scenario": route = .scenario
        case "profile": route = .profile
        case "import": route = .importData
        case "alerts": route = .alerts
        case "themes": route = .themes
        case "journal": route = .journal
        case "elio": tab = 2
        case "morning", "evening":
            tab = 2
            draft = path.capitalized + " briefing"
            requestedBriefing = path
        case "voice": route = .voice
        case "habit": route = .habits
        case "focus": route = .focus
        case "task": route = .life(Entry("tasks"))
        case "water": route = .life(Entry("water", amount: 250))
        case "planner": route = .planner
        case "quick": route = .quick
        case "wellness": tab = 3
        case "insights": tab = 4
        case "settings": route = .settings
        default: tab = 0
        }
    }
    func transaction(_ type: String) -> Entry {
        Entry(
            "transactions", type: type,
            account: ledger.accounts.first(where: {
                $0["archived"] != "true" && !$0.isProtected && $0.type != "credit"
            })?.id ?? "", currency: currency)
    }
    func schedule() {
        guard !demo, signedIn, !locked else { return }
        guard !syncing else {
            syncAgain = true
            return
        }
        reconnect?.cancel()
        reconnect = Task {
            do {
                try await Task.sleep(for: .seconds(retry))
                await sync()
            } catch {}
        }
    }
    func resolve(_ row: Remote, keepLocal: Bool) {
        var value = workspace
        value.resolve(row, keepLocal: keepLocal)
        do {
            try commit(value)
            schedule()
        } catch { self.error = error.localizedDescription }
    }
    func discardDuplicate(_ id: String) {
        var next = workspace
        next.discardDuplicate(id)
        do {
            try commit(next)
            publish()
            schedule()
        } catch { self.error = error.localizedDescription }
    }
    func sync() async {
        guard signedIn, !demo, !syncing, !locked else { return }
        let token = generation
        syncing = true
        defer {
            if generation == token {
                syncing = false
                if syncAgain {
                    syncAgain = false
                    schedule()
                }
            }
        }
        do {
            guard connected else { throw URLError(.notConnectedToInternet) }
            var skipped = Set(workspace.conflicts.keys)
            var rejected: String?
            while !locked && !Task.isCancelled {
                let batch = workspace.nextBatch(avoiding: skipped)
                guard let op = batch.first else { break }
                do {
                    let versions: [Int]
                    if batch.count == 1 {
                        let ack = try await api.get(Ack.self, "sync/push", "POST", JSONEncoder().encode(op))
                        versions = [ack.version]
                    } else {
                        struct BatchAck: Decodable { let versions: [Int] }
                        let data = try JSONEncoder().encode(["mutations": batch])
                        versions = try await api.get(BatchAck.self, "sync/batch", "POST", data).versions
                    }
                    guard generation == token, !locked else { return }
                    guard versions.count == batch.count else { throw Failure("Incomplete sync acknowledgment.") }
                    var next = workspace
                    for (item, version) in zip(batch, versions) { next.acknowledge(item, version: version) }
                    try commit(next)
                } catch let issue as Failure where [400, 409, 413, 422].contains(issue.status) {
                    guard generation == token else { return }
                    skipped.formUnion(batch.map(\.recordId))
                    if let existing = issue.existingRecordId,
                        let conflicting = batch.first(where: { $0.recordId == (issue.recordId ?? op.recordId) }),
                        conflicting.baseVersion == 0
                    {
                        var next = workspace
                        if next.duplicateSalaries == nil { next.duplicateSalaries = [:] }
                        next.duplicateSalaries?[conflicting.recordId] = existing
                        try commit(next)
                    }
                    rejected = issue.reason
                }
            }
            guard !locked, !Task.isCancelled else { return }
            var more = true
            while more {
                let page = try await api.get(Page.self, "sync/pull?cursor=" + workspace.cursor)
                guard generation == token else { return }
                var value = workspace
                for row in page.records { value.receive(row) }
                more = page.hasMore
                value.cursor = page.cursor
                value.lastSync = .now
                try commit(value)
            }
            retry = 1
            offline = false
            Life.reconcileFocus(self)
            status = rejected ?? (workspace.queue.isEmpty ? "Up to date" : "Review pending changes")
            publish()
            if !workspace.nextBatch(avoiding: skipped.union(workspace.conflicts.keys)).isEmpty { schedule() }
        } catch {
            guard generation == token else { return }
            offline = true
            if (error as? Failure)?.status == 401 {
                do {
                    try close()
                    self.error = "Your session expired. Sign in again to sync. Local changes were kept."
                } catch {
                    locked = true
                    status = "Sign in again. Changes are saved here."
                }
            } else {
                status = error.localizedDescription
                retry = min(120, retry * 2)
                if connected { schedule() }
            }
        }
    }
}
