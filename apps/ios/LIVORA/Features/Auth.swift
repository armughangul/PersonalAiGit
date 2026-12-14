import LocalAuthentication
import SwiftUI

enum Gate: Identifiable {
    case login, register, verify, forgot, reset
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
        .fullScreenCover(item: $gate) { page in AuthView(page: page).modifier(PrivacyCurtain()) }
    }
}

private extension Gate {
    var title: LocalizedStringKey {
        switch self {
        case .login: "Welcome back"
        case .register: "Create Account"
        case .forgot: "Reset password"
        case .verify: "Verify your email"
        case .reset: "Choose a password"
        }
    }
    var subtitle: LocalizedStringKey {
        switch self {
        case .login: "Sign in to pick up where you left off."
        case .register: "We’ll send a verification code to your email."
        case .forgot: "Enter your email to request a reset code."
        case .verify: "Enter the six-digit code from your email."
        case .reset: "Enter your email code and a new password."
        }
    }
    var action: LocalizedStringKey {
        switch self {
        case .login: "Continue with Email"
        case .register: "Create Account"
        case .forgot: "Send reset code"
        case .verify: "Verify email"
        case .reset: "Update password"
        }
    }
}

struct AuthView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase

    @State var page: Gate
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var code = ""
    @State private var agreed = false
    @State private var busy = false
    @State private var failure = ""
    @State private var info = ""
    @State private var cooldown = Date.distantPast
    @State private var revealed: Set<Field> = []
    @State private var invalid: Field?
    @FocusState private var focus: Field?
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize = 36
    private enum Field: Hashable { case name, email, password, confirm, code, terms }
    private var dark: Bool { scheme == .dark }
    private var panel: Color { dark ? Color(red: 0.035, green: 0.107, blue: 0.109) : .ivory }
    private var ink: Color { dark ? .white : .deep }
    private var muted: Color { ink.opacity(dark ? 0.72 : 0.7) }
    private var accent: Color { dark ? .sprout : .pine }
    private var warning: Color { dark ? Color(red: 1, green: 0.69, blue: 0.61) : Color(red: 0.66, green: 0.12, blue: 0.12) }
    private var compact: Bool { page == .register || page == .reset }
    private var motion: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.26) }

    var body: some View {
        NavigationStack {
            GeometryReader { space in
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(spacing: 0) {
                            banner
                            Spacer(minLength: compact ? 76 : 104)
                            content
                        }
                        .frame(minHeight: space.size.height)
                        .background(alignment: .top) {
                            scenery(width: space.size.width, top: space.safeAreaInsets.top)
                        }
                    }
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                    .background(panel.ignoresSafeArea())
                    .onChange(of: page) { _, _ in reader.scrollTo("header", anchor: .top) }
                    .onChange(of: failure) { _, text in
                        if !text.isEmpty {
                            withAnimation(motion) { reader.scrollTo("feedback", anchor: .center) }
                            UIAccessibility.post(notification: .announcement, argument: text)
                        }
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onChange(of: phase) { _, value in if value != .active { revealed.removeAll() } }
        }
        .interactiveDismissDisabled(busy)
    }

    private func scenery(width: CGFloat, top: CGFloat) -> some View {
        let height = max(450, width * 1.35)
        let offset = width * (compact ? -0.32 : -0.17)
        return ZStack(alignment: .top) {
            Image("Alpine").resizable().scaledToFill().frame(width: width, height: width * 2.17)
                .offset(y: offset)
            LinearGradient(stops: [
                .init(color: .black.opacity(0.63), location: 0),
                .init(color: .black.opacity(0.32), location: 0.18),
                .init(color: .clear, location: 0.38),
                .init(color: panel, location: 1),
            ], startPoint: .top, endPoint: .bottom)
        }
        .frame(width: width, height: height, alignment: .top).clipped()
        .offset(y: -top)
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private var banner: some View {
        HStack(spacing: 7) {
            Image("Mark").resizable().frame(width: 42, height: 42)
            Text(verbatim: "LIVORA AI").font(.system(size: 15, weight: .bold)).tracking(3.5)
        }
        .foregroundStyle(.white).shadow(color: .black.opacity(0.22), radius: 5, y: 2)
        .frame(maxWidth: .infinity, minHeight: 46)
        .overlay(alignment: .leading) {
            Button {
                if page == .login || page == .register { dismiss() } else { go(.login) }
            } label: {
                Image(systemName: "chevron.backward").font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.22), in: Circle())
                    .overlay(Circle().strokeBorder(.white.opacity(0.34)))
            }
            .buttonStyle(.plain).foregroundStyle(.white).disabled(busy)
            .accessibilityLabel("Back").accessibilityIdentifier("auth.back")
        }
        .padding(.horizontal, 20).padding(.top, 8).id("header")
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 7) {
                Text(page.title).font(.system(size: titleSize, weight: .medium, design: .serif))
                    .accessibilityAddTraits(.isHeader)
                Text(page.subtitle).font(.subheadline).foregroundStyle(muted)
            }
            .padding(.bottom, compact ? 22 : 28)
            VStack(spacing: 13) {
                if page == .register {
                    field(.name, "Full name", "person", $name, .name)
                }
                field(.email, "Email address", "envelope", $email, .emailAddress)
                if page == .verify || page == .reset {
                    field(.code, "6-digit email code", "number", $code, .oneTimeCode)
                    TimelineView(.periodic(from: .now, by: 1)) { time in
                        let wait = max(0, Int(ceil(cooldown.timeIntervalSince(time.date))))
                        Button {
                            focus = nil
                            Task { await submit(resend: true) }
                        } label: {
                            Group {
                                if wait > 0 { Text("Resend in \(wait)s") } else { Text("Resend code") }
                            }.frame(minHeight: 44)
                        }
                        .font(.subheadline.weight(.semibold)).disabled(wait > 0 || busy)
                        .accessibilityIdentifier("auth.resend")
                    }
                }
                if page != .verify && page != .forgot {
                    field(.password, "Password", "lock", $password, page == .login ? .password : .newPassword)
                    if compact {
                        field(.confirm, "Confirm password", "lock.badge.checkmark", $confirm, .newPassword)
                        Label("Use 10 to 128 characters.", systemImage: validLength ? "checkmark.circle.fill" : "info.circle")
                            .font(.footnote).foregroundStyle(validLength ? accent : muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .disabled(busy)
            if page == .register { consent.padding(.top, 8) }
            if page == .login {
                Button("Forgot password?") { go(.forgot) }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(accent)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .trailing)
                    .accessibilityIdentifier("auth.forgot")
            }
            #if DEBUG
                if store.api.labMode {
                    Text("Connected to your development Mac. Email codes appear in its private outbox.")
                        .font(.footnote).foregroundStyle(muted).padding(.vertical, 8)
                }
            #endif
            if !failure.isEmpty || !info.isEmpty {
                Label {
                    Text(failure.isEmpty ? info : failure).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: failure.isEmpty ? "envelope.badge" : "exclamationmark.circle.fill")
                }
                .font(.subheadline).foregroundStyle(failure.isEmpty ? accent : warning)
                .padding(.vertical, 12).id("feedback").accessibilityIdentifier("auth.feedback")
            }
            Button { runSubmit() } label: {
                HStack(spacing: 10) {
                    if busy {
                        ProgressView().tint(dark ? Color.deep : .white)
                    } else {
                        Text(page.action)
                        Image(systemName: "arrow.forward").font(.subheadline.bold())
                    }
                }
                .font(.headline).padding(.horizontal).frame(maxWidth: .infinity, minHeight: 56)
                .foregroundStyle(dark ? Color.deep : .white)
                .background(dark ? Color.sprout : Color.pine, in: Capsule())
            }
            .buttonStyle(.plain).padding(.top, 16).accessibilityIdentifier("auth.submit")
            footer.padding(.top, 14)
        }
        .buttonStyle(.plain).tint(accent).foregroundStyle(ink)
        .disabled(busy)
        .padding(.horizontal, 25).padding(.top, 30).padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 36, topTrailingRadius: 36)
                .fill(panel)
        }
    }

    private var validLength: Bool { (10...128).contains(password.utf16.count) }

    private var consent: some View {
        let layout = textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            Button {
                agreed.toggle()
                clearError()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: agreed ? "checkmark.square.fill" : "square")
                        .font(.title2).foregroundStyle(invalid == .terms ? warning : agreed ? accent : muted)
                    Text(textSize.isAccessibilitySize ? "I agree" : "I agree to the").foregroundStyle(muted)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("I accept the terms and privacy policy")
            .accessibilityAddTraits(agreed ? .isSelected : [])
            .accessibilityIdentifier("auth.consent")
            NavigationLink {
                PolicyView().toolbar(.visible, for: .navigationBar)
            } label: {
                Text("Terms & Privacy Policy").underline().fontWeight(.semibold)
                    .foregroundStyle(accent).padding(.leading, 4).frame(minHeight: 44)
            }
            .accessibilityIdentifier("auth.policy")
        }
        .font(.subheadline).fixedSize(horizontal: false, vertical: true)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            if page == .login || page == .register {
                let login = page == .login
                Button { go(login ? .register : .login) } label: {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 5) { switchLabel(login) }.fixedSize(horizontal: true, vertical: false)
                        VStack(spacing: 4) { switchLabel(login) }
                    }
                    .font(.subheadline).multilineTextAlignment(.center)
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .accessibilityIdentifier("auth.switch")
                if login {
                    Button("Verify existing email") { go(.verify) }
                        .font(.footnote.weight(.medium)).foregroundStyle(muted)
                        .frame(minHeight: 44).accessibilityIdentifier("auth.verify")
                }
            } else {
                Button("Back to sign in") { go(.login) }
                    .foregroundStyle(accent).font(.subheadline.bold()).frame(minHeight: 44)
                    .accessibilityIdentifier("auth.switch")
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func switchLabel(_ login: Bool) -> some View {
        Text(login ? "New to LIVORA?" : "Already have an account?").foregroundStyle(muted)
        Text(login ? "Create Account" : "Sign in").fontWeight(.bold).foregroundStyle(accent)
    }

    private func field(
        _ kind: Field, _ label: LocalizedStringKey, _ icon: String, _ value: Binding<String>,
        _ contentType: UITextContentType
    ) -> some View {
        let active = focus == kind
        let secure = kind == .password || kind == .confirm
        let visible = revealed.contains(kind)
        let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)
        return HStack(spacing: 13) {
            Image(systemName: icon).font(.body.weight(.medium)).dynamicTypeSize(...DynamicTypeSize.xxxLarge).foregroundStyle(active ? accent : muted)
                .frame(width: textSize.isAccessibilitySize ? 32 : 22).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if !value.wrappedValue.isEmpty {
                    Text(label).font(.caption2.weight(.medium)).foregroundStyle(active ? accent : muted)
                        .accessibilityHidden(true)
                }
                Group {
                    if secure {
                        PasswordInput(
                            text: value,
                            visible: visible, contentType: contentType, identifier: "auth.\(kind)",
                            prompt: kind == .confirm ? String(localized: "Confirm password") : String(localized: "Password"),
                            tint: accent, ink: ink, muted: muted, hasNext: next(kind) != nil
                        ) { advance(kind) }
                        .focused($focus, equals: kind)
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        TextField(label, text: value, prompt: Text(label).foregroundColor(muted))
                            .textContentType(contentType).focused($focus, equals: kind)
                            .textInputAutocapitalization(kind == .name ? .words : .never)
                            .autocorrectionDisabled().textFieldStyle(.plain)
                            .keyboardType(kind == .email ? .emailAddress : kind == .code ? .numberPad : .default)
                            .submitLabel(next(kind) == nil ? .go : .next)
                            .onSubmit { advance(kind) }
                            .accessibilityIdentifier("auth.\(kind)")
                    }
                }
                .privacySensitive()
                .onChange(of: value.wrappedValue) { _, _ in clearError() }
            }
            if secure {
                Button {
                    if visible { revealed.remove(kind) } else { revealed.insert(kind) }
                } label: {
                    Image(systemName: visible ? "eye.slash" : "eye").foregroundStyle(muted)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel(visible ? "Hide password" : "Show password")
                .accessibilityIdentifier("auth.reveal.\(kind)")
            }
        }
        .padding(.leading, 17).padding(.trailing, secure ? 6 : 16).padding(.vertical, 6)
        .frame(minHeight: 58)
        .background(dark ? Color.white.opacity(0.065) : .white, in: shape)
        .overlay(shape.strokeBorder(invalid == kind ? warning : active ? accent : ink.opacity(0.14),
                                    lineWidth: active || invalid == kind ? 1.5 : 1))
        .contentShape(shape).onTapGesture { focus = kind }
        .animation(motion, value: active)
    }

    private func advance(_ kind: Field) {
        if let item = next(kind) { focus = item } else { runSubmit() }
    }

    private func next(_ kind: Field) -> Field? {
        switch kind {
        case .name: .email
        case .email: page == .forgot ? nil : page == .verify || page == .reset ? .code : .password
        case .password: compact ? .confirm : nil
        case .code: page == .reset ? .password : nil
        default: nil
        }
    }

    private func runSubmit() {
        focus = nil
        Task { await submit() }
    }

    private func clearError() {
        failure = ""
        invalid = nil
    }

    private func go(_ gate: Gate) {
        focus = nil
        revealed.removeAll()
        password = ""
        confirm = ""
        code = ""
        agreed = false
        clearError()
        info = ""
        withAnimation(motion) { page = gate }
    }

    private func submit(resend: Bool = false) async {
        guard !busy else { return }
        busy = true
        clearError()
        info = ""
        defer { busy = false }
        do {
            let address = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let displayName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if page == .register && !(1...100).contains(displayName.utf16.count) {
                invalid = .name
                throw Failure("Enter your name using up to 100 characters.")
            }
            guard address.utf16.count < 255, address.wholeMatch(of: /[^@\s]+@[^@\s]+\.[^@\s]+/) != nil else {
                invalid = .email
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
                guard code.wholeMatch(of: /[0-9]{6}/) != nil else {
                    invalid = .code
                    throw Failure("Enter all six digits.")
                }
                values["code"] = code
            }
            if compact && !validLength {
                invalid = .password
                throw Failure("Use 10 to 128 characters for your password.")
            }
            if compact && password != confirm {
                invalid = .confirm
                throw Failure("Your passwords don’t match.")
            }
            if page == .login && password.isEmpty {
                invalid = .password
                throw Failure("Enter your password.")
            }
            switch page {
            case .register:
                guard agreed else {
                    invalid = .terms
                    throw Failure("Please accept the terms and privacy policy.")
                }
                values["name"] = displayName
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
        } catch is URLError {
            failure = "Can’t connect right now. Check your internet connection and try again."
        } catch {
            failure = error.localizedDescription
        }
    }
}

// Keep one input alive while revealing a password. Removing a SecureField can
// trigger an iOS password-save prompt before the user has even submitted.
private struct PasswordInput: UIViewRepresentable {
    @Binding var text: String
    let visible: Bool
    let contentType: UITextContentType
    let identifier: String
    let prompt: String
    let tint: Color
    let ink: Color
    let muted: Color
    let hasNext: Bool
    let submit: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.edited), for: .editingChanged)
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.spellCheckingType = .no
        field.smartQuotesType = .no
        field.smartDashesType = .no
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.input = self
        field.accessibilityIdentifier = identifier
        field.accessibilityLabel = prompt
        field.textContentType = contentType
        field.returnKeyType = hasNext ? .next : .go
        field.tintColor = UIColor(tint)
        field.textColor = UIColor(ink)
        field.attributedPlaceholder = NSAttributedString(string: prompt, attributes: [.foregroundColor: UIColor(muted)])
        if field.isSecureTextEntry == visible {
            let selection = field.selectedTextRange
            field.isSecureTextEntry = !visible
            field.text = text
            field.selectedTextRange = selection
        } else if field.text != text {
            field.text = text
        }
    }

    @MainActor final class Coordinator: NSObject, UITextFieldDelegate {
        var input: PasswordInput
        init(_ input: PasswordInput) { self.input = input }
        @objc func edited(_ field: UITextField) { input.text = field.text ?? "" }
        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            input.submit()
            return false
        }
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
