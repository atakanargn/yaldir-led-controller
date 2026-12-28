import AppKit
import CoreGraphics

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".build/Yaldir.iconset"
let standaloneLogoPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : nil
let iosIconPath = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : nil

let fm = FileManager.default
try? fm.removeItem(atPath: outDir)
try fm.createDirectory(atPath: outDir, withIntermediateDirectories: true)

/// Draws an understated, architectural Turkic 8-pointed woven Seljuk star ("Yaldır")
/// in deep obsidian slate, refined turquoise (Turkuaz), and pale gilded gold (Yaldız).
func renderYaldirBitmap(size: Int, fullBleed: Bool = false) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext
    let s = CGFloat(size)

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    let colorSpace = CGColorSpaceCreateDeviceRGB()

    let margin = fullBleed ? 0.0 : s * 0.085
    let rect = CGRect(x: margin, y: margin, width: s - margin * 2, height: s - margin * 2)
    let cornerRadius = fullBleed ? 0.0 : rect.width * 0.228
    let squircle = fullBleed
        ? CGPath(rect: rect, transform: nil)
        : CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
    let center = CGPoint(x: rect.midX, y: rect.midY)

    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    // 1. Deep nocturnal obsidian slate base
    let bgColors = [
        CGColor(red: 0.058, green: 0.076, blue: 0.122, alpha: 1.0),
        CGColor(red: 0.032, green: 0.042, blue: 0.072, alpha: 1.0),
        CGColor(red: 0.020, green: 0.026, blue: 0.044, alpha: 1.0)
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.55, 1.0]) {
        ctx.drawLinearGradient(bgGrad, start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY), options: [])
    }

    // 2. Subtle ambient Turkuaz + warm Yaldız glow behind emblem
    let auraColors = [
        CGColor(red: 0.12, green: 0.84, blue: 0.92, alpha: 0.30),
        CGColor(red: 0.95, green: 0.76, blue: 0.36, alpha: 0.10),
        CGColor(red: 0.03, green: 0.05, blue: 0.09, alpha: 0.0)
    ] as CFArray
    if let aura = CGGradient(colorsSpace: colorSpace, colors: auraColors, locations: [0.0, 0.48, 1.0]) {
        ctx.drawRadialGradient(aura, startCenter: center, startRadius: 0, endCenter: center, endRadius: rect.width * 0.46, options: [])
    }

    func rotatedSquarePath(side: CGFloat, corner: CGFloat, angle: CGFloat) -> CGPath {
        var t = CGAffineTransform(translationX: center.x, y: center.y).rotated(by: angle)
        let sq = CGRect(x: -side / 2, y: -side / 2, width: side, height: side)
        return CGPath(roundedRect: sq, cornerWidth: corner, cornerHeight: corner, transform: &t)
    }

    let starSide = rect.width * 0.46
    let starCorner = starSide * 0.10
    let strokeW = max(1.3, rect.width * 0.045)
    let gapStrokeW = strokeW + max(1.0, rect.width * 0.018)

    let sqA = rotatedSquarePath(side: starSide, corner: starCorner, angle: 0)
    let sqB = rotatedSquarePath(side: starSide, corner: starCorner, angle: .pi / 4)

    func drawTurkuazSquare() {
        ctx.saveGState()
        ctx.addPath(sqA)
        ctx.setLineWidth(strokeW)
        ctx.setLineJoin(.round)
        ctx.replacePathWithStrokedPath()
        ctx.clip()

        let turqColors = [
            CGColor(red: 0.30, green: 0.95, blue: 0.99, alpha: 1.0),
            CGColor(red: 0.08, green: 0.74, blue: 0.86, alpha: 1.0),
            CGColor(red: 0.04, green: 0.48, blue: 0.66, alpha: 1.0)
        ] as CFArray
        if let tg = CGGradient(colorsSpace: colorSpace, colors: turqColors, locations: [0.0, 0.55, 1.0]) {
            ctx.drawLinearGradient(
                tg,
                start: CGPoint(x: center.x - starSide * 0.65, y: center.y + starSide * 0.65),
                end: CGPoint(x: center.x + starSide * 0.65, y: center.y - starSide * 0.65),
                options: []
            )
        }
        ctx.restoreGState()
    }

    func drawGoldSquare(withUnderCutout: Bool) {
        if withUnderCutout {
            ctx.saveGState()
            ctx.addPath(sqB)
            ctx.setLineWidth(gapStrokeW)
            ctx.setLineJoin(.round)
            ctx.setStrokeColor(CGColor(red: 0.032, green: 0.042, blue: 0.072, alpha: 0.85))
            ctx.strokePath()
            ctx.restoreGState()
        }

        ctx.saveGState()
        ctx.addPath(sqB)
        ctx.setLineWidth(strokeW)
        ctx.setLineJoin(.round)
        ctx.replacePathWithStrokedPath()
        ctx.clip()

        let goldColors = [
            CGColor(red: 1.0, green: 0.93, blue: 0.70, alpha: 1.0),
            CGColor(red: 0.94, green: 0.74, blue: 0.34, alpha: 1.0),
            CGColor(red: 0.72, green: 0.48, blue: 0.16, alpha: 1.0)
        ] as CFArray
        if let gg = CGGradient(colorsSpace: colorSpace, colors: goldColors, locations: [0.0, 0.52, 1.0]) {
            ctx.drawLinearGradient(
                gg,
                start: CGPoint(x: center.x - starSide * 0.65, y: center.y + starSide * 0.65),
                end: CGPoint(x: center.x + starSide * 0.65, y: center.y - starSide * 0.65),
                options: []
            )
        }
        ctx.restoreGState()
    }

    // Recessed center shadow
    ctx.saveGState()
    ctx.setFillColor(CGColor(red: 0.03, green: 0.05, blue: 0.09, alpha: 0.52))
    ctx.addPath(sqA); ctx.fillPath()
    ctx.addPath(sqB); ctx.fillPath()
    ctx.restoreGState()

    // Base weave pass: Turkuaz, then dark gap strictly on Turkuaz where Gold crosses, then Gold
    drawTurkuazSquare()

    ctx.saveGState()
    ctx.addPath(sqA)
    ctx.setLineWidth(strokeW)
    ctx.setLineJoin(.round)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    ctx.addPath(sqB)
    ctx.setLineWidth(gapStrokeW)
    ctx.setLineJoin(.round)
    ctx.setStrokeColor(CGColor(red: 0.032, green: 0.042, blue: 0.072, alpha: 0.92))
    ctx.strokePath()
    ctx.restoreGState()

    drawGoldSquare(withUnderCutout: false)

    // Interlocking weave pass at 4 alternating crossings: dark gap strictly on Gold, then seamless Turkuaz
    let h = starSide / 2.0
    let crossR = h / cos(.pi / 8.0)
    let clipDiskR = strokeW * 2.15

    ctx.saveGState()
    let weaveMask = CGMutablePath()
    for k in [0, 2, 4, 6] {
        let theta = CGFloat(2 * k + 1) * (.pi / 8.0)
        let cx = center.x + cos(theta) * crossR
        let cy = center.y + sin(theta) * crossR
        weaveMask.addEllipse(in: CGRect(x: cx - clipDiskR, y: cy - clipDiskR, width: clipDiskR * 2, height: clipDiskR * 2))
    }
    ctx.addPath(weaveMask)
    ctx.clip()

    // Carve dark separation strictly out of the Gold bar (never touches Turkuaz or background)
    ctx.saveGState()
    ctx.addPath(sqB)
    ctx.setLineWidth(strokeW)
    ctx.setLineJoin(.round)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    ctx.addPath(sqA)
    ctx.setLineWidth(gapStrokeW)
    ctx.setLineJoin(.round)
    ctx.setStrokeColor(CGColor(red: 0.032, green: 0.042, blue: 0.072, alpha: 0.92))
    ctx.strokePath()
    ctx.restoreGState()

    drawTurkuazSquare()
    ctx.restoreGState()

    // 3. Central smooth concave 4-point "Yaldır" gleam spark
    let sparkR = rect.width * 0.16
    let sparkPath = CGMutablePath()
    let top = CGPoint(x: center.x, y: center.y + sparkR)
    let right = CGPoint(x: center.x + sparkR, y: center.y)
    let bottom = CGPoint(x: center.x, y: center.y - sparkR)
    let left = CGPoint(x: center.x - sparkR, y: center.y)
    let ctrlOffset = sparkR * 0.12

    sparkPath.move(to: top)
    sparkPath.addQuadCurve(to: right, control: CGPoint(x: center.x + ctrlOffset, y: center.y + ctrlOffset))
    sparkPath.addQuadCurve(to: bottom, control: CGPoint(x: center.x + ctrlOffset, y: center.y - ctrlOffset))
    sparkPath.addQuadCurve(to: left, control: CGPoint(x: center.x - ctrlOffset, y: center.y - ctrlOffset))
    sparkPath.addQuadCurve(to: top, control: CGPoint(x: center.x - ctrlOffset, y: center.y + ctrlOffset))
    sparkPath.closeSubpath()

    // Core glow behind curved spark
    let coreHalo = [
        CGColor(red: 1.0, green: 0.96, blue: 0.84, alpha: 0.72),
        CGColor(red: 0.22, green: 0.92, blue: 0.96, alpha: 0.22),
        CGColor(red: 0.22, green: 0.92, blue: 0.96, alpha: 0.0)
    ] as CFArray
    if let ch = CGGradient(colorsSpace: colorSpace, colors: coreHalo, locations: [0.0, 0.45, 1.0]) {
        ctx.drawRadialGradient(ch, startCenter: center, startRadius: 0, endCenter: center, endRadius: sparkR * 1.35, options: [])
    }

    ctx.saveGState()
    ctx.addPath(sparkPath)
    ctx.clip()
    let sparkFill = [
        CGColor(red: 1.0, green: 1.0, blue: 0.97, alpha: 1.0),
        CGColor(red: 0.98, green: 0.84, blue: 0.48, alpha: 1.0)
    ] as CFArray
    if let sf = CGGradient(colorsSpace: colorSpace, colors: sparkFill, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(sf, startCenter: center, startRadius: 0, endCenter: center, endRadius: sparkR, options: [])
    }
    ctx.restoreGState()

    // 4. Delicate glass rim highlight
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.setLineWidth(max(1.0, s * 0.011))
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let rimColors = [
        CGColor(red: 0.55, green: 0.92, blue: 0.98, alpha: 0.28),
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.06),
        CGColor(red: 0.96, green: 0.80, blue: 0.42, alpha: 0.22)
    ] as CFArray
    if let rimGrad = CGGradient(colorsSpace: colorSpace, colors: rimColors, locations: [0.0, 0.5, 1.0]) {
        ctx.drawLinearGradient(rimGrad, start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY), options: [])
    }
    ctx.restoreGState()

    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func savePNG(_ rep: NSBitmapImageRep, to path: String) throws {
    guard let png = rep.representation(using: .png, properties: [:]) else {
        return
    }
    let url = URL(fileURLWithPath: path)
    try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try png.write(to: url)
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in specs {
    try savePNG(renderYaldirBitmap(size: px, fullBleed: false), to: "\(outDir)/\(filename)")
}

if let logoPath = standaloneLogoPath {
    try savePNG(renderYaldirBitmap(size: 512, fullBleed: false), to: logoPath)
    print("Generated standalone logo at \(logoPath)")
}
if let iosPath = iosIconPath {
    try savePNG(renderYaldirBitmap(size: 1024, fullBleed: true), to: iosPath)
    print("Generated full-bleed iOS AppIcon at \(iosPath)")
}
print("Generated iconset at \(outDir)")
