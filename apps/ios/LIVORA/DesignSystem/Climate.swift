import CoreMotion
import SwiftUI

enum Design {
    static let margin: CGFloat = 16
    static let gap: CGFloat = 14
    static let radius: CGFloat = 26
    static let control: CGFloat = 44
    static let hero = Font.system(.largeTitle, design: .serif, weight: .medium)
    static let change = Animation.snappy(duration: 0.38)
    static let sunlight = Animation.easeInOut(duration: 0.65)
    static let titleShadow = Color.black.opacity(0.35)
    static let symbol = "leaf"
    static let surface = Material.thin
}

struct WeatherReport: Decodable, Sendable {
    struct Current: Decodable, Sendable {
        let temperature_2m: Double
        let weather_code, is_day: Int
        let time: TimeInterval
    }
    struct Daily: Decodable, Sendable {
        let sunrise, sunset: [TimeInterval]
    }
    let current: Current
    let daily: Daily
    func fresh(_ date: Date) -> Bool {
        abs(date.timeIntervalSince1970 - current.time) < 5400
    }
    func daylight(_ date: Date) -> Bool {
        if let rise = daily.sunrise.first, let set = daily.sunset.first, rise < set {
            return (rise..<set).contains(date.timeIntervalSince1970)
        }
        return current.is_day == 1
    }
    var effect: Landscape {
        switch current.weather_code {
        case 71...77, 85, 86: .snow
        case 51...67, 80...82, 95...99: .rain
        default: .auto
        }
    }
    var symbol: String {
        if effect == .rain { return "cloud.rain" }
        if effect == .snow { return "cloud.snow" }
        if current.weather_code > 3 { return "cloud.fog" }
        if current.weather_code > 0 { return "cloud" }
        return current.is_day == 1 ? "sun.max" : "moon.stars"
    }
}

@MainActor @Observable final class Climate {
    static let places = [
        "Karachi": "24.86,67.01", "Lahore": "31.52,74.36", "Islamabad": "33.69,73.04",
        "Rawalpindi": "33.60,73.04", "Peshawar": "34.02,71.58", "Quetta": "30.18,66.98", "Multan": "30.20,71.47",
        "Dubai": "25.20,55.27", "Abu Dhabi": "24.45,54.38", "Riyadh": "24.71,46.67", "Jeddah": "21.49,39.19",
        "London": "51.51,-0.13", "New York": "40.71,-74.01", "Los Angeles": "34.05,-118.24",
        "Toronto": "43.65,-79.38", "Vancouver": "49.28,-123.12", "Sydney": "-33.87,151.21",
        "Melbourne": "-37.81,144.96",
    ]
    private(set) var place = ""
    private(set) var report: WeatherReport?
    private(set) var message = ""
    private var nonce = UUID()
    func reset() {
        place = ""
        report = nil
        message = ""
        nonce = UUID()
    }
    func update(_ city: String) async {
        #if DEBUG
            if place != city { reset() }
            guard let pair = Self.places[city]?.split(separator: ","), pair.count == 2,
                let url = URL(
                    string:
                        "https://api.open-meteo.com/v1/forecast?latitude=\(pair[0])&longitude=\(pair[1])&current=temperature_2m,weather_code,is_day&daily=sunrise,sunset&timezone=auto&timeformat=unixtime&forecast_days=1"
                )
            else { return }
            if report?.fresh(.now) == true || message == "Checking weather…" { return }
            place = city
            let id = nonce
            message = "Checking weather…"
            do {
                let config = URLSessionConfiguration.ephemeral
                config.timeoutIntervalForRequest = 10
                let (data, response) = try await URLSession(configuration: config).data(from: url)
                guard id == nonce else { return }
                guard (response as? HTTPURLResponse)?.statusCode == 200,
                    let result = try? JSONDecoder().decode(WeatherReport.self, from: data), result.fresh(.now)
                else { throw Failure("Weather unavailable") }
                report = result
                message = ""
            } catch {
                if id == nonce {
                    report = nil
                    message = "Weather unavailable. Using time of day."
                }
            }
        #endif
    }
}

struct WeatherSettings: View {
    @Environment(Store.self) var store
    var body: some View {
        Section("Weather and daylight") {
            Picker(
                "City",
                selection: Binding(
                    get: { store.preference("weather") },
                    set: { city in
                        store.prefer("weather", city)
                        Task { await store.climate.update(city) }
                    })
            ) {
                Text("Off").tag("")
                ForEach(Climate.places.keys.sorted(), id: \.self) { Text($0).tag($0) }
            }
            Text(
                "Only the chosen city’s coordinates are sent to Open-Meteo. Automatic scenery follows sunrise, sunset, rain and snow. No GPS access."
            ).font(.footnote)
            if !store.climate.message.isEmpty { Text(store.climate.message).font(.footnote) }
            if let report = store.climate.report, let rise = report.daily.sunrise.first,
                let set = report.daily.sunset.first
            {
                LabeledContent("Sunrise") { Text(Date(timeIntervalSince1970: rise), style: .time) }
                LabeledContent("Sunset") { Text(Date(timeIntervalSince1970: set), style: .time) }
                Text("Times use your profile time zone.").font(.footnote)
            }
            Link("Weather data by Open-Meteo", destination: URL(string: "https://open-meteo.com/")!)
        }
    }
}

@MainActor @Observable final class SceneTilt {
    private let motion = CMMotionManager()
    var offset = CGSize.zero
    func run(_ active: Bool) {
        motion.stopDeviceMotionUpdates()
        offset = .zero
        guard active, motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1 / 24.0
        motion.startDeviceMotionUpdates(to: .main) { [weak self] sample, _ in
            guard let vector = sample?.gravity else { return }
            let x = max(-12, min(12, vector.x * 22))
            let y = max(-12, min(12, (vector.y + 0.75) * 16))
            Task { @MainActor in
                guard let self, self.motion.isDeviceMotionActive else { return }
                self.offset = CGSize(width: x, height: y)
            }
        }
    }
}
