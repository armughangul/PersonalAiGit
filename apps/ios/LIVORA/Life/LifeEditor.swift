import ImageIO
import PhotosUI
import SwiftUI

enum JournalPhoto {
    static func folder(_ root: URL) -> URL { root.appending(path: "Journal", directoryHint: .isDirectory) }

    static func location(_ item: Entry, root: URL) -> URL? {
        guard let id = UUID(uuidString: item["photo"]) else { return nil }
        return folder(root).appending(path: id.uuidString + ".jpg")
    }

    @concurrent static func downsample(_ data: Data) async throws -> Data {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 1600,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
            let result = UIImage(cgImage: image).jpegData(compressionQuality: 0.8)
        else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return result
    }

    static func save(_ data: Data, to root: URL) throws -> String {
        var directory = folder(root)
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.complete])
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try directory.setResourceValues(flags)
        let id = UUID().uuidString
        try data.write(
            to: directory.appending(path: id + ".jpg"), options: [.atomic, .completeFileProtection])
        return id
    }
}

struct LifeEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var row: Entry
    @State private var checklist: [ChecklistItem]
    @State private var newSubtask = ""
    @State private var quantity: String
    @State private var photo: PhotosPickerItem?
    @State private var imageData: Data?
    @State private var loading = false
    @State private var issue: String?
    @State private var confirmDelete = false
    @State private var didLoad = false

    init(_ record: Entry) {
        var entry = record
        let defaults: [String: String] = ["tasks": "Never", "habits": "Daily", "reminders": "Daily"]
        if entry.type.isEmpty { entry.type = defaults[record.kind] ?? "" }
        if entry.category.isEmpty {
            if entry.kind == "wellness" { entry.category = "steps" }
            if entry.kind == "reminders" { entry.category = "Water" }
        }
        if entry["priority"].isEmpty && entry.kind == "tasks" { entry["priority"] = "Normal" }
        if entry.kind == "habits" {
            if entry["icon"].isEmpty { entry["icon"] = "leaf.fill" }
            if entry["color"].isEmpty { entry["color"] = "Pine" }
            entry.amount = max(1, entry.amount)
        }
        if entry.kind == "water" && entry.amount == 0 { entry.amount = 250 }
        if entry.kind == "moods" && entry["energy"].isEmpty { entry["energy"] = "3" }
        _row = State(initialValue: entry)
        _checklist = State(initialValue: entry.subtasks)
        _quantity = State(
            initialValue: entry.amount > 0 ? entry.amount.formatted(.number.grouping(.never)) : "")
    }

    private var existing: Entry? { store.items(row.kind).first { $0.id == row.id } }
    private var title: String {
        switch row.kind {
        case "tasks": "Task"
        case "task-lists": "Project"
        case "habits": "Habit"
        case "water": "Log water"
        case "wellness": "Daily measurement"
        case "journal": "Journal entry"
        case "moods": "Daily check-in"
        default: "Reminder"
        }
    }
    private var metric: HealthMetric { HealthMetric(rawValue: row.category) ?? .steps }
    private var dayOfWeek: Int { store.calendar.component(.weekday, from: row.date) }
    private var days: Set<Int> {
        Set(row["days"].split(separator: ",").compactMap { Int($0) })
    }

    var body: some View {
        NavigationStack {
            Form {
                switch row.kind {
                case "tasks": taskFields
                case "habits": habitFields
                case "journal", "moods": journalFields
                case "wellness", "water": measurementFields
                case "reminders": reminderFields
                default:
                    TextField("Project name", text: $row.title)
                    TextField("Notes", text: $row.notes, axis: .vertical).lineLimit(3...10)
                }
                if existing != nil {
                    Section {
                        if row.kind == "habits" {
                            Button(row["archived"] == "1" ? "Restore habit" : "Archive habit") {
                                row["archived"] = row["archived"] == "1" ? "" : "1"
                                save()
                            }
                        }
                        Button("Delete", role: .destructive) { confirmDelete = true }
                            .confirmationDialog("Delete this record?", isPresented: $confirmDelete) {
                                Button("Delete", role: .destructive) { delete() }
                            }
                    }
                }
            }
            .onAppear {
                guard !didLoad else { return }
                didLoad = true
                if row.kind == "moods", existing == nil,
                    let previous = store.items("moods").first(where: {
                        store.calendar.isDate($0.date, inSameDayAs: row.date)
                    })
                {
                    row = previous
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(loading).accessibilityIdentifier("life.save")
                }
            }
            .alert(
                "Couldn’t save", isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })
            ) {
                Button("OK") { issue = nil }
            } message: {
                Text(issue ?? "")
            }
            .environment(\.timeZone, store.calendar.timeZone)
        }
        .overlay {
            if phase == .background {
                Color.deep.ignoresSafeArea().overlay {
                    Image(systemName: "lock.fill").font(.largeTitle).foregroundStyle(.white)
                }
            }
        }
    }

    @ViewBuilder private var taskFields: some View {
        Section {
            TextField("Task name", text: $row.title)
            DatePicker("Deadline", selection: $row.date)
            Toggle("Task reminder", isOn: flag("notify"))
            if row["notify"] == "1" {
                Picker("Notify me", selection: field("lead")) {
                    Text("At deadline").tag("")
                    ForEach([5, 15, 30, 60, 1440], id: \.self) { minutes in
                        Text(minutes == 1440 ? "One day before" : "\(minutes) minutes before").tag(
                            String(minutes))
                    }
                }
                Text("If the advance time has passed, the reminder arrives at the deadline.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Picker("Repeat", selection: $row.type) {
                ForEach(["Never", "Daily", "Weekly", "Monthly"], id: \.self) { Text($0) }
            }
            Picker("Priority", selection: field("priority")) {
                ForEach(["High", "Normal", "Low"], id: \.self) { Text($0) }
            }
            Picker("Project", selection: field("project")) {
                Text("None").tag("")
                ForEach(store.items("task-lists")) { Text($0.title).tag($0.id) }
            }
            TextField("Category", text: $row.category)
            TextField("Notes", text: $row.notes, axis: .vertical).lineLimit(2...8)
        }
        Section("Checklist") {
            ForEach($checklist) { $item in
                Toggle(isOn: $item.done) { TextField("Subtask", text: $item.title) }
            }.onDelete { checklist.remove(atOffsets: $0) }
            HStack {
                TextField("Add subtask", text: $newSubtask).onSubmit(appendSubtask)
                Button("Add", systemImage: "plus.circle.fill", action: appendSubtask)
                    .labelStyle(.iconOnly).buttonStyle(.borderless)
            }
        }
    }

    @ViewBuilder private var reminderFields: some View {
        Section {
            Picker("Reminder", selection: $row.category) {
                ForEach(["Water", "Medication", "Exercise", "Sleep", "Other"], id: \.self) { Text($0) }
            }
            TextField("Your instructions", text: $row.title, axis: .vertical)
            Picker("Repeat", selection: $row.type) {
                Text("Once").tag("Once")
                Text("Daily").tag("Daily")
                Text("Selected days").tag("Selected days")
            }
            .onChange(of: row.type) { _, value in
                if value == "Selected days", days.isEmpty { row["days"] = String(dayOfWeek) }
            }
            if row.type == "Selected days" { dayToggles }
            Toggle("Pause this reminder", isOn: flag("disabled"))
            DatePicker(
                "At", selection: $row.date,
                displayedComponents: row.type == "Once" ? [.date, .hourAndMinute] : .hourAndMinute)
        } footer: {
            Text(
                "The notification keeps your instructions private. Open Wellness to review them. Notifications can be delayed or silenced by your device."
            )
        }
    }

    private var dayToggles: some View {
        ForEach(1...7, id: \.self) { day in
            Toggle(
                store.calendar.weekdaySymbols[day - 1],
                isOn: Binding(
                    get: { days.contains(day) },
                    set: { value in
                        var selection = days
                        if value { selection.insert(day) } else { selection.remove(day) }
                        row["days"] = selection.sorted().map(String.init).joined(separator: ",")
                    }))
        }
    }

    @ViewBuilder private var habitFields: some View {
        Section {
            TextField("Habit name", text: $row.title)
            Picker("Symbol", selection: field("icon")) {
                ForEach(
                    [
                        "leaf.fill", "sunset.fill", "book.fill", "figure.run", "drop.fill", "pencil", "brain",
                        "wallet.bifold.fill", "moon.stars.fill",
                    ], id: \.self
                ) { icon in
                    Image(systemName: icon).tag(icon)
                }
            }
            Picker("Color", selection: field("color")) {
                ForEach(["Pine", "Indigo", "Rose", "Amber", "Ocean"], id: \.self) { Text($0) }
            }
            TextField("Daily target", text: $quantity).keyboardType(.numberPad)
            TextField("Unit, e.g. pages", text: field("unit"))
        } footer: {
            Text("Use a target of 1 for a simple checkmark.")
        }
        Section {
            Picker("Frequency", selection: $row.type) {
                ForEach(["Daily", "Weekly", "Selected days"], id: \.self) { Text($0) }
            }
            .onChange(of: row.type) { _, value in row["days"] = value == "Daily" ? "" : String(dayOfWeek) }
            if row.type == "Weekly" {
                Picker("Day", selection: field("days")) {
                    ForEach(1...7, id: \.self) { day in
                        Text(store.calendar.weekdaySymbols[day - 1]).tag(String(day))
                    }
                }
            } else if row.type == "Selected days" {
                dayToggles
            }
            Toggle("Reminder", isOn: flag("notify"))
            if row["notify"] == "1" {
                DatePicker("Time", selection: $row.date, displayedComponents: .hourAndMinute)
            }
        }
    }

    @ViewBuilder private var journalFields: some View {
        Section {
            DatePicker("Date", selection: $row.date, in: ...Date.now)
            Picker("Mood", selection: field("mood")) {
                Text("Choose").tag("")
                ForEach(["Low", "Tense", "Okay", "Content", "Joyful"], id: \.self) { Text($0) }
            }
            if row.kind == "moods" {
                Picker("Energy", selection: field("energy")) {
                    ForEach(1...5, id: \.self) { Text("\($0) of 5").tag(String($0)) }
                }
            } else {
                TextField("Title", text: $row.title)
            }
            TextField("What’s on your mind?", text: $row.notes, axis: .vertical).lineLimit(5...25)
        } footer: {
            Text("Your reflections stay on this device.")
        }
        if row.kind == "journal" {
            Section {
                if loading { ProgressView() }
                if let image = previewImage {
                    Image(uiImage: image).resizable().scaledToFit()
                    Button("Remove photo", role: .destructive) {
                        imageData = nil
                        row["photo"] = ""
                        photo = nil
                    }
                }
                PhotosPicker(selection: $photo, matching: .images) {
                    Label("Choose photo", systemImage: "photo")
                }
                .task(id: photo) {
                    guard let photo else { return }
                    loading = true
                    defer { loading = false }
                    do {
                        guard let data = try await photo.loadTransferable(type: Data.self),
                            data.count <= 25_000_000
                        else {
                            throw CocoaError(.fileReadCorruptFile)
                        }
                        let image = try await JournalPhoto.downsample(data)
                        if !Task.isCancelled { imageData = image }
                    } catch {
                        if !Task.isCancelled { issue = "Choose a readable image under 25 MB." }
                    }
                }
            }
        }
    }
    private var previewImage: UIImage? {
        if let imageData { return UIImage(data: imageData) }
        guard let url = JournalPhoto.location(row, root: store.directory) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    @ViewBuilder private var measurementFields: some View {
        Section {
            if row.kind == "wellness" {
                Picker("Measure", selection: $row.category) {
                    ForEach(HealthMetric.allCases.filter { $0 != .water }) { Text($0.label).tag($0.rawValue) }
                }
            } else {
                HStack {
                    ForEach([150, 250, 500, 750], id: \.self) { value in
                        Button("\(value)") { quantity = String(value) }.buttonStyle(.bordered)
                    }
                }
            }
            HStack {
                TextField("Amount", text: $quantity).keyboardType(
                    row.kind == "water" ? .numberPad : .decimalPad)
                Text(row.kind == "water" ? "mL" : metric.unit).foregroundStyle(.secondary)
            }
            DatePicker("Recorded", selection: $row.date, in: ...Date.now)
        } footer: {
            Text(
                row.kind == "water"
                    ? "Apple Health export is optional. Removing a local drink doesn't delete a previously exported copy."
                    : "The latest manual value on that date replaces its Apple Health total in LIVORA.")
        }
    }

    private func field(_ key: String) -> Binding<String> {
        Binding(get: { row[key] }, set: { row[key] = $0 })
    }
    private func flag(_ key: String) -> Binding<Bool> {
        Binding(get: { row[key] == "1" }, set: { row[key] = $0 ? "1" : "" })
    }
    private func appendSubtask() {
        let text = newSubtask.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            checklist.append(ChecklistItem(title: text))
            newSubtask = ""
        }
    }
    private func delete() {
        guard let existing else { return }
        store.remove(existing)
        guard store.error == nil else { return }
        if existing.kind == "habits" {
            for log in store.items("habit-logs") where log["habit"] == existing.id { store.remove(log) }
        }
        if existing.kind == "task-lists" {
            var tasks = store.items("tasks").filter { $0["project"] == existing.id }
            for index in tasks.indices { tasks[index]["project"] = "" }
            if !tasks.isEmpty { store.saveAll(tasks) }
        }
        if existing.kind == "journal", let url = JournalPhoto.location(existing, root: store.directory) {
            try? FileManager.default.removeItem(at: url)
        }
        LifeAlerts.cancel(existing)
        dismiss()
    }
    private func save() {
        row.title = row.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if ["tasks", "task-lists", "habits"].contains(row.kind), row.title.isEmpty {
            issue = "Enter a name."
            return
        }
        if ["water", "habits", "wellness"].contains(row.kind) {
            guard let value = try? Decimal(quantity, format: .number), value > 0, value <= 1_000_000,
                row.kind == "wellness" || value == Decimal(NSDecimalNumber(decimal: value).intValue),
                row.kind != "water" || value <= 10000,
                row.kind != "wellness" || metric != .sleep || value <= 24
            else {
                issue = "Enter a valid positive amount for this measure."
                return
            }
            row.amount = value
        }
        let previous = existing
        switch row.kind {
        case "journal":
            guard
                !row.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !row.title.isEmpty
                    || previewImage != nil
            else {
                issue = "Add a reflection, title or photo."
                return
            }
            if let imageData {
                do { row["photo"] = try JournalPhoto.save(imageData, to: store.directory) } catch {
                    issue = "Your photo couldn't be saved."
                    return
                }
            }
        case "moods":
            guard !row["mood"].isEmpty else {
                issue = "Select your mood."
                return
            }
            if let today = store.items("moods").first(where: {
                store.calendar.isDate($0.date, inSameDayAs: row.date)
            }) {
                guard row.id == today.id else {
                    issue = "That day already has a check-in. Edit it in Journal."
                    return
                }
            }
            row.title = row["mood"]
        case "habits":
            if row.type != "Daily", days.isEmpty {
                issue = "Select a weekday."
                return
            }
        case "tasks":
            appendSubtask()
            row.subtasks = checklist.filter {
                !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
            if row["notify"] == "1" && !row.isComplete && row.date <= Date.now {
                issue = "Choose a future deadline for your reminder."
                return
            }
            if previous?.date != row.date { row["monthlyDay"] = "" }
        case "reminders":
            if row.type == "Selected days", days.isEmpty {
                issue = "Select a weekday."
                return
            }
            if row.type == "Once", row.date <= Date.now {
                issue = "Choose a future time."
                return
            }
            if row.category == "Medication", row.title.isEmpty {
                issue = "Enter your own instructions."
                return
            }
            if row.title.isEmpty { row.title = row.category }
        case "water":
            row.title = "Water"
            Life.saveWater(row, store)
            if store.error == nil { dismiss() }
            return
        case "wellness": row.title = metric.label
        default: break
        }
        store.save(row)
        guard store.error == nil else {
            if row.kind == "journal", imageData != nil,
                let url = JournalPhoto.location(row, root: store.directory)
            {
                try? FileManager.default.removeItem(at: url)
                row["photo"] = previous?["photo"] ?? ""
            }
            issue = store.error
            store.error = nil
            return
        }
        if row.kind == "journal", let previous, row["photo"] != previous["photo"],
            let old = JournalPhoto.location(previous, root: store.directory)
        {
            try? FileManager.default.removeItem(at: old)
        }
        if ["tasks", "habits", "reminders"].contains(row.kind) { LifeAlerts.sync(row, store) }
        dismiss()
    }
}
