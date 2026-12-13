import SwiftUI

extension Color {
    static let pine = Color(
        uiColor: UIColor {
            $0.userInterfaceStyle == .dark
                ? UIColor(red: 0.48, green: 0.89, blue: 0.69, alpha: 1)
                : UIColor(red: 0.06, green: 0.37, blue: 0.26, alpha: 1)
        })
    static let sprout = Color(red: 0.65, green: 0.92, blue: 0.77)
    static let deep = Color(red: 0.032, green: 0.145, blue: 0.145)
    static let ivory = Color(red: 0.98, green: 0.975, blue: 0.95)
}
struct Panel: ViewModifier {
    @Environment(\.colorScheme) var scheme
    @Environment(\.colorSchemeContrast) var contrast
    @Environment(\.accessibilityReduceTransparency) var solid
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Design.radius, style: .continuous)
        content.padding(Design.margin).frame(maxWidth: .infinity, alignment: .leading)
            .background(
                (scheme == .dark ? Color(red: 0.065, green: 0.125, blue: 0.13) : Color.ivory).opacity(
                    solid || contrast == .increased ? 1 : 0.81), in: shape
            )
            .background(Design.surface, in: shape)
            .overlay(shape.strokeBorder(.white.opacity(0.24)))

    }
}
extension View {
    func panel() -> some View { modifier(Panel()) }
    func roundGlass() -> some View {
        frame(width: Design.control, height: Design.control).glassEffect(.regular.interactive(), in: Circle())
    }
}
enum Landscape: String, CaseIterable {
    case auto = "Automatic"
    case valley = "Mountain Valley"
    case alps = "Swiss Alps"
    case forest = "Peaceful Forest"
    case ocean = "Ocean Horizon"
    case rain = "Rainy Window"
    case snow = "Snowy Mountains"
    case dark = "Minimal Dark"
    case black = "Pure Black OLED"
    case soft = "Soft Abstract"
    case custom = "My wallpaper"
}
struct Atmosphere: View {
    @Environment(Store.self) var store
    @Environment(\.scenePhase) var scene
    @Environment(\.accessibilityReduceMotion) var reduce
    @AppStorage("still") var still = false
    @AppStorage("landscape") var selected = "Automatic"
    var intro = false
    var theme: Landscape { intro ? .valley : Landscape(rawValue: selected) ?? .auto }
    @State private var tilt = SceneTilt()
    var tiltEnabled: Bool {
        active && !intro && store.signedIn && !store.locked && store.preference("tilt") == "true"
    }
    @State var custom: UIImage?
    var active: Bool { scene == .active && !reduce && !still && !ProcessInfo.processInfo.isLowPowerModeEnabled }
    var body: some View {
        GeometryReader { proxy in
            TimelineView(.everyMinute) { time in
                let hour = store.calendar.component(.hour, from: time.date)
                let weather = store.climate.report.flatMap { $0.fresh(time.date) ? $0 : nil }
                let night =
                    theme == .auto && (weather.map { !$0.daylight(time.date) } ?? (hour < 5 || hour >= 20))
                let effect = theme == .auto ? weather?.effect ?? .auto : theme
                ZStack {
                    Color.deep
                    switch theme {
                    case .black: Color.black
                    case .dark: LinearGradient(colors: [.deep, .black], startPoint: .top, endPoint: .bottom)
                    case .soft:
                        LinearGradient(
                            colors: [.indigo, .teal, .mint, .deep], startPoint: .topLeading,
                            endPoint: .bottomTrailing)
                    case .forest:
                        EvergreenGrove().scaleEffect(tiltEnabled ? 1.10 : 1).offset(tilt.offset)
                        WeatherLayer(theme: .forest, night: false, active: active)
                    case .custom:
                        if let custom { Image(uiImage: custom).resizable().scaledToFill() }
                    default:
                        Image(theme == .ocean ? "Ocean" : "Alpine").resizable().scaledToFill()
                            .scaleEffect(
                                theme == .snow ? 1.72 : theme == .alps ? 1.32 : 1,
                                anchor: theme == .snow ? .leading : .topLeading
                            )
                            .saturation(night || effect == .snow || effect == .rain ? 0.32 : 1)
                            .scaleEffect(tiltEnabled ? 1.09 : 1)
                            .offset(tilt.offset)
                            .blur(radius: theme == .rain ? 5 : 0)
                            .overlay(theme == .snow ? Color.cyan.opacity(0.16) : Color.clear)
                        if theme == .auto {
                            let tint: Color =
                                switch hour {
                                case 5..<7: .orange.opacity(0.1)
                                case 7..<12: .cyan.opacity(0.22)
                                case 12..<16: .blue.opacity(0.17)
                                case 16..<18: .orange.opacity(0.21)
                                case 18..<20: .pink.opacity(0.25)
                                default: Color(red: 0.01, green: 0.125, blue: 0.28).opacity(0.50)
                                }
                            (night ? Color(red: 0.01, green: 0.095, blue: 0.24).opacity(0.62) : tint)
                                .animation(reduce ? nil : Design.sunlight, value: hour)
                        }
                        WeatherLayer(theme: effect, night: night, active: active)
                    }
                    LinearGradient(
                        stops: [
                            .init(color: .black.opacity(0.48), location: 0),
                            .init(color: .black.opacity(0.28), location: 0.21),
                            .init(color: .clear, location: 0.33),
                            .init(color: .black.opacity(intro ? 0.65 : 0.28), location: 1),
                        ], startPoint: .top, endPoint: .bottom)
                }.frame(
                    width: proxy.size.width.isFinite ? max(0, proxy.size.width) : 0,
                    height: proxy.size.height.isFinite ? max(0, proxy.size.height) : 0
                ).clipped()
            }
        }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
            .onChange(of: tiltEnabled, initial: true) { _, on in tilt.run(on) }
            .onDisappear { tilt.run(false) }
            .task(id: selected + store.owner) {
                custom =
                    theme == .custom
                    ? UIImage(contentsOfFile: store.directory.appending(path: "wall.jpg").path) : nil
            }
    }
}
struct WeatherLayer: View {
    let theme: Landscape
    let night, active: Bool
    var body: some View {
        TimelineView(
            .animation(minimumInterval: theme == .rain || theme == .snow ? 1 / 22 : 1 / 10, paused: !active)
        ) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                if night || theme == .rain || theme == .snow {
                    for i in 1...78 {
                        let n = Double(i)
                        let x = (0.5 + 0.5 * cos(n * 39.43)) * size.width
                        let y =
                            (0.5 + 0.5 * sin(n * 723.32) + t * (night ? 0 : theme == .snow ? 0.042 : 0.49))
                            .truncatingRemainder(dividingBy: 1) * size.height
                        let r = night ? 1.6 : theme == .snow ? 3.8 : 1.1
                        if !night || y < size.height * 0.26 {
                            let rect = CGRect(
                                x: x + (theme == .snow ? 14 * cos(t + n) : 0), y: y, width: r,
                                height: theme == .rain ? 14 : r)
                            ctx.fill(
                                Path(ellipseIn: rect), with: .color(.white.opacity(0.35 + 0.22 * sin(t + n))))
                        }
                    }
                }
                if !night && theme != .rain && theme != .snow && theme != .ocean {
                    let sun = CGPoint(x: size.width * 0.86, y: size.height * 0.34)
                    for beam in 0...3 {
                        var ray = Path()
                        ray.move(to: sun)
                        let x = size.width * (0.2 * Double(beam) + 0.05 * cos(t / 24))
                        ray.addLine(to: CGPoint(x: x, y: size.height * 0.85))
                        ray.addLine(to: CGPoint(x: x + size.width * 0.09, y: size.height * 0.85))
                        ray.closeSubpath()
                        ctx.fill(
                            ray,
                            with: .linearGradient(
                                Gradient(colors: [.orange.opacity(0.13), .clear]), startPoint: sun,
                                endPoint: CGPoint(x: x, y: size.height * 0.85)))
                    }
                }
                if theme == .forest || theme == .auto || theme == .alps {
                    for n in 0...4 {
                        let x = size.width * (0.5 + 0.65 * cos(t / 49 + CGFloat(n) * 1.82))
                        let y = size.height * (0.27 + CGFloat(n) * 0.044)
                        let rect = CGRect(x: x - size.width / 2, y: y - 32, width: size.width, height: 64)
                        ctx.fill(
                            Path(ellipseIn: rect),
                            with: .linearGradient(
                                Gradient(colors: [.clear, .white.opacity(night ? 0.027 : 0.09), .clear]),
                                startPoint: CGPoint(x: x, y: y - 32), endPoint: CGPoint(x: x, y: y + 32)))
                    }
                }
                for i in 0...2 {
                    let x = size.width * (0.5 + 0.43 * cos(t / 29 + Double(i) * 2))
                    let point = CGPoint(x: x, y: size.height * (0.19 + Double(i) * 0.11))
                    ctx.fill(
                        Path(CGRect(origin: .zero, size: size)),
                        with: .radialGradient(
                            Gradient(colors: [.white.opacity(night ? 0.055 : 0.16), .clear]), center: point,
                            startRadius: 0, endRadius: size.width * 0.4))
                }
            }
        }
    }
}

/// Render independent ridges once per layout. The separate fog layer moves above this still.
struct EvergreenGrove: View {
    var body: some View {
        Canvas(opaque: true, rendersAsynchronously: true) { context, size in
            let w = size.width
            let h = size.height
            guard w > 0, h > 0 else { return }
            let extent = Path(CGRect(origin: .zero, size: size))
            context.fill(
                extent,
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.13, green: 0.28, blue: 0.32), Color(red: 0.62, green: 0.75, blue: 0.67),
                        Color(red: 0.9, green: 0.83, blue: 0.64), Color.deep,
                    ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.8)))
            context.fill(
                extent,
                with: .radialGradient(
                    Gradient(colors: [.yellow.opacity(0.6), .clear]), center: CGPoint(x: 0.77 * w, y: 0.34 * h),
                    startRadius: 0, endRadius: 0.4 * w))
            for layer in 0..<6 {
                let depth = CGFloat(layer)
                let baseline = h * (0.295 + depth * 0.113)
                let height = h * (0.034 + 0.013 * depth * depth)
                let count = Int(55 / (1 + depth * 0.42))
                var path = Path()
                for index in -1...count + 1 {
                    let n = CGFloat(index)
                    let x = w * (n + 0.3 * sin(n * 8.13 + depth)) / CGFloat(count)
                    let y = baseline + h * 0.045 * sin(x / w * 4.1 + depth * 2)
                    let tree = height * (0.74 + 0.24 * cos(n * 714.44 + depth * 22))
                    let top = y - tree
                    path.addRect(CGRect(x: x - tree * 0.013, y: top, width: tree * 0.026, height: tree * 1.3))
                    for branch in 0..<12 {
                        let fraction = CGFloat(branch + 1) / 12
                        let radius = tree * (0.018 + 0.19 * fraction) * (1 + 0.1 * sin(n + CGFloat(branch) * 1.4))
                        let base = top + tree * 0.87 * fraction
                        path.move(to: CGPoint(x: x - radius, y: base))
                        path.addLine(to: CGPoint(x: x, y: base - tree * 0.19))
                        path.addLine(to: CGPoint(x: x + radius, y: base))
                        path.addLine(to: CGPoint(x: x, y: base - tree * 0.034))
                        path.closeSubpath()
                    }
                    path.addRect(
                        CGRect(
                            x: x - w / CGFloat(count), y: y - tree * 0.185, width: 2 * w / CGFloat(count),
                            height: h))
                }
                let color = Color(
                    red: 0.025 + 0.022 * (5 - depth), green: 0.15 + 0.026 * (5 - depth),
                    blue: 0.15 + 0.03 * (5 - depth))
                context.fill(path, with: .color(color.opacity(0.42 + 0.114 * depth)))
                if layer < 5 {
                    context.fill(
                        extent,
                        with: .linearGradient(
                            Gradient(colors: [.clear, .white.opacity(0.25), .clear]),
                            startPoint: CGPoint(x: 0, y: baseline - h * 0.09),
                            endPoint: CGPoint(x: 0, y: baseline + h * 0.07)))
                }
            }
        }.drawingGroup()
    }
}
