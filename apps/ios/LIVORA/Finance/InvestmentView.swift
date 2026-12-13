import Charts
import SwiftUI
import UserNotifications

enum EconomicSeries: String, CaseIterable, Sendable {
    case fx = "PA.NUS.FCRF"
    case inflation = "FP.CPI.TOTL.ZG"
    case realRate = "FR.INR.RINR"
    case deposit = "FR.INR.DPST"
    case growth = "NY.GDP.MKTP.KD.ZG"
    var name: String {
        switch self {
        case .fx: "Official exchange rate"
        case .inflation: "Consumer inflation"
        case .realRate: "Real interest rate"
        case .deposit: "Deposit interest rate"
        case .growth: "GDP growth"
        }
    }
    var basis: String {
        switch self {
        case .fx: "Annual average of local currency per US dollar"
        case .inflation: "Annual change in the consumer price index"
        case .realRate: "Lending rate adjusted for inflation using the GDP deflator"
        case .deposit: "Reported annual deposit rate. Bank products and reporting methods vary."
        case .growth: "Annual GDP growth at constant prices"
        }
    }
}
struct HistoricalSeries: Sendable {
    struct Sample: Decodable, Identifiable, Sendable {
        let date: String
        let value: Decimal?
        let indicator: Identifier
        let country: Identifier
        struct Identifier: Decodable, Sendable { let id: String }
        var id: String { date }
    }
    let country, unit, source: String
    let series: EconomicSeries
    let retrieved: Date
    let observations: [Sample]
}

extension HistoricalSeries {
    struct MatchedYear {
        let year: String
        let first, second: Decimal
    }
    func matches(_ other: HistoricalSeries) -> [MatchedYear] {
        guard series == other.series, unit == other.unit, series != .fx else { return [] }
        return observations.reversed().compactMap { point in
            guard let left = point.value,
                let right = other.observations.first(where: { $0.date == point.date })?.value
            else { return nil }
            return MatchedYear(year: point.date, first: left, second: right)
        }
    }
}

protocol MarketHistoryProvider: Sendable {
    func history(_ series: EconomicSeries, country: String) async throws -> HistoricalSeries
}
struct WorldBankHistory: MarketHistoryProvider {
    private struct Response: Decodable {
        let points: [HistoricalSeries.Sample]
        private struct Metadata: Decodable { let lastupdated: String }
        init(from decoder: Decoder) throws {
            var input = try decoder.unkeyedContainer()
            _ = try input.decode(Metadata.self)
            points = try input.decode([HistoricalSeries.Sample].self)
        }
    }
    func history(_ series: EconomicSeries, country: String) async throws -> HistoricalSeries {
        let codes = [
            "PK": "PKR", "US": "USD", "GB": "GBP", "AE": "AED", "SA": "SAR", "CA": "CAD", "AU": "AUD",
        ]
        guard let currency = codes[country],
            let url = URL(
                string:
                    "https://api.worldbank.org/v2/country/\(country)/indicator/\(series.rawValue)?format=json&per_page=12"
            )
        else {
            throw URLError(.unsupportedURL)
        }
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        let (data, result) = try await URLSession.shared.data(for: request)
        guard let http = result as? HTTPURLResponse, http.statusCode == 200,
            http.url?.host == "api.worldbank.org"
        else { throw URLError(.badServerResponse) }
        return try Self.parse(data, series: series, country: country, currency: currency, fetched: .now)
    }
    static func parse(_ data: Data, series: EconomicSeries, country: String, currency: String, fetched: Date)
        throws -> HistoricalSeries
    {
        let response = try JSONDecoder().decode(Response.self, from: data)
        let points = response.points.filter { $0.value != nil && $0.date.count == 4 && Int($0.date) != nil }
            .sorted { $0.date < $1.date }
        guard !points.isEmpty, Set(points.map(\.date)).count == points.count,
            points.allSatisfy({ $0.indicator.id == series.rawValue && $0.country.id == country })
        else { throw URLError(.cannotParseResponse) }
        return HistoricalSeries(
            country: country, unit: series == .fx ? currency + "/USD" : "%",
            source: "World Bank • World Development Indicators", series: series, retrieved: fetched,
            observations: points)
    }
}

private struct ResearchLink: Identifiable {
    let name, source, url: String
    var id: String { name }
    init(_ name: String, _ source: String, _ url: String) {
        self.name = name
        self.source = source
        self.url = url
    }
    static let pakistan = [
        ResearchLink("Savings products", "National Savings", "https://savings.gov.pk/products/"),
        ResearchLink(
            "Treasury bills and government bonds", "State Bank of Pakistan",
            "https://investpak.sbp.org.pk/benefits_of_investment_in_government_bonds/pages"),
        ResearchLink(
            "Bank rates and currency data", "State Bank of Pakistan", "https://www.sbp.org.pk/economic-data"),
        ResearchLink(
            "Stocks and ETFs", "Pakistan Stock Exchange",
            "https://www.psx.com.pk/psx/product-and-services/data-services-vending"),
        ResearchLink(
            "Fund performance", "MUFAP", "https://www.mufap.com.pk/Industry/IndustryStatDaily?tab=1"),
        ResearchLink(
            "Inflation and prices", "Pakistan Bureau of Statistics",
            "https://www.pbs.gov.pk/price-statistics/"),
        ResearchLink(
            "Small business feasibility studies", "SMEDA",
            "https://smeda.org/index.php?id=122%3Asmeda-pre-feasibilities&option=com_phocadownload&view=category"
        ),
    ]
    static let islamic = [
        ResearchLink(
            "Shariah-compliant products", "National Savings",
            "https://savings.gov.pk/shariah-compliant-product/"),
        ResearchLink(
            "Shariah screening principles", "SECP",
            "https://www.secp.gov.pk/document/guidelines-for-shariah-compliant-investing-on-pakistan-stock-exchange-limited-august-2022/"
        ),
        ResearchLink(
            "Islamic fund categories", "MUFAP", "https://www.mufap.com.pk/Industry/IndustryStatDaily?tab=1"),
    ]
    static let international = [
        ResearchLink(
            "Shares, bonds and funds", "Investor.gov",
            "https://www.investor.gov/introduction-investing/investing-basics/investment-products"),
        ResearchLink(
            "Index funds", "Investor.gov",
            "https://www.investor.gov/introduction-investing/investing-basics/investment-products/mutual-funds-and-exchange-traded-4"
        ),
        ResearchLink(
            "Gold and other commodity trends", "World Bank",
            "https://www.worldbank.org/en/research/commodity-markets"),
        ResearchLink(
            "Risk and time horizons", "Investor.gov",
            "https://www.investor.gov/introduction-investing/getting-started/asset-allocation"),
    ]
}

struct InvestmentView: View {
    @Environment(Store.self) private var store
    @State private var series = EconomicSeries.fx
    @State private var history: HistoricalSeries?
    @State private var loading = false
    @State private var failed = false
    @State private var draft: Entry?
    @State private var shariah = false
    @State private var studyCost = ""
    @State private var gain = ""
    var provider: any MarketHistoryProvider = WorldBankHistory()
    private var country: String { store.profile["country"] }
    var body: some View {
        Form {
            Section {
                Label("Live prices unavailable", systemImage: "clock.badge.questionmark")
                Text(
                    "Educational research only. No trades or personal investment recommendations. Market prices and returns can fall."
                ).font(.caption)
                if !store.profile["risk"].isEmpty {
                    LabeledContent("Your risk preference", value: store.profile["risk"])
                }
            }
            Section("Watchlist") {
                ForEach(store.ledger.items("investment-watchlists")) { item in
                    NavigationLink {
                        WatchDetail(initial: item)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(item.title)
                            if item.amount > 0 {
                                Text("Alert \(item.type) \(store.money(item.amount))").font(.caption)
                            }
                        }
                    }
                }
                Button("Watch an item", systemImage: "plus") { draft = Entry("investment-watchlists") }
            }
            if !store.demo && store.signedIn {
                NavigationLink("ECB reference alerts") { ReferenceAlerts() }
                ECBReference()
            }
            Section("Compare") {
                NavigationLink("Historical rates and regional growth") {
                    CompareRegions(
                        provider: provider,
                        region: ["PK", "GB", "US", "CA", "AU", "AE", "SA"].contains(country) ? country : "PK")
                }
                NavigationLink("Business feasibility and break-even") { CompareBusiness() }
            }
            Section("Historical context • " + country) {
                Picker("Indicator", selection: $series) {
                    ForEach(EconomicSeries.allCases, id: \.self) { Text($0.name).tag($0) }
                }.disabled(loading).onChange(of: series) {
                    history = nil
                    failed = false
                }
                Button("Load World Bank history", systemImage: "arrow.down.circle") {
                    Task {
                        history = nil
                        failed = false
                        loading = true
                        defer { loading = false }
                        do { history = try await provider.history(series, country: country) } catch {
                            failed = true
                        }
                    }
                }.disabled(loading)
                if loading { ProgressView() }
                if failed {
                    Text("History unavailable for this region or connection. No estimates shown.").font(
                        .caption)
                }
                if let history {
                    Chart(history.observations) { sample in
                        if let value = sample.value {
                            LineMark(
                                x: .value("Year", sample.date), y: .value(history.unit, value.chartValue))
                            PointMark(
                                x: .value("Year", sample.date), y: .value(history.unit, value.chartValue)
                            )
                            .accessibilityLabel(Text(sample.date))
                            .accessibilityValue(Text(value.quantized(4).description + " " + history.unit))
                        }
                    }.chartXAxis(.hidden).frame(height: 130)
                    Text("\(history.source) • Historical annual data • \(history.country) • \(history.unit)")
                        .font(.caption.bold())
                    Text("\(history.series.basis). Retrieved \(history.retrieved.formatted()).").font(
                        .caption)
                    DisclosureGroup("Observations") {
                        ForEach(history.observations.reversed()) { sample in
                            LabeledContent(
                                sample.date,
                                value: (sample.value?.quantized(4).description ?? "Unavailable") + " "
                                    + history.unit)
                        }
                    }
                    if let url = URL(
                        string: "https://data.worldbank.org/indicator/" + history.series.rawValue)
                    {
                        Link("Source and methodology", destination: url)
                    }
                }
                Text(
                    "On request, the country code and indicator go to the World Bank. Values describe past years and cannot price a trade."
                ).font(.caption).foregroundStyle(.secondary)
            }
            if country == "PK" {
                Section("Pakistan") {
                    Toggle("Focus on Shariah resources", isOn: $shariah)
                    links(shariah ? ResearchLink.islamic : ResearchLink.pakistan + ResearchLink.islamic)
                    Text(
                        "Verify certification, fees, liquidity and eligibility with the provider. This filter selects resources only."
                    ).font(.caption)
                }
            }
            Section("Compare exposure") {
                Text(
                    "Short horizon • Check deposit withdrawal rules, treasury maturity and inflation exposure. Early sale can change proceeds."
                )
                Text(
                    "Long horizon • Equity and index funds can fluctuate sharply. Check holdings, trading volume, currency exposure and fees."
                )
                Text(
                    "Business or education • Recovery of your initial cost may take years. Test the effect of lower revenue and recurring costs."
                )
                DisclosureGroup("Compare risk and liquidity") {
                    Label("Savings accounts", systemImage: "building.columns")
                    Text(
                        "Lower price volatility. Review withdrawal limits and local deposit protection before treating funds as immediately available."
                    )
                    Label("Treasury bills", systemImage: "doc.plaintext")
                    Text(
                        "Short term. Review maturity and reinvestment risk. Selling early can change the price."
                    )
                    Label("Equity funds and ETFs", systemImage: "chart.line.uptrend.xyaxis")
                    Text(
                        "Higher price volatility. Compare diversification, costs, trading spreads and whether your horizon can absorb losses."
                    )
                    Label("Gold and currencies", systemImage: "globe")
                    Text(
                        "Prices can move against your home currency. Compare dealing spreads, custody costs and how quickly you could sell."
                    )
                    if let url = URL(
                        string:
                            "https://www.investor.gov/introduction-investing/getting-started/asset-allocation"
                    ) {
                        Link("Investor.gov • risk and time horizons", destination: url)
                    }
                    if let url = URL(string: "https://www.sbp.org.pk/dmmd/Guidelines/MTB.pdf") {
                        Link("SBP • treasury bill terms", destination: url)
                    }
                    Text("These are broad comparisons. Individual products can differ.").font(.caption)
                }
                NavigationLink("Compare return scenarios") { ScenarioView() }
            }
            Section("Business or skills investment") {
                InputProxy(label: "Startup or training cost", text: $studyCost)
                InputProxy(label: "Net gain per month", text: $gain)
                if let cost = Decimal.read(studyCost), let net = Decimal.read(gain), cost > 0 && net > 0 {
                    LabeledContent(
                        "Simple payback", value: store.masked ? "••••" : "\((cost / net).quantized(1)) months"
                    )
                    Text("Assumes constant monthly gain after expenses, with no financing cost.").font(
                        .caption)
                }
            }
            Section("International resources") { links(ResearchLink.international) }
        }.navigationTitle("Investment research")
            .onAppear { shariah = store.profile["shariah"] == "true" }
            .sheet(item: $draft) { EntryEditor($0) }
            .modifier(FinancialPrivacy())
    }
    @ViewBuilder private func links(_ resources: [ResearchLink]) -> some View {
        ForEach(resources) { item in
            if let url = URL(string: item.url) {
                Link(destination: url) {
                    VStack(alignment: .leading) {
                        Text(item.name)
                        Text(item.source).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

private struct InputProxy: View {
    let label: String
    @Binding var text: String
    var body: some View {
        HStack {
            Text(label)
            TextField("0", text: $text).multilineTextAlignment(.trailing).keyboardType(.decimalPad)
        }
    }
}

private struct WatchDetail: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let initial: Entry
    @State private var price = ""
    @State private var date = Date.now
    @State private var source = ""
    @State private var draft: Entry?
    @State private var crossed = false
    @State private var confirmRemoval = false
    var body: some View {
        let ledger = store.ledger
        let watch = ledger.records.first { $0.id == initial.id } ?? initial
        let snapshots = ledger.items("market-observations").filter { $0["link"] == watch.id }.sorted {
            $0.date < $1.date
        }
        Form {
            Section("Manual observation") {
                TextField("Source and price basis", text: $source)
                InputProxy(label: store.currency, text: $price)
                DatePicker("Market date", selection: $date, in: ...Date.now)
                Button("Record historical price") {
                    guard let value = Decimal.read(price), value > 0, !source.isEmpty else {
                        store.error = "Enter a price and source."
                        return
                    }
                    store.save(
                        Entry(
                            "market-observations", title: source, amount: value, date: date,
                            currency: store.currency,
                            extra: ["link": watch.id, "entered": String(Date.now.timeIntervalSince1970)]))
                    crossed =
                        watch.amount > 0
                        && (watch.type == "above" ? value >= watch.amount : value <= watch.amount)
                    price = ""
                }
                Text(
                    "Device-only history. Thresholds are checked on entry only. No continuous price monitoring."
                )
                .font(.caption)
            }
            Section("Historical prices • user entered") {
                if !store.masked && snapshots.count > 1 {
                    Chart(snapshots) { item in
                        LineMark(
                            x: .value("Date", item.date), y: .value(store.currency, item.amount.chartValue))
                    }.frame(height: 160)
                    if let first = snapshots.first, let last = snapshots.last,
                        let change = Decimal.change(from: first.amount, to: last.amount)
                    {
                        LabeledContent("Price change only", value: "\(change)%")
                    }
                }
                ForEach(snapshots.reversed()) { item in
                    VStack(alignment: .leading) {
                        Text(item.title + " • " + store.money(item.amount))
                        Text(
                            "Market date \(item.date.formatted()) • Entered \(item.instant("entered")?.formatted() ?? "unknown")"
                        ).font(.caption)
                    }.swipeActions { Button("Delete", role: .destructive) { store.remove(item) } }
                }
            }
            Button("Remove from watchlist", role: .destructive) { confirmRemoval = true }
        }.navigationTitle(watch.title).toolbar { Button("Edit") { draft = watch } }
            .sheet(item: $draft) { EntryEditor($0) }
            .alert("Threshold reached", isPresented: $crossed) { Button("OK") {} }
            .confirmationDialog("Also delete device history?", isPresented: $confirmRemoval) {
                Button("Remove item and observations", role: .destructive) {
                    for snapshot in snapshots { store.remove(snapshot) }
                    store.remove(watch)
                    dismiss()
                }
            }
    }
}

struct ReferenceResponse: Decodable {
    struct Quote: Decodable, Identifiable {
        let id, value, marketDate, retrievedAt, symbol, currency, source, assumptions: String
    }
    let symbol, source, currency, assumptions, freshness: String
    let quote: Quote?
    let history: [Quote]
}

private struct ECBReference: View {
    static let units = ["USD", "GBP", "CAD", "AUD", "JPY", "CNY", "INR", "CHF"]
    @Environment(Store.self) private var store
    @State private var currency = "USD"
    @State private var reference: ReferenceResponse?
    @State private var loading = false
    @State private var unavailable = false
    var body: some View {
        Section {
            Picker("Currency per EUR", selection: $currency) {
                ForEach(Self.units, id: \.self) { Text($0) }
            }.disabled(loading).onChange(of: currency) {
                reference = nil
                unavailable = false
            }
            Button("Request reference rate", systemImage: "arrow.clockwise") {
                Task {
                    reference = nil
                    unavailable = false
                    loading = true
                    defer { loading = false }
                    do {
                        let payload = try JSONEncoder().encode(["currency": currency])
                        let result = try await store.api.get(
                            ReferenceResponse.self, "ai/investment-research", "POST", payload)
                        guard let quote = result.quote, result.currency == currency,
                            quote.currency == currency,
                            quote.symbol == "EUR/" + currency,
                            quote.source == "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml",
                            ["daily-reference", "prior-market-date", "cached"].contains(result.freshness)
                        else {
                            unavailable = true
                            return
                        }
                        reference = result
                    } catch { unavailable = true }
                }
            }.disabled(loading)
            if loading { ProgressView() }
            if unavailable {
                Text("Reference rate unavailable. Check the provider configuration or try later.").font(
                    .caption)
            }
            if let reference, let quote = reference.quote {
                details(quote, freshness: reference.freshness)
                let older = reference.history.filter {
                    $0.id != quote.id && $0.source == quote.source && $0.currency == currency
                        && $0.symbol == quote.symbol
                }
                if !older.isEmpty {
                    DisclosureGroup("Earlier observations") {
                        ForEach(older) { observation in details(observation, freshness: "cached") }
                    }
                }
            }
        } header: {
            Text("ECB reference rates")
        } footer: {
            Text(
                "A manual request sends only the selected currency to LIVORA’s market provider. Daily reference values are for research only."
            )
        }
    }
    private func details(_ quote: ReferenceResponse.Quote, freshness: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            LabeledContent(quote.symbol, value: quote.value + " " + quote.currency)
            Text(freshness.replacingOccurrences(of: "-", with: " ").capitalized).font(.caption.bold())
            Text("Market date \(quote.marketDate.prefix(10)) • Retrieved \(quote.retrievedAt)").font(.caption)
            Text(quote.assumptions).font(.caption)
            if let url = URL(string: quote.source) { Link("European Central Bank", destination: url) }
        }
    }
}

@MainActor enum FinanceMaintenance {
    static func capture(
        _ next: inout Workspace, touched: [Entry], calendar: Calendar, currency: String, demo: Bool
    ) {
        guard
            touched.contains(where: {
                [
                    "transactions", "accounts", "budgets", "recurring-bills", "subscriptions", "debts",
                    "savings-goals",
                ].contains($0.kind)
            })
        else { return }
        if let snapshot = Ledger(next.entries, calendar: calendar, currency: currency).newSnapshot() {
            next.apply(snapshot, local: demo)
        }
    }

    private static var checking = false
    static func checkAlerts(_ store: Store, manual: Bool = false) async {
        guard store.signedIn, !store.demo, !store.locked, !checking else { return }
        let generation = store.generation
        let rules = store.items("market-rules").filter { $0["enabled"] == "true" }
        guard !rules.isEmpty else { return }
        checking = true
        defer { checking = false }
        let units = Set(rules.map { $0["unit"] }).intersection(ECBReference.units)
        for unit in units {
            guard !Task.isCancelled, generation == store.generation, !store.locked else { return }
            if !manual, let last = store.items("market-checks").first(where: { $0["unit"] == unit }),
                Date.now.timeIntervalSince(last.date) < 3600
            {
                continue
            }
            var status =
                store.items("market-checks").first(where: { $0["unit"] == unit })
                ?? Entry("market-checks", extra: ["unit": unit])
            status.date = .now
            status.title = "No fresh rate available"
            do {
                let payload = try JSONEncoder().encode(["currency": unit])
                let result = try await store.api.get(
                    ReferenceResponse.self, "ai/investment-research", "POST", payload)
                guard generation == store.generation, !store.locked, !Task.isCancelled else { return }
                if let sample = result.current(unit, now: .now) {
                    status.title = "Checked daily reference"
                    for rule in store.items("market-rules")
                    where rule["enabled"] == "true" && rule["unit"] == unit {
                        let previous = store.items("market-alert-history").filter { $0["link"] == rule.id }
                            .max { $0.date < $1.date }
                        if let previous, previous.date >= sample.market { continue }
                        let fire = sample.fires(rule, previous: previous, now: .now)
                        let observation = Entry(
                            "market-alert-history", title: AlertSample.source,
                            amount: sample.price, date: sample.market, currency: unit,
                            extra: [
                                "link": rule.id, "retrieved": String(sample.retrieved.timeIntervalSince1970),
                                "triggered": String(fire),
                            ])
                        store.save(observation)
                        if fire {
                            let content = UNMutableNotificationContent()
                            content.title = "LIVORA"
                            content.body =
                                "A research threshold was reached. Open your watchlist to review the reference date."
                            content.userInfo = ["route": "research"]
                            content.sound = .default
                            let notification = UNNotificationRequest(
                                identifier: observation.id, content: content, trigger: nil)
                            try? await UNUserNotificationCenter.current().add(notification)
                            guard generation == store.generation, !store.locked else { return }
                        }
                    }
                }
            } catch { status.title = "Provider unavailable" }
            guard generation == store.generation, !store.locked, !Task.isCancelled else { return }
            store.save(status)
        }
    }
}
extension ReferenceResponse {
    func current(_ unit: String, now: Date) -> AlertSample? {
        guard let quote, source == AlertSample.source, quote.source == source, symbol == quote.symbol,
            quote.currency == unit, currency == unit,
            quote.symbol == "EUR/" + unit, freshness == "daily-reference",
            let market = try? Date(
                quote.marketDate, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)),
            let retrieved = try? Date(
                quote.retrievedAt, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)),
            let value = Decimal.read(quote.value)
        else { return nil }
        let sample = AlertSample(unit: unit, price: value, market: market, retrieved: retrieved)
        return sample.fresh(at: now) ? sample : nil
    }
}

private struct ReferenceAlerts: View {
    @Environment(Store.self) private var store
    @State private var unit = "USD"
    @State private var direction = "above"
    @State private var threshold = ""
    @State private var loading = false
    @State private var permission = ""
    @State private var proposed: Entry?
    var body: some View {
        Form {
            Section {
                Picker("Units for EUR 1", selection: $unit) {
                    ForEach(ECBReference.units, id: \.self) { Text($0) }
                }
                Picker("Condition", selection: $direction) {
                    Text("At or above").tag("above")
                    Text("At or below").tag("below")
                }.pickerStyle(.segmented)
                InputProxy(label: unit, text: $threshold)
                Button("Enable checks on this device") {
                    guard let amount = Decimal.read(threshold), amount > 0 else { return }
                    let rule = Entry(
                        "market-rules", title: "EUR/" + unit, amount: amount, type: direction,
                        currency: unit, extra: ["unit": unit, "enabled": "true"])
                    store.save(rule)
                    threshold = ""
                    Task {
                        if (try? await UNUserNotificationCenter.current().requestAuthorization(options: [
                            .alert, .sound,
                        ])) != true {
                            permission = "Notifications are off. Review threshold events here."
                        }
                        await FinanceMaintenance.checkAlerts(store, manual: true)
                    }
                }.disabled((Decimal.read(threshold) ?? 0) <= 0)
                if !permission.isEmpty { Text(permission).font(.caption) }
            } header: {
                Text("Daily ECB reference")
            } footer: {
                Text(
                    "Enabling a rule sends just the currency code to LIVORA’s reference service on app refresh. iOS controls background timing. No continuous monitoring. Only fresh daily observations can trigger a notification, initially or when crossing into range."
                )
            }
            if !store.items("market-rules").isEmpty {
                Button("Check enabled rules now", systemImage: "arrow.clockwise") {
                    Task {
                        loading = true
                        await FinanceMaintenance.checkAlerts(store, manual: true)
                        loading = false
                    }
                }.disabled(loading)
                ForEach(store.items("market-rules")) { rule in
                    Section(rule.title + " " + rule.type + " " + rule.amount.description) {
                        Toggle(
                            "Enabled",
                            isOn: Binding(
                                get: { rule["enabled"] == "true" },
                                set: { on in
                                    var edited = rule
                                    edited["enabled"] = String(on)
                                    store.save(edited)
                                }))
                        if let status = store.items("market-checks").first(where: {
                            $0["unit"] == rule["unit"]
                        }) {
                            Text(status.title + " • " + status.date.formatted()).font(.caption)
                        }
                        let history = store.items("market-alert-history").filter { $0["link"] == rule.id }
                            .sorted { $0.date > $1.date }
                        if history.isEmpty { Text("No fresh observations recorded yet.").font(.caption) }
                        ForEach(history.prefix(15)) { point in
                            VStack(alignment: .leading) {
                                Text(point.amount.description + " " + point.currency + " per EUR")
                                Text(
                                    "ECB historical daily reference • " + String(point["date"].prefix(10))
                                        + " UTC"
                                ).font(.caption)
                                Text("Retrieved " + (point.instant("retrieved")?.formatted() ?? "unknown"))
                                    .font(.caption)
                                if point["triggered"] == "true" {
                                    Label("Threshold reached", systemImage: "bell")
                                }
                            }
                        }
                        Button("Remove rule and history", role: .destructive) { proposed = rule }
                    }
                }
            }
            if let source = URL(string: AlertSample.source) {
                Link("European Central Bank source", destination: source)
            }
        }.navigationTitle("Reference alerts")
            .confirmationDialog(
                "Remove this rule and its local history?",
                isPresented: Binding(get: { proposed != nil }, set: { if !$0 { proposed = nil } }),
                presenting: proposed
            ) { rule in
                Button("Remove", role: .destructive) {
                    for item in store.items("market-alert-history") where item["link"] == rule.id {
                        store.remove(item)
                    }
                    store.remove(rule)
                }
            }
    }
}

private struct CompareRegions: View {
    let provider: any MarketHistoryProvider
    @State var region: String
    @State private var second = "GB"
    @State private var series = EconomicSeries.inflation
    @State private var pair: [HistoricalSeries] = []
    @State private var loading = false
    @State private var unavailable = false
    private let regions = ["PK", "GB", "US", "CA", "AU", "AE", "SA"]
    private func choose(_ label: String, _ binding: Binding<String>) -> some View {
        Picker(label, selection: binding) {
            ForEach(regions, id: \.self) { region in
                Text(Locale.current.localizedString(forRegionCode: region) ?? region).tag(region)
            }
        }
    }
    var body: some View {
        Form {
            Section {
                choose("First region", $region)
                choose("Second region", $second)
                Picker("Indicator", selection: $series) {
                    ForEach(EconomicSeries.allCases.filter { $0 != .fx }, id: \.self) {
                        Text($0.name).tag($0)
                    }
                }
            }.disabled(loading)
            Section {
                Button("Compare annual observations") {
                    Task {
                        pair = []
                        loading = true
                        unavailable = false
                        defer { loading = false }
                        do {
                            async let a = provider.history(series, country: region)
                            async let b = provider.history(series, country: second)
                            pair = try await [a, b]
                        } catch { unavailable = true }
                    }
                }.disabled(region == second || loading)
                if loading { ProgressView() }
                if unavailable { Text("Data unavailable. No missing values were estimated.") }
                Text(
                    "This request shares the country codes and indicator with the World Bank. Historical observations can be revised. Percentages use each region’s own economic data."
                ).font(.caption)
            }
            if let a = pair.first, let b = pair.last, pair.count == 2 {
                let rows = a.matches(b)
                Section(a.source) {
                    Text(a.series.basis).font(.caption)
                    ForEach(pair, id: \.country) { item in
                        Text(
                            item.country + " • Historical annual % • Retrieved " + item.retrieved.formatted()
                        ).font(.caption)
                    }
                    if rows.isEmpty { Text("No matching years.") }
                    ForEach(rows, id: \.year) { row in
                        VStack(alignment: .leading) {
                            Text(row.year).font(.headline)
                            LabeledContent(a.country, value: row.first.quantized(2).description + "%")
                            LabeledContent(b.country, value: row.second.quantized(2).description + "%")
                            LabeledContent(
                                "Difference in percentage points",
                                value: (row.first - row.second).quantized(2).description)
                        }.accessibilityElement(children: .combine)
                    }
                    if let url = URL(string: "https://data.worldbank.org/indicator/" + series.rawValue) {
                        Link("Source and definitions", destination: url)
                    }
                }
            }
        }.navigationTitle("Compare regions")
            .onChange(of: region) { pair = [] }
            .onChange(of: second) { pair = [] }
            .onChange(of: series) { pair = [] }
            .onAppear { if region == second { second = "PK" } }
    }
}

private struct CompareBusiness: View {
    @Environment(Store.self) private var store
    @State private var opening = ""
    @State private var fixed = ""
    @State private var revenue = ""
    @State private var cost = ""
    @State private var units = ""
    @State private var months = 12
    var body: some View {
        Form {
            Section("Monthly business assumptions") {
                InputProxy(label: "Startup costs", text: $opening)
                InputProxy(label: "Overhead", text: $fixed)
                InputProxy(label: "Price per sale", text: $revenue)
                InputProxy(label: "Variable cost per sale", text: $cost)
                InputProxy(label: "Sales per month", text: $units)
                Stepper("Review after " + String(months) + " months", value: $months, in: 1...120)
            }
            if let principal = Decimal.read(opening), let overhead = Decimal.read(fixed),
                let unitRevenue = Decimal.read(revenue), let expense = Decimal.read(cost),
                let count = Int(units), (0...1_000_000_000).contains(count),
                min(principal, overhead, unitRevenue, expense) >= 0
            {
                let proposal = BusinessCase(
                    revenue: unitRevenue, perUnit: expense, units: count, monthlyFixed: overhead,
                    opening: principal)
                Section("Operating results") {
                    LabeledContent("Monthly cash flow", value: store.money(proposal.monthly))
                    LabeledContent(
                        "Break-even sales per month",
                        value: proposal.breakEvenUnits?.description ?? "No positive margin")
                    LabeledContent(
                        "Startup cost recovery",
                        value: proposal.paybackMonths.map { $0.description + " months" }
                            ?? "No monthly surplus")
                }
                Section("After startup costs") {
                    LabeledContent(
                        "20% fewer sales",
                        value: store.money(proposal.outcome(months: months, volumePercent: 80)))
                    LabeledContent("Base", value: store.money(proposal.outcome(months: months)))
                    LabeledContent(
                        "20% more sales",
                        value: store.money(proposal.outcome(months: months, volumePercent: 120)))
                    Text(
                        "Assumes constant prices, whole units sold, no financing, tax or resale proceeds. Model local demand independently."
                    ).font(.caption)
                }
            } else {
                Text("Enter nonnegative costs and a whole number of sales to compare scenarios.")
            }
            if let url = URL(
                string:
                    "https://smeda.org/index.php?id=122%3Asmeda-pre-feasibilities&option=com_phocadownload&view=category"
            ) {
                Link("SMEDA feasibility studies", destination: url)
            }
            if let url = URL(
                string: "https://www.sba.gov/business-guide/plan-your-business/calculate-your-startup-costs")
            {
                Link("US Small Business Administration planning guide", destination: url)
            }
        }.navigationTitle("Business feasibility")
    }
}
