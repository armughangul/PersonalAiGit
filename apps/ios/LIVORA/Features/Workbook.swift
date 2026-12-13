import Foundation
import zlib

/// Read a bounded, values-only Excel statement. Nothing is extracted to the file system.
enum Workbook {
    static func transactions(_ data: Data, currency: String, calendar: Calendar, layout: BankLayout = .standard)
        throws -> [Entry]
    {
        let parts = try members(data)
        guard let sheet = parts["xl/worksheets/sheet1.xml"], let book = parts["xl/workbook.xml"] else {
            throw Failure("Choose a standard, single-sheet .xlsx file or export it as CSV.")
        }
        let metadata = try SheetReader.read(book)
        guard metadata.sheets == 1 else { throw Failure("Export only the statement sheet as a workbook.") }
        let strings = try parts["xl/sharedStrings.xml"].map { try SheetReader.read($0).strings } ?? []
        var rows = try SheetReader.read(sheet, strings: strings).rows
        guard let headers = rows.first, let index = headers.firstIndex(where: { ImportParser.key($0) == "date" })
        else {
            throw Failure("Include date and amount column headings on the first row.")
        }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        guard
            let origin = gregorian.date(
                from: DateComponents(
                    year: metadata.use1904 ? 1904 : 1899,
                    month: metadata.use1904 ? 1 : 12, day: metadata.use1904 ? 1 : 30))
        else { throw Failure("Invalid spreadsheet date system.") }
        for i in 1..<rows.count {
            guard rows[i].count <= headers.count else { throw Failure("A value has no column heading.") }
            rows[i] += Array(repeating: "", count: headers.count - rows[i].count)
            if let serial = Double(rows[i][index]), serial >= (metadata.use1904 ? 0 : 61), serial < 2_957_000,
                let date = gregorian.date(byAdding: .day, value: Int(serial), to: origin)
            {
                let c = gregorian.dateComponents([.year, .month, .day], from: date)
                rows[i][index] = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
            }
        }
        return try ImportParser.transactions(rows, currency: currency, calendar: calendar, layout: layout)
    }

    /// Only three known OOXML parts are needed. Use the central directory so streamed ZIPs also work.
    private static func members(_ input: Data) throws -> [String: Data] {
        let bad = Failure("Invalid or unsupported workbook. Use an unlocked .xlsx file or UTF-8 CSV.")
        guard (22...12_000_000).contains(input.count) else { throw bad }
        let bytes = Array(input)
        func word(_ offset: Int) -> Int {
            Int(bytes[offset]) | Int(bytes[offset + 1]) << 8
        }
        func long(_ offset: Int) -> Int {
            word(offset) | word(offset + 2) << 16
        }
        guard
            let end = stride(from: bytes.count - 22, through: max(0, bytes.count - 65557), by: -1)
                .first(where: { long($0) == 0x0605_4b50 && $0 + 22 + word($0 + 20) == bytes.count }),
            long(end + 4) == 0, word(end + 8) == word(end + 10), word(end + 10) <= 512
        else { throw bad }
        let start = long(end + 16)
        guard start + long(end + 12) == end else { throw bad }
        var cursor = start
        var result = [String: Data]()
        for _ in 0..<word(end + 10) {
            guard cursor + 46 <= end, long(cursor) == 0x0201_4b50 else { throw bad }
            let header = cursor
            let length = word(header + 28)
            cursor += 46 + length + word(header + 30) + word(header + 32)
            guard cursor <= end else { throw bad }
            let name = String(decoding: bytes[(header + 46)..<(header + 46 + length)], as: UTF8.self)
            guard ["xl/worksheets/sheet1.xml", "xl/sharedStrings.xml", "xl/workbook.xml"].contains(name) else {
                continue
            }
            let source = long(header + 42)
            let method = word(header + 10)
            let packed = long(header + 20)
            let size = long(header + 24)
            guard result[name] == nil, word(header + 8) & 1 == 0, source + 30 <= start,
                long(source) == 0x0403_4b50, word(source + 8) == method, (1...4_000_000).contains(size)
            else { throw bad }
            let offset = source + 30 + word(source + 26) + word(source + 28)
            guard packed > 0, offset + packed <= start else { throw bad }
            var content: Data
            if method == 0 && packed == size {
                content = Data(bytes[offset..<(offset + packed)])
            } else if method == 8 {
                var stream = z_stream()
                guard inflateInit2_(&stream, -MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK
                else { throw bad }
                defer { inflateEnd(&stream) }
                var compressed = Array(bytes[offset..<(offset + packed)])
                var out = [UInt8](repeating: 0, count: size + 1)
                let status = compressed.withUnsafeMutableBufferPointer { src in
                    out.withUnsafeMutableBufferPointer { dst in
                        stream.next_in = src.baseAddress
                        stream.avail_in = uInt(packed)
                        stream.next_out = dst.baseAddress
                        stream.avail_out = uInt(size + 1)
                        return inflate(&stream, Z_FINISH)
                    }
                }
                guard status == Z_STREAM_END, stream.total_out == size, stream.total_in == packed else {
                    throw bad
                }
                content = Data(out.prefix(size))
            } else {
                throw bad
            }
            let checksum = content.withUnsafeBytes {
                crc32(0, $0.bindMemory(to: UInt8.self).baseAddress, uInt(size))
            }
            guard checksum == long(header + 16) else { throw bad }
            result[name] = content
        }
        return result
    }
}

private final class SheetReader: NSObject, XMLParserDelegate {
    var rows = [[String]]()
    var strings = [String]()
    var use1904 = false
    var sheets = 0
    private var shared = [String]()
    private var row = [String]()
    private var text = ""
    private var type = ""
    private var reading = false
    private var budget = 4_000_000
    private var depth = 0
    private var problem: Failure?

    static func read(_ data: Data, strings: [String] = []) throws -> SheetReader {
        guard let xml = String(data: data, encoding: .utf8), !xml.contains("\0"),
            !xml.contains("<!DOCTYPE"), !xml.contains("<!ENTITY")
        else { throw Failure("Unsupported workbook XML.") }
        let reader = SheetReader()
        reader.shared = strings
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.shouldProcessNamespaces = true
        parser.delegate = reader
        let success = parser.parse()
        if let error = reader.problem { throw error }
        guard success else { throw Failure("Unreadable spreadsheet. Try exporting a CSV.") }
        return reader
    }

    func parser(
        _ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
        attributes: [String: String]
    ) {
        depth += 1
        guard depth <= 64 else {
            parser.abortParsing()
            return
        }
        switch name {
        case "workbookPr": use1904 = ["1", "true"].contains(attributes["date1904"] ?? "")
        case "sheet": sheets += 1
        case "row": row = []
        case "si": text = ""
        case "c":
            text = ""
            type = attributes["t"] ?? "n"
            guard ["n", "s", "inlineStr", "str", "d"].contains(type) else {
                problem = Failure("Use plain text, date and number cells only.")
                parser.abortParsing()
                return
            }
            if let reference = attributes["r"] {
                var column = 0
                for byte in reference.utf8.prefix(3) where (65...90).contains(byte) {
                    column = column * 26 + Int(byte) - 64
                }
                guard column > row.count, column <= 64 else {
                    parser.abortParsing()
                    return
                }
                while row.count < column - 1 { row.append("") }
            }
        case "t", "v": reading = true
        case "f":
            problem = Failure("Paste formulas as values before importing the statement.")
            parser.abortParsing()
        default: break
        }
    }
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard reading else { return }
        guard text.utf8.count + string.utf8.count <= 8192 else {
            parser.abortParsing()
            return
        }
        text += string
    }
    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        depth -= 1
        switch name {
        case "t", "v": reading = false
        case "si":
            guard strings.count < 64064 else {
                parser.abortParsing()
                return
            }
            strings.append(text)
        case "c":
            if type == "s" {
                guard let i = Int(text), shared.indices.contains(i) else {
                    parser.abortParsing()
                    return
                }
                text = shared[i]
            }
            budget -= text.utf8.count
            guard row.count < 64, budget >= 0 else {
                parser.abortParsing()
                return
            }
            row.append(text.trimmingCharacters(in: .whitespacesAndNewlines))
        case "row":
            if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
            guard rows.count <= 1001 else {
                parser.abortParsing()
                return
            }
        default: break
        }
    }
}
