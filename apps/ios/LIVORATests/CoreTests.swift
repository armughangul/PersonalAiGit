import Foundation
import Testing
import UIKit

@testable import LIVORA

struct CoreTests {
    @Test func expenseParsing() {
        for example in [
            "I spent 2500 on petrol, 1200 on lunch and 300 on coffee.",
            "Aaj maine 2500 ka petrol dalwaya, 1200 ka lunch kia aur 300 ki coffee pi.",
        ] {
            let rows = ExpenseExtractionService.parse(example)
            #expect(rows.map(\.amount) == [2500, 1200, 300])
            #expect(rows.map(\.title) == ["Petrol", "Lunch", "Coffee"])
        }
    }
    @Test func importAndReconciliation() throws {
        let csv = "date,merchant,amount,category,id\n2024-02-29,\"Books, etc\",\"1,000.25\",Books,ABC"
        let row = try #require(ImportParser.csv(csv, currency: "PKR", calendar: .current).first)
        #expect(row.amount == Decimal(string: "1000.25"))
        #expect(row.title == "Books, etc")
        var another = row
        another.id = "second"
        #expect(ImportParser.duplicate(row, in: [another], calendar: .current))
        #expect(throws: Failure.self) {
            try ImportParser.csv(
                csv.replacingOccurrences(of: "2024", with: "2023"), currency: "PKR", calendar: .current)
        }
    }
    @Test func receiptParsing() {
        let receipt = ImportParser.receipt(
            "Bistro\n2024-02-29\nSubtotal 1000\nTax 99.50\nTotal PKR 1099.50", currency: "USD", calendar: .current
        )
        #expect(receipt?.title == "Bistro")
        #expect(receipt?.amount == Decimal(string: "1099.5"))
        #expect(receipt?.currency == "PKR")
        #expect(receipt?["tax"] == "99.5")
    }
    @Test func conflictAndTombstone() throws {
        var workspace = Workspace()
        var entry = Entry("transactions", amount: 180, type: "expense", extra: ["receipt": "local.jpg"])
        workspace.apply(entry)
        let first = try #require(workspace.queue.first)
        #expect(first.data["receipt"] == nil)
        workspace.acknowledge(first, version: 1)
        entry.amount = 210
        workspace.apply(entry)
        let theirs = Remote(
            recordId: entry.id, kind: entry.kind, version: 2, deleted: false, data: ["amount": "300"])
        workspace.receive(theirs)
        #expect(workspace.entries.first?.amount == 210)
        #expect(workspace.conflicts.count == 1)
        workspace.resolve(theirs, keepLocal: true)
        let next = try #require(workspace.queue.first)
        #expect(next.baseVersion == 2)
        #expect(next.data["amount"] == "210")
        workspace.acknowledge(next, version: 3)
        workspace.receive(Remote(recordId: entry.id, kind: entry.kind, version: 4, deleted: true, data: [:]))
        workspace.receive(theirs)
        #expect(workspace.entries.isEmpty)
    }
    @Test func chatRequiresOptIn() {
        var workspace = Workspace()
        workspace.apply(Entry("ai-messages", notes: "private"))
        workspace.apply(Entry("ai-memories", notes: "private"))
        #expect(workspace.queue.isEmpty)
    }
    @Test func queueSurvivesRelaunch() throws {
        var workspace = Workspace()
        let record = Entry("transactions", amount: 2500, type: "expense")
        workspace.apply(record)
        workspace.apply(record, delete: true)
        let restored = try JSONDecoder().decode(Workspace.self, from: JSONEncoder().encode(workspace))
        #expect(restored.queue.map(\.baseVersion) == [0, 1])
        #expect(restored.queue.map(\.id) == workspace.queue.map(\.id))
        #expect(restored.entries.isEmpty)
    }
}

struct ProposalTests {
    @Test func noMutationOrOvercommitment() {
        let rows = [
            Entry("accounts", amount: 10000, type: "cash"),
            Entry("transactions", amount: 3000, type: "expense", category: "Food"),
            Entry("transactions", amount: 1000, type: "expense", category: "Coffee"),
        ]
        let ledger = Ledger(rows)
        let proposed = BudgetRecommendationService.propose(ledger)
        #expect(proposed.count == 2)
        #expect(ledger.items("budgets").isEmpty)
        #expect(proposed.reduce(Decimal.zero) { $0 + $1.amount } == 10000)
        #expect(proposed.allSatisfy { $0["frequency"] == "cycle" })
        #expect(BudgetRecommendationService.propose(Ledger(rows + proposed)).isEmpty)
    }
}

struct ReceiptPrivacyTests {
    @Test func lineItemsAndImagesStayLocal() throws {
        let entry = try #require(
            ImportParser.receipt(
                "Market\n2 x Coffee 200.00\nTax 12.00\nTotal PKR 212.00", currency: "PKR", calendar: .current))
        #expect(entry["localItems"] == "2 × Coffee · 200")
        #expect(entry.amount == 212)
        var snapshot = Workspace()
        snapshot.apply(entry)
        #expect(snapshot.queue.first?.data["localItems"] == nil)
        #expect(snapshot.entries.first?["localItems"] == entry["localItems"])
    }
}

struct StatementTests {
    @Test func embeddedNewlinesAndEscapedQuotes() throws {
        let input = "\u{feff}date,merchant,amount\r\n2026-01-02,\"A \"\"Store\"\"\nKarachi\",\"12,300.12\"\r\n"
        let rows = try ImportParser.csv(input, currency: "PKR", calendar: .current)
        #expect(rows.count == 1)
        #expect(rows.first?.title == "A \"Store\"\nKarachi")
        #expect(rows.first?.amount == Decimal(string: "12300.12"))
    }
    @Test func rejectAmbiguousAmountsAndMalformedRecords() {
        for input in [
            "date,amount,amount\n2026-01-02,2,500",
            "date,amount\n2026-01-02,\"12,50\"",
            "date,amount\n2026-01-02,\"100",
            "date,amount\n2026-01-02,\"500\"0",
        ] {
            #expect(throws: Failure.self) {
                try ImportParser.csv(input, currency: "PKR", calendar: .current)
            }
        }
    }
    @Test @MainActor func mixedStatementUsesOCRForImagePageOnly() throws {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 480, height: 640))
        let pdf = renderer.pdfData { context in
            context.beginPage()
            NSString(string: "2026-01-01 Bakery 12.00").draw(at: CGPoint(x: 15, y: 30), withAttributes: nil)
            context.beginPage()
            context.cgContext.fill(CGRect(x: 20, y: 50, width: 340, height: 20))
        }
        var scans = 0
        let text = try ImportParser.pdfText(pdf) { image in
            scans += 1
            #expect(image.width > 0)
            return "02/01/2026 Train -250.00"
        }
        let rows = ImportParser.statement(text, currency: "PKR", calendar: .current)
        #expect(scans == 1)
        #expect(rows.map(\.title) == ["Bakery", "Train"])
        #expect(rows.map(\.amount) == [12, 250])
    }
}

private final class FixtureOwner {}
struct WorkbookTests {
    func fixture(_ name: String) throws -> Data {
        let url = try #require(Bundle(for: FixtureOwner.self).url(forResource: name, withExtension: "xlsx"))
        return try Data(contentsOf: url)
    }
    @Test func readExcelDatesAndSharedStrings() throws {
        let data = try fixture("Statement")
        let rows = try Workbook.transactions(data, currency: "PKR", calendar: .current)
        #expect(rows.count == 1)
        let first = try #require(rows.first)
        #expect(first.date == ImportParser.date("2026-12-01", calendar: .current))
        #expect(first.title == "Corner Market")
        #expect(first.amount == Decimal(string: "1250.01"))
        #expect(first.category.isEmpty)
        #expect(first["importID"] == "demo-ledger")
    }
    @Test func rejectFormulaAndDamagedInput() throws {
        let data = try fixture("Statement")
        for invalid in [try fixture("Formula"), Data(data.dropLast()), Data(repeating: 255, count: 100)] {
            #expect(throws: Failure.self) {
                try Workbook.transactions(invalid, currency: "PKR", calendar: .current)
            }
        }
    }
}
