import AppKit
// Draw the sunrise and two tapered ridgelines on a square canvas.
for icon in [true,false] {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:1024,pixelsHigh:1024,bitsPerSample:8,samplesPerPixel:icon ? 3:4,hasAlpha:!icon,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)
    func color(_ red:CGFloat,_ green:CGFloat,_ blue:CGFloat)->NSColor {NSColor(srgbRed:red/255,green:green/255,blue:blue/255,alpha:1)}
    if icon {
        NSGradient(colors:[color(7,35,38),color(13,85,70),color(48,138,103)])!.draw(in:NSRect(x:0,y:0,width:1024,height:1024),angle:75)
    }
    color(255,222,151).setFill()
    NSBezierPath(ovalIn:NSRect(x:510,y:555,width:238,height:238)).fill()
    let leaf=NSBezierPath()
    leaf.move(to:.init(x:181,y:747))
    leaf.curve(to:.init(x:502,y:379),controlPoint1:.init(x:400,y:690),controlPoint2:.init(x:486,y:580))
    leaf.curve(to:.init(x:181,y:747),controlPoint1:.init(x:306,y:412),controlPoint2:.init(x:177,y:554))
    color(245,253,234).setFill()
    leaf.fill()
    let base=NSBezierPath()
    base.move(to:.init(x:180,y:449))
    base.curve(to:.init(x:844,y:517),controlPoint1:.init(x:480,y:192),controlPoint2:.init(x:520,y:562))
    base.curve(to:.init(x:180,y:449),controlPoint1:.init(x:703,y:175),controlPoint2:.init(x:361,y:88))
    NSGradient(starting:color(121,220,175),ending:color(237,255,225))!.draw(in:base,angle:38)
    let name=icon ? "AppIcon.appiconset/AppIcon":"Mark.imageset/Mark"
    try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"LIVORA/Resources/Assets.xcassets/"+name+".png"))
}
