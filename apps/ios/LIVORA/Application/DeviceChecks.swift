#if DEBUG
    import UIKit
    import HealthKit
    import LocalAuthentication
    import VisionKit

    /// Opt-in launch check for the local demo. No input from private accounts or the camera.
    @MainActor enum DeviceChecks {
        static func run(_ store: Store) async {
            guard store.demo, !store.locked, ProcessInfo.processInfo.arguments.contains("-verifyDevice") else {
                return
            }
            let output = URL.cachesDirectory.appending(path: "livora-checks.json")
            var results = [
                "demo": store.ledger.transactions.count > 0,
                "keychainSnapshot": SharedSnapshot.read()?.generation == store.generation.uuidString,
                "cameraSupported": VNDocumentCameraViewController.isSupported,
                "deviceAuthenticationSupported": LAContext().canEvaluatePolicy(
                    .deviceOwnerAuthentication, error: nil),
                "healthKitSupported": HKHealthStore.isHealthDataAvailable(),
                "storage": false, "vision": false, "labConfigured": store.api.labMode,
            ]
            func persist() {
                try? JSONEncoder().encode(results).write(to: output, options: [.atomic, .completeFileProtection])
            }
            do {
                let directory = URL.temporaryDirectory.appending(
                    path: UUID().uuidString, directoryHint: .isDirectory)
                defer { try? FileManager.default.removeItem(at: directory) }
                let repo = try LocalRepository(directory: directory, owner: UUID().uuidString)
                var sample = Workspace()
                sample.apply(Entry("transactions", amount: 1200, type: "expense", currency: "PKR"))
                sample.apply(Entry("journal", title: "Fixture"))
                try repo.write(sample)
                let restored = try repo.load()
                results["storage"] =
                    restored.entries.count == 2 && restored.queue.count == 1
                    && Ledger(restored.entries).spent == 1200
            } catch { results["storage"] = false }
            persist()
            let bytes = printedReceipt()
            results["vision"] = await Task.detached(priority: .utility) {
                guard let text = try? ImportParser.recognize(bytes) else { return false }
                return ImportParser.receipt(text, currency: "PKR", calendar: .current)?.amount == 1250
            }.value
            persist()
            if store.api.labMode {
                results["privateHTTPS"] = await store.api.labReady()
                persist()
            }
        }

        static func printedReceipt() -> Data {
            let format = UIGraphicsImageRendererFormat()
            format.opaque = true
            format.scale = 1
            return UIGraphicsImageRenderer(size: CGSize(width: 1000, height: 600), format: format).pngData {
                context in
                UIColor.white.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 1000, height: 600))
                for (index, line) in [
                    "CORNER MARKET", "2026-12-01", "Coffee 250.00", "Lunch 1000.00", "TOTAL PKR 1250.00",
                ].enumerated() {
                    NSString(string: line).draw(
                        at: CGPoint(x: 50, y: 50 + index * 100),
                        withAttributes: [
                            .foregroundColor: UIColor.black,
                            .font: UIFont.monospacedSystemFont(ofSize: 55, weight: .medium),
                        ])
                }
            }
        }
    }
#endif
