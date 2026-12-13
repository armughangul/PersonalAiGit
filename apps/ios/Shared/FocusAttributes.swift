import ActivityKit
import AppIntents
import Foundation

struct FocusAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var start: Date
        var end: Date
        var interval: ClosedRange<Date> { min(start, end)...end }
    }

    let session: String
    let isBreak: Bool
    var generation: String?
}

/// A foreground LiveActivityIntent always routes through the app process. The extension
/// has no repository, access credentials or direct access to the health store.
struct LifeWidgetAction: LiveActivityIntent {
    static var title: LocalizedStringResource { "Use LIVORA control" }
    static var supportedModes: IntentModes { .foreground }
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Command") var command: String
    @Parameter(title: "Workspace") var generation: String
    @Parameter(title: "Reference") var reference: String

    @MainActor static var dispatch: ((String, String, String) -> Void)?

    init() {}
    init(_ command: String, generation: String, reference: String = "-") {
        self.command = command
        self.generation = generation
        self.reference = reference
    }

    @MainActor func perform() async throws -> some IntentResult {
        guard let dispatch = Self.dispatch else { throw CocoaError(.featureUnsupported) }
        dispatch(command, generation, reference)
        return .result()
    }
}
