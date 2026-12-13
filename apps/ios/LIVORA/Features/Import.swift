import AVFoundation
import ImageIO
import PDFKit
import SwiftUI
import UniformTypeIdentifiers
import Vision
import VisionKit

enum BankLayout: String, CaseIterable, Sendable {
    case standard = "Type column or expense"
    case bank = "Bank • positive is income"
    case card = "Card • positive is expense"
}
enum ImportParser {
    static func key(_ header: String) -> String {
        let text = header.lowercased().trimmingCharacters(in: .whitespaces)
        switch text {
        case "transaction date", "posting date", "value date", "trans date", "booking date": return "date"
        case "debit amount", "withdrawal", "withdrawals", "money out", "dr": return "debit"
        case "credit amount", "deposit", "deposits", "money in", "cr": return "credit"
        case "transaction id", "reference", "reference no", "reference number", "transaction reference", "ref":
            return "id"
        case "narration", "particulars", "details", "transaction description", "memo",
            "description of transaction":
            return "description"
        case "transaction amount", "signed amount": return "amount"
        default: return text
        }
    }
    /// A newline terminates a record only outside a quoted field. Swift treats CRLF as one Character.
    static func records(_ input: String) throws -> [[String]] {
        var rows = [[String]]()
        var fields = [String]()
        var value = ""
        var quoted = false
        var closed = false
        var length = 0
        func push() throws {
            guard fields.count < 64 else { throw Failure("Use a CSV with at most 64 columns.") }
            fields.append(value.trimmingCharacters(in: .whitespacesAndNewlines))
            value = ""
            closed = false
            length = 0
        }
        func finish() throws {
            try push()
            if fields.count > 1 || !fields[0].isEmpty { rows.append(fields) }
            guard rows.count <= 1001 else { throw Failure("Use at most 1,000 transactions.") }
            fields = []
        }
        var i = input.startIndex
        if input.first == "\u{feff}" { i = input.index(after: i) }
        while i < input.endIndex {
            let ch = input[i]
            i = input.index(after: i)
            length += 1
            guard length <= 8192 else { throw Failure("A CSV field is too long.") }
            if quoted {
                if ch != "\"" {
                    value.append(ch)
                } else if i < input.endIndex && input[i] == "\"" {
                    value.append("\"")
                    i = input.index(after: i)
                } else {
                    quoted = false
                    closed = true
                }
            } else if ch.isNewline {
                try finish()
            } else if ch == "," {
                try push()
            } else if closed {
                guard ch.isWhitespace else { throw Failure("Unexpected text after a closing quote.") }
            } else if ch == "\"" {
                guard value.isEmpty else { throw Failure("Check the quotation marks in the CSV.") }
                quoted = true
            } else {
                value.append(ch)
            }
        }
        guard !quoted else { throw Failure("The CSV has an unclosed quoted field.") }
        try finish()
        return rows
    }
    static func date(_ input: String, calendar: Calendar) -> Date? {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = calendar.timeZone
        df.isLenient = false
        for format in ["yyyy-MM-dd", "dd/MM/yyyy", "dd-MM-yyyy", "dd MMM yyyy"] {
            df.dateFormat = format
            if let result = df.date(from: input), df.string(from: result) == input { return result }
        }
        return nil
    }
    static func number(_ raw: String) -> Decimal? {
        if raw.contains(","), raw.wholeMatch(of: /-?[0-9]{1,3}(,[0-9]{3})+(\.[0-9]{1,4})?/) == nil {
            return nil
        }
        let normalized = raw.replacingOccurrences(of: ",", with: "")
        guard normalized.wholeMatch(of: /-?[0-9]{1,16}(\.[0-9]{1,4})?/) != nil else { return nil }
        return Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }
    static func csv(_ input: String, currency: String, calendar: Calendar, layout: BankLayout = .standard) throws
        -> [Entry]
    {
        try transactions(records(input), currency: currency, calendar: calendar, layout: layout)
    }
    static func transactions(
        _ lines: [[String]], currency: String, calendar: Calendar, layout: BankLayout = .standard
    ) throws -> [Entry] {
        guard let first = lines.first, lines.count >= 2 else {
            throw Failure("Choose a statement with 1 to 1,000 rows.")
        }
        let keys = first.map(key)
        let split = keys.contains("debit") && keys.contains("credit")
        guard Set(keys).count == keys.count, keys.contains("date"), keys.contains("amount") != split else {
            throw Failure(
                "Use a date and either an amount or separate debit and credit columns. Use unique headings.")
        }
        var rows = [Entry]()
        for (index, values) in lines.dropFirst().enumerated() {
            func field(_ key: String) -> String {
                guard let i = keys.firstIndex(of: key), i < values.count else { return "" }
                return values[i]
            }
            let signedValue: Decimal?
            var type = field("type").lowercased()
            if split {
                let debit = field("debit").isEmpty ? 0 : number(field("debit"))
                let credit = field("credit").isEmpty ? 0 : number(field("credit"))
                guard let debit, let credit, debit >= 0, credit >= 0, (debit == 0) != (credit == 0) else {
                    throw Failure("Row \(index+2) needs exactly one positive debit or credit.")
                }
                signedValue = credit - debit
                let implied = debit > 0 ? "expense" : (layout == .card ? "refund" : "income")
                guard type.isEmpty || type == implied || (credit > 0 && type == "refund") else {
                    throw Failure("Row \(index+2) has a conflicting transaction type.")
                }
                if type.isEmpty { type = implied }
            } else {
                signedValue = number(field("amount"))
                if type.isEmpty, let value = signedValue {
                    switch layout {
                    case .bank: type = value > 0 ? "income" : "expense"
                    case .card: type = value > 0 ? "expense" : "refund"
                    case .standard: type = "expense"
                    }
                }
            }
            guard values.count == keys.count, let day = date(field("date"), calendar: calendar),
                let signed = signedValue, signed != 0,
                field("currency").isEmpty || field("currency") == currency,
                ["", "expense", "income", "refund"].contains(field("type").lowercased())
            else { throw Failure("Check row \(index+2). Use the active currency and the column format shown.") }
            let title = field("merchant").isEmpty ? field("description") : field("merchant")
            var row = Entry(
                "transactions", title: title, amount: abs(signed), date: day, type: type,
                category: field("category"), currency: currency)
            row["importID"] = field("id")
            row["reference"] = field("id")
            row["imported"] = "true"
            row["sourceRow"] = String(index + 2)
            rows.append(row)
        }
        return rows
    }
    static func receipt(_ input: String, currency: String, calendar: Calendar) -> Entry? {
        let lines = input.split(whereSeparator: \.isNewline).map(String.init)
        guard let merchant = lines.first else { return nil }
        var row = Entry(
            "transactions", title: String(merchant.prefix(120)), type: "expense", category: "Other",
            currency: currency)
        var items = [String]()
        for line in lines {
            let lower = line.lowercased()
            if let stamp = line.firstMatch(of: /\d{4}-\d{2}-\d{2}|\d{2}[\/-]\d{2}[\/-]\d{4}/),
                let date = date(String(stamp.output), calendar: calendar)
            {
                row.date = date
            }
            if let code = line.firstMatch(of: /\b(PKR|USD|AED|CAD|GBP|AUD|SAR)\b/) {
                row.currency = String(code.1)
            }
            guard let value = line.matches(of: /[0-9][0-9,]*(?:\.[0-9]{1,2})?/).last,
                let amount = number(String(value.output))
            else { continue }
            if lower.contains("subtotal") || lower.contains("sub total") {
                row["subtotal"] = amount.description
            } else if lower.contains("discount") {
                row["discount"] = amount.description
            } else if lower.contains("tax") || lower.contains("vat") {
                row["tax"] = amount.description
            } else if lower.contains("total") || lower.contains("amount due") {
                row.amount = amount
            } else if line != merchant,
                let item = line.firstMatch(of: /^\s*(?:(\d{1,3})\s*[xX×]\s*)?(.+?)\s+([0-9,]+[.]\d{2})\s*$/),
                let price = number(String(item.3)), !lower.contains("change"), !lower.contains("cash")
            {
                let count = item.1.map(String.init) ?? "1"
                items.append("\(count) × \(item.2) · \(price.description)")
            }
        }
        row["localItems"] = String(items.joined(separator: "\n").prefix(4000))
        return row
    }
    static func statement(_ text: String, currency: String, calendar: Calendar, layout: BankLayout = .standard)
        -> [Entry]
    {
        text.split(whereSeparator: \.isNewline).prefix(1000).enumerated().compactMap { index, line in
            guard
                let parts = line.firstMatch(
                    of: /^(\d{4}-\d{2}-\d{2}|\d{2}\/\d{2}\/\d{4})\s+(.+?)\s+(-?[\d,]+\.\d{2})(?:\s+(CR|DR))?$/),
                let stamp = date(String(parts.1), calendar: calendar), let amount = number(String(parts.3)),
                amount != 0
            else { return nil }
            let type: String
            if let suffix = parts.4 {
                type = suffix == "DR" ? "expense" : (layout == .card ? "refund" : "income")
            } else if layout == .bank {
                type = amount > 0 ? "income" : "expense"
            } else {
                type = layout == .card && amount < 0 ? "refund" : "expense"
            }
            return Entry(
                "transactions", title: String(parts.2), amount: abs(amount), date: stamp, type: type,
                currency: currency, extra: ["imported": "true", "sourceRow": String(index + 1)])
        }
    }
    static func duplicate(_ row: Entry, in others: [Entry], calendar: Calendar) -> Bool {
        others.contains { old in
            old.kind == "transactions" && old.id != row.id && old.currency == row.currency
                && ((!row["importID"].isEmpty && old["importID"] == row["importID"])
                    || (row.amount == old.amount && calendar.isDate(row.date, inSameDayAs: old.date)
                        && row.title.caseInsensitiveCompare(old.title) == .orderedSame))
        }
    }
    static func recognize(_ data: Data) throws -> String {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(
                source, 0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 3000,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                ] as CFDictionary)
        else { throw Failure("Invalid image.") }
        return try recognize(image)
    }
    static func recognize(_ image: CGImage) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        try VNImageRequestHandler(cgImage: image).perform([request])
        // Vision often returns dates, descriptions and amounts as separate columns.
        let blocks = (request.results ?? []).sorted { $0.boundingBox.midY > $1.boundingBox.midY }
        var lines = [[VNRecognizedTextObservation]]()
        for block in blocks {
            let box = block.boundingBox
            if let previous = lines.last?.first?.boundingBox,
                abs(box.midY - previous.midY) <= 0.45 * max(box.height, previous.height)
            {
                lines[lines.count - 1].append(block)
            } else {
                lines.append([block])
            }
        }
        return lines.map { line in
            line.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
                .compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
        }.joined(separator: "\n")
    }
    static func pdfText(_ data: Data, scan: (CGImage) throws -> String = recognize) throws -> String {
        guard let document = PDFDocument(data: data), !document.isLocked,
            (1...50).contains(document.pageCount)
        else { throw Failure("Use an unlocked PDF of up to 50 pages.") }
        var text = ""
        var scans = 0
        for index in 0..<document.pageCount {
            try Task.checkCancellation()
            let content: String = try autoreleasepool {
                guard let page = document.page(at: index) else { throw Failure("Unreadable PDF page.") }
                let layer = page.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if !layer.isEmpty { return layer }
                scans += 1
                guard scans <= 10 else {
                    throw Failure("Split the statement into files of up to 10 scanned pages.")
                }
                let bounds = page.bounds(for: .cropBox)
                let edge = max(bounds.width, bounds.height)
                guard edge.isFinite, min(bounds.width, bounds.height) > 0 else {
                    throw Failure("Invalid page dimensions.")
                }
                let size = CGSize(width: 2200 * (bounds.width / edge), height: 2200 * (bounds.height / edge))
                guard let image = page.thumbnail(of: size, for: .cropBox).cgImage else {
                    throw Failure("Unable to read a scanned page.")
                }
                return try scan(image)
            }
            guard text.utf8.count + content.utf8.count < 300000 else {
                throw Failure("Split the statement into smaller files.")
            }
            text += content + "\n"
        }
        return text
    }
}
struct Scanner: UIViewControllerRepresentable {
    var finish: (Data?) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(finish) }
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scanner = VNDocumentCameraViewController()
        scanner.delegate = context.coordinator
        return scanner
    }
    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}
    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let finish: (Data?) -> Void
        init(_ finish: @escaping (Data?) -> Void) { self.finish = finish }
        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan
        ) { finish(scan.pageCount > 0 ? scan.imageOfPage(at: 0).jpegData(compressionQuality: 0.85) : nil) }
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { finish(nil) }
        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController, didFailWithError error: Error
        ) { finish(nil) }
    }
}
struct ImportView: View {
    @Environment(Store.self) var store
    @Environment(\.dismiss) var dismiss
    var camera = false
    @State var scan = false
    @State var choose = false
    @State var rows = [Entry]()
    @State var selected: Entry?
    @State var raw = ""
    @State var issue = ""
    @State var busy = false
    @State var image: Data?
    @State var saved = 0
    @State private var layout = BankLayout.standard
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Statement format", selection: $layout) {
                        ForEach(BankLayout.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.disabled(!rows.isEmpty)
                    Button("Scan one receipt", systemImage: "viewfinder") { Task { await start() } }
                    Button("Choose from Files", systemImage: "doc") { choose = true }
                    Text(
                        "Images, PDF (50 pages, up to 10 scanned) or UTF-8 CSV / single-sheet XLSX up to 12 MB. Use date,merchant,amount,category,type,currency,id. Dates use yyyy-MM-dd or dd/MM/yyyy. Separate debit and credit columns also work. Confirm each entry. Review transfers, card repayments and signs."
                    ).font(.caption)
                }.disabled(busy)
                if busy { ProgressView("Reading locally…") }
                if !issue.isEmpty { Text(issue).foregroundStyle(.red) }
                if !raw.isEmpty { DisclosureGroup("Original text") { Text(raw).textSelection(.enabled) } }
                if !rows.isEmpty, rows.first?["imported"] == "true" {
                    Section("Remaining for review") {
                        Text("\(rows.count) entries")
                        ForEach(["expense", "income", "refund"], id: \.self) { type in
                            let total = rows.filter { $0.type == type }.reduce(Decimal.zero) { $0 + $1.amount }
                            if total > 0 { LabeledContent(type.capitalized, value: store.money(total)) }
                        }
                    }
                }
                if saved > 0 { Text("\(saved) saved") }
                Section("Review each entry") {
                    ForEach(rows) { row in
                        let duplicate = ImportParser.duplicate(
                            row, in: store.entries + rows, calendar: store.calendar)
                        Button {
                            var draft = row
                            draft.account = store.transaction("expense").account
                            selected = draft
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                if !row["sourceRow"].isEmpty {
                                    Text("Row " + row["sourceRow"] + " · " + row.type.capitalized).font(
                                        .caption.bold())
                                }
                                Text(row.displayName)
                                Text(
                                    "\(row.date.formatted(date:.abbreviated,time:.omitted)) · \(row.currency) \(row.amount.description)"
                                )
                                if duplicate {
                                    Text("Possible duplicate · check before saving").foregroundStyle(.orange)
                                }
                                ForEach(["subtotal", "tax", "discount"], id: \.self) { field in
                                    if !row[field].isEmpty {
                                        Text(field.capitalized + " " + row[field]).font(.caption)
                                    }
                                }
                            }
                        }.swipeActions { Button("Skip") { rows.removeAll { $0.id == row.id } } }
                    }
                }
            }.navigationTitle("Review import").toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
            .task { if camera { await start() } }
            .fullScreenCover(isPresented: $scan) {
                Scanner { bytes in
                    scan = false
                    if let bytes { process(bytes, "image") } else { issue = "No receipt captured." }
                }
            }
            .sheet(
                item: $selected,
                onDismiss: {
                    let ids = Set(store.items("transactions").map(\.id))
                    let count = rows.count
                    rows.removeAll { ids.contains($0.id) }
                    saved += count - rows.count
                }
            ) { EntryEditor($0, receiptImage: image) }
            .fileImporter(
                isPresented: $choose,
                allowedContentTypes: [
                    .commaSeparatedText, .image, .pdf, UTType(filenameExtension: "xlsx") ?? .spreadsheet,
                ]
            ) {
                result in
                do {
                    let file = try result.get()
                    let scoped = file.startAccessingSecurityScopedResource()
                    defer { if scoped { file.stopAccessingSecurityScopedResource() } }
                    guard let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 12_000_000
                    else { throw Failure("File too large.") }
                    process(try Data(contentsOf: file), file.pathExtension.lowercased())
                } catch { issue = error.localizedDescription }
            }
        }
    }
    func start() async {
        guard VNDocumentCameraViewController.isSupported, await AVCaptureDevice.requestAccess(for: .video) else {
            issue = "Camera unavailable. Select an image in Files."
            return
        }
        scan = true
    }
    func process(_ data: Data, _ ext: String) {
        issue = ""
        rows = []
        raw = ""
        image = nil
        busy = true
        let calendar = store.calendar
        let currency = store.currency
        let layout = layout
        Task {
            defer { busy = false }
            do {
                let result = try await Task.detached(priority: .userInitiated) { () -> ([Entry], String) in
                    if ext == "xlsx" {
                        return (
                            try Workbook.transactions(
                                data, currency: currency, calendar: calendar, layout: layout), ""
                        )
                    }
                    if ext == "csv" {
                        guard let csv = String(data: data, encoding: .utf8) else {
                            throw Failure("Choose a UTF-8 CSV.")
                        }
                        return (
                            try ImportParser.csv(csv, currency: currency, calendar: calendar, layout: layout), ""
                        )
                    }
                    if ext == "pdf" {
                        let text = try ImportParser.pdfText(data)
                        return (
                            ImportParser.statement(text, currency: currency, calendar: calendar, layout: layout),
                            text
                        )
                    }
                    let text = try ImportParser.recognize(data)
                    let transactions = ImportParser.statement(
                        text, currency: currency, calendar: calendar, layout: layout)
                    if !transactions.isEmpty { return (transactions, text) }
                    return (
                        [ImportParser.receipt(text, currency: currency, calendar: calendar)].compactMap { $0 },
                        text
                    )
                }.value
                rows = result.0
                raw = result.1
                if !["csv", "pdf", "xlsx"].contains(ext), rows.first?["imported"] != "true" {
                    image = UIImage(data: data)?.jpegData(compressionQuality: 0.8)
                }
                if rows.first?["imported"] == "true" && !raw.isEmpty {
                    let omitted = raw.split(whereSeparator: \.isNewline).count - rows.count
                    if omitted > 0 {
                        issue =
                            "\(omitted) lines did not match, including any headers. Compare against the original text."
                    }
                }
                if rows.isEmpty { issue = "No clear entries found. Use a CSV or manual entry." }
            } catch { issue = error.localizedDescription }
        }
    }
}
