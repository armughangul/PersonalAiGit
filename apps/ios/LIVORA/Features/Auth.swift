import LocalAuthentication
import SwiftUI

enum Gate: String, Identifiable {
    case login = "Welcome back to LIVORA."
    case register = "Create account"
    case verify = "Verify your email"
    case forgot = "Reset password"
    case reset = "Choose a password"
    var id: Self { self }
}
struct Welcome: View {
    @Environment(Store.self) var store
    @Environment(\.accessibilityReduceMotion) var reduce
    @Binding var verify: Bool
    @State private var gate: Gate?
    @State private var shown = false
    @State private var page = 0
    var body: some View {
        ZStack {
            Atmosphere(intro: true)
            VStack(spacing: 10) {
                Image("Mark").resizable().frame(width: 86, height: 86).scaleEffect(shown ? 1 : 0.8)
                Text("LIVORA  AI").font(.headline.bold()).tracking(5)
                Spacer()
                VStack(alignment: .leading, spacing: 14) {
                    Text("Your Life,\nIntelligently Managed.").font(
                        .system(.largeTitle, design: .serif, weight: .medium)
                    ).minimumScaleFactor(0.8)
                    TabView(selection: $page) {
                        Text("One place for your money, health, habits and future.").tag(0)
                        Text("Plan around real paydays and know what you can spend.").tag(1)
                        Text("Track habits, water and focus. Your wellness data stays on this device.").tag(2)
                        Text("Meet ELIO. Ask a question in English or Roman Urdu and review every action.").tag(3)
                    }.tabViewStyle(.page).frame(height: 120).multilineTextAlignment(.leading)
                    Button {
                        gate = .register
                    } label: {
                        Text("Get started").frame(maxWidth: .infinity).bold()
                    }.buttonStyle(.glassProminent).tint(Color.sprout).foregroundStyle(Color.deep).controlSize(
                        .large)
                    Button {
                        gate = .login
                    } label: {
                        Text("Continue with Email").frame(maxWidth: .infinity)
                    }.buttonStyle(.glass).controlSize(.large)
                }
                Button("Explore the demo") { Task { await store.open("demo") } }.padding(.top, 12).bold()
            }.padding(26).foregroundStyle(.white).opacity(shown ? 1 : 0)
        }.onAppear {
            withAnimation(reduce ? nil : .easeOut(duration: 0.58)) { shown = true }
            if verify {
                gate = .verify
                verify = false
            }
            #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-screen=register") { gate = .register }
                if ProcessInfo.processInfo.arguments.contains("-screen=login") { gate = .login }
            #endif
        }.onChange(of: verify) { _, on in
            if on {
                gate = .verify
                verify = false
            }
        }
        .sheet(item: $gate) { page in AuthView(page: page).modifier(PrivacyCurtain()) }
    }
}

struct AuthView: View {
    @Environment(Store.self) var store
    @Environment(\.dismiss) var dismiss
    @State var page: Gate
    @State var name = ""
    @State var email = ""
    @State var password = ""
    @State var confirm = ""
    @State var code = ""
    @State var agreed = false
    @State var busy = false
    @State var failure = ""
    @State var info = ""
    @State var cooldown = Date.distantPast
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if page == .register { TextField("Full name", text: $name).textContentType(.name) }
                    TextField("Email address", text: $email).keyboardType(.emailAddress).textContentType(
                        .emailAddress
                    ).textInputAutocapitalization(.never).autocorrectionDisabled()
                    if page == .verify || page == .reset {
                        TextField("6-digit email code", text: $code).textContentType(.oneTimeCode).keyboardType(
                            .numberPad)
                        TimelineView(.periodic(from: .now, by: 1)) { time in
                            let wait = max(0, Int(ceil(cooldown.timeIntervalSince(time.date))))
                            Button(wait > 0 ? "Resend in \(wait)s" : "Resend code") {
                                Task { await submit(resend: true) }
                            }.disabled(wait > 0 || busy)
                        }
                    }
                    if page != .verify && page != .forgot {
                        SecureField("Password", text: $password).textContentType(
                            page == .login ? .password : .newPassword)
                        if page != .login {
                            SecureField("Confirm password", text: $confirm).textContentType(.newPassword)
                            Text("Use 10 to 128 characters.").font(.caption)
                        }
                    }
                    if page == .register {
                        NavigationLink("Privacy and terms") { PolicyView() }
                        Toggle("I accept the terms and privacy policy", isOn: $agreed)
                    }
                }
                #if DEBUG
                    if store.api.labMode {
                        Text(
                            "Connected to your development Mac. Use test data. Email codes appear in the Mac’s private development outbox."
                        ).font(.footnote)
                    }
                #endif
                if !failure.isEmpty { Text(failure).foregroundStyle(.red) }
                if !info.isEmpty { Text(info).font(.callout) }
                Section {
                    Button {
                        Task { await submit() }
                    } label: {
                        if busy {
                            ProgressView()
                        } else {
                            Text(
                                page == .login
                                    ? "Continue with Email" : page == .forgot ? "Send reset code" : page.rawValue
                            ).bold()
                        }
                    }.disabled(busy)
                    if page == .login {
                        Button("Forgot password?") { go(.forgot) }
                        Button("Create Account") { go(.register) }
                        Button("Verify existing email") { go(.verify) }
                    } else {
                        Button("Back to sign in") { go(.login) }
                    }
                }
            }.navigationTitle(page.rawValue).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() }.disabled(busy) }
                }
                .interactiveDismissDisabled(busy)
        }
    }
    func go(_ gate: Gate) {
        page = gate
        password = ""
        confirm = ""
        failure = ""
        info = ""
        code = ""
    }
    func submit(resend: Bool = false) async {
        guard !busy else { return }
        busy = true
        failure = ""
        info = ""
        defer { busy = false }
        do {
            let address = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard address.contains("@"), address.count < 255 else {
                throw Failure("Enter a valid email address.")
            }
            var values = ["email": address]
            if resend || page == .forgot {
                _ = try await store.api.publicPost(page == .verify ? "resend-otp" : "forgot-password", values)
                if page == .forgot { go(.reset) }
                cooldown = Date().addingTimeInterval(60)
                info = "If eligible, check your email for a code. It expires in 10 minutes."
                return
            }
            if page == .reset || page == .verify {
                guard code.count == 6, code.allSatisfy(\.isNumber) else { throw Failure("Enter all six digits.") }
                values["code"] = code
            }
            if page == .register || page == .reset {
                guard password == confirm, (10...128).contains(password.count) else {
                    throw Failure("Check password length and confirmation.")
                }
            }
            switch page {
            case .register:
                guard agreed, !name.trimmingCharacters(in: .whitespaces).isEmpty else {
                    throw Failure("Add your name and accept the terms.")
                }
                values["name"] = name
                values["password"] = password
                _ = try await store.api.publicPost("register", values)
                go(.verify)
                cooldown = Date.now.addingTimeInterval(60)
                info = "Enter your email code within 10 minutes."
            case .reset:
                values["newPassword"] = password
                _ = try await store.api.publicPost("reset-password", values)
                go(.login)
                info = "Password updated. Sign in to continue."
            case .login, .verify:
                if page == .login { values["password"] = password }
                values["deviceName"] = "iPhone"
                let data = try await store.api.publicPost(page == .login ? "login" : "verify-email", values)
                let auth = try JSONDecoder().decode(Session.self, from: data)
                try store.api.set(auth)
                dismiss()
                await store.open(auth.userId)
            case .forgot: break
            }
        } catch { failure = error.localizedDescription }
    }
}

struct LockScreen: View {
    @Environment(Store.self) var store
    @State var password = ""
    @State var busy = false
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "lock.shield.fill").font(.largeTitle)
            Text("LIVORA is locked").font(.title2.bold())
            if !store.status.hasPrefix("Sign in again") {
                Button("Unlock with device") { Task { await store.unlock() } }.buttonStyle(.glassProminent)
            }
            if let current = store.api.session {
                SecureField("Account password", text: $password).textFieldStyle(.roundedBorder)
                Button("Sign in again") {
                    Task {
                        busy = true
                        defer {
                            busy = false
                            password = ""
                        }
                        do {
                            let data = try await store.api.publicPost(
                                "login", ["email": current.email, "password": password])
                            let session = try JSONDecoder().decode(Session.self, from: data)
                            guard current.userId == session.userId else { throw Failure("Wrong account.") }
                            try store.api.set(session)
                            store.locked = false
                            await store.resume()
                        } catch { store.error = error.localizedDescription }
                    }
                }.disabled(busy)
            }
            Button("Sign out on this device") {
                do { try store.close() } catch { store.error = error.localizedDescription }
            }
            Text("Unsynced changes stay on this device for the same account.").font(.footnote)
        }.padding()
    }
}
struct PolicyView: View {
    var body: some View {
        List {
            Section("Privacy") {
                Text(
                    "Accounts, financial records, tasks and focus sessions sync to LIVORA. Email delivery uses the configured provider. Health, journal entries, habits, wallpaper and receipt images remain on this device. Deleting the app can remove local-only data."
                )
                Text(
                    "Cloud AI is optional. Messages you send with cloud access enabled may be processed by Google Gemini. Avoid sharing health data or secrets. Conversation and memory storage have separate controls."
                )
                Text(
                    "Export your account or request deletion in Settings. Other devices may retain local copies until they reconnect or are erased."
                )
            }
            Section("Terms of use") {
                Text(
                    "Development release for personal evaluation. Review all records, calculations and extracted text before relying on them. LIVORA provides budgeting tools and educational scenarios. It does not execute trades or provide medical, credit or investment decisions."
                )
                Text(
                    "Keep your device and password secure. Only import data you are authorized to use. Back up important records separately."
                )
            }
        }.navigationTitle("Privacy and terms")
    }
}
