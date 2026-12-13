import SwiftUI
import WatchConnectivity

@MainActor @Observable final class Link: NSObject, WCSessionDelegate {
    var state = WidgetState()
    var message = "Keep LIVORA open on iPhone."
    var sending = false
    override init() {
        super.init()
        WCSession.default.delegate = self
        WCSession.default.activate()
    }
    nonisolated func session(
        _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?
    ) {
        self.session(session, didReceiveApplicationContext: session.receivedApplicationContext)
    }
    nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        guard let data = context["today"] as? Data,
            let info = try? JSONDecoder().decode(WidgetState.self, from: data)
        else { return }
        Task { @MainActor in
            state = info
            message = info.generation.isEmpty ? "Unlock LIVORA on iPhone." : "Updated from iPhone."
            sending = false
        }
    }
    func send(_ command: String, _ value: String = "") {
        guard !sending, WCSession.default.isReachable, !state.safe(at: .now).generation.isEmpty else {
            message = "Open LIVORA on iPhone."
            return
        }
        sending = true
        message = "Check iPhone to review."
        WCSession.default.sendMessage(
            ["command": command, "value": value, "generation": state.generation], replyHandler: nil,
            errorHandler: { [weak self] _ in
                Task { @MainActor in
                    self?.message = "iPhone unavailable."
                    self?.sending = false
                }
            })
        Task {
            try? await Task.sleep(for: .seconds(2))
            sending = false
        }
    }
}
@main struct LivoraWatch: App {
    @State var link = Link()
    @State var amount = ""
    @State var cancelID: String?
    var body: some Scene {
        WindowGroup {
            TimelineView(.everyMinute) { time in
                let state = link.state.safe(at: time.date)
                List {
                    if state.generation.isEmpty {
                        Text("Unlock LIVORA on your iPhone to refresh.")
                    } else {
                        Section("Allowance") { Text(state.allowance).privacySensitive() }
                        Text(link.message).font(.footnote)
                        Section("Focus") {
                            if let interval = state.focusInterval, let id = state.focusID {
                                Text(timerInterval: interval, countsDown: true).monospacedDigit()
                                Button("Pause focus") { link.send("pause", id) }
                            } else if state.focus == "Paused", let id = state.focusID {
                                let seconds = state.pausedSeconds ?? 0
                                Text(String(format: "%02d:%02d left", seconds / 60, seconds % 60))
                                    .monospacedDigit()
                                Button("Resume focus") { link.send("resume", id) }
                            } else {
                                Button("Start 25 min") { link.send("start") }
                            }
                            if let id = state.focusID {
                                Button("Cancel session", role: .destructive) { cancelID = id }
                            }
                        }
                        Section("Expense") {
                            TextField("Amount", text: $amount)
                            Button("Review on iPhone") { link.send("expense", amount) }.disabled(
                                amount.isEmpty)
                        }
                        Section("Water") {
                            if let progress = state.waterFraction {
                                ProgressView(value: progress) { Text(state.water) }.privacySensitive()
                            }
                            Button("Log 250 mL") { link.send("water") }
                        }
                        Section("Habits") {
                            Button("Open · " + state.habits) { link.send("habit") }.privacySensitive()
                            ForEach(state.habitOptions.keys.sorted(), id: \.self) { id in
                                Button("Log " + (state.habitOptions[id] ?? "habit")) {
                                    link.send("complete", id)
                                }
                                .privacySensitive()
                            }
                        }
                    }
                }.disabled(link.sending)
                    .confirmationDialog(
                        "Discard session?",
                        isPresented: Binding(
                            get: { cancelID != nil }, set: { if !$0 { cancelID = nil } }
                        )
                    ) {
                        Button("Discard", role: .destructive) {
                            if let cancelID { link.send("cancel", cancelID) }
                        }
                    }
            }
        }
    }
}
