import SwiftUI

struct LifestyleInsightsView: View {
    @Environment(Store.self) private var store
    @State private var days = 90
    @State private var date = Date.now
    private var enabled: Bool { store.profile["correlations"] == "true" }
    private var record: Entry? {
        store.items("wellness").first {
            $0.category == "routine" && store.calendar.isDate($0.date, inSameDayAs: date)
        }
    }
    var body: some View {
        List {
            Section {
                Toggle(
                    "Local lifestyle comparisons",
                    isOn: Binding(
                        get: { enabled },
                        set: { value in
                            var profile = store.profile
                            profile["correlations"] = String(value)
                            store.save(profile)
                        }))
            } footer: {
                Text(
                    "Your routine stays on this device. These comparisons describe recorded patterns and cannot show what caused them."
                )
            }
            if enabled {
                Section {
                    DatePicker("Check-in", selection: $date, in: ...Date.now, displayedComponents: .date)
                    choice("Lunch", key: "homeLunch", yes: "From home", no: "Other")
                    choice("Work", key: "lateWork", yes: "Until 8 PM or later", no: "Finished earlier")
                } header: {
                    Text("Daily routine")
                } footer: {
                    Text(
                        "Selections save automatically. Leave days off blank. A work check-in takes priority over the last completed Work focus session that day."
                    )
                }
                if store.masked {
                    Text("Unhide amounts to view spending comparisons.")
                } else {
                    Picker("Completed days", selection: $days) {
                        ForEach([30, 90, 180, 365], id: \.self) { Text("\($0) days") }
                    }.pickerStyle(.segmented)
                    let report = LifestyleReport(
                        entries: store.entries, calendar: store.calendar,
                        currency: store.currency, ending: .now, days: days, enabled: enabled)
                    Section {
                        if report.lunchDays > 0 {
                            LabeledContent(
                                "Lunches from home", value: "\(report.lunches) of \(report.lunchDays) entries"
                            )
                        }
                        if report.comparisons.isEmpty {
                            Text(
                                "More recorded days are needed for a comparison. Continue adding check-ins and purchases as usual."
                            )
                        }
                        ForEach(report.comparisons) { comparison in
                            comparisonCard(comparison)
                        }
                    } header: {
                        Text(period(report.period.lowerBound, report.period.upperBound))
                    } footer: {
                        Text(
                            "Each group needs five purchase days and each comparison needs three nonzero observations overall. Weekly averages need three full weeks per group and at least three matched lunch and purchase days per week. Averages use gross expenses in \(store.currency). Missing days, transfers, repayments and refunds are excluded."
                        )
                    }
                    DisclosureGroup("Which categories count?") {
                        Text(
                            "Restaurants, Restaurant and Dining Out count toward restaurant spending. Delivery and Food Delivery count as delivery, as do restaurant purchases named Delivery or Foodpanda. Leisure includes Entertainment and Leisure. Coffee includes Coffee and Café. Work sessions ending at 8 PM or later count as late."
                        )
                    }.font(.footnote)
                }
            }
        }
        .environment(\.timeZone, store.calendar.timeZone)
        .navigationTitle("Lifestyle & spending")
        .navigationBarTitleDisplayMode(.inline)
    }
    private func period(_ start: Date, _ end: Date) -> String {
        start.formatted(date: .abbreviated, time: .omitted) + " – "
            + end.formatted(date: .abbreviated, time: .omitted)
    }
    private func comparisonCard(_ report: LifestyleReport.Comparison) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(report.title).font(.headline)
            let weekly = report.id == "weeks"
            let unit = weekly ? "weeks" : "days"
            Text((weekly ? "Weeks starting " : "") + period(report.start, report.end)).font(.caption)
                .foregroundStyle(.secondary)
            LabeledContent(
                "\(report.firstLabel) · \(report.firstCount) \(unit)", value: store.money(report.first))
            LabeledContent(
                "\(report.secondLabel) · \(report.secondCount) \(unit)", value: store.money(report.second))
            Text(
                weekly
                    ? "Mean of weekly averages per recorded purchase day"
                    : "Average per recorded purchase day"
            )
            .font(.caption).foregroundStyle(.secondary)
        }.padding(.vertical, 5)
    }
    private func choice(_ title: String, key: String, yes: String, no: String) -> some View {
        Picker(
            title,
            selection: Binding(
                get: { record?[key] ?? "" },
                set: { value in
                    var item = record ?? Entry("wellness", date: date, category: "routine")
                    item[key] = value
                    if item["homeLunch"].isEmpty && item["lateWork"].isEmpty {
                        store.remove(item)
                    } else {
                        store.save(item)
                    }
                    store.feedback(.toggle)
                })
        ) {
            Text("Unrecorded").tag("")
            Text(yes).tag("true")
            Text(no).tag("false")
        }
    }
}
