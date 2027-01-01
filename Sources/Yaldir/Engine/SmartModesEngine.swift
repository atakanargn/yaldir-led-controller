import Foundation
import Combine
import QuartzCore
#if os(macOS)
import Darwin
import IOKit.ps
#elseif os(iOS)
import UIKit
#endif

enum SmartModeKind: String, CaseIterable, Identifiable {
    case cpuMeter
    case batteryGauge
    case ambientClock
    case breathing478
    case circadian
    case morseBeacon

    var id: String { rawValue }

    static var platformModes: [SmartModeKind] {
        #if os(iOS)
        return [.batteryGauge, .ambientClock, .breathing478, .circadian, .morseBeacon]
        #else
        return Self.allCases
        #endif
    }

    @MainActor
    var title: String {
        switch self {
        case .cpuMeter: return L("CPU Yükü Barı", "Live CPU Meter")
        case .batteryGauge: return L("Pil Göstergesi", "Battery Gauge")
        case .ambientClock: return L("Ortam Saati", "Ambient Clock")
        case .breathing478: return L("4-7-8 Nefes Rehberi", "4-7-8 Breathing")
        case .circadian: return L("Sirkadiyen Işık", "Circadian Solar")
        case .morseBeacon: return L("Mors Kodu Feneri", "Morse Beacon")
        }
    }

    @MainActor
    var subtitle: String {
        switch self {
        case .cpuMeter: return L("Mac işlemci yükünü canlı termal bara çevirir", "Real-time macOS CPU load thermal bar")
        case .batteryGauge: return L("Pil yüzdesi ve şarj dalgasını şeritte gösterir", "Battery percentage bar with charging wave")
        case .ambientClock: return L("Saat, dakika ve saniyeyi 20 LED üzerinde gösterir", "Hours, minutes, and live second dot on 20 LEDs")
        case .breathing478: return L("4sn nefes al · 7sn tut · 8sn ver ışık koçu", "4s inhale · 7s hold · 8s exhale light coach")
        case .circadian: return L("Günün saatine göre otomatik renk sıcaklığı", "Auto color temperature synced to time of day")
        case .morseBeacon: return L("Yazdığın mesajı LED şeritte Mors koduyla yakar", "Flashes any text message in real Morse code")
        }
    }

    var icon: String {
        switch self {
        case .cpuMeter: return "cpu.fill"
        case .batteryGauge: return "battery.75percent"
        case .ambientClock: return "clock.fill"
        case .breathing478: return "lungs.fill"
        case .circadian: return "sun.horizon.fill"
        case .morseBeacon: return "dot.radiowaves.right"
        }
    }

    var accentColor: HSVColor {
        switch self {
        case .cpuMeter: return .orange
        case .batteryGauge: return .emerald
        case .ambientClock: return .cyan
        case .breathing478: return .sky
        case .circadian: return .amber
        case .morseBeacon: return .magenta
        }
    }
}

@MainActor
final class SmartModesEngine: ObservableObject {
    @Published var isRunning: Bool = false
    @Published var activeMode: SmartModeKind = .cpuMeter
    @Published var brightness: Double = 90
    let frame = StripFrame()
    private(set) var stripBuffer: [HSVColor] {
        get { frame.colors }
        set { if frame.colors != newValue { frame.colors = newValue } }
    }
    private(set) var liveReadout: String {
        get { frame.readout }
        set { if frame.readout != newValue { frame.readout = newValue } }
    }

    // Morse settings
    @Published var morseText: String = "YALDIR"
    @Published var morseColor: HSVColor = .cyan
    @Published var morseLoop: Bool = true
    @Published var morseUnitDuration: Double = 0.14 // seconds per dot
    @Published var morseVisualSymbol: String = ""

    // Telemetry snapshots
    @Published var cpuUsagePercent: Int = 0
    @Published var batteryPercent: Int = 100
    @Published var isCharging: Bool = false

    private weak var ble: BLEManager?
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let ownerID = "smart_modes"
    private let segmentCount = 20

    // CPU sampling previous ticks
    private var prevUser: UInt64 = 0
    private var prevSys: UInt64 = 0
    private var prevIdle: UInt64 = 0
    private var prevNice: UInt64 = 0
    private var smoothCPU: Double = 0.0

    // Breathing & clock animations
    private var startTime: CFTimeInterval = 0
    private var chargeWavePhase: Double = 0

    // Morse playback timeline: array of (isOn, durationSeconds, symbolChar)
    private struct MorseStep {
        let isOn: Bool
        let duration: Double
        let display: String
    }
    private var morseTimeline: [MorseStep] = []
    private var morseIndex: Int = 0
    private var morseStepElapsed: Double = 0
    private var lastSentSignature: [Int] = []

    func attach(to ble: BLEManager) {
        self.ble = ble
        ble.modeClaimSubject
            .sink { [weak self] owner in
                guard let self, owner != self.ownerID else { return }
                self.stopSilently()
            }
            .store(in: &cancellables)
    }

    func start(_ mode: SmartModeKind? = nil) {
        if let mode {
            activeMode = mode
        }
        ble?.claimExclusiveControl(owner: ownerID, mode: .smart)
        isRunning = true
        startTime = CACurrentMediaTime()
        chargeWavePhase = 0
        lastSentSignature = []

        if activeMode == .morseBeacon {
            buildMorseTimeline()
        }

        timer?.invalidate()
        let interval: TimeInterval
        switch activeMode {
        case .cpuMeter: interval = 0.25
        case .batteryGauge: interval = 0.16
        case .ambientClock: interval = 0.25
        case .breathing478: interval = 0.11
        case .circadian: interval = 5.0
        case .morseBeacon: interval = 0.07
        }

        let t = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick(dt: interval)
            }
        }
        t.tolerance = interval * 0.2
        timer = t
        tick(dt: interval)
    }

    func stop() {
        stopSilently()
        if let ble {
            ble.applySolidColor(ble.selectedColor, throttled: false)
        }
    }

    private func stopSilently() {
        timer?.invalidate()
        timer = nil
        isRunning = false
        morseVisualSymbol = ""
    }

    // MARK: - Tick Dispatcher

    private func tick(dt: Double) {
        guard isRunning else { return }
        switch activeMode {
        case .cpuMeter:
            stepCPUMeter()
        case .batteryGauge:
            stepBatteryGauge(dt: dt)
        case .ambientClock:
            stepAmbientClock()
        case .breathing478:
            stepBreathing478()
        case .circadian:
            stepCircadian()
        case .morseBeacon:
            stepMorseBeacon(dt: dt)
        }
        // Deduplicate unchanged frames to avoid unnecessary BLE wakeups (especially in Clock/Circadian/Battery)
        let briScale = brightness / 100.0
        let sig = stripBuffer.map { (Int($0.hue.rounded()) << 16) | (Int($0.saturation.rounded()) << 8) | Int(($0.value * briScale).rounded()) }
        if sig != lastSentSignature {
            lastSentSignature = sig
            ble?.streamLiveSegments(stripBuffer, brightness: brightness, paced: false)
        }
    }

    // MARK: - 1. Live macOS CPU Meter (Mach host_processor_info)

    private func stepCPUMeter() {
        let load = sampleSystemCPULoad()
        smoothCPU = smoothCPU * 0.55 + load * 0.45
        let pct = Int((smoothCPU * 100.0).rounded())
        cpuUsagePercent = pct
        liveReadout = "CPU \(pct)%"

        let activeLEDs = max(1, Int((smoothCPU * Double(segmentCount)).rounded()))
        stripBuffer = (0..<segmentCount).map { i in
            if i < activeLEDs {
                let ratio = Double(i) / Double(segmentCount - 1)
                // Emerald (145) -> Yellow (55) -> Red (0)
                let hue = max(0, 145.0 - ratio * 145.0)
                return HSVColor(hue: hue, saturation: 100, value: 95)
            } else {
                return HSVColor(hue: 215, saturation: 80, value: 8)
            }
        }
    }

    private func sampleSystemCPULoad() -> Double {
        #if os(macOS)
        var numCPUs: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCPUInfo: mach_msg_type_number_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &numCPUs,
            &cpuInfo,
            &numCPUInfo
        )
        guard result == KERN_SUCCESS, let info = cpuInfo else { return smoothCPU }
        defer {
            let size = vm_size_t(Int(numCPUInfo) * MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), size)
        }

        var user: UInt64 = 0, sys: UInt64 = 0, idle: UInt64 = 0, nice: UInt64 = 0
        let stride = Int(CPU_STATE_MAX)
        for cpu in 0..<Int(numCPUs) {
            let base = cpu * stride
            user += UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]))
            sys += UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]))
            idle += UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)]))
            nice += UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)]))
        }

        defer {
            prevUser = user; prevSys = sys; prevIdle = idle; prevNice = nice
        }

        if prevUser == 0 && prevIdle == 0 {
            return 0.15
        }
        let du = user &- prevUser
        let ds = sys &- prevSys
        let di = idle &- prevIdle
        let dn = nice &- prevNice
        let total = du + ds + di + dn
        guard total > 0 else { return smoothCPU }
        return Double(du + ds + dn) / Double(total)
        #else
        return 0.2
        #endif
    }

    // MARK: - 2. Battery Gauge (IOKit.ps)

    private func stepBatteryGauge(dt: Double) {
        let info = readBatteryStatus()
        batteryPercent = info.percent
        isCharging = info.charging
        chargeWavePhase = (chargeWavePhase + dt * 7.5).truncatingRemainder(dividingBy: Double(segmentCount))

        let chargeText = info.charging ? L("Şarj Oluyor", "Charging") : L("Pil", "Battery")
        liveReadout = "\(chargeText) · %\(info.percent)"

        let litCount = max(1, Int((Double(info.percent) / 100.0 * Double(segmentCount)).rounded()))
        let baseHue: Double
        if info.percent <= 20 {
            baseHue = 0 // Red
        } else if info.percent <= 50 {
            baseHue = 38 // Amber
        } else {
            baseHue = 136 // Emerald
        }

        stripBuffer = (0..<segmentCount).map { i in
            if i < litCount {
                var val = 82.0
                var sat = 100.0
                if info.charging {
                    let d = abs(Double(i) - chargeWavePhase)
                    if d < 1.8 {
                        val = 100.0
                        sat = 35.0
                    }
                }
                return HSVColor(hue: baseHue, saturation: sat, value: val)
            } else {
                return HSVColor(hue: baseHue, saturation: 80, value: 6)
            }
        }
    }

    private func readBatteryStatus() -> (percent: Int, charging: Bool) {
        #if os(macOS)
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else {
            return (100, true)
        }
        for ps in list {
            if let desc = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any] {
                let current = desc[kIOPSCurrentCapacityKey] as? Int ?? 100
                let maxCap = desc[kIOPSMaxCapacityKey] as? Int ?? 100
                let pct = max(0, min(100, (current * 100) / max(1, maxCap)))
                let state = desc[kIOPSPowerSourceStateKey] as? String ?? ""
                let charging = (desc[kIOPSIsChargingKey] as? Bool ?? false) || (state == kIOPSACPowerValue)
                return (pct, charging)
            }
        }
        return (100, true)
        #elseif os(iOS)
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel
        let pct = level < 0 ? 100 : max(0, min(100, Int((level * 100).rounded())))
        let state = UIDevice.current.batteryState
        let charging = (state == .charging || state == .full)
        return (pct, charging)
        #else
        return (100, false)
        #endif
    }

    // MARK: - 3. Ambient LED Clock

    private func stepAmbientClock() {
        let now = Date()
        let cal = Calendar.current
        let comps = cal.dateComponents([.hour, .minute, .second], from: now)
        let h = comps.hour ?? 0
        let m = comps.minute ?? 0
        let s = comps.second ?? 0
        liveReadout = String(format: "%02d:%02d:%02d", h, m, s)

        let hourIdx = Int((Double(h % 12) / 12.0) * Double(segmentCount - 1))
        let minIdx = Int((Double(m) / 59.0) * Double(segmentCount - 1))
        let secIdx = Int((Double(s) / 59.0) * Double(segmentCount - 1))

        var frame = Array(repeating: HSVColor(hue: 230, saturation: 85, value: 8), count: segmentCount)

        // Subtle hour marker zone (cyan)
        for offset in -1...1 {
            let idx = hourIdx + offset
            if idx >= 0 && idx < segmentCount {
                frame[idx] = HSVColor.cyan.withValue(offset == 0 ? 92 : 38)
            }
        }

        // Minute marker (amber)
        frame[minIdx] = HSVColor.amber.withValue(95)

        // Gliding second hand (bright white-pink)
        if secIdx > 0 { frame[secIdx - 1] = HSVColor.lerp(frame[secIdx - 1], .magenta, t: 0.45) }
        frame[secIdx] = .pureWhite

        stripBuffer = frame
    }

    // MARK: - 4. Guided 4-7-8 Breathing Coach

    private func stepBreathing478() {
        let elapsed = (CACurrentMediaTime() - startTime).truncatingRemainder(dividingBy: 19.0)
        var frame = Array(repeating: HSVColor.off, count: segmentCount)

        if elapsed < 4.0 {
            // Inhale 4s: expand outward from center in calm ocean cyan
            let t = elapsed / 4.0
            let eased = t * t * (3.0 - 2.0 * t)
            let halfSpan = eased * 10.0
            liveReadout = String(format: "%@ · %.1fs", L("Nefes Al", "Inhale"), 4.0 - elapsed)
            for i in 0..<segmentCount {
                let d = abs(Double(i) - 9.5)
                if d <= halfSpan {
                    let edgeFade = max(0.2, 1.0 - (d / max(1, halfSpan)) * 0.35)
                    frame[i] = HSVColor(hue: 192, saturation: 85, value: (25 + 75 * eased) * edgeFade)
                }
            }
        } else if elapsed < 11.0 {
            // Hold 7s: gentle shimmering mint-gold aura
            let holdT = elapsed - 4.0
            liveReadout = String(format: "%@ · %.1fs", L("Tut", "Hold"), 7.0 - holdT)
            for i in 0..<segmentCount {
                let wave = (sin(holdT * 2.2 + Double(i) * 0.35) + 1.0) * 0.5
                frame[i] = HSVColor.lerp(.mint, .sky, t: wave).withValue(70 + wave * 25)
            }
        } else {
            // Exhale 8s: contract smoothly back to center in soft lavender/indigo
            let exT = (elapsed - 11.0) / 8.0
            let eased = 1.0 - (exT * exT * (3.0 - 2.0 * exT))
            let halfSpan = eased * 10.0
            liveReadout = String(format: "%@ · %.1fs", L("Yavaşça Ver", "Exhale"), 8.0 - (elapsed - 11.0))
            for i in 0..<segmentCount {
                let d = abs(Double(i) - 9.5)
                if d <= max(0.8, halfSpan) {
                    frame[i] = HSVColor(hue: 256, saturation: 72, value: max(12, eased * 88))
                }
            }
        }

        stripBuffer = frame
    }

    // MARK: - 5. Circadian Solar Sync

    private func stepCircadian() {
        let cal = Calendar.current
        let comps = cal.dateComponents([.hour, .minute], from: Date())
        let hourFloat = Double(comps.hour ?? 12) + Double(comps.minute ?? 0) / 60.0

        let color: HSVColor
        let phaseLabel: String
        switch hourFloat {
        case 6..<9.5:
            color = HSVColor(hue: 30, saturation: 62, value: 85)
            phaseLabel = L("Sabah Isınması · 3000K", "Morning Warmup · 3000K")
        case 9.5..<16.5:
            color = HSVColor(hue: 205, saturation: 14, value: 100)
            phaseLabel = L("Odak Gün Işığı · 5800K", "Focus Daylight · 5800K")
        case 16.5..<19.5:
            color = HSVColor(hue: 38, saturation: 36, value: 90)
            phaseLabel = L("İkindi Yumuşak · 4000K", "Afternoon Soft · 4000K")
        case 19.5..<22.5:
            color = HSVColor(hue: 28, saturation: 72, value: 70)
            phaseLabel = L("Akşam Kehribar · 2600K", "Evening Amber · 2600K")
        default:
            color = HSVColor(hue: 16, saturation: 92, value: 38)
            phaseLabel = L("Gece Koruma · 2000K", "Night Ember · 2000K")
        }

        liveReadout = phaseLabel
        stripBuffer = Array(repeating: color, count: segmentCount)
    }

    // MARK: - 6. Morse Code Light Beacon

    private static let morseMap: [Character: String] = [
        "A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "F": "..-.",
        "G": "--.", "H": "....", "I": "..", "J": ".---", "K": "-.-", "L": ".-..",
        "M": "--", "N": "-.", "O": "---", "P": ".--.", "Q": "--.-", "R": ".-.",
        "S": "...", "T": "-", "U": "..-", "V": "...-", "W": ".--", "X": "-..-",
        "Y": "-.--", "Z": "--..",
        "0": "-----", "1": ".----", "2": "..---", "3": "...--", "4": "....-",
        "5": ".....", "6": "-....", "7": "--...", "8": "---..", "9": "----."
    ]

    func buildMorseTimeline() {
        let u = max(0.08, min(0.35, morseUnitDuration))
        let cleaned = morseText
            .uppercased()
            .replacingOccurrences(of: "İ", with: "I")
            .replacingOccurrences(of: "Ş", with: "S")
            .replacingOccurrences(of: "Ğ", with: "G")
            .replacingOccurrences(of: "Ü", with: "U")
            .replacingOccurrences(of: "Ö", with: "O")
            .replacingOccurrences(of: "Ç", with: "C")

        var steps: [MorseStep] = []
        for ch in cleaned {
            if ch == " " {
                steps.append(MorseStep(isOn: false, duration: u * 6, display: " / "))
                continue
            }
            guard let pattern = Self.morseMap[ch] else { continue }
            for sym in pattern {
                let dur = (sym == "-") ? (u * 3) : u
                steps.append(MorseStep(isOn: true, duration: dur, display: "\(ch)  \(pattern)"))
                steps.append(MorseStep(isOn: false, duration: u, display: "\(ch)  \(pattern)"))
            }
            steps.append(MorseStep(isOn: false, duration: u * 2.5, display: "\(ch)"))
        }
        steps.append(MorseStep(isOn: false, duration: u * 6, display: "..."))
        morseTimeline = steps.isEmpty ? [MorseStep(isOn: false, duration: 0.5, display: "")] : steps
        morseIndex = 0
        morseStepElapsed = 0
    }

    private func stepMorseBeacon(dt: Double) {
        guard !morseTimeline.isEmpty else { return }
        let current = morseTimeline[morseIndex]
        morseVisualSymbol = current.display
        liveReadout = current.isOn ? "MORS ● \(current.display)" : "MORS ○ \(current.display)"
        stripBuffer = Array(repeating: current.isOn ? morseColor : HSVColor.off, count: segmentCount)

        morseStepElapsed += dt
        if morseStepElapsed >= current.duration {
            morseStepElapsed = 0
            morseIndex += 1
            if morseIndex >= morseTimeline.count {
                if morseLoop {
                    morseIndex = 0
                } else {
                    stopSilently()
                    stripBuffer = Array(repeating: .off, count: segmentCount)
                    liveReadout = L("Mesaj tamamlandı", "Transmission complete")
                }
            }
        }
    }
}
