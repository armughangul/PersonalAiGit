import Foundation
import SwiftData

struct Mutation: Codable, Identifiable {
    let operationId, recordId, kind: String
    var baseVersion: Int
    let deleted: Bool
    let data: [String: String]
    var id: String { operationId }
}
struct Remote: Codable, Identifiable {
    let recordId, kind: String
    let version: Int
    let deleted: Bool
    let data: [String: String]
    var id: String { recordId }
    var entry: Entry {
        var row = Entry(kind, id: recordId)
        row.data = data
        return row
    }
}
struct Page: Decodable {
    let cursor: String
    let hasMore: Bool
    let records: [Remote]
}
struct Ack: Decodable { let version: Int }

struct Workspace: Codable {
    static let privateLife: Set<String> = [
        "habits", "habit-logs", "water", "wellness", "moods", "journal", "life-settings", "reminders",
    ]
    static let synchronized: Set<String> = [
        "financial-score-history", "financial-scenarios", "profiles", "accounts", "transactions", "incomes",
        "salaries", "salary-cycles", "budgets", "categories",
        "recurring-bills", "subscriptions", "savings-goals", "debts", "receivables", "investment-watchlists",
        "tasks", "task-lists", "focus-sessions", "ai-conversations", "ai-messages", "ai-memories",
    ]
    var entries: [Entry] = []
    var queue: [Mutation] = []
    var versions: [String: Int] = [:]
    var conflicts: [String: Remote] = [:]
    // Only operation IDs are grouped. The wire shape of a Mutation is unchanged.
    var groups: [String: String]?
    var duplicateSalaries: [String: String]?
    var cursor = "0"

    mutating func linkOperations(since index: Int) {
        let added = queue.dropFirst(index)
        guard added.count > 1, let first = added.first else { return }
        if groups == nil { groups = [:] }
        for op in added { groups?[op.id] = first.id }
    }
    func nextBatch(avoiding unavailable: Set<String>) -> [Mutation] {
        var blocked = unavailable.union(duplicateSalaries?.keys.map { $0 } ?? [])
        let groups = self.groups ?? [:]
        var seen = Set<String>()
        for op in queue {
            guard let key = groups[op.id] else {
                if !blocked.contains(op.recordId) { return [op] }
                continue
            }
            guard seen.insert(key).inserted else { continue }
            let linked = queue.filter { groups[$0.id] == key }
            if linked.contains(where: { blocked.contains($0.recordId) }) {
                blocked.formUnion(linked.map(\.recordId))
            } else {
                return linked
            }
        }
        return []
    }
    mutating func discardDuplicate(_ id: String) {
        guard duplicateSalaries?[id] != nil, versions[id, default: 0] == 0 else { return }
        for op in queue where op.recordId == id { groups?[op.id] = nil }
        queue.removeAll { $0.recordId == id }
        entries.removeAll { $0.id == id }
        duplicateSalaries?[id] = nil
    }
    var lastSync: Date?
    mutating func apply(_ entry: Entry, delete: Bool = false, local: Bool = false) {
        entries.removeAll { $0.id == entry.id }
        if !delete { entries.append(entry) }
        guard !local, !Self.privateLife.contains(entry.kind), Self.synchronized.contains(entry.kind),
            !entry.kind.hasPrefix("ai-") || entry["consent"] == "true"
        else { return }
        var payload = entry.data
        for key in ["receipt", "image", "photo", "wallpaper", "attachment", "localItems", "sourceRow"] {
            payload.removeValue(forKey: key)
        }
        queue.append(
            Mutation(
                operationId: UUID().uuidString.lowercased(), recordId: entry.id, kind: entry.kind,
                baseVersion: versions[entry.id, default: 0] + queue.filter { $0.recordId == entry.id }.count,
                deleted: delete, data: delete ? [:] : payload))
    }
    mutating func acknowledge(_ op: Mutation, version: Int) {
        groups?[op.id] = nil
        versions[op.recordId] = version
        queue.removeAll { $0.id == op.id }
    }
    mutating func receive(_ row: Remote) {
        guard Self.synchronized.contains(row.kind), !Self.privateLife.contains(row.kind),
            row.version > versions[row.id, default: 0],
            !entries.contains(where: { $0.id == row.id && Self.privateLife.contains($0.kind) })
        else { return }
        if queue.contains(where: { $0.recordId == row.id }) {
            if row.version > conflicts[row.id]?.version ?? 0 { conflicts[row.id] = row }
        } else {
            var entry = row.entry
            for key in ["receipt", "image", "photo", "attachment", "wallpaper", "localItems", "sourceRow"] {
                entry[key] = ""
            }
            if let old = entries.first(where: { $0.id == row.id }) {
                for key in ["receipt", "image", "photo", "attachment", "localItems", "sourceRow"] {
                    entry[key] = old[key]
                }
            }
            apply(entry, delete: row.deleted, local: true)
            versions[row.id] = row.version
        }
    }
    mutating func resolve(_ row: Remote, keepLocal: Bool) {
        let mine = entries.first { $0.id == row.id }
        let pending = queue.filter { $0.recordId == row.id }
        let linked = pending.compactMap { groups?[$0.id] }.first
        for op in pending { groups?[op.id] = nil }
        queue.removeAll { $0.recordId == row.id }
        conflicts.removeValue(forKey: row.id)
        receive(row)
        if keepLocal {
            let count = queue.count
            if let mine { apply(mine) } else if !row.deleted { apply(row.entry, delete: true) }
            if let linked, queue.count > count {
                let op = queue.removeLast()
                let insertAt = queue.firstIndex { groups?[$0.id] == linked } ?? queue.count
                groups?[op.id] = linked
                queue.insert(op, at: insertAt)
            }
        }
    }
}

@Model final class Snapshot {
    @Attribute(.unique) var owner: String
    var payload: Data
    init(owner: String, payload: Data) {
        self.owner = owner
        self.payload = payload
    }
}

@MainActor protocol Repository {
    func load() throws -> Workspace
    func write(_ value: Workspace) throws
    func erase() throws
}

@MainActor final class LocalRepository: Repository {
    let container: ModelContainer
    let owner: String
    init(directory: URL, owner: String) throws {
        self.owner = owner
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.complete])
        var folder = directory
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try folder.setResourceValues(flags)
        container = try ModelContainer(
            for: Snapshot.self,
            configurations: ModelConfiguration(
                url: directory.appending(path: "vault.store"), cloudKitDatabase: .none))
        container.mainContext.autosaveEnabled = false
    }
    // Separate records share a transaction so a failed save cannot commit only one half.
    private var privateKey: String { "private-life/" + owner }

    private func row(_ key: String) throws -> Snapshot? {
        try container.mainContext.fetch(FetchDescriptor<Snapshot>(predicate: #Predicate { $0.owner == key }))
            .first
    }

    func lifeEntries() throws -> [Entry] {
        guard let snapshot = try row(privateKey) else { return [] }
        return try JSONDecoder().decode([Entry].self, from: snapshot.payload)
    }

    func load() throws -> Workspace {
        guard let value = try row(owner) else { return Workspace() }
        var workspace = try JSONDecoder().decode(Workspace.self, from: value.payload)
        let needsSplit = workspace.entries.contains { Workspace.privateLife.contains($0.kind) }
        workspace.entries += try lifeEntries()
        if needsSplit { try write(workspace) }
        return workspace
    }

    func write(_ value: Workspace) throws {
        var general = value
        let personal = general.entries.filter { Workspace.privateLife.contains($0.kind) }
        general.entries.removeAll { Workspace.privateLife.contains($0.kind) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let generalData = try encoder.encode(general)
        let privateData = try encoder.encode(personal)
        let context = container.mainContext
        do {
            if let record = try row(owner) {
                record.payload = generalData
            } else {
                context.insert(Snapshot(owner: owner, payload: generalData))
            }
            if let record = try row(privateKey) {
                if personal.isEmpty {
                    context.delete(record)
                } else if record.payload != privateData {
                    record.payload = privateData
                }
            } else if !personal.isEmpty {
                context.insert(Snapshot(owner: privateKey, payload: privateData))
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func erase() throws {
        let context = container.mainContext
        do {
            for key in [owner, privateKey] {
                if let record = try row(key) { context.delete(record) }
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
