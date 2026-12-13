import LocalAuthentication
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

extension Store {
    func flag(_ key: String) -> Binding<Bool> {
        Binding(
            get: { self.preference(key) == "true" },
            set: {
                self.prefer(key, String($0))
                self.feedback(.toggle)
            })
    }
}
struct SettingsView: View {
    @Environment(Store.self) var store
    @AppStorage("appearance") var appearance = "System"
    @State var confirmation = ""
    @State var show = false
    @State var export = false
    @State var file = ExportFile()
    @State var busy = false
    var body: some View {
        List {
            Section(store.demo ? "Demo workspace" : store.api.session?.email ?? "Account") {
                Button {
                    store.route = .profile
                } label: {
                    Label("Profile, region and salary", systemImage: "person.crop.circle")
                }
                NavigationLink("Security and privacy") { SecurityView() }
                NavigationLink("Expense categories") { Categories() }
                NavigationLink("Sync and conflicts") { SyncView() }
                NavigationLink("ELIO and memory") { AISettings() }
            }
            Section("Personalize") {
                Picker("Appearance", selection: $appearance) {
                    ForEach(["System", "Light", "Dark"], id: \.self) { Text($0) }
                }
                NavigationLink("Background and motion") { Themes() }
                NavigationLink("Sounds and haptics") { AudioSettings() }
                NavigationLink("Customize Today") { LayoutEditor() }
                NavigationLink("Health permissions") { HealthSettingsView() }
                NavigationLink("Briefings and reminders") { BriefingSettings() }
                Button("Accessibility settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            }
            Section("Data") {
                Button("Import receipt or statement") { store.route = .importData }
                Button("Export local records, including private data") { confirm("Export local records") }
                if !store.demo { Button("Export cloud account") { confirm("Export cloud account") } }
                NavigationLink("Membership") { Membership() }
                NavigationLink("Privacy policy and terms") { PolicyView() }
                NavigationLink("Help and about") { Help() }
            }
            if store.demo { Button("Reset demo", role: .destructive) { confirm("Reset demo") } }
            Button(store.demo ? "Leave demo" : "Sign out", role: .destructive) { confirm("Sign out") }
            if !store.demo { NavigationLink("Delete account") { DeleteAccount() }.foregroundStyle(.red) }
            if busy { ProgressView() }
        }.navigationTitle("Settings").disabled(busy)
            .confirmationDialog(confirmation, isPresented: $show, titleVisibility: .visible) {
                Button(confirmation, role: confirmation.contains("Export") ? nil : .destructive) {
                    Task { await action() }
                }
            } message: {
                Text(
                    confirmation.contains("Export")
                        ? "The exported JSON file may contain sensitive information. Save it somewhere private."
                        : confirmation == "Reset demo"
                            ? "This replaces only the demonstration workspace."
                            : "\(store.workspace.queue.count) pending edits will remain on this device until you sign back in."
                )
            }
            .fileExporter(isPresented: $export, document: file, contentType: .json, defaultFilename: "LIVORA") {
                result in
                if case .failure(let e) = result { store.error = e.localizedDescription }
                file = ExportFile()
            }
    }
    func confirm(_ name: String) {
        confirmation = name
        show = true
    }
    func action() async {
        busy = true
        defer { busy = false }
        do {
            switch confirmation {
            case "Export local records":
                file.data = try JSONEncoder().encode(store.entries)
                export = true
            case "Export cloud account":
                file.data = try await store.api.send("users/me/export")
                export = true
            case "Reset demo":
                Life.reset()
                store.route = nil
                await store.open("demo", reset: true)
            default:
                if !store.demo {
                    do { try await store.api.send("auth/logout", "POST", Data("{}".utf8)) } catch {
                        store.toast = "Signed out locally. Revoke the session when online."
                    }
                }
                try store.close()
            }
        } catch { store.error = error.localizedDescription }
    }
}
struct ExportFile: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    var data = Data()
    init() {}
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
struct Help: View {
    var body: some View {
        List {
            Section("LIVORA AI · 1.0") { Text("Your Life, Intelligently Managed.") }
            Section("Getting started") {
                Text(
                    "Add a spending account under Finance. Record only money you’ve received. Use + on Today to record an expense, scan a receipt or add a task. Tap the arrow on your spending plan to review the calculation."
                )
            }
            Section("Working offline") {
                Text(
                    "Check Sync and conflicts before switching devices. Review conflicting versions one at a time. Never remove this app with unsent changes. Health and journals stay local."
                )
            }
            Section("Accessibility") {
                Text(
                    "LIVORA follows system settings for larger text, increased contrast, reduced motion and reduced transparency. Static wallpapers also stop ambient animations."
                )
            }
        }.navigationTitle("Help and about")
    }
}
struct Themes: View {
    @Environment(Store.self) var store
    @AppStorage("landscape") var selected = "Automatic"
    @AppStorage("still") var still = false
    @State var photo: PhotosPickerItem?
    var body: some View {
        List {
            Toggle("Static background", isOn: $still)
            Toggle("Tilt scenery with phone", isOn: store.flag("tilt")).disabled(still)
            #if DEBUG
                WeatherSettings()
            #endif
            ForEach(Landscape.allCases.filter { $0 != .custom }, id: \.self) { choice in
                Button {
                    selected = choice.rawValue
                    store.feedback(.tap)
                } label: {
                    HStack {
                        Text(choice.rawValue)
                        Spacer()
                        if selected == choice.rawValue { Image(systemName: "checkmark") }
                    }
                }
            }
            PhotosPicker("Choose a wallpaper", selection: $photo, matching: .images)
            if selected == Landscape.custom.rawValue {
                Button("Remove wallpaper", role: .destructive) {
                    try? FileManager.default.removeItem(at: store.directory.appending(path: "wall.jpg"))
                    selected = "Automatic"
                }
            }
        }.navigationTitle("Background")
            .task(id: photo) {
                guard let photo else { return }
                do {
                    guard let data = try await photo.loadTransferable(type: Data.self), data.count < 20_000_000,
                        let image = UIImage(data: data),
                        let file = await image.byPreparingThumbnail(ofSize: CGSize(width: 1600, height: 2800))?
                            .jpegData(compressionQuality: 0.86)
                    else { throw Failure("Choose a smaller image under 20 MB.") }
                    try file.write(
                        to: store.directory.appending(path: "wall.jpg"),
                        options: [.atomic, .completeFileProtection])
                    selected = Landscape.custom.rawValue
                } catch { store.error = error.localizedDescription }
            }
    }
}
struct AudioSettings: View {
    @AppStorage("sound") var sound = true
    @AppStorage("haptics") var haptics = true
    @AppStorage("volume") var volume = 0.35
    @AppStorage("strength") var strength = 0.48
    @AppStorage("ambient") var ambient = 0.2
    var body: some View {
        Form {
            Toggle("Sound effects", isOn: $sound)
            if sound { LabeledContent("Volume") { Slider(value: $volume) } }
            Toggle("Haptics", isOn: $haptics)
            if haptics { LabeledContent("Strength") { Slider(value: $strength) } }
            LabeledContent("Ambience") { Slider(value: $ambient) }.onChange(of: ambient) { _, v in
                AmbientAudioManager.shared.adjust(v)
            }
            Section("Events") {
                ForEach(Feedback.allCases, id: \.self) { event in
                    FeedbackSwitch(event: event)
                }
            }
            Section("Preview") {
                ForEach(Feedback.allCases, id: \.self) { event in
                    Button(event.rawValue.capitalized) { InteractionFeedbackManager.shared.play(event) }
                }
            }
        }.navigationTitle("Sounds and haptics")
    }
}
struct SyncView: View {
    @State var duplicate: String?
    @Environment(Store.self) var store
    var body: some View {
        List {
            Section("Status") {
                Text(store.demo ? "Demo data stays on this device." : store.status)
                if let date = store.workspace.lastSync { Text(date, style: .relative) }
                if !store.demo {
                    Text("\(store.workspace.queue.count) pending changes")
                    if store.syncing {
                        ProgressView()
                    } else {
                        Button("Sync now") { Task { await store.sync() } }
                    }
                }
            }
            ForEach(Array((store.workspace.duplicateSalaries ?? [:]).keys).sorted(), id: \.self) { id in
                if let local = store.entries.first(where: { $0.id == id }) {
                    Section("Possible duplicate salary") {
                        Text(
                            "This device and another device recorded similar pay. Until resolved, both may affect your balance."
                        )
                        LabeledContent("Here", value: store.money(local.amount))
                        if let remote = store.entries.first(where: {
                            $0.id == store.workspace.duplicateSalaries?[id]
                        }) {
                            LabeledContent("Synced", value: store.money(remote.amount))
                            Text(remote.date, style: .date)
                        }
                        Button("Discard unsynced copy", role: .destructive) { duplicate = id }
                    }
                }
            }
            ForEach(Array(store.workspace.conflicts.values)) { other in
                let local = store.entries.first { $0.id == other.id }
                Section(other.kind.capitalized) {
                    let keys = Set(other.data.keys).union(local?.data.keys.map { $0 } ?? []).sorted()
                    ForEach(keys, id: \.self) { key in
                        if local?[key] != other.data[key] {
                            Text(key.capitalized).bold()
                            Text("Here · " + (local?[key] ?? "Removed"))
                            Text("Server · " + (other.data[key] ?? "Removed"))
                        }
                    }
                    Button("Use server version \(other.version)") { store.resolve(other, keepLocal: false) }
                    Button("Keep this device’s version") { store.resolve(other, keepLocal: true) }
                }
            }
        }.navigationTitle("Sync")
            .confirmationDialog(
                "Keep the synced deposit and discard this local copy?",
                isPresented: Binding(
                    get: { duplicate != nil }, set: { if !$0 { duplicate = nil } }), presenting: duplicate
            ) { id in
                Button("Discard this copy", role: .destructive) { store.discardDuplicate(id) }
            }
    }
}
struct SecurityView: View {
    @Environment(Store.self) var store
    @State var devices = [DeviceSession]()
    @State var current = ""
    @State var next = ""
    @State var message = ""
    var body: some View {
        Form {
            Section("Device lock") {
                Picker(
                    "Face ID or passcode",
                    selection: Binding(
                        get: { store.lockTimeout }, set: { value in Task { await setLock(value) } })
                ) {
                    Text("Disabled").tag(-1)
                    Text("Immediately").tag(0)
                    ForEach([1, 5, 15], id: \.self) { Text("After \($0) min").tag($0 * 60) }
                }
                Toggle("Allow Siri to speak my allowance", isOn: store.flag("voiceMoney"))
                Toggle("Show money in widgets", isOn: store.flag("widgetMoney")).disabled(store.lockTimeout >= 0)
                Toggle("Show wellness and habits in widgets", isOn: store.flag("widgetLife"))
                Toggle(
                    "Local lifestyle comparisons",
                    isOn: Binding(
                        get: { store.profile["correlations"] == "true" },
                        set: { on in
                            var p = store.profile
                            p["correlations"] = String(on)
                            store.save(p)
                        }))
                Text(
                    "Financial alerts hide amounts. Receipts and health stay on this device. Usage analytics are off."
                ).font(.caption)
            }
            if !store.demo {
                NavigationLink("Change email address") { EmailChangeView() }
                Section("Change password") {
                    SecureField("Current password", text: $current)
                    SecureField("New password", text: $next)
                    Button("Update and sign out everywhere") {
                        perform("auth/change-password", ["currentPassword": current, "newPassword": next])
                    }.disabled(current.isEmpty || next.count < 10)
                }
                Section("Sessions") {
                    ForEach(devices) { device in
                        VStack(alignment: .leading) {
                            Text(device.deviceName + (device.current ? " · Here" : ""))
                            Text(device.createdAt).font(.caption)
                            if !device.current {
                                Button("Revoke", role: .destructive) {
                                    perform("auth/sessions/" + device.id, [:], logout: false)
                                }
                            }
                        }
                    }
                    Button("Sign out everywhere", role: .destructive) { perform("auth/logout-all", [:]) }
                }
            }
            if !message.isEmpty { Text(message) }
        }.task { await load() }.navigationTitle("Security")
    }
    func load() async {
        guard !store.demo else { return }
        do { devices = try await store.api.get([DeviceSession].self, "auth/sessions") } catch {
            message = error.localizedDescription
        }
    }
    func setLock(_ value: Int) async {
        do {
            if try await LAContext().evaluatePolicy(
                .deviceOwnerAuthentication, localizedReason: "Change LIVORA lock")
            {
                store.prefer("lock", String(value))
            }
        } catch { message = error.localizedDescription }
    }
    func perform(_ route: String, _ data: [String: String], logout: Bool = true) {
        Task {
            do {
                try await store.api.send(route, logout ? "POST" : "DELETE", JSONEncoder().encode(data))
                if logout { try store.close() } else { await load() }
            } catch { message = error.localizedDescription }
        }
    }
}
struct DeleteAccount: View {
    @Environment(Store.self) var store
    @State var password = ""
    @State var confirm = false
    var body: some View {
        Form {
            Text(
                "Permanently erase your server account, all synchronized data and this device’s workspace including \(store.workspace.queue.count) pending edits. Export first if you need a copy."
            )
            SecureField("Password", text: $password)
            Button("Delete account", role: .destructive) { confirm = true }.disabled(password.isEmpty)
        }.confirmationDialog("This cannot be undone.", isPresented: $confirm, titleVisibility: .visible) {
            Button("Permanently delete", role: .destructive) {
                Task {
                    do {
                        try await store.api.send(
                            "users/me", "DELETE", JSONEncoder().encode(["password": password]))
                        try store.close(erase: true)
                    } catch { store.error = error.localizedDescription }
                }
            }
        }
    }
}

struct EmailChangeView: View {
    @Environment(Store.self) private var store
    @State private var email = ""
    @State private var password = ""
    @State private var code = ""
    @State private var sent = false
    @State private var busy = false
    @State private var message = ""
    @Environment(\.dismiss) private var dismiss
    var address: String { email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    var body: some View {
        Form {
            Section("New email") {
                TextField("Email address", text: $email).keyboardType(.emailAddress).textInputAutocapitalization(
                    .never
                )
                .autocorrectionDisabled().disabled(sent)
                if sent {
                    TextField("Six-digit code", text: $code).keyboardType(.numberPad).textContentType(
                        .oneTimeCode)
                    Button("Use another address or resend") {
                        sent = false
                        code = ""
                        message = ""
                    }
                } else {
                    SecureField("Current password", text: $password).textContentType(.password)
                }
            }
            Text(
                "Verification sends a code to the new address. Changing your email signs out your other sessions."
            )
            if busy { ProgressView() }
            if !message.isEmpty { Text(message) }
            Button(sent ? "Verify and change email" : "Send verification code") { Task { await submit() } }
                .disabled(
                    sent
                        ? code.count != 6 || !code.allSatisfy(\.isNumber)
                        : password.isEmpty || !address.contains("@") || address == store.api.session?.email)
        }.disabled(busy).navigationTitle("Change email")
    }
    func submit() async {
        let generation = store.generation
        busy = true
        defer {
            busy = false
            password = ""
        }
        do {
            if sent {
                let data = try JSONEncoder().encode(["email": address, "code": code])
                let session = try await store.api.get(Session.self, "users/me/verify-email-change", "POST", data)
                guard generation == store.generation, session.userId == store.owner else { return }
                try store.api.set(session)
                store.toast = "Email updated"
                dismiss()
            } else {
                let data = try JSONEncoder().encode(["email": address, "currentPassword": password])
                try await store.api.send("users/me/change-email", "POST", data)
                sent = true
                message = "Check your new address for the verification code."
            }
        } catch { message = error.localizedDescription }
    }
}

private struct FeedbackSwitch: View {
    let event: Feedback
    @AppStorage var muted: Bool
    init(event: Feedback) {
        self.event = event
        _muted = AppStorage(wrappedValue: false, "mute." + event.rawValue)
    }
    var body: some View {
        Toggle(event.rawValue.capitalized, isOn: Binding(get: { !muted }, set: { muted = !$0 }))
    }
}
