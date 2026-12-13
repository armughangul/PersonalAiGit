import CryptoKit
import Foundation

/// Only runs against the development service on this Mac. No credentials reach stdout.
@main struct LocalCheck {
  struct Code: Decodable { let code: String }
  @MainActor static func main() async throws {
    let bridge = ProcessInfo.processInfo.environment["LIVORA_LAB"] != nil
    let client = API(base: bridge ? nil : "http://localhost:3000", persist: false)
    #if DEBUG
      if bridge && !client.labMode { throw Failure("Refusing unrecognized bridge") }
    #endif
    let email = UUID().uuidString.lowercased() + "@example.test"
    let password = UUID().uuidString
    let hash = SHA256.hash(data: Data(email.utf8)).map { String(format: "%02x", $0) }.joined()
    let outbox = URL(fileURLWithPath: "backend/.local/outbox/" + hash + ".json")
    _ = try await client.publicPost(
      "register", ["email": email, "name": "Integration", "password": password])
    let otp = try JSONDecoder().decode(Code.self, from: Data(contentsOf: outbox))
    let data = try await client.publicPost(
      "verify-email", ["email": email, "code": otp.code, "deviceName": "Swift integration"])
    let auth = try JSONDecoder().decode(Session.self, from: data)
    try client.set(auth)
    let cleanup = try JSONEncoder().encode(["password": password])
    do {
      let sessions = try await client.get([DeviceSession].self, "auth/sessions")
      guard sessions.contains(where: { $0.current }) else { throw Failure("Session mismatch") }
      var workspace = Workspace()
      let account = Entry(
        "accounts", title: "Local check", amount: 5000, type: "bank", currency: "PKR")
      workspace.apply(
        Entry(
          "profiles", id: auth.userId, title: "Integration", currency: "PKR",
          extra: ["timezone": "Asia/Karachi"]))
      workspace.apply(account)
      workspace.apply(
        Entry(
          "transactions", title: "Lunch", amount: 2500, type: "expense", account: account.id,
          currency: "PKR"))
      struct Versions: Decodable { let versions: [Int] }
      let batch = try JSONEncoder().encode(["mutations": Array(workspace.queue.prefix(2))])
      for _ in 0..<2 {
        let ack = try await client.get(Versions.self, "sync/batch", "POST", batch)
        guard ack.versions == [1, 1] else { throw Failure("Batch retry mismatch") }
      }
      for op in workspace.queue.dropFirst(2) {
        let body = try JSONEncoder().encode(op)
        for _ in 0..<(op.kind == "transactions" ? 6 : 1) {
          let ack = try await client.get(Ack.self, "sync/push", "POST", body)
          guard ack.version == 1 else { throw Failure("Unexpected version") }
        }
      }
      let page = try await client.get(Page.self, "sync/pull?cursor=0")
      var restored = Workspace()
      for row in page.records { restored.receive(row) }
      let report = Ledger(restored.entries)
      guard report.transactions.count == 1, report.available == 2500, report.spent == 2500 else {
        throw Failure("Swift ledger and server disagree")
      }
      let updated = UUID().uuidString.lowercased() + "@example.test"
      let payload = try JSONEncoder().encode(["email": updated, "currentPassword": password])
      try await client.send("users/me/change-email", "POST", payload)
      let digest = SHA256.hash(data: Data(updated.utf8)).map { String(format: "%02x", $0) }.joined()
      let file = URL(fileURLWithPath: "backend/.local/outbox/" + digest + ".json")
      let next = try JSONDecoder().decode(Code.self, from: Data(contentsOf: file))
      let verify = try JSONEncoder().encode(["email": updated, "code": next.code])
      let session = try await client.get(
        Session.self, "users/me/verify-email-change", "POST", verify)
      guard session.userId == auth.userId, session.email == updated else {
        throw Failure("Verified email mismatch")
      }
      try client.set(session)
      try? FileManager.default.removeItem(at: file)
      print("Batch replay and verified email change passed.")
      print(
        "Swift → Nest → Postgres → Swift verified. Email, OTP, session, profile, account and 6 delivery attempts produced 1 expense."
      )
    } catch {
      _ = try? await client.send("users/me", "DELETE", cleanup)
      throw error
    }
    try await client.send("users/me", "DELETE", cleanup)
    try? FileManager.default.removeItem(at: outbox)
    print("Removed isolated integration account.")
  }
}
