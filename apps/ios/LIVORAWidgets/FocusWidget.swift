import ActivityKit
import SwiftUI
import WidgetKit

struct FocusWidget: Widget {
    private let mint = Color(red: 0.65, green: 0.91, blue: 0.77)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusAttributes.self) { context in
            HStack(spacing: 14) {
                symbol(context)
                    .font(.title)
                    .foregroundStyle(mint)
                VStack(alignment: .leading, spacing: 4) {
                    Text("LIVORA").font(.caption2.bold()).tracking(2).foregroundStyle(mint)
                    Text(label(context)).font(.headline)
                    if !context.isStale {
                        ProgressView(timerInterval: context.state.interval, countsDown: false) {
                        } currentValueLabel: {
                        }
                        .tint(mint)
                    }
                }
                Spacer()
                countdown(context).font(.title2.monospacedDigit().bold())
                pause(context)
            }
            .padding()
            .foregroundStyle(.white)
            .activityBackgroundTint(Color(red: 0.05, green: 0.14, blue: 0.13))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(URL(string: "livora://focus"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack {
                        symbol(context)
                        Text(label(context))
                    }.foregroundStyle(mint)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdown(context).font(.title2.monospacedDigit())
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if !context.isStale {
                        ProgressView(timerInterval: context.state.interval, countsDown: false) {
                        } currentValueLabel: {
                        }
                        .padding(.horizontal).tint(mint)
                        pause(context)
                    }
                }
            } compactLeading: {
                symbol(context).foregroundStyle(mint)
            } compactTrailing: {
                countdown(context).font(.caption.monospacedDigit()).frame(maxWidth: 54)
            } minimal: {
                symbol(context).foregroundStyle(mint)
            }
            .widgetURL(URL(string: "livora://focus"))
            .keylineTint(mint)
        }
    }

    @ViewBuilder private func pause(_ context: ActivityViewContext<FocusAttributes>) -> some View {
        if !context.isStale, let token = context.attributes.generation {
            Button(
                intent: LifeWidgetAction("pause", generation: token, reference: context.attributes.session)
            ) {
                Label("Pause session", systemImage: "pause.fill").labelStyle(.iconOnly)
            }.buttonStyle(.bordered).tint(mint)
        }
    }

    private func label(_ context: ActivityViewContext<FocusAttributes>) -> String {
        context.isStale ? "Time’s up" : context.attributes.isBreak ? "Take a break" : "Focus"
    }
    private func symbol(_ context: ActivityViewContext<FocusAttributes>) -> Image {
        Image(
            systemName: context.isStale
                ? "checkmark.circle.fill" : context.attributes.isBreak ? "cup.and.saucer.fill" : "timer")
    }
    @ViewBuilder private func countdown(_ context: ActivityViewContext<FocusAttributes>) -> some View {
        if context.isStale {
            Image(systemName: "checkmark")
        } else {
            Text(timerInterval: context.state.interval, countsDown: true).multilineTextAlignment(.trailing)
        }
    }
}
