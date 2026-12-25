import AVFAudio
import SwiftUI

struct Orb: View {
    let state: String
    @Environment(\.accessibilityReduceMotion) var reduce
    @Environment(\.scenePhase) var phase
    var body: some View {
        TimelineView(
            .animation(
                minimumInterval: 1 / 24,
                paused: reduce || phase != .active || ProcessInfo.processInfo.isLowPowerModeEnabled)
        ) { time in
            let t = time.date.timeIntervalSinceReferenceDate
            let hue: Color =
                state == "Error" ? .orange : state == "Offline" ? .gray : state == "Review" ? .yellow : .sprout
            ZStack {
                Circle().fill(
                    RadialGradient(
                        colors: [.white, hue, .teal, Color.deep], center: .topLeading, startRadius: 1,
                        endRadius: 115))
                ForEach(0..<5, id: \.self) { i in
                    Ellipse().stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.82), .clear, hue], startPoint: .leading, endPoint: .trailing
                        ), lineWidth: 1.3
                    )
                    .scaleEffect(x: 0.75 + 0.22 * cos(t + Double(i)), y: 0.95)
                    .rotationEffect(.radians(t * (state == "Thinking" ? 1.8 : 0.32) + Double(i)))
                }
                Image("Mark").resizable().frame(width: 51, height: 51)
            }.shadow(color: hue.opacity(0.44), radius: 15)
                .scaleEffect(0.95 + sin(t * (state == "Listening" ? 5 : 1.8)) * 0.05)
        }.frame(width: 96, height: 96).accessibilityLabel("ELIO, " + state)
    }
}
struct ElioView: View {
    @Environment(Store.self) var store
    @FocusState private var composing: Bool
    @State private var aiSettings = false
    @State var history = false
    @State var thread = ""
    @State var pending = [Entry]()
    @State var busy = false
    @State var issue = ""
    @State var speech = AVSpeechSynthesizer()
    @State var request: Task<Void, Never>?
    @State var speaking = false
    @State var ephemeral = [Entry]()
    @State var editing: Entry?
    var messages: [Entry] {
        (store.items("ai-messages") + ephemeral).filter { $0["thread"] == thread }.sorted { $0.date < $1.date }
    }
    var state: String {
        busy
            ? "Thinking"
            : speaking
                ? "Speaking"
                : (!issue.isEmpty
                    ? "Error"
                    : !pending.isEmpty
                        ? "Review" : store.offline ? "Offline" : messages.isEmpty ? "Idle" : "Ready")
    }
    var body: some View {
        @Bindable var store = store
        VStack(spacing: 10) {
            HStack {
                Button("History", systemImage: "clock.arrow.circlepath") { composing = false; history = true }
                Spacer()
                Button {
                    composing = false
                    aiSettings = true
                } label: {
                    Label(store.demo || store.preference("cloud") != "true" ? "On device" : "Cloud enabled",
                          systemImage: "chevron.down.circle").font(.caption.bold())
                }.accessibilityHint("Open ELIO settings")
                Spacer()
                Button("New", systemImage: "square.and.pencil") { open(UUID().uuidString) }
            }.foregroundStyle(.white).font(.subheadline).disabled(busy)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 14) {
                        Button {
                            openVoice()
                        } label: {
                            Orb(state: state)
                        }.padding(.top, 8)
                        if messages.isEmpty {
                            Text("How can I help?").font(.system(.largeTitle, design: .serif)).foregroundStyle(
                                .white
                            ).shadow(radius: 5)
                            ForEach(
                                [
                                    "How much can I spend today?",
                                    "Meri salary mein se kitne paise remaining hain?",
                                    "What bills are due this week?", "Give me my daily briefing",
                                ], id: \.self
                            ) { text in
                                Button {
                                    store.draft = text
                                    ask()
                                } label: {
                                    HStack {
                                        Text(text).multilineTextAlignment(.leading)
                                        Spacer()
                                        Image(systemName: "arrow.up.right")
                                    }.panel()
                                }.buttonStyle(.plain).disabled(busy)
                            }
                        }
                        ForEach(messages) { message in
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(message.type == "user" ? "You" : "ELIO").font(.caption.bold())
                                        .foregroundStyle(Color.pine)
                                    Spacer()
                                    Button(
                                        speaking ? "Stop" : "Speak",
                                        systemImage: speaking ? "stop.fill" : "speaker.wave.2"
                                    ) { speak(message.notes) }.labelStyle(.iconOnly).disabled(store.masked)
                                }
                                Text(store.masked ? "Hidden in privacy mode" : message.notes).textSelection(
                                    .enabled)
                            }.panel()
                        }
                        if busy {
                            HStack {
                                ProgressView()
                                Button("Cancel") {
                                    request?.cancel()
                                    busy = false
                                }
                            }.panel()
                        }
                        if !issue.isEmpty { Text(issue).panel() }
                        if !pending.isEmpty {
                            VStack(alignment: .leading, spacing: 13) {
                                Text("Review before saving").bold()
                                ForEach(pending) { entry in
                                    Button {
                                        editing = entry
                                    } label: {
                                        HStack {
                                            Text(entry.displayName)
                                            Spacer()
                                            if entry.amount > 0 { Text(store.money(entry.amount)) }
                                            Image(systemName: "chevron.right")
                                        }
                                    }
                                }
                                Button("Discard remaining", role: .destructive) { pending = [] }
                            }.panel()
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                }
                .contentShape(Rectangle())
                .simultaneousGesture(TapGesture().onEnded { composing = false })
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: messages.count + pending.count) { _, _ in proxy.scrollTo("bottom") }
                .onChange(of: issue) { _, value in
                    if !value.isEmpty { proxy.scrollTo("bottom") }
                }
            }
            HStack {
                Button("Voice entry", systemImage: "mic.fill") { openVoice() }.labelStyle(.iconOnly)
                TextField("Ask ELIO", text: $store.draft, axis: .vertical).lineLimit(1...5)
                    .focused($composing)
                if composing {
                    Button("Hide keyboard", systemImage: "keyboard.chevron.compact.down") {
                        composing = false
                    }.labelStyle(.iconOnly).frame(minWidth: 40, minHeight: 40)
                }
                Button("Send", systemImage: "arrow.up.circle.fill") { ask() }.font(.title).labelStyle(.iconOnly)
                    .disabled(busy || store.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }.padding(.horizontal).padding(.vertical, 10).background(
                .regularMaterial, in: .rect(cornerRadius: 28))
        }.padding(.horizontal, 16).padding(.bottom, 6).navigationTitle("ELIO")
            .sheet(isPresented: $aiSettings) {
                NavigationStack {
                    AISettings().toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { aiSettings = false }
                        }
                    }
                }
            }
            .sheet(isPresented: $history) {
                ChatHistory { key in
                    open(key)
                    history = false
                }
            }
            .sheet(item: $editing, onDismiss: reviewSaved) { row in
                if ["reminders", "water", "tasks"].contains(row.kind) {
                    LifeEditor(row)
                } else {
                    EntryEditor(row)
                }
            }
            .onChange(of: store.requestedBriefing, initial: true) { _, value in
                if value != nil && !busy {
                    if thread.isEmpty { open(UUID().uuidString) }
                    store.requestedBriefing = nil
                    ask()
                }
            }
            .onChange(of: store.masked) { _, hidden in
                if hidden {
                    speech.stopSpeaking(at: .immediate)
                    pending = []
                    speaking = false
                }
            }
            .onDisappear {
                speech.stopSpeaking(at: .immediate)
                speaking = false
            }
            .onAppear {
                if thread.isEmpty { open(store.items("ai-messages").last?["thread"] ?? UUID().uuidString) }
            }
    }
    func reviewSaved() {
        let confirmed = pending.filter { row in store.entries.contains { $0.id == row.id } }
        if !confirmed.isEmpty {
            let actual = store.entries.filter { entry in confirmed.contains(where: { $0.id == entry.id }) }
            pending.removeAll { confirmed.contains($0) }
            append("Saved " + actual.map(\.displayName).joined(separator: ", "), user: false)
        }
    }
    func openVoice() {
        composing = false
        speech.stopSpeaking(at: .immediate)
        speaking = false
        store.route = .voice
    }
    func open(_ id: String) {
        composing = false
        thread = id
        pending = []
        issue = ""
        ephemeral = []
    }
    func append(_ text: String, user: Bool, local: Bool = false) {
        var row = Entry("ai-messages", type: user ? "user" : "assistant", notes: text, extra: ["thread": thread])
        if !local && store.preference("syncChat") == "true" { row["consent"] = "true" }
        if store.preference("chat") == "off" { ephemeral.append(row) } else { store.save(row) }
    }
    func ask() {
        composing = false
        let prompt = store.draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !busy, !prompt.isEmpty, prompt.count <= 2000 else {
            issue = "Use 1–2,000 characters."
            return
        }
        if store.masked {
            issue = "Turn off privacy mode to chat."
            return
        }
        issue = ""
        pending = []
        busy = true
        store.draft = ""
        store.feedback(.activate)
        let resolved = ConversationContext.resolve(
            prompt, previous: messages.last(where: { $0.type == "user" })?.notes)
        let privateIntent = [
            "water", "sleep", "habit", "workout", "step", "pani", "paani", "neend", "health", "wellness", "mood",
            "medical", "journal", "medicine", "heart", "weight", "exercise", "task", "kaam",
        ].contains(where: prompt.lowercased().contains)
        append(prompt, user: true, local: privateIntent)
        let generation = store.generation
        request = Task {
            defer { if !Task.isCancelled { busy = false } }
            do {
                let response = try await AIOrchestrator.answer(resolved, store: store)
                guard !Task.isCancelled, store.generation == generation else { return }
                append(response.text, user: false, local: response.local)
                pending = response.proposals
                store.feedback(.response)
            } catch {
                if !Task.isCancelled {
                    issue = error.localizedDescription
                    store.draft = prompt
                }
            }
        }
    }
    func speak(_ text: String) {
        if speech.isSpeaking {
            speech.stopSpeaking(at: .immediate)
            speaking = false
            return
        }
        speech.speak(AVSpeechUtterance(string: text))
        speaking = true
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            while speech.isSpeaking { try? await Task.sleep(for: .milliseconds(300)) }
            speaking = false
        }
    }
}
struct ChatHistory: View {
    @Environment(Store.self) var store
    @State var query = ""
    let select: (String) -> Void
    var body: some View {
        NavigationStack {
            let messages = store.items("ai-messages")
            let threads = Dictionary(grouping: messages, by: { $0["thread"] })
            List {
                if messages.isEmpty { Text("No saved conversations.") }
                ForEach(threads.keys.sorted(), id: \.self) { key in
                    if let group = threads[key],
                        query.isEmpty
                            || group.contains(where: { $0.notes.localizedCaseInsensitiveContains(query) })
                    {
                        Button(store.masked ? "Hidden" : (group.first?.notes ?? "Conversation")) { select(key) }
                            .swipeActions {
                                Button("Delete", role: .destructive) {
                                    group.forEach(store.remove)
                                    select(UUID().uuidString)
                                }
                            }
                    }
                }
            }.navigationTitle("Conversations").searchable(text: $query)
        }
    }
}
struct VoiceSheet: View {
    @Environment(Store.self) var store
    @State var input = VoiceInput()
    @FocusState private var editingTranscript: Bool
    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Orb(state: input.listening ? "Listening" : "Idle")
                Text("Speech may use Apple servers if on-device recognition is unavailable.").font(.footnote)
                Button(input.listening ? "Stop listening" : "Start speaking") {
                    editingTranscript = false
                    if input.listening {
                        input.stop()
                    } else {
                        Task { await input.start(roman: store.profile["language"] == "Roman Urdu") }
                    }
                }.buttonStyle(.glassProminent).disabled(input.starting)
                if !input.error.isEmpty { Text(input.error) }
                TextField("Edit your words", text: $input.transcript, axis: .vertical).lineLimit(2...7)
                    .textFieldStyle(.roundedBorder).focused($editingTranscript)
                    .toolbar {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            Button("Done") { editingTranscript = false }
                        }
                    }
                Button("Review in ELIO") {
                    store.draft = input.transcript
                    store.tab = 2
                    store.route = nil
                }.disabled(input.transcript.isEmpty || input.listening || input.starting)
            }.padding().navigationTitle("Voice entry")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { input.stop(); store.route = nil }
                    }
                }
        }.onDisappear { input.stop() }
    }
}
