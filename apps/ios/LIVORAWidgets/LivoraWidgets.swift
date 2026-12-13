import AppIntents
import SwiftUI
import WidgetKit

enum Metric: String, AppEnum {
    case quick, allowance, salary, countdown, goals, tasks, habits, water, focus, activity
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Today" }
    static var caseDisplayRepresentations: [Metric: DisplayRepresentation] {
        [
            .quick: "Quick expense", .allowance: "Daily allowance", .salary: "Remaining salary",
            .countdown: "Next salary", .goals: "Saving goals", .tasks: "Tasks", .habits: "Habits",
            .water: "Water", .focus: "Focus", .activity: "Activity",
        ]
    }
    var details: (String, String, String, KeyPath<WidgetState, String>?) {
        switch self {
        case .quick: ("Add expense", "plus.circle", "expense", nil)
        case .allowance: ("Daily allowance", "sunrise", "finance", \.allowance)
        case .salary: ("Salary left", "wallet.pass", "finance", \.salary)
        case .countdown: ("Payday", "calendar", "finance", \.countdown)
        case .goals: ("Saving goals", "target", "goals", \.goals)
        case .tasks: ("Tasks", "list.bullet", "planner", \.tasks)
        case .habits: ("Habits", "checkmark.circle", "habit", \.habits)
        case .water: ("Water", "drop.fill", "water", \.water)
        case .focus: ("Focus", "timer", "focus", \.focus)
        case .activity: ("Steps", "figure.walk", "wellness", \.activity)
        }
    }
}
struct SelectMetric: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Today in LIVORA" }
    @Parameter(title: "Show", default: .quick) var metric: Metric
}
struct Moment: TimelineEntry {
    var date: Date
    var metric: Metric
    var state: WidgetState
}
struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> Moment {
        .init(date: .now, metric: .quick, state: WidgetState())
    }
    func snapshot(for configuration: SelectMetric, in context: Context) async -> Moment {
        let now = Date.now
        let state = context.isPreview ? WidgetState() : SharedSnapshot.read()?.safe(at: now) ?? WidgetState()
        return Moment(date: now, metric: configuration.metric, state: state)
    }
    func timeline(for configuration: SelectMetric, in context: Context) async -> Timeline<Moment> {
        let now = Date.now
        let snapshot = SharedSnapshot.read() ?? WidgetState()
        var times = [now]
        if configuration.metric == .focus, let end = snapshot.focusEnd, end > now { times.append(end) }
        if let expiry = snapshot.validUntil, expiry > now { times.append(expiry) }
        let entries = Set(times).sorted().map {
            Moment(date: $0, metric: configuration.metric, state: snapshot.safe(at: $0))
        }
        return Timeline(entries: entries, policy: .after(now.addingTimeInterval(1800)))
    }
}

struct Glance: View {
    let moment: Moment
    @Environment(\.widgetFamily) var family
    private var state: WidgetState { moment.state }
    private var progress: Double? {
        switch moment.metric {
        case .water: state.waterFraction
        case .habits: state.habitFraction
        case .activity: state.stepFraction
        default: nil
        }
    }
    var body: some View {
        let (label, symbol, link, key) = moment.metric.details
        Group {
            if family == .accessoryCircular {
                ZStack {
                    if let interval = state.focusInterval, moment.metric == .focus {
                        ProgressView(timerInterval: interval, countsDown: true) {
                        } currentValueLabel: {
                        }
                        .progressViewStyle(.circular)
                    } else if let progress {
                        Gauge(value: progress) { EmptyView() }.gaugeStyle(.accessoryCircularCapacity)
                    } else {
                        AccessoryWidgetBackground()
                    }
                    if moment.metric == .countdown {
                        Text(state.countdown.split(separator: " ").first.map(String.init) ?? "—").font(
                            .headline)
                    } else {
                        Image(systemName: symbol)
                    }
                }.privacySensitive().accessibilityLabel(label)
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    if family == .systemSmall || family == .systemMedium {
                        HStack {
                            Text("LIVORA").font(.caption.bold()).tracking(2)
                            Spacer()
                            Image(systemName: symbol).foregroundStyle(.tint)
                        }
                        Spacer(minLength: 0)
                    }
                    Text(label).font(.caption.bold())
                    if let interval = state.focusInterval, moment.metric == .focus {
                        Text(timerInterval: interval, countsDown: true).font(.title3.monospacedDigit())
                    } else if let key {
                        Text(state[keyPath: key]).font(.headline).minimumScaleFactor(0.55).privacySensitive()
                    }
                    if let progress { ProgressView(value: progress).privacySensitive() }
                    if family == .systemSmall || family == .systemMedium {
                        Spacer(minLength: 0)
                        HStack {
                            controls
                            if family == .systemMedium,
                                [.water, .focus, .tasks, .habits, .goals].contains(moment.metric),
                                let shortcut = URL(string: "livora://quick")
                            {
                                Spacer()
                                Link(destination: shortcut) {
                                    Label("Quick add", systemImage: "plus.circle")
                                }
                            }
                        }.font(.caption.bold())
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .widgetURL(URL(string: "livora://" + link))
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [.teal.opacity(0.32), .green.opacity(0.17)], startPoint: .topLeading,
                endPoint: .bottomTrailing)
        }
    }
    @ViewBuilder private var controls: some View {
        switch moment.metric {
        case .quick:
            action("Expense", "minus.circle.fill", "expense")
            if family == .systemMedium { action("Income", "plus.circle.fill", "income") }
        case .water:
            if let glass = state.glassML {
                action("+ \(glass) mL", "drop.fill", "water", String(glass))
            } else {
                action("Log water", "drop", "water")
            }
        case .focus:
            if state.focus == "Running", let id = state.focusID {
                action("Pause", "pause.fill", "pause", id)
            } else if state.focus == "Paused", let id = state.focusID {
                action("Resume", "play.fill", "resume", id)
            } else {
                action("25 min", "play.fill", "start")
            }
        case .tasks: action("Add task", "plus", "task")
        case .habits: action("Check in", "checkmark.circle", "habit")
        case .goals: action("Review", "target", "goals")
        default: action("Quick add", "plus", "quick")
        }
    }
    private func action(_ label: String, _ icon: String, _ command: String, _ reference: String = "-")
        -> some View
    {
        Button(intent: LifeWidgetAction(command, generation: state.generation, reference: reference)) {
            Label(label, systemImage: icon).lineLimit(1).minimumScaleFactor(0.65)
        }.buttonStyle(.bordered).tint(.teal)
    }
}

struct DailyWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "Today", intent: SelectMetric.self, provider: Provider()) {
            Glance(moment: $0)
        }
        .configurationDisplayName("Today in LIVORA").description("Choose a shortcut or daily metric.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
    }
}
@main struct LivoraWidgets: WidgetBundle {
    var body: some Widget {
        DailyWidget()
        FocusWidget()
    }
}
