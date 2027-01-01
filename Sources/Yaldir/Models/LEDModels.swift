import SwiftUI

struct HSVColor: Equatable, Hashable, Codable {
    /// Hue in degrees: 0...360
    var hue: Double
    /// Saturation percentage: 0...100
    var saturation: Double
    /// Value (brightness) percentage: 0...100
    var value: Double

    static let warmWhite = HSVColor(hue: 34, saturation: 48, value: 100)
    static let pureWhite = HSVColor(hue: 0, saturation: 0, value: 100)
    static let coolWhite = HSVColor(hue: 205, saturation: 24, value: 100)
    static let red = HSVColor(hue: 0, saturation: 100, value: 100)
    static let crimson = HSVColor(hue: 352, saturation: 100, value: 100)
    static let orange = HSVColor(hue: 24, saturation: 100, value: 100)
    static let amber = HSVColor(hue: 40, saturation: 100, value: 100)
    static let yellow = HSVColor(hue: 56, saturation: 100, value: 100)
    static let lime = HSVColor(hue: 94, saturation: 100, value: 100)
    static let green = HSVColor(hue: 122, saturation: 100, value: 100)
    static let emerald = HSVColor(hue: 146, saturation: 95, value: 100)
    static let mint = HSVColor(hue: 164, saturation: 88, value: 100)
    static let cyan = HSVColor(hue: 186, saturation: 100, value: 100)
    static let sky = HSVColor(hue: 208, saturation: 100, value: 100)
    static let blue = HSVColor(hue: 236, saturation: 100, value: 100)
    static let indigo = HSVColor(hue: 260, saturation: 100, value: 100)
    static let purple = HSVColor(hue: 282, saturation: 100, value: 100)
    static let magenta = HSVColor(hue: 312, saturation: 100, value: 100)
    static let pink = HSVColor(hue: 332, saturation: 82, value: 100)
    static let sakura = HSVColor(hue: 340, saturation: 42, value: 100)
    static let coral = HSVColor(hue: 348, saturation: 88, value: 100)
    static let off = HSVColor(hue: 0, saturation: 0, value: 0)

    var clampedHue: Int { max(0, min(360, Int(hue.rounded()))) }
    var clampedSaturation: Int { max(0, min(100, Int(saturation.rounded()))) }
    var clampedValue: Int { max(0, min(100, Int(value.rounded()))) }

    var swiftUIColor: Color {
        let normalizedHue = (hue.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) / 360.0
        return Color(
            hue: normalizedHue,
            saturation: max(0, min(1, saturation / 100.0)),
            brightness: max(0, min(1, value / 100.0))
        )
    }

    var vividSwiftUIColor: Color {
        let normalizedHue = (hue.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) / 360.0
        return Color(
            hue: normalizedHue,
            saturation: max(0, min(1, saturation / 100.0)),
            brightness: max(0.35, min(1, value / 100.0))
        )
    }

    var rgbTuple: (r: Int, g: Int, b: Int) {
        let h = ((hue.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360)
        let s = max(0, min(1, saturation / 100.0))
        let v = max(0, min(1, value / 100.0))
        let c = v * s
        let x = c * (1 - abs((h / 60.0).truncatingRemainder(dividingBy: 2) - 1))
        let m = v - c
        let (r1, g1, b1): (Double, Double, Double)
        switch h {
        case 0..<60: (r1, g1, b1) = (c, x, 0)
        case 60..<120: (r1, g1, b1) = (x, c, 0)
        case 120..<180: (r1, g1, b1) = (0, c, x)
        case 180..<240: (r1, g1, b1) = (0, x, c)
        case 240..<300: (r1, g1, b1) = (x, 0, c)
        default: (r1, g1, b1) = (c, 0, x)
        }
        return (
            Int(((r1 + m) * 255).rounded()),
            Int(((g1 + m) * 255).rounded()),
            Int(((b1 + m) * 255).rounded())
        )
    }

    var hexString: String {
        let (r, g, b) = rgbTuple
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    func withValue(_ newValue: Double) -> HSVColor {
        HSVColor(hue: hue, saturation: saturation, value: max(0, min(100, newValue)))
    }

    static func lerp(_ a: HSVColor, _ b: HSVColor, t: Double) -> HSVColor {
        let clampedT = max(0, min(1, t))
        if a.value <= 0.1 {
            return HSVColor(hue: b.hue, saturation: b.saturation, value: b.value * clampedT)
        }
        if b.value <= 0.1 {
            return HSVColor(hue: a.hue, saturation: a.saturation, value: a.value * (1 - clampedT))
        }
        var dh = b.hue - a.hue
        if dh > 180 { dh -= 360 }
        if dh < -180 { dh += 360 }
        var h = a.hue + dh * clampedT
        if h < 0 { h += 360 }
        if h >= 360 { h -= 360 }
        return HSVColor(
            hue: h,
            saturation: a.saturation + (b.saturation - a.saturation) * clampedT,
            value: a.value + (b.value - a.value) * clampedT
        )
    }
}

enum LEDOperatingMode: String, Equatable {
    case solid
    case segments
    case animation
    case liveFX
    case game
    case smart
    case focus
    case music
    case unknown

    @MainActor
    var localizedName: String {
        switch self {
        case .solid: return L("Sabit Renk", "Solid Color")
        case .segments: return L("Bölge Boyama", "Zone Painter")
        case .animation: return L("Animasyon", "Animation")
        case .liveFX: return L("Canlı Efekt", "Live FX")
        case .game: return L("LED Oyun", "LED Arcade")
        case .smart: return L("Akıllı Mod", "Smart Mode")
        case .focus: return L("Odak / Zamanlayıcı", "Focus Timer")
        case .music: return L("Müzik", "Music Sync")
        case .unknown: return L("Bilinmiyor", "Unknown")
        }
    }
}

struct LEDDeviceState: Equatable {
    var isPowerOn: Bool = true
    var rawModeByte: UInt8 = 0xA3
    var subModeByte: UInt8 = 0x66
    var speed: Int = 60
    var brightness: Int = 100
    var productId: UInt16 = 0x004C
    var ledVersion: UInt8 = 3
    var ledCount: Int = 100

    var hardwareMode: LEDOperatingMode {
        switch rawModeByte {
        case 0xA3: return .solid
        case 0x70: return .animation
        case 0x62: return .music
        default: return .unknown
        }
    }
}

struct DiscoveredLEDDevice: Identifiable, Equatable {
    let id: UUID
    var name: String
    var macAddress: String?
    var rssi: Int
    var productId: UInt16?
    var firmwareVersion: UInt8?
    var lastSeen: Date

    var displayName: String {
        if let mac = macAddress, !mac.isEmpty {
            return "\(name) (\(mac.suffix(5)))"
        }
        return name
    }
}

struct PacketLogEntry: Identifiable, Equatable {
    enum Direction: String {
        case tx = "TX"
        case rx = "RX"
    }

    let id = UUID()
    let timestamp: Date
    let direction: Direction
    let label: String
    let byteCount: Int
    let hexPreview: String

    var timeString: String {
        Self.formatter.string(from: timestamp)
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()
}

struct SavedScene: Identifiable, Codable, Equatable {
    enum Kind: String, Codable {
        case solid
        case segments
        case animation
    }

    var id: UUID = UUID()
    var name: String
    var kind: Kind
    var solidColor: HSVColor?
    var segmentColors: [HSVColor]?
    var segmentBrightness: Double?
    var animationPresetID: String?
    var animationMode: UInt8?
    var animationDirection: UInt8?
    var animationSpeed: Double?
    var animationBrightness: Double?
    var animationPalette: [HSVColor]?
    var animationStyleIndex: Int?

    var previewSwatches: [HSVColor] {
        switch kind {
        case .solid:
            let c = solidColor ?? .cyan
            return [c, c.withValue(max(40, c.value * 0.7))]
        case .segments:
            let segs = segmentColors ?? [.cyan, .magenta]
            if segs.count >= 4 {
                return [segs[0], segs[segs.count / 3], segs[(2 * segs.count) / 3], segs[segs.count - 1]]
            }
            return segs
        case .animation:
            return animationPalette ?? [.cyan, .purple]
        }
    }
}

struct AnimationPreset: Identifiable, Equatable {
    enum PatternStyle: Equatable {
        case smoothGradient([HSVColor])
        case cometTail(head: HSVColor, tail: HSVColor, activeCount: Int)
        case dualComet(first: HSVColor, second: HSVColor, tailLen: Int)
        case chaseBlocks([HSVColor], gapCount: Int)
        case rainbowFull
        case pulseBands([HSVColor])
        case sparkleStars(base: HSVColor, star: HSVColor, density: Int)
        case dualHarmonic(primary: HSVColor, secondary: HSVColor, accent: HSVColor)
    }

    let id: String
    let name: String
    let subtitle: String
    let category: String
    let engineMode: UInt8
    let defaultDirection: UInt8
    let defaultSpeed: Int
    let defaultBrightness: Int
    let pixelCount: Int
    let previewColors: [HSVColor]
    let style: PatternStyle

    func buildPixels() -> [HSVColor] {
        let n = max(20, min(100, pixelCount))
        switch style {
        case .rainbowFull:
            return (0..<n).map { i in
                HSVColor(hue: Double(i) * 360.0 / Double(n), saturation: 100, value: 100)
            }
        case .smoothGradient(let stops):
            guard stops.count >= 2 else {
                return Array(repeating: stops.first ?? .cyan, count: n)
            }
            return (0..<n).map { i in
                let pos = Double(i) / Double(max(1, n - 1)) * Double(stops.count - 1)
                let idx = min(stops.count - 2, Int(pos))
                let frac = pos - Double(idx)
                return HSVColor.lerp(stops[idx], stops[idx + 1], t: frac)
            }
        case .cometTail(let head, let tail, let activeCount):
            let active = max(4, min(n, activeCount))
            return (0..<n).map { i in
                if i < active {
                    let frac = Double(i) / Double(max(1, active - 1))
                    let color = HSVColor.lerp(head, tail, t: frac)
                    let fade = pow(1.0 - frac, 1.55) * 100.0
                    return color.withValue(max(4, fade))
                }
                return .off
            }
        case .dualComet(let first, let second, let tailLen):
            let half = n / 2
            let len = max(4, min(half - 2, tailLen))
            return (0..<n).map { i in
                if i < len {
                    let frac = Double(i) / Double(max(1, len - 1))
                    return first.withValue(max(4, pow(1.0 - frac, 1.6) * 100.0))
                } else if i >= half && i < half + len {
                    let frac = Double(i - half) / Double(max(1, len - 1))
                    return second.withValue(max(4, pow(1.0 - frac, 1.6) * 100.0))
                }
                return .off
            }
        case .chaseBlocks(let colors, let gapCount):
            guard !colors.isEmpty else { return Array(repeating: .cyan, count: n) }
            let strideLen = colors.count + max(0, gapCount)
            return (0..<n).map { i in
                let m = i % max(1, strideLen)
                return m < colors.count ? colors[m] : .off
            }
        case .pulseBands(let colors):
            guard !colors.isEmpty else { return Array(repeating: .purple, count: n) }
            let bandSize = max(1, n / colors.count)
            return (0..<n).map { i in
                let idx = min(colors.count - 1, i / bandSize)
                let localPos = Double(i % bandSize) / Double(max(1, bandSize - 1))
                let envelope = sin(localPos * .pi)
                return colors[idx].withValue(22 + 78 * envelope)
            }
        case .sparkleStars(let base, let star, let density):
            let step = max(3, density)
            return (0..<n).map { i in
                let hash = (i * 37 + 13) % step
                if hash == 0 {
                    return star
                } else if hash == 1 {
                    return HSVColor.lerp(base, star, t: 0.45)
                }
                return base
            }
        case .dualHarmonic(let primary, let secondary, let accent):
            return (0..<n).map { i in
                let t = Double(i) / Double(n) * .pi * 2.0
                let w1 = (sin(t * 2.0) + 1.0) * 0.5
                let w2 = (cos(t * 3.0) + 1.0) * 0.5
                let mixed = HSVColor.lerp(primary, secondary, t: w1)
                return w2 > 0.78 ? HSVColor.lerp(mixed, accent, t: (w2 - 0.78) / 0.22) : mixed.withValue(35 + 65 * w1)
            }
        }
    }

    static let catalog: [AnimationPreset] = [
        // Atmosfer
        AnimationPreset(
            id: "aurora_flow",
            name: "Kuzey Işıkları",
            subtitle: "Turkuaz ve zümrüt akış",
            category: "Atmosfer",
            engineMode: 0x06,
            defaultDirection: 0x01,
            defaultSpeed: 28,
            defaultBrightness: 85,
            pixelCount: 100,
            previewColors: [.cyan, .mint, .indigo],
            style: .smoothGradient([.cyan, .mint, .sky, .indigo, .cyan])
        ),
        AnimationPreset(
            id: "sunset_drift",
            name: "Gün Batımı",
            subtitle: "Sıcak mercan ve altın geçiş",
            category: "Atmosfer",
            engineMode: 0x06,
            defaultDirection: 0x01,
            defaultSpeed: 24,
            defaultBrightness: 85,
            pixelCount: 100,
            previewColors: [.orange, .coral, .purple],
            style: .smoothGradient([.amber, .orange, .coral, .magenta, .purple, .amber])
        ),
        AnimationPreset(
            id: "ocean_breath",
            name: "Derin Okyanus",
            subtitle: "Sakin lacivert ve camgöbeği",
            category: "Atmosfer",
            engineMode: 0x06,
            defaultDirection: 0x01,
            defaultSpeed: 18,
            defaultBrightness: 80,
            pixelCount: 100,
            previewColors: [.blue, .sky, .cyan],
            style: .smoothGradient([.blue, .sky, .cyan, .mint, .blue])
        ),
        AnimationPreset(
            id: "sakura_breeze",
            name: "Sakura Rüzgarı",
            subtitle: "Yumuşak kiraz çiçeği ve beyaz",
            category: "Atmosfer",
            engineMode: 0x06,
            defaultDirection: 0x01,
            defaultSpeed: 22,
            defaultBrightness: 82,
            pixelCount: 100,
            previewColors: [.sakura, .pink, .warmWhite],
            style: .smoothGradient([.sakura, .pink, .warmWhite, .coral, .sakura])
        ),
        AnimationPreset(
            id: "fire_ember",
            name: "Şömine Ateşi",
            subtitle: "Köz ve alev titreşimi",
            category: "Atmosfer",
            engineMode: 0x04,
            defaultDirection: 0x01,
            defaultSpeed: 42,
            defaultBrightness: 85,
            pixelCount: 100,
            previewColors: [.red, .orange, .amber],
            style: .pulseBands([.red, .orange, .amber, .orange, .red])
        ),
        AnimationPreset(
            id: "emerald_forest",
            name: "Orman Esintisi",
            subtitle: "Yeşil ve nane tonları",
            category: "Atmosfer",
            engineMode: 0x05,
            defaultDirection: 0x01,
            defaultSpeed: 30,
            defaultBrightness: 80,
            pixelCount: 100,
            previewColors: [.green, .emerald, .lime],
            style: .smoothGradient([.green, .emerald, .mint, .lime, .green])
        ),

        // Dinamik
        AnimationPreset(
            id: "cyberpunk_neon",
            name: "Cyberpunk",
            subtitle: "Neon pembe ve elektrik mavi",
            category: "Dinamik",
            engineMode: 0x06,
            defaultDirection: 0x01,
            defaultSpeed: 55,
            defaultBrightness: 95,
            pixelCount: 100,
            previewColors: [.magenta, .purple, .cyan],
            style: .smoothGradient([.magenta, .purple, .blue, .cyan, .magenta])
        ),
        AnimationPreset(
            id: "vaporwave_dream",
            name: "Vaporwave 84",
            subtitle: "Retro gün batımı ve elektrik mor",
            category: "Dinamik",
            engineMode: 0x05,
            defaultDirection: 0x01,
            defaultSpeed: 44,
            defaultBrightness: 92,
            pixelCount: 100,
            previewColors: [.pink, .purple, .cyan],
            style: .dualHarmonic(primary: .pink, secondary: .purple, accent: .cyan)
        ),
        AnimationPreset(
            id: "rainbow_wave",
            name: "Gökkuşağı Dalga",
            subtitle: "Tam spektrum akıcı gökkuşağı",
            category: "Dinamik",
            engineMode: 0x06,
            defaultDirection: 0x01,
            defaultSpeed: 50,
            defaultBrightness: 95,
            pixelCount: 100,
            previewColors: [.red, .yellow, .green, .cyan, .blue, .magenta],
            style: .rainbowFull
        ),
        AnimationPreset(
            id: "bioluminescence",
            name: "Biyolüminesans",
            subtitle: "Karanlık denizde parlayan planktonlar",
            category: "Dinamik",
            engineMode: 0x06,
            defaultDirection: 0x01,
            defaultSpeed: 34,
            defaultBrightness: 88,
            pixelCount: 100,
            previewColors: [.indigo.withValue(35), .cyan, .mint],
            style: .sparkleStars(base: .blue.withValue(25), star: .cyan, density: 7)
        ),
        AnimationPreset(
            id: "magma_flow",
            name: "Lav Akışı",
            subtitle: "Volkanik kırmızı ve altın damarlar",
            category: "Dinamik",
            engineMode: 0x05,
            defaultDirection: 0x01,
            defaultSpeed: 36,
            defaultBrightness: 92,
            pixelCount: 100,
            previewColors: [.crimson, .orange, .yellow],
            style: .dualHarmonic(primary: .crimson, secondary: .orange, accent: .yellow)
        ),

        // Efekt
        AnimationPreset(
            id: "gold_meteor",
            name: "Altın Meteor",
            subtitle: "Kuyruklu yıldız akışı",
            category: "Efekt",
            engineMode: 0x02,
            defaultDirection: 0x01,
            defaultSpeed: 78,
            defaultBrightness: 90,
            pixelCount: 100,
            previewColors: [.amber, .orange, .off],
            style: .cometTail(head: .amber, tail: .orange, activeCount: 36)
        ),
        AnimationPreset(
            id: "ice_comet",
            name: "Buz Kuyruklu",
            subtitle: "Parlak buz mavisi meteor",
            category: "Efekt",
            engineMode: 0x02,
            defaultDirection: 0x01,
            defaultSpeed: 74,
            defaultBrightness: 90,
            pixelCount: 100,
            previewColors: [.coolWhite, .cyan, .blue],
            style: .cometTail(head: .coolWhite, tail: .blue, activeCount: 34)
        ),
        AnimationPreset(
            id: "dual_blade",
            name: "Çift Lazer",
            subtitle: "Kırmızı ve turkuaz ikiz kuyruklu",
            category: "Efekt",
            engineMode: 0x02,
            defaultDirection: 0x01,
            defaultSpeed: 82,
            defaultBrightness: 95,
            pixelCount: 100,
            previewColors: [.cyan, .off, .crimson],
            style: .dualComet(first: .cyan, second: .crimson, tailLen: 26)
        ),
        AnimationPreset(
            id: "matrix_code",
            name: "Matrix Kodu",
            subtitle: "Dijital yeşil akış ve beyaz parıltı",
            category: "Efekt",
            engineMode: 0x02,
            defaultDirection: 0x01,
            defaultSpeed: 72,
            defaultBrightness: 90,
            pixelCount: 100,
            previewColors: [.pureWhite, .green, .emerald.withValue(30)],
            style: .sparkleStars(base: .green.withValue(24), star: .lime, density: 6)
        ),
        AnimationPreset(
            id: "thunder_storm",
            name: "Şimşek Fırtınası",
            subtitle: "Koyu fırtına bulutunda ani çakmalar",
            category: "Efekt",
            engineMode: 0x0B,
            defaultDirection: 0x01,
            defaultSpeed: 78,
            defaultBrightness: 95,
            pixelCount: 100,
            previewColors: [.indigo.withValue(35), .pureWhite, .sky],
            style: .sparkleStars(base: .indigo.withValue(20), star: .coolWhite, density: 9)
        ),
        AnimationPreset(
            id: "starlight_twinkle",
            name: "Yıldızlı Gece",
            subtitle: "Gece mavisi üzerinde altın yıldızlar",
            category: "Efekt",
            engineMode: 0x0C,
            defaultDirection: 0x01,
            defaultSpeed: 32,
            defaultBrightness: 82,
            pixelCount: 100,
            previewColors: [.blue.withValue(30), .warmWhite, .amber],
            style: .sparkleStars(base: .blue.withValue(22), star: .warmWhite, density: 8)
        ),

        // Parti
        AnimationPreset(
            id: "arcade_chase",
            name: "Renk Takibi",
            subtitle: "Klasik çok renkli yürüyüş",
            category: "Parti",
            engineMode: 0x07,
            defaultDirection: 0x01,
            defaultSpeed: 42,
            defaultBrightness: 92,
            pixelCount: 84,
            previewColors: [.red, .yellow, .green, .cyan, .magenta],
            style: .chaseBlocks([.red, .yellow, .green, .cyan, .blue, .magenta], gapCount: 2)
        ),
        AnimationPreset(
            id: "synth_pulse",
            name: "Synth Nabız",
            subtitle: "Mor ve turkuaz enerji dalgası",
            category: "Parti",
            engineMode: 0x03,
            defaultDirection: 0x01,
            defaultSpeed: 64,
            defaultBrightness: 95,
            pixelCount: 100,
            previewColors: [.purple, .magenta, .cyan],
            style: .pulseBands([.magenta, .purple, .cyan, .blue])
        ),
        AnimationPreset(
            id: "neon_candy",
            name: "Neon Şeker",
            subtitle: "Hızlı neon şeker blokları",
            category: "Parti",
            engineMode: 0x07,
            defaultDirection: 0x02,
            defaultSpeed: 58,
            defaultBrightness: 95,
            pixelCount: 84,
            previewColors: [.pink, .yellow, .cyan, .lime],
            style: .chaseBlocks([.pink, .yellow, .cyan, .lime], gapCount: 1)
        )
    ]
}

struct HardwareEngineMode: Identifiable, Equatable {
    let id: UInt8
    let name: String

    static let all: [HardwareEngineMode] = [
        HardwareEngineMode(id: 0x01, name: "Mod 1 (Sabit/Geçiş)"),
        HardwareEngineMode(id: 0x02, name: "Mod 2 (Meteor / Akış)"),
        HardwareEngineMode(id: 0x03, name: "Mod 3 (Şerit / Dalga)"),
        HardwareEngineMode(id: 0x04, name: "Mod 4 (Yığılma / Alev)"),
        HardwareEngineMode(id: 0x05, name: "Mod 5 (Su Akışı)"),
        HardwareEngineMode(id: 0x06, name: "Mod 6 (Yumuşak Geçiş)"),
        HardwareEngineMode(id: 0x07, name: "Mod 7 (Takip / Marquee)"),
        HardwareEngineMode(id: 0x08, name: "Mod 8 (Döngü)"),
        HardwareEngineMode(id: 0x09, name: "Mod 9 (Nefes)"),
        HardwareEngineMode(id: 0x0A, name: "Mod 10 (Sıçrama)"),
        HardwareEngineMode(id: 0x0B, name: "Mod 11 (Çakma)"),
        HardwareEngineMode(id: 0x0C, name: "Mod 12 (Yıldız)")
    ]
}

struct HardwareMusicMode: Identifiable, Equatable {
    let id: UInt8
    let name: String
    let icon: String

    static let all: [HardwareMusicMode] = [
        HardwareMusicMode(id: 1, name: "Spektrum", icon: "waveform"),
        HardwareMusicMode(id: 3, name: "Yansıma", icon: "arrow.left.and.right"),
        HardwareMusicMode(id: 5, name: "Enerji Patlaması", icon: "bolt.fill"),
        HardwareMusicMode(id: 6, name: "Strobe Ritim", icon: "sparkles"),
        HardwareMusicMode(id: 8, name: "Ritim Zıplama", icon: "music.note"),
        HardwareMusicMode(id: 9, name: "Parlaklık Nabzı", icon: "sun.max.fill"),
        HardwareMusicMode(id: 10, name: "Davul Vuruşu", icon: "dot.radiowaves.left.and.right"),
        HardwareMusicMode(id: 12, name: "Ateşböceği", icon: "flame.fill"),
        HardwareMusicMode(id: 13, name: "Kayan Ritim", icon: "lines.measurement.horizontal"),
        HardwareMusicMode(id: 14, name: "Renk Değişimi", icon: "paintpalette.fill"),
        HardwareMusicMode(id: 19, name: "Renkli Flaş", icon: "wand.and.stars"),
        HardwareMusicMode(id: 21, name: "Yıldız Parıltısı", icon: "star.fill")
    ]
}

struct SegmentPreset: Identifiable {
    let id: String
    let name: String
    let colors: [HSVColor]

    static func gradient(from stops: [HSVColor], count: Int = 20) -> [HSVColor] {
        guard stops.count >= 2 else {
            return Array(repeating: stops.first ?? .pureWhite, count: count)
        }
        return (0..<count).map { i in
            let pos = Double(i) / Double(max(1, count - 1)) * Double(stops.count - 1)
            let idx = min(stops.count - 2, Int(pos))
            let frac = pos - Double(idx)
            return HSVColor.lerp(stops[idx], stops[idx + 1], t: frac)
        }
    }

    static let presets: [SegmentPreset] = [
        SegmentPreset(id: "cyber", name: "Cyberpunk", colors: gradient(from: [.magenta, .purple, .cyan])),
        SegmentPreset(id: "sunset", name: "Gün Batımı", colors: gradient(from: [.amber, .orange, .coral, .purple])),
        SegmentPreset(id: "aurora", name: "Aurora", colors: gradient(from: [.mint, .cyan, .blue, .indigo])),
        SegmentPreset(id: "rainbow", name: "Gökkuşağı", colors: (0..<20).map { HSVColor(hue: Double($0) * 18, saturation: 100, value: 100) }),
        SegmentPreset(id: "warm_cozy", name: "Sıcak Oda", colors: gradient(from: [.warmWhite, .amber, .orange, .warmWhite])),
        SegmentPreset(id: "fire_ice", name: "Ateş & Buz", colors: gradient(from: [.red, .orange, .cyan, .blue]))
    ]
}

/// Live 20-zone frame kept out of the engines' own `objectWillChange`, so a new frame redraws only the strip preview.
@MainActor
final class StripFrame: ObservableObject {
    @Published var colors: [HSVColor] = Array(repeating: .off, count: 20)
    @Published var readout: String = ""
}
