import Foundation
import HealthKit
import Observation

enum HealthMetric: String, CaseIterable, Identifiable, Sendable {
    case steps, distance, energy, workouts, sleep, resting, heart, weight, mindfulness, water
    var id: String { rawValue }
    var key: String { "read." + rawValue }
    var label: String {
        switch self {
        case .steps: "Steps"
        case .distance: "Walking & running"
        case .energy: "Active energy"
        case .workouts: "Workout time"
        case .sleep: "Time asleep"
        case .resting: "Resting heart rate"
        case .heart: "Average heart rate"
        case .weight: "Weight"
        case .mindfulness: "Mindful time"
        case .water: "Dietary water"
        }
    }
    var icon: String {
        switch self {
        case .steps: "figure.walk"
        case .distance: "map.fill"
        case .energy: "flame.fill"
        case .workouts: "figure.run"
        case .sleep: "bed.double.fill"
        case .resting, .heart: "heart.fill"
        case .weight: "scalemass.fill"
        case .mindfulness: "wind"
        case .water: "drop.fill"
        }
    }
    var unit: String {
        switch self {
        case .steps: "steps"
        case .distance: "km"
        case .energy: "kcal"
        case .workouts, .mindfulness: "min"
        case .sleep: "hr"
        case .resting, .heart: "bpm"
        case .weight: "kg"
        case .water: "mL"
        }
    }
    var sample: HKSampleType {
        switch self {
        case .steps: HKQuantityType(.stepCount)
        case .distance: HKQuantityType(.distanceWalkingRunning)
        case .energy: HKQuantityType(.activeEnergyBurned)
        case .workouts: HKWorkoutType.workoutType()
        case .sleep: HKCategoryType(.sleepAnalysis)
        case .resting: HKQuantityType(.restingHeartRate)
        case .heart: HKQuantityType(.heartRate)
        case .weight: HKQuantityType(.bodyMass)
        case .mindfulness: HKCategoryType(.mindfulSession)
        case .water: HKQuantityType(.dietaryWater)
        }
    }
    var hkUnit: HKUnit {
        switch self {
        case .distance: .meterUnit(with: .kilo)
        case .energy: .kilocalorie()
        case .resting, .heart: .count().unitDivided(by: .minute())
        case .weight: .gramUnit(with: .kilo)
        case .water: .literUnit(with: .milli)
        default: .count()
        }
    }
    var summary: HKStatisticsOptions {
        switch self {
        case .resting, .heart: .discreteAverage
        case .weight: .mostRecent
        default: .cumulativeSum
        }
    }
    var defaultGoal: Int? {
        switch self {
        case .steps: 8000
        case .energy: 400
        case .workouts: 30
        case .distance: 5
        case .sleep: 8
        case .mindfulness: 10
        default: nil
        }
    }
}

struct WorkoutSummary: Identifiable {
    let id: UUID
    let title: String
    let date: Date
    let minutes: Double
}

struct HealthSeries {
    var totals: [Date: Double] = [:]
    var workouts: [WorkoutSummary] = []

    // Merge overlapping phone, watch and third-party samples before bucketing by local day.
    // Group nighttime sleep stages with their following morning.
    static func durations(_ ranges: [DateInterval], calendar: Calendar, isSleep: Bool) -> [Date: Double] {
        var combined = [DateInterval]()
        for range in ranges.sorted(by: { $0.start < $1.start }) where range.duration > 0 {
            if let last = combined.last, last.end >= range.start {
                combined[combined.count - 1] = DateInterval(start: last.start, end: max(last.end, range.end))
            } else {
                combined.append(range)
            }
        }
        var result = [Date: Double]()
        for range in combined {
            // Use a noon boundary so sleep stages before and after midnight count toward the same night.
            var start = range.start
            while start < range.end {
                let midnight = calendar.startOfDay(for: start)
                guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: midnight) else { break }
                let day = isSleep && calendar.component(.hour, from: start) >= 12 ? tomorrow : midnight
                let boundary =
                    isSleep
                    ? calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? tomorrow : tomorrow
                let end = min(boundary, range.end)
                guard end > start else { break }
                result[day, default: 0] += end.timeIntervalSince(start) / (isSleep ? 3600 : 60)
                start = end
            }
        }
        return result
    }

    /// A tracker reports active duration but may not identify every pause. Break each
    /// elapsed interval at source boundaries and use the highest active fraction
    /// covering each slice. This keeps partial overlaps and splits at local midnight.
    static func workoutMinutes(_ recordings: [(DateInterval, TimeInterval)], calendar: Calendar) -> [Date:
        Double]
    {
        var changes = [Date: [(Int, Double)]]()
        for (index, item) in recordings.enumerated() {
            let (range, active) = item
            guard range.duration > 0, active.isFinite, active > 0 else { continue }
            changes[range.start, default: []].append((index, min(1, active / range.duration)))
            changes[range.end, default: []].append((index, 0))
        }
        var active = [Int: Double]()
        var totals = [Date: Double]()
        var last: Date?
        for point in changes.keys.sorted() {
            if let last, let fraction = active.values.max() {
                let slice = DateInterval(start: last, end: point)
                for (date, minutes) in durations([slice], calendar: calendar, isSleep: false) {
                    totals[date, default: 0] += minutes * fraction
                }
            }
            for (source, rate) in changes[point] ?? [] {
                active[source] = rate > 0 ? rate : nil
            }
            last = point
        }
        return totals
    }

    func dailyValues(_ days: [Date], calendar: Calendar, manual: [Entry]) -> [Date: Double] {
        let wanted = Set(days.map { calendar.startOfDay(for: $0) })
        var values = totals.filter { wanted.contains($0.key) }
        var mostRecent = [Date: Date]()
        for item in manual {
            let date = item.date
            let day = calendar.startOfDay(for: date)
            guard wanted.contains(day), date > (mostRecent[day] ?? .distantPast) else { continue }
            mostRecent[day] = date
            values[day] = item.lifeValue
        }
        return values
    }

    func value(day: Date, calendar: Calendar, manual: [Entry]) -> Double? {
        // Manual daily totals override the corresponding source, never add a second copy of it.
        let value = manual.filter { calendar.isDate($0.date, inSameDayAs: day) }.max { $0.date < $1.date }
        return value?.lifeValue ?? totals[calendar.startOfDay(for: day)]
    }
}

// The SDK's observer acknowledgement lacks Sendable conformance. Transfer it once
// to the refresh task and invoke it only there, including when a query is superseded.
private struct ObserverAcknowledgement: @unchecked Sendable {
    let finish: HKObserverQueryCompletionHandler
}

@Observable @MainActor
final class HealthReader {
    static let shared = HealthReader()
    private let health = HKHealthStore()
    private var observers: [HealthMetric: HKObserverQuery] = [:]
    private var owner = ""
    @ObservationIgnored private weak var workspace: Store?
    private(set) var exporting = Set<String>()
    private var requests: [HealthMetric: UUID] = [:]
    private var calendar = Calendar.current
    private(set) var readings: [HealthMetric: HealthSeries] = [:]
    private(set) var failures = Set<HealthMetric>()
    var available: Bool { HKHealthStore.isHealthDataAvailable() }
    var loading: Bool { !requests.isEmpty }

    // Install observers early on cold launches when the signed-in account is readable.
    // If the device is locked, foreground reconciliation handles missed deliveries.
    func bootstrap() {
        guard !UserDefaults.standard.bool(forKey: "demoActive"),
            let account = Vault.read()?.userId, UUID(uuidString: account) != nil
        else { return }
        let directory = URL.applicationSupportDirectory.appending(
            path: "LIVORA/" + account, directoryHint: .isDirectory)
        guard FileManager.default.fileExists(atPath: directory.appending(path: "vault.store").path),
            let repository = try? LocalRepository(directory: directory, owner: account),
            let settings = try? repository.lifeEntries().first(where: { $0.kind == "life-settings" }),
            available
        else { return }
        owner = account
        observe(settings)
    }

    func disconnect() {
        owner = ""
        workspace = nil
        exporting.removeAll()
        for metric in Array(observers.keys) { stop(metric) }
        readings.removeAll()
        failures.removeAll()
        requests.removeAll()
    }

    private func stop(_ metric: HealthMetric) {
        requests[metric] = nil
        readings[metric] = nil
        failures.remove(metric)
        if let observer = observers.removeValue(forKey: metric) {
            health.stop(observer)
            health.disableBackgroundDelivery(for: metric.sample) { _, _ in }
        }
    }

    func connect(_ store: Store) {
        guard !store.demo, !store.owner.isEmpty, available else {
            disconnect()
            return
        }
        if owner != store.owner { disconnect() }
        owner = store.owner
        workspace = store
        calendar = store.calendar
        observe(Life.settings(store))
        if store.preference("widgetLife") == "true" { store.publish() }
    }

    private func observe(_ settings: Entry) {
        for metric in HealthMetric.allCases {
            guard settings[metric.key] == "1" else {
                stop(metric)
                continue
            }
            if observers[metric] == nil {
                let observer = HKObserverQuery(sampleType: metric.sample, predicate: nil) {
                    _, finish, error in
                    guard error == nil else {
                        finish()
                        return
                    }
                    let acknowledgement = ObserverAcknowledgement(finish: finish)
                    Task { @MainActor in
                        await HealthReader.shared.load(metric)
                        acknowledgement.finish()
                    }
                }
                observers[metric] = observer
                health.execute(observer)
                health.enableBackgroundDelivery(for: metric.sample, frequency: .hourly) { _, _ in }
            }
            Task { await load(metric) }
        }
    }

    func authorize(_ metric: HealthMetric, enabled: Bool, write: Bool = false, in store: Store) async {
        guard available, !store.demo, !store.owner.isEmpty, !write || metric == .water else { return }
        let account = store.owner
        do {
            if enabled {
                try await health.requestAuthorization(
                    toShare: write ? [metric.sample] : [], read: write ? [] : [metric.sample])
                guard account == store.owner, !store.demo else { return }
                if write, health.authorizationStatus(for: metric.sample) != .sharingAuthorized {
                    store.error = "To export new drinks, allow LIVORA to write dietary water in Apple Health."
                    return
                }
            }
            Life.set(write ? "exportWater" : metric.key, enabled ? "1" : "", in: store)
            connect(store)
        } catch {
            if account == store.owner {
                store.error = "Apple Health could not open. Try again after unlocking your phone."
            }
        }
    }

    func export(_ drink: Entry, in store: Store) async {
        guard !store.demo, store.signedIn, available, Life.settings(store)["exportWater"] == "1",
            drink.kind == "water", ["pending", "failed"].contains(drink["healthExport"]),
            store.items("water").contains(drink), exporting.insert(drink.id).inserted
        else { return }
        let token = store.generation
        defer { if token == store.generation { exporting.remove(drink.id) } }
        var result = drink
        let type = HKQuantityType(.dietaryWater)
        let value = HKQuantity(unit: HealthMetric.water.hkUnit, doubleValue: drink.lifeValue)
        let sample = HKQuantitySample(
            type: type, quantity: value, start: drink.date, end: drink.date,
            metadata: [HKMetadataKeySyncIdentifier: drink.id, HKMetadataKeySyncVersion: 1])
        do {
            guard health.authorizationStatus(for: type) == .sharingAuthorized else {
                throw CocoaError(.userCancelled)
            }
            try await health.save(sample)
            result["healthExport"] = "saved"
        } catch {
            result["healthExport"] = "failed"
        }
        guard token == store.generation, store.items("water").contains(drink) else { return }
        store.save(result)
        if result["healthExport"] == "failed" {
            store.error = "Water saved locally. Check Apple Health access, then retry in Water history."
        }
    }

    private func load(_ metric: HealthMetric) async {
        guard observers[metric] != nil else { return }
        let request = UUID()
        requests[metric] = request
        let end = Date.now
        let start = calendar.date(byAdding: .day, value: -32, to: calendar.startOfDay(for: end)) ?? end
        do {
            let result = try await query(metric, start: start, end: end, calendar: calendar)
            guard requests[metric] == request else { return }
            readings[metric] = result
            failures.remove(metric)
        } catch {
            guard requests[metric] == request else { return }
            readings[metric] = nil
            failures.insert(metric)
        }
        requests[metric] = nil
        if metric == .steps, let workspace, workspace.owner == owner, !workspace.locked,
            workspace.preference("widgetLife") == "true"
        {
            workspace.publish()
        }
    }

    private nonisolated func query(
        _ metric: HealthMetric, start: Date, end: Date,
        calendar: Calendar
    ) async throws -> HealthSeries {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        var series = HealthSeries()
        if let type = metric.sample as? HKQuantityType {
            let descriptor = HKStatisticsCollectionQueryDescriptor(
                predicate: .quantitySample(type: type, predicate: predicate), options: metric.summary,
                anchorDate: start,
                intervalComponents: DateComponents(calendar: calendar, timeZone: calendar.timeZone, day: 1))
            let result = try await descriptor.result(for: health)
            for stat in result.statistics() {
                let quantity: HKQuantity?
                switch metric.summary {
                case .discreteAverage: quantity = stat.averageQuantity()
                case .mostRecent: quantity = stat.mostRecentQuantity()
                default: quantity = stat.sumQuantity()
                }
                if let quantity { series.totals[stat.startDate] = quantity.doubleValue(for: metric.hkUnit) }
            }
        } else if let type = metric.sample as? HKCategoryType {
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.categorySample(type: type, predicate: predicate)],
                sortDescriptors: [])
            let samples = try await descriptor.result(for: health)
            let intervals = samples.compactMap { sample -> DateInterval? in
                if metric == .sleep,
                    !HKCategoryValueSleepAnalysis.allAsleepValues.contains(where: {
                        $0.rawValue == sample.value
                    })
                {
                    return nil
                }
                guard sample.startDate < sample.endDate else { return nil }
                return DateInterval(start: sample.startDate, end: sample.endDate)
            }
            series.totals = HealthSeries.durations(intervals, calendar: calendar, isSleep: metric == .sleep)
        } else {
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.workout(predicate)],
                sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)])
            let workouts = try await descriptor.result(for: health)
            let ranges = workouts.compactMap { workout -> (DateInterval, TimeInterval)? in
                guard workout.endDate > workout.startDate else { return nil }
                return (DateInterval(start: workout.startDate, end: workout.endDate), workout.duration)
            }
            series.totals = HealthSeries.workoutMinutes(ranges, calendar: calendar)
            var covered = [DateInterval]()
            for workout in workouts.sorted(by: { $0.duration > $1.duration }) {
                guard workout.endDate > workout.startDate, workout.duration > 0 else { continue }
                let range = DateInterval(start: workout.startDate, end: workout.endDate)
                guard !covered.contains(where: { $0.start <= range.start && $0.end >= range.end }) else {
                    continue
                }
                covered.append(range)
                let title: String =
                    switch workout.workoutActivityType {
                    case .walking: "Walk"
                    case .running: "Run"
                    case .cycling: "Cycling"
                    case .swimming: "Swim"
                    case .yoga: "Yoga"
                    case .hiking: "Hike"
                    case .functionalStrengthTraining, .traditionalStrengthTraining: "Strength"
                    default: "Workout"
                    }
                series.workouts.append(
                    WorkoutSummary(
                        id: workout.uuid, title: title, date: workout.startDate,
                        minutes: workout.duration / 60))
            }
            series.workouts.sort { $0.date > $1.date }
        }
        return series
    }
}
