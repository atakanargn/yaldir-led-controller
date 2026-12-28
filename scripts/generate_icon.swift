import AppKit
import CoreGraphics

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Yaldir.iconset"
let fm = FileManager.default
try? fm.removeItem(atPath: outDir)
try fm.createDirectory(atPath: outDir, withIntermediateDirectories: true)

func renderIcon(size: Int) -> NSImage {
    let s = CGFloat(size)
    let image = NSImage(size: NSSize(width: s, height: s))
    image.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }

    // Rounded squircle canvas
    let margin = s * 0.08
    let rect = CGRect(x: margin, y: margin, width: s - margin * 2, height: s - margin * 2)
    let radius = rect.width * 0.225
    let bgPath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    // Deep midnight gradient background
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        CGColor(red: 0.05, green: 0.06, blue: 0.11, alpha: 1.0),
        CGColor(red: 0.09, green: 0.07, blue: 0.16, alpha: 1.0),
        CGColor(red: 0.04, green: 0.05, blue: 0.09, alpha: 1.0)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.5, 1.0]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])
    }

    // Soft prismatic radial aura
    let auraColors = [
        CGColor(red: 0.0, green: 0.88, blue: 1.0, alpha: 0.42),
        CGColor(red: 0.68, green: 0.25, blue: 1.0, alpha: 0.25),
        CGColor(red: 1.0, green: 0.22, blue: 0.58, alpha: 0.0)
    ] as CFArray
    if let radial = CGGradient(colorsSpace: colorSpace, colors: auraColors, locations: [0.0, 0.48, 1.0]) {
        let center = CGPoint(x: s * 0.5, y: s * 0.52)
        ctx.drawRadialGradient(radial, startCenter: center, startRadius: 0, endCenter: center, endRadius: s * 0.48, options: [])
    }

    // Glowing RGB LED Ribbon Wave (3 layered luminous bars)
    let ledColors: [(CGFloat, CGFloat, CGFloat)] = [
        (1.0, 0.22, 0.48),
        (1.0, 0.56, 0.16),
        (1.0, 0.88, 0.18),
        (0.18, 0.94, 0.56),
        (0.06, 0.84, 1.0),
        (0.46, 0.42, 1.0),
        (0.86, 0.26, 1.0)
    ]

    let count = ledColors.count
    let stripWidth = rect.width * 0.72
    let startX = rect.midX - stripWidth / 2
    let spacing = stripWidth / CGFloat(count - 1)
    let centerY = rect.midY

    // Connecting glowing ribbon
    let ribbonPath = CGMutablePath()
    for i in 0..<count {
        let x = startX + CGFloat(i) * spacing
        let wave = sin(CGFloat(i) / CGFloat(count - 1) * .pi * 2.0 - .pi / 2.0) * (rect.height * 0.14)
        let pt = CGPoint(x: x, y: centerY + wave)
        if i == 0 { ribbonPath.move(to: pt) } else { ribbonPath.addLine(to: pt) }
    }

    ctx.saveGState()
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.setLineWidth(s * 0.115)
    ctx.addPath(ribbonPath)
    ctx.replacePathWithStrokedPath()
    ctx.clip()

    let spectrumCG = ledColors.map { CGColor(red: $0.0, green: $0.1, blue: $0.2, alpha: 1.0) } as CFArray
    if let specGrad = CGGradient(colorsSpace: colorSpace, colors: spectrumCG, locations: nil) {
        ctx.drawLinearGradient(specGrad, start: CGPoint(x: startX, y: centerY), end: CGPoint(x: startX + stripWidth, y: centerY), options: [])
    }
    ctx.restoreGState()

    // Crisp individual LED diode cores along the wave
    for i in 0..<count {
        let x = startX + CGFloat(i) * spacing
        let wave = sin(CGFloat(i) / CGFloat(count - 1) * .pi * 2.0 - .pi / 2.0) * (rect.height * 0.14)
        let y = centerY + wave
        let col = ledColors[i]

        // Outer halo
        let haloColors = [
            CGColor(red: col.0, green: col.1, blue: col.2, alpha: 0.75),
            CGColor(red: col.0, green: col.1, blue: col.2, alpha: 0.0)
        ] as CFArray
        if let hg = CGGradient(colorsSpace: colorSpace, colors: haloColors, locations: [0, 1]) {
            ctx.drawRadialGradient(hg, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: s * 0.11, options: [])
        }

        // Bright white-tinted LED core
        let dotR = s * 0.032
        ctx.setFillColor(CGColor(red: min(1, col.0 + 0.55), green: min(1, col.1 + 0.55), blue: min(1, col.2 + 0.55), alpha: 0.98))
        ctx.fillEllipse(in: CGRect(x: x - dotR, y: y - dotR, width: dotR * 2, height: dotR * 2))
    }

    // Subtle glass rim highlight
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.16))
    ctx.setLineWidth(max(1, s * 0.014))
    ctx.addPath(bgPath)
    ctx.strokePath()

    ctx.restoreGState()
    image.unlockFocus()
    return image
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
    let img = renderIcon(size: px)
    if let tiff = img.tiffRepresentation,
       let rep = NSBitmapImageRep(data: tiff),
       let png = rep.representation(using: .png, properties: [:]) {
        try png.write(to: URL(fileURLWithPath: "\(outDir)/\(filename)"))
    }
}
print("Generated iconset at \(outDir)")
