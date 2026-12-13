import Foundation

struct Entry: Identifiable, Hashable, Codable, Sendable {
    var id: String
    var kind: String
    var data: [String: String]
    init(
        _ kind: String, id: String = UUID().uuidString.lowercased(), title: String = "", amount: Decimal = 0,
        date: Date = .now, type: String = "", category: String = "", account: String = "",
        destination: String = "", notes: String = "", currency: String = "", extra: [String: String] = [:]
    ) {
        self.kind = kind
        self.id = id
        self.data = extra
        self.title = title
        self.amount = amount
        self.date = date
        self.type = type
        self.category = category
        self.account = account
        self.destination = destination
        self.notes = notes
        self.currency = currency
    }
    subscript(_ key: String) -> String {
        get { data[key] ?? "" }
        set { data[key] = newValue.isEmpty ? nil : newValue }
    }
    var amount: Decimal {
        get { Decimal(string: self["amount"], locale: Locale(identifier: "en_US_POSIX")) ?? 0 }
        set { self["amount"] = NSDecimalNumber(decimal: newValue).stringValue }
    }
    var date: Date {
        get {
            (try? Date(self["date"], strategy: .iso8601))
                ?? (try? Date(self["date"], strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
                ?? .distantPast
        }
        set { self["date"] = newValue.ISO8601Format() }
    }
    var title: String {
        get { self["title"] }
        set { self["title"] = newValue }
    }
    var type: String {
        get { self["type"] }
        set { self["type"] = newValue }
    }
    var category: String {
        get { self["category"] }
        set { self["category"] = newValue }
    }
    var account: String {
        get { self["account"] }
        set { self["account"] = newValue }
    }
    var destination: String {
        get { self["destination"] }
        set { self["destination"] = newValue }
    }
    var notes: String {
        get { self["notes"] }
        set { self["notes"] = newValue }
    }
    var currency: String {
        get { self["currency"] }
        set { self["currency"] = newValue }
    }
}
enum Feedback: String, CaseIterable {
    case tap, toggle, task, habit, expense, salary, goal, warning, activate, response, calendar, drag, drop,
        focus, refresh
}
