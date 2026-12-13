import Foundation
import StoreKit
import StoreKitTest
import Testing

@testable import LIVORA

private final class LocalProducts {}
@MainActor @Suite(.serialized) struct MembershipTests {
    private func setupSession() throws -> SKTestSession {
        let config = try #require(
            Bundle(for: LocalProducts.self).url(forResource: "Local", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: config)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        return session
    }

    // StoreKit publishes asynchronous status changes after the test session operation returns.
    private func awaitEntitlement(_ model: Entitlements, id: String, active: Bool) async throws {
        for _ in 0..<32 {
            await model.refresh()
            guard model.active.contains(id) != active else { return }
            try await Task.sleep(for:.milliseconds(250))
        }
    }

    @Test func purchaseRenewExpireRefund() async throws {
        let session = try setupSession()
        defer {
            session.clearTransactions()
            session.resetToDefaultState()
        }
        let model = Entitlements()
        let products = try await Product.products(for: model.ids)
        #expect(products.count == 2)
        model.products = products
        let premium = try #require(model.ids.first)
        let receipt = try await session.buyProduct(identifier: premium)
        #expect(receipt.environment == .xcode)
        try await awaitEntitlement(model, id: premium, active: true)
        #expect(model.active.contains(premium))
        try session.forceRenewalOfSubscription(productIdentifier: premium)
        #expect(session.allTransactions().count >= 2)
        try session.expireSubscription(productIdentifier: premium)
        try await awaitEntitlement(model, id: premium, active: false)
        #expect(!model.active.contains(premium))
        let family = try #require(model.ids.last)
        let familyReceipt = try await session.buyProduct(identifier: family)
        try await awaitEntitlement(model, id: family, active: true)
        #expect(model.active.contains(family))
        try session.refundTransaction(identifier: UInt(familyReceipt.id))
        try await awaitEntitlement(model, id: family, active: false)
        #expect(!model.active.contains(family))
    }

    @Test func graceAndRetry() async throws {
        let session = try setupSession()
        defer {
            session.clearTransactions()
            session.resetToDefaultState()
        }
        let model = Entitlements()
        let id = try #require(model.ids.first)
        model.products = try await Product.products(for: model.ids)
        session.billingGracePeriodIsEnabled = true
        session.shouldEnterBillingRetryOnRenewal = true
        session.timeRate = .oneRenewalEveryTwoSeconds
        _ = try await session.buyProduct(identifier: id)
        for _ in 0..<44 {
            try await Task.sleep(for: .milliseconds(250))
            await model.refresh()
            if model.billing[id]?.contains("Grace period") == true { break }
        }
        #expect(model.billing[id]?.contains("Grace period") == true)
        #expect(model.active.contains(id))
        session.clearTransactions()
        session.billingGracePeriodIsEnabled = false
        session.shouldEnterBillingRetryOnRenewal = true
        _ = try await session.buyProduct(identifier: id)
        for _ in 0..<44 {
            try await Task.sleep(for: .milliseconds(250))
            await model.refresh()
            if model.billing[id]?.contains("Billing retry") == true { break }
        }
        #expect(
            model.billing[id]?.contains("Billing retry") == true, "Status was \(model.billing[id] ?? "missing")")
        #expect(!model.active.contains(id))
    }
}
