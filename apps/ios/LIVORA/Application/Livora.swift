import BackgroundTasks
import SwiftUI
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        InteractionFeedbackManager.defaults()
        Life.bindWidgetActions()
        WatchBridge.shared.start()
        HealthReader.shared.bootstrap()
        return true
    }
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        let path = response.notification.request.content.userInfo["route"] as? String ?? "finance"
        await Store.live.navigate(path)
    }
}
@main struct Livora: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @Environment(\.scenePhase) private var phase
    @State private var store = Store.live
    @AppStorage("appearance") var mode = "System"
    var body: some Scene {
        WindowGroup {
            RootView().environment(store)
                .environment(\.calendar, store.calendar).environment(\.timeZone, store.calendar.timeZone)
                .tint(Color.pine)
                .preferredColorScheme(mode == "Light" ? .light : mode == "Dark" ? .dark : nil)
                .onReceive(
                    NotificationCenter.default.publisher(
                        for: UIApplication.protectedDataWillBecomeUnavailableNotification)
                ) { _ in
                    guard store.signedIn, store.lockTimeout >= 0 else { return }
                    store.locked = true
                    store.route = nil
                    store.publish()
                }
                .onChange(of: phase) { _, new in
                    if new == .background {
                        store.lastInactive = .now
                        AmbientAudioManager.shared.stop()
                        if store.signedIn && !store.demo {
                            let request = BGAppRefreshTaskRequest(identifier: "app.livora.ios.refresh")
                            request.earliestBeginDate = Date.now.addingTimeInterval(1800)
                            try? BGTaskScheduler.shared.submit(request)
                        }
                    } else if new == .active {
                        store.checkLock()
                        if store.signedIn && !store.locked {
                            if !store.loading { store.schedule() }
                            Life.refresh(store)
                            Task { await FinanceMaintenance.checkAlerts(store) }
                        }
                    }
                }
        }.backgroundTask(.appRefresh("app.livora.ios.refresh")) {
            await Store.live.sync()
            await FinanceMaintenance.checkAlerts(Store.live)
        }
    }
}

struct RootView: View {
    @Environment(Store.self) var store
    @Environment(\.scenePhase) var scene
    @State var loading = true
    @State var verify = false
    var body: some View {
        @Bindable var store = store
        ZStack {
            if loading || store.loading {
                Atmosphere(intro: true)
                VStack {
                    Image("Mark").resizable().frame(width: 110, height: 110)
                    Text("LIVORA").tracking(6).font(.title.bold())
                    ProgressView().tint(.white)
                }.foregroundStyle(.white)
            } else if store.locked {
                LockScreen()
            } else if store.signedIn {
                MainTabs().id(store.generation)
                    .sheet(item: $store.route) { route in
                        Presented(route: route)
                            .modifier(PrivacyCurtain())
                            .modifier(Alerts())
                    }
            } else {
                Welcome(verify: $verify)
            }
        }.modifier(PrivacyCurtain()).modifier(Alerts())
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                guard let link = activity.webpageURL,
                    let route = LinkRoute.web(
                        link, origin: Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String)
                else { return }
                store.navigate(route)
            }
            .onOpenURL { url in
                guard url.scheme == "livora", let host = url.host else { return }
                if host == "verify" { verify = true } else { store.navigate(host) }
            }
            .task {
                guard loading else { return }
                #if DEBUG
                    let args = ProcessInfo.processInfo.arguments
                    if args.contains("-previewWelcome") && store.api.session == nil {
                        loading = false
                        return
                    }
                    if args.contains("-previewDemo") && store.api.session == nil {
                        await store.open("demo", reset: args.contains("-freshDemo"))
                    } else {
                        await store.restore()
                    }
                    if let route = args.first(where: { $0.hasPrefix("-screen=") }) {
                        store.navigate(String(route.dropFirst(8)))
                    }
                #else
                    await store.restore()
                #endif
                loading = false
                #if DEBUG
                    await DeviceChecks.run(store)
                #endif
            }
    }
}
struct PrivacyCurtain: ViewModifier {
    @Environment(\.scenePhase) var phase
    func body(content: Content) -> some View {
        content.overlay {
            if phase != .active {
                Color.deep.ignoresSafeArea().overlay { Image("Mark").resizable().frame(width: 75, height: 75) }
            }
        }
    }
}
struct Alerts: ViewModifier {
    @Environment(Store.self) var store
    func body(content: Content) -> some View {
        content.onChange(of: store.error) { _, value in if value != nil { store.feedback(.warning) } }.alert(
            "LIVORA", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })
        ) {
            Button("OK") { store.error = nil }
        } message: {
            Text(store.error ?? "")
        }
        .overlay(alignment: .top) {
            if let message = store.toast {
                Text(message).font(.subheadline.bold()).padding().background(.regularMaterial, in: Capsule())
                    .allowsHitTesting(false)
                    .task(id: message) {
                        try? await Task.sleep(for: .seconds(2))
                        if !Task.isCancelled { store.toast = nil }
                    }
            }
        }
    }
}
struct MainTabs: View {
    @Environment(Store.self) var store
    var body: some View {
        @Bindable var store = store
        TabView(selection: $store.tab) {
            Tab("Today", systemImage: "sun.max.fill", value: 0) { page { TodayView() } }
            Tab("Finance", systemImage: "wallet.bifold.fill", value: 1) { page { FinanceView() } }
            Tab("ELIO", systemImage: "circle.hexagongrid.fill", value: 2) { page { ElioView() } }
            Tab("Wellness", systemImage: "heart.fill", value: 3) { page { WellnessView() } }
            Tab("Insights", systemImage: "chart.xyaxis.line", value: 4) { page { InsightsView() } }
        }.onChange(of: store.tab) { _, _ in store.feedback(.tap) }
    }
    func page<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        NavigationStack {
            content().background { Atmosphere() }
                .navigationBarTitleDisplayMode(.inline)
                .toolbarColorScheme(.dark, for: .navigationBar)
                .toolbarBackground(.hidden, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Settings", systemImage: "gearshape") { store.route = .settings }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Quick Add", systemImage: "plus") { store.route = .quick }
                    }
                }

        }
    }
}
struct Presented: View {
    @Environment(Store.self) var store
    let route: Route
    var body: some View {
        switch route {
        case .editor(let entry): EntryEditor(entry)
        case .life(let entry): LifeEditor(entry)
        case .quick: QuickAdd().presentationDetents([.medium, .large])
        case .profile: ProfileSetup()
        case .voice: VoiceSheet()
        case .camera:
            if store.masked {
                Text("Unhide amounts on Today before reviewing receipts.")
            } else {
                ImportView(camera: true)
            }
        case .importData:
            if store.masked { Text("Unhide amounts on Today before reviewing files.") } else { ImportView() }
        default:
            NavigationStack {
                Group {
                    switch route {
                    case .settings: SettingsView()
                    case .book(let view): BookView(book: view)
                    case .affordability: AffordabilityView()
                    case .research: InvestmentView()
                    case .scenario: ScenarioView()
                    case .planner: PlannerView()
                    case .focus: FocusView()
                    case .habits: HabitsView()
                    case .journal: JournalView()
                    case .themes: Themes()
                    case .sync: SyncView()
                    case .layout: LayoutEditor()
                    case .alerts: BriefingSettings()
                    default: EmptyView()
                    }
                }.toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { store.route = nil } } }
            }
        }
    }
}
struct QuickAdd: View {
    @Environment(Store.self) var store
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Quick Add").font(.title.bold())
                    Spacer()
                    Button("Close", systemImage: "xmark") { store.route = nil }.labelStyle(.iconOnly).buttonStyle(
                        .glass)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 94))], spacing: 18) {
                    action("Expense", "minus.circle.fill", .editor(store.transaction("expense")))
                    action("Income", "plus.circle.fill", .editor(store.transaction("income")))
                    action("Salary received", "banknote", .editor(store.transaction("salary")))
                    action("Transfer", "arrow.left.arrow.right", .editor(store.transaction("transfer")))
                    action("Scan receipt", "viewfinder", .camera)
                    action("Speak", "mic.fill", .voice)
                    action("Water", "drop", .life(Entry("water", amount: 250)))
                    action("Habits", "checkmark.circle", .habits)
                    action("Task", "checklist", .life(Entry("tasks")))
                    action("Reminder", "bell", .life(Entry("reminders")))
                    action("Journal", "book", .life(Entry("journal")))
                    action("Import", "doc", .importData)
                }
            }.padding(20)
        }
    }
    func action(_ title: String, _ icon: String, _ target: Route) -> some View {
        Button {
            store.feedback(.tap)
            store.route = target
        } label: {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.title2).roundGlass()
                Text(title).font(.caption.bold()).multilineTextAlignment(.center)
            }
        }
    }
}
