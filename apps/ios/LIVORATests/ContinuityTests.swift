import Foundation
import Testing

@testable import LIVORA

struct ContinuityTests {
    @Test func linkedOperationsStayTogether() throws {
        var work = Workspace()
        let a = Entry("accounts")
        let b = Entry("transactions", account: a.id)
        work.apply(a)
        work.apply(b)
        work.linkOperations(since: 0)
        work.apply(b)
        let c = Entry("tasks")
        work.apply(c)
        let copy = try JSONDecoder().decode(Workspace.self, from: JSONEncoder().encode(work))
        #expect(copy.nextBatch(avoiding: []).map(\.recordId) == [a.id, b.id])
        #expect(copy.nextBatch(avoiding: [a.id]).map(\.recordId) == [c.id])
        for op in work.nextBatch(avoiding: []) { work.acknowledge(op, version: 1) }
        #expect(work.groups?.isEmpty == true)
        #expect(work.nextBatch(avoiding: []).first?.baseVersion == 1)
    }
    @Test func salaryReviewPreservesRemote() {
        var w = Workspace()
        let a = Entry("transactions", amount: 40000, type: "salary")
        let b = Entry("transactions", amount: 40000, type: "salary")
        w.apply(a)
        w.apply(b, local: true)
        w.duplicateSalaries = [a.id: b.id]
        #expect(w.nextBatch(avoiding: []).isEmpty)
        w.discardDuplicate(a.id)
        #expect(w.entries.map(\.id) == [b.id])
        #expect(w.queue.isEmpty)
    }
    @Test func followupNeverRepeatsWrites() {
        #expect(
            ConversationContext.resolve("And yesterday?", previous: "How much did I spend today?").contains(
                "spend"))
        #expect(ConversationContext.resolve("Aur kal?", previous: "Aaj kitna kharch hua?").contains("spend"))
        #expect(ConversationContext.resolve("and tomorrow?", previous: "Add a task").contains("Add") == false)
        let date = Date(timeIntervalSince1970: 1_797_200_000)
        let ledger = Ledger([], now: date)
        let yesterday = ConversationContext.range("and yesterday?", ledger: ledger)
        #expect(yesterday.upperBound == ledger.interval(.today).lowerBound)
    }
    @Test func sunlightAndExpiry() throws {
        let weather = try JSONDecoder().decode(
            WeatherReport.self,
            from: Data(
                #"{"current":{"temperature_2m":11,"weather_code":71,"is_day":1,"time":10000},"daily":{"sunrise":[8000],"sunset":[18000]}}"#
                    .utf8))
        #expect(weather.effect == .snow)
        #expect(weather.daylight(Date(timeIntervalSince1970: 9000)))
        #expect(!weather.daylight(Date(timeIntervalSince1970: 18000)))
        #expect(!weather.fresh(Date(timeIntervalSince1970: 20000)))
    }
}

struct ReconciliationTests {
    @Test func pairedBankColumns() throws {
        let input =
            "Posting date,Narration,Debit Amount,Credit Amount,Reference No\n2026-01-02,Lunch,450,,ABC\n2026-01-03,Work,,5000,XYZ"
        let rows = try ImportParser.csv(input, currency: "PKR", calendar: .current)
        #expect(rows.map(\.type) == ["expense", "income"])
        #expect(rows.map(\.amount) == [450, 5000])
        #expect(rows.last?["sourceRow"] == "3")
        #expect(rows.last?["importID"] == "XYZ")
        #expect(throws: Failure.self) {
            try ImportParser.csv(
                input.replacingOccurrences(of: "450,,", with: "450,12,"), currency: "PKR", calendar: .current)
        }
    }
    @Test func signTemplatesAndStatementDirection() throws {
        let input = "date,description,amount\n2026-02-13,ABC,12\n2026-02-14,Return,-12"
        #expect(
            try ImportParser.csv(input, currency: "PKR", calendar: .current, layout: .bank).map(\.type) == [
                "income", "expense",
            ])
        #expect(
            try ImportParser.csv(input, currency: "PKR", calendar: .current, layout: .card).map(\.type) == [
                "expense", "refund",
            ])
        let pdf = "Header\n2026-03-29 Train 120.00 DR\n2026-03-30 Credit 33.50 CR"
        let parsed = ImportParser.statement(pdf, currency: "PKR", calendar: .current)
        #expect(parsed.map(\.type) == ["expense", "income"])
        #expect(parsed.first?["sourceRow"] == "2")
    }
    #if DEBUG
        @Test func developmentAddressRestrictions() throws {
            let pin = Data(repeating: 65, count: 32).base64EncodedString()
            func read(_ origin: String) throws -> LabConfig? {
                let data = try JSONEncoder().encode([
                    "origin": origin, "token": String(repeating: "a", count: 64), "pin": pin,
                ])
                return LabConfig.parse(String(decoding: data, as: UTF8.self))
            }
            #expect(try read("https://192.168.10.2:3443") != nil)
            #expect(try read("https://10.0.0.2:3443/leak") == nil)
            #expect(try read("https://example.com:3443") == nil)
            #expect(try read("http://10.0.0.1:3443") == nil)
        }
    #endif
}

struct NavigationTests {
    @Test func onlyOpenSafeScreens() throws {
        let base = "https://testing.invalid"
        for (path, expected) in [
            ("/open/expense", "expense"), ("/open/finance", "finance"), ("/open/delete", nil),
            ("/open/focus/extra", nil),
        ] {
            let url = try #require(URL(string: base + path))
            #expect(LinkRoute.web(url, origin: base) == expected)
            #expect(LinkRoute.web(url, origin: "https://example.org") == nil)
        }
    }
    @Test func timestampWithFraction() {
        var entry = Entry("transactions")
        entry["date"] = "2026-01-02T00:00:00.999Z"
        #expect(entry.date > Date(timeIntervalSince1970: 1_767_312_000))
    }
    #if DEBUG
        @Test @MainActor func receiptRenderer() throws {
            let bytes = DeviceChecks.printedReceipt()
            #expect(bytes.count > 1000)
        }
    #endif
}
#if DEBUG
    @MainActor struct LocalAssistantTests {
        @Test func elioConversationalRouting() async throws {
            let store = Store(api: API(persist: false))
            for prompt in ["Hello", "Salam", "Assalam o Alaikum"] {
                let greeting = try await AIOrchestrator.answer(prompt, store: store)
                #expect(greeting.local)
                #expect(!greeting.text.contains("enable cloud"))
            }
            for prompt in ["What is the most efficient way to learn Swift?", "How does a power bank work?", "Explain budgeting for beginners"] {
                let reply = try await AIOrchestrator.answer(prompt, store: store)
                #expect(reply.text.contains("cloud AI"))
            }
            for prompt in ["Mujhe budget banana sikhao. Shuru kahan se karun?", "Budget kaise banau?", "Savings kya hoti hain?"] {
                let reply = try await AIOrchestrator.answer(prompt, store: store)
                #expect(reply.text.contains("upar On device"))
                #expect(reply.proposals.isEmpty)
            }
        }
        @Test func spendingAndHealthStayScoped() async throws {
            let store = Store(api: API(persist: false))
            let reply = try await AIOrchestrator.answer("How much did I spend yesterday?", store: store)
            #expect(reply.text.contains("PKR 0"))
            let health = try await AIOrchestrator.answer("What was my sleep?", store: store)
            #expect(health.local)
            let action = try await AIOrchestrator.answer("Log 250 ml water", store: store)
            #expect(action.proposals.first?.amount == 250)
            #expect(action.proposals.first?.kind == "water")
            let habit = try await AIOrchestrator.answer("How many habits?", store: store)
            #expect(habit.local)
            #expect(store.entries.isEmpty)
        }
        @Test func queueOfTenThousand() throws {
            var queue = Workspace()
            queue.queue = (0..<10000).map { index in
                Mutation(
                    operationId: "op\(index)", recordId: "row\(index)", kind: "tasks", baseVersion: 0,
                    deleted: false, data: [:])
            }
            let restored = try JSONDecoder().decode(Workspace.self, from: JSONEncoder().encode(queue))
            #expect(restored.queue.count == 10000)
            #expect(restored.nextBatch(avoiding: ["row0"]).first?.recordId == "row1")
        }
    }
#endif
