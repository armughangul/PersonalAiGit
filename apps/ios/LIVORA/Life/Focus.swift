import ActivityKit
import Foundation
import SwiftUI

extension Entry {
    var focusDuration: TimeInterval {
        let value = lifeValue
        guard value.isFinite, (1...180).contains(value) else { return 0 }
        return value * 60
    }

    var focusEnd: Date {
        if let end = Double(self["deadline"]), end.isFinite,
            abs(end - date.timeIntervalSince1970 - focusDuration) < 1.1
        {
            return Date(timeIntervalSince1970: end)
        }
        return date.addingTimeInterval(focusDuration)
    }

    func remaining(at time: Date) -> TimeInterval {
        guard kind == "focus-sessions" else { return 0 }
        let duration = focusDuration
        switch self["status"] {
        case "paused": return max(0, min(duration, Double(self["remaining"]) ?? 0))
        case "running": return max(0, min(duration, focusEnd.timeIntervalSince(time)))
        default: return 0
        }
    }

    mutating func setPaused(_ paused: Bool, at time: Date) {
        guard self["status"] == (paused ? "running" : "paused") else { return }
        let left = remaining(at: time)
        guard left > 0 else { return }
        if paused {
            self["remaining"] = String(left)
        } else {
            date = time.addingTimeInterval(left - focusDuration)
            self["deadline"] = String(time.timeIntervalSince1970 + left)
            self["remaining"] = ""
        }
        self["status"] = paused ? "paused" : "running"
    }
}

struct FocusTimeline {
    let running: [Entry]
    let expired: [Entry]

    init(_ rows: [Entry], now: Date) {
        let sessions = rows.filter {
            $0.kind == "focus-sessions" && $0["status"] == "running" && $0.focusDuration > 0
        }
        running = sessions.filter { $0.focusEnd > now }.sorted { $0.focusEnd < $1.focusEnd }
        expired = sessions.filter { $0.focusEnd <= now }
    }

    func matches(session id: String, deadline: Date) -> Bool {
        running.contains { $0.id == id && abs($0.focusEnd.timeIntervalSince(deadline)) < 0.01 }
    }
}

extension Life {
    private static var ambientSession: String?
    private static var completionTask: Task<Void, Never>?
    private static func scheduleCompletion(_ session: Entry?, in store: Store) {
        completionTask?.cancel()
        guard let session else { return }
        let generation = store.generation
        completionTask = Task { [weak store] in
            do { try await Task.sleep(for: .seconds(max(0, session.focusEnd.timeIntervalSinceNow))) } catch {
                return
            }
            guard let store, generation == store.generation, !store.locked else { return }
            reconcileFocus(store)
        }
    }

    static func currentFocus(_ store: Store) -> Entry? {
        store.items("focus-sessions").filter {
            ["running", "paused"].contains($0["status"]) && $0.focusDuration > 0
        }
        .max { $0.date < $1.date }
    }

    static func startFocus(
        _ store: Store, minutes: Int = 25, mode: String = "Focus", category: String = "Personal",
        task: Entry? = nil, ambient: String = ""
    ) {
        reconcileFocus(store)
        guard currentFocus(store) == nil else {
            store.toast = "A session is already active."
            return
        }
        guard (1...180).contains(minutes) else {
            store.error = "Choose 1 to 180 minutes."
            return
        }
        let start = Date.now
        let session = Entry(
            "focus-sessions", title: task?.title ?? mode, amount: Decimal(minutes), date: start, type: mode,
            category: category,
            extra: [
                "status": "running", "task": task?.id ?? "", "ambient": ambient,
                "deadline": String(start.timeIntervalSince1970 + Double(minutes * 60)),
            ])
        store.save(session)
        if store.error == nil { runFocus(session, store) }
    }

    private static func runFocus(_ session: Entry, _ store: Store) {
        LifeAlerts.sync(session, store)
        scheduleCompletion(session, in: store)
        if !session["ambient"].isEmpty {
            ambientSession = session.id
            AmbientAudioManager.shared.play(session["ambient"])
        }
        startActivity(session, in: store)
    }

    static func startActivity(_ session: Entry, in store: Store) {
        guard session["status"] == "running", session.focusEnd > .now, !store.locked,
            Life.settings(store)["hideActivity"] != "1",
            ActivityAuthorizationInfo().areActivitiesEnabled
        else { return }
        guard
            !Activity<FocusAttributes>.activities.contains(where: {
                $0.attributes.session == session.id
                    && abs($0.content.state.end.timeIntervalSince(session.focusEnd)) < 0.01
                    && $0.activityState == .active
            })
        else { return }
        let state = FocusAttributes.ContentState(
            start: session.focusEnd.addingTimeInterval(-session.focusDuration), end: session.focusEnd)
        let attributes = FocusAttributes(
            session: session.id, isBreak: session.type != "Focus",
            generation: store.generation.uuidString)
        do {
            _ = try Activity.request(
                attributes: attributes, content: ActivityContent(state: state, staleDate: session.focusEnd))
        } catch {
            store.toast = "Timer running. Live Activity unavailable."
        }
    }

    @concurrent private static func finishActivity(id: String) async {
        guard let activity = Activity<FocusAttributes>.activities.first(where: { $0.id == id }) else {
            return
        }
        await activity.end(nil, dismissalPolicy: .immediate)
    }

    static func reconcileFocus(_ store: Store, now: Date = .now) {
        guard store.signedIn, !store.locked else { return }
        let timeline = FocusTimeline(store.items("focus-sessions"), now: now)
        scheduleCompletion(timeline.running.first, in: store)
        if let ambientSession, !timeline.running.contains(where: { $0.id == ambientSession }) {
            AmbientAudioManager.shared.stop()
            Self.ambientSession = nil
        }
        if !timeline.expired.isEmpty {
            let finished = timeline.expired.map { row in
                var entry = row
                entry["status"] = "complete"
                return entry
            }
            store.saveAll(finished)
            if store.error == nil {
                for session in finished { LifeAlerts.cancel(session) }
                store.feedback(.focus)
                store.toast = "Session complete"
            }
        }
        var retained = Set<String>()
        let enabled = settings(store)["hideActivity"] != "1"
        for activity in Activity<FocusAttributes>.activities {
            let id = activity.attributes.session
            if enabled, timeline.matches(session: id, deadline: activity.content.state.end),
                retained.insert(id).inserted
            {
                continue
            }
            Task { [id = activity.id] in await finishActivity(id: id) }
        }
    }

    static func stopFocusServices() {
        completionTask?.cancel()
        ambientSession = nil
        AmbientAudioManager.shared.stop()
        for activity in Activity<FocusAttributes>.activities {
            Task { [id = activity.id] in await finishActivity(id: id) }
        }
    }

    static func pauseFocus(_ store: Store) {
        reconcileFocus(store)
        guard var session = currentFocus(store), session["status"] == "running" else { return }
        session.setPaused(true, at: .now)
        store.save(session)
        guard store.error == nil else { return }
        LifeAlerts.cancel(session)
        stopFocusServices()
    }

    static func resumeFocus(_ store: Store) {
        guard var session = currentFocus(store), session["status"] == "paused" else { return }
        session.setPaused(false, at: .now)
        store.save(session)
        if store.error == nil, session["status"] == "running" { runFocus(session, store) }
    }

    static func cancelFocus(_ store: Store) {
        guard let session = currentFocus(store) else { return }
        store.remove(session)
        guard store.error == nil else { return }
        LifeAlerts.cancel(session)
        stopFocusServices()
    }
}

struct FocusView: View {
    @Environment(Store.self) private var store
    @State private var mode = "Focus"
    @State private var minutes = 25
    @State private var category = "Personal"
    @State private var ambient = ""
    @State private var taskID = ""
    @State private var confirmCancel = false
    private var session: Entry? { Life.currentFocus(store) }
    private var tasks: [Entry] { store.items("tasks").filter { !$0.isComplete } }
    private var history: [Entry] {
        store.items("focus-sessions").filter { $0["status"] == "complete" && $0.focusDuration > 0 }.sorted {
            $0.date > $1.date
        }
    }
    private var total: Int {
        history.filter { $0.type == "Focus" && store.calendar.isDateInToday($0.focusEnd) }
            .reduce(0) { $0 + Int($1.lifeValue) }
    }
    private var goal: Int { Int(Life.settings(store)["focusGoal"]) ?? 90 }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 20) {
                    if let session {
                        Text(session.type).font(.headline)
                        if !session["task"].isEmpty { Text(session.title).font(.subheadline) }
                    } else {
                        Picker("Session", selection: $mode) {
                            ForEach(["Focus", "Short break", "Long break"], id: \.self) { Text($0) }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: mode) { _, value in
                            minutes = value == "Focus" ? 25 : value == "Short break" ? 5 : 15
                        }
                    }
                    if session?["status"] == "running" {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            ring(at: context.date)
                        }
                    } else {
                        ring(at: .now)
                    }
                    if session == nil {
                        Stepper("\(minutes) minutes", value: $minutes, in: 1...180)
                        TextField("Focus category", text: $category).textFieldStyle(.roundedBorder)
                        LabeledContent("Link task") {
                            Picker("Task", selection: $taskID) {
                                Text("None").tag("")
                                ForEach(tasks) { Text($0.title).tag($0.id) }
                            }.labelsHidden()
                        }
                        LabeledContent("Ambient sound") {
                            Picker("Sound", selection: $ambient) {
                                Text("Off").tag("")
                                ForEach(AmbientAudioManager.shared.sounds, id: \.self) { Text($0) }
                            }.labelsHidden()
                        }
                    } else {
                        Button("Cancel session", role: .destructive) { confirmCancel = true }
                            .confirmationDialog("Discard this session?", isPresented: $confirmCancel) {
                                Button("Discard session", role: .destructive) { Life.cancelFocus(store) }
                            }
                    }
                }.panel()
                VStack(alignment: .leading, spacing: 12) {
                    Toggle(
                        "Live Activity",
                        isOn: Binding(
                            get: {
                                Life.settings(store)["hideActivity"] != "1"
                            },
                            set: { enabled in
                                Life.set("hideActivity", enabled ? "" : "1", in: store)
                                Life.reconcileFocus(store)
                                if enabled, let session { Life.startActivity(session, in: store) }
                            }))
                    Divider()
                    Text("Daily focus").font(.headline)
                    ProgressView(value: Double(min(total, goal)), total: Double(goal)).tint(Color.pine)
                    Text("\(total) of \(goal) minutes").font(.subheadline.monospacedDigit())
                    Stepper(
                        "Daily goal",
                        value: Binding(
                            get: { goal },
                            set: {
                                Life.set("focusGoal", String($0), in: store)
                            }), in: 5...720, step: 5)
                    let week = store.calendar.lifeDays(ending: .now, count: 7)
                    HStack(alignment: .bottom) {
                        ForEach(week, id: \.self) { day in
                            let sum = history.filter {
                                $0.type == "Focus" && store.calendar.isDate($0.focusEnd, inSameDayAs: day)
                            }
                            .reduce(0) { $0 + Int($1.lifeValue) }
                            VStack(spacing: 6) {
                                Text("\(sum)").font(.caption2)
                                Capsule().fill(Color.pine.opacity(sum > 0 ? 0.9 : 0.15))
                                    .frame(width: 14, height: 5 + min(1, Double(sum) / Double(goal)) * 64)
                                Text(day, format: .dateTime.weekday(.abbreviated)).font(.caption2)
                            }.frame(maxWidth: .infinity)
                        }
                    }
                }.panel()
                VStack(alignment: .leading, spacing: 12) {
                    Text("Session history").font(.headline)
                    if history.isEmpty {
                        Text("Completed sessions will appear here.").foregroundStyle(.secondary)
                    }
                    ForEach(history) { item in
                        Divider()
                        HStack {
                            VStack(alignment: .leading) {
                                Text(item.title).font(.headline)
                                Text(
                                    item.category + " · "
                                        + item.focusEnd.formatted(date: .abbreviated, time: .shortened)
                                )
                                .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(Int(item.lifeValue)) min").monospacedDigit()
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).panel()
            }.padding()
        }
        .onAppear { Life.reconcileFocus(store) }
        .navigationTitle("Focus")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func ring(at date: Date) -> some View {
        let duration = (session?.lifeValue ?? Double(minutes)) * 60
        let left = session?.remaining(at: date) ?? duration
        let action = session == nil ? "Start" : session?["status"] == "paused" ? "Resume" : "Pause"
        return Button {
            if let session {
                if session["status"] == "paused" { Life.resumeFocus(store) } else { Life.pauseFocus(store) }
            } else {
                Life.startFocus(
                    store, minutes: minutes, mode: mode, category: category,
                    task: tasks.first { $0.id == taskID }, ambient: ambient)
            }
        } label: {
            ZStack {
                Circle().stroke(Color.pine.opacity(0.1), lineWidth: 16)
                Circle().trim(from: 0, to: left / max(1, duration))
                    .stroke(
                        AngularGradient(colors: [.sprout, .pine, .sprout], center: .center),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 8) {
                    Text(String(format: "%02d:%02d", Int(ceil(left)) / 60, Int(ceil(left)) % 60))
                        .font(.system(size: 52, weight: .medium, design: .rounded).monospacedDigit())
                        .minimumScaleFactor(0.55).lineLimit(1).padding(.horizontal, 20)
                    Label(action, systemImage: action == "Pause" ? "pause.fill" : "play.fill")
                        .font(.headline).foregroundStyle(Color.pine)
                }
            }.frame(maxWidth: 244).aspectRatio(1, contentMode: .fit).padding(8)
        }.buttonStyle(.plain).accessibilityIdentifier("focus.action")
    }
}
