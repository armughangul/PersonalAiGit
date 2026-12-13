import AppKit
import ImageIO

// Run from apps/ios. The mark and every icon appearance share these contours.
let catalog = URL(fileURLWithPath: "LIVORA/Resources/Assets.xcassets")
let sun = NSBezierPath(ovalIn: NSRect(x: 510, y: 555, width: 238, height: 238))
let leaf = NSBezierPath()
leaf.move(to: .init(x: 181, y: 747))
leaf.curve(to: .init(x: 502, y: 379), controlPoint1: .init(x: 400, y: 690), controlPoint2: .init(x: 486, y: 580))
leaf.curve(to: .init(x: 181, y: 747), controlPoint1: .init(x: 306, y: 412), controlPoint2: .init(x: 177, y: 554))
let wave = NSBezierPath()
wave.move(to: .init(x: 180, y: 449))
wave.curve(to: .init(x: 844, y: 517), controlPoint1: .init(x: 480, y: 192), controlPoint2: .init(x: 520, y: 562))
wave.curve(to: .init(x: 180, y: 449), controlPoint1: .init(x: 703, y: 175), controlPoint2: .init(x: 361, y: 88))

func color(_ rgb: Int, alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: alpha)
}

enum Style: String {
    case standard = "AppIcon", dark = "AppIconDark", tinted = "AppIconTinted"
}

func drawIcon(_ style: Style, in context: CGContext) {
    let dark = style == .dark
    let mono = style == .tinted
    func gradient(_ colors: [Int]) -> NSGradient {
        NSGradient(colors: colors.map { color($0) })!
    }
    func glow(_ center: CGPoint, radius: CGFloat, rgb: Int, intensity: CGFloat) {
        NSGradient(starting: color(rgb, alpha: intensity), ending: color(rgb, alpha: 0))!
            .draw(fromCenter: center, radius: 0, toCenter: center, radius: radius, options: [])
    }
    func layer(_ path: NSBezierPath, _ colors: [Int], angle: CGFloat, detail: () -> Void = {}) {
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -17), blur: 26, color: color(0x001715, alpha: 0.36).cgColor)
        color(colors[0]).setFill()
        path.fill()
        context.restoreGState()
        context.saveGState()
        path.addClip()
        gradient(colors).draw(in: path.bounds, angle: angle)
        detail()
        context.restoreGState()
    }

    let canvas = CGRect(x: 0, y: 0, width: 1024, height: 1024)
    let background = dark ? [0x020C12, 0x062126, 0x0C3735] : [0x03262D, 0x065346, 0x14906C]
    gradient(mono ? [0x090909, 0x222222] : background).draw(in: canvas, angle: 64)
    if !mono {
        glow(.init(x: 630, y: 688), radius: 442, rgb: 0xFFDD74, intensity: dark ? 0.16 : 0.23)
        glow(.init(x: 0, y: 780), radius: 820, rgb: 0x26F5C4, intensity: dark ? 0.09 : 0.23)
        glow(.init(x: 860, y: 0), radius: 630, rgb: 0x06C79D, intensity: dark ? 0.13 : 0.26)
    }

    context.translateBy(x: 512, y: 512)
    context.scaleBy(x: 1.08, y: 1.08)
    context.translateBy(x: -512, y: -498)

    layer(sun, mono ? [0xD2D2D2, 0xFFFFFF] : [0xFFA340, 0xFFCF60, 0xFFF1A2], angle: 76) {
        if !mono { glow(.init(x: 593, y: 762), radius: 120, rgb: 0xFFFDE7, intensity: 0.63) }
    }
    layer(leaf, mono ? [0x9A9A9A, 0xFFFFFF] : [0x37B995, 0xB1FFD4, 0xFAFFDF], angle: 109) {
        let fold = NSBezierPath()
        fold.move(to: .init(x: 181, y: 747))
        fold.curve(to: .init(x: 502, y: 379), controlPoint1: .init(x: 347, y: 595), controlPoint2: .init(x: 393, y: 445))
        fold.line(to: .init(x: 506, y: 755))
        color(0xFFFFFF, alpha: 0.3).setFill()
        fold.fill()
    }
    layer(wave, mono ? [0xA4A4A4, 0xFFFFFF] : [0x13C993, 0x72F1B8, 0xF4FFCF], angle: 29) {
        let sweep = NSBezierPath()
        sweep.move(to: .init(x: 180, y: 449))
        sweep.curve(to: .init(x: 844, y: 517), controlPoint1: .init(x: 443, y: 121), controlPoint2: .init(x: 654, y: 479))
        sweep.line(to: .init(x: 848, y: 550))
        sweep.line(to: .init(x: 178, y: 550))
        color(0xFFFFFF, alpha: 0.33).setFill()
        sweep.fill()
    }
}

// Core Graphics draws into a four-byte pixel buffer. Skip the padding byte for opaque PNGs.
func render(_ path: String, transparent: Bool = false, drawing: (CGContext) -> Void) throws {
    let alpha: CGImageAlphaInfo = transparent ? .premultipliedLast : .noneSkipLast
    let context = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: alpha.rawValue)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    drawing(context)
    NSGraphicsContext.restoreGraphicsState()
    let image = context.makeImage()!
    let png = NSMutableData()
    let output = CGImageDestinationCreateWithData(png, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(output, image, nil)
    precondition(CGImageDestinationFinalize(output))
    try (png as Data).write(to: catalog.appendingPathComponent(path), options: .atomic)
}

for style in [Style.standard, .dark, .tinted] {
    try render("AppIcon.appiconset/\(style.rawValue).png") { drawIcon(style, in: $0) }
}
let icon = try Data(contentsOf: catalog.appendingPathComponent("AppIcon.appiconset/AppIcon.png"))
try icon.write(to: URL(fileURLWithPath: "LIVORAWatch/Resources/Watch.xcassets/AppIcon.appiconset/AppIcon.png"), options: .atomic)

if CommandLine.arguments.contains("--include-mark") {
    try render("Mark.imageset/Mark.png", transparent: true) { _ in
        color(0xFFDE97).setFill()
        sun.fill()
        color(0xF5FDEA).setFill()
        leaf.fill()
        NSGradient(starting: color(0x79DCAF), ending: color(0xEDFFE1))!.draw(in: wave, angle: 38)
    }
}
