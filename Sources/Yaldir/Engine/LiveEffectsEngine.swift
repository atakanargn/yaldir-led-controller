import Foundation
import Combine
import QuartzCore

enum LiveEffectKind: String, CaseIterable, Identifiable {
    case elasticBounce = "elasticBounce"
    case gravityBounce = "gravityBounce"
    case particleCollider = "particleCollider"
    case proceduralFire = "proceduralFire"
    case matrixRain = "matrixRain"
    case auroraPlasma = "auroraPlasma"
    case heartbeat = "heartbeat"
    case lightning = "lightning"
    case dualStrobe = "dualStrobe"

    var id: String { rawValue }

    @MainActor
    var title: String {
        switch self {
        case .elasticBounce: return L("Bounce (Sekme)", "Elastic Bounce")
        case .gravityBounce: return L("Yerçekimi Bounce", "Gravity Bounce")
        case .particleCollider: return L("Parçacık Çarpışması", "Particle Collider")
        case .proceduralFire: return L("Canlı Şömine", "Procedural Fire")
        case .matrixRain: return L("Matrix Yağmuru", "Matrix Rain")
        case .auroraPlasma: return L("Plazma Dalgası", "Aurora Plasma")
        case .heartbeat: return L("Kalp Atışı", "Heartbeat Pulse")
        case .lightning: return L("Şimşek Fırtınası", "Lightning Storm")
        case .dualStrobe: return L("Çakar (Kırmızı/Mavi)", "Dual Strobe")
        }
    }

    @MainActor
    var subtitle: String {
        switch self {
        case .elasticBounce: return L("Duvarlarda renk değiştiren 1-3 ışık topu", "1-3 light balls bouncing with wall sparks")
        case .gravityBounce: return L("Gerçekçi yerçekimi ve sönümlü zıplama", "Realistic damped 1D gravity bounces")
        case .particleCollider: return L("İki uçtan çarpışan parçacık ve şok dalgası", "Opposing particles colliding in a shockwave")
        case .proceduralFire: return L("20 bölgeli gerçek zamanlı alev simülasyonu", "Real-time 20-zone thermal fireplace simulation")
        case .matrixRain: return L("Dijital yeşil-turkuaz neon damlalar", "Decaying digital neon droplets")
        case .auroraPlasma: return L("Üç harmonikli sıvı ışık dalgaları", "Three-harmonic liquid light interference")
        case .heartbeat: return L("Merkezden yayılan çift ritim nabız", "Dual-beat pulse radiating from center")
        case .lightning: return L("Fırtına bulutu üzerinde ani elektrik çakması", "Storm clouds with sudden electric flashes")
        case .dualStrobe: return L("İki yarım şerit senkron acil çakar", "Alternating split red/blue strobe bursts")
        }
    }

    var icon: String {
        switch self {
        case .elasticBounce: return "circle.dotted.and.circle"
        case .gravityBounce: return "arrow.down.to.line.compact"
        case .particleCollider: return "atom"
        case .proceduralFire: return "flame.fill"
        case .matrixRain: return "chevron.down.2"
        case .auroraPlasma: return "water.waves"
        case .heartbeat: return "waveform.path.ecg"
        case .lightning: return "bolt.fill"
        case .dualStrobe: return "light.beacon.max.fill"
        }
    }

    var previewColors: [HSVColor] {
        switch self {
        case .elasticBounce: return [.cyan, .magenta, .yellow]
        case .gravityBounce: return [.amber, .orange, .cyan]
        case .particleCollider: return [.cyan, .pureWhite, .magenta]
        case .proceduralFire: return [.red, .orange, .yellow]
        case .matrixRain: return [.green.withValue(35), .lime, .pureWhite]
        case .auroraPlasma: return [.indigo, .cyan, .mint]
        case .heartbeat: return [.crimson.withValue(35), .red, .pink]
        case .lightning: return [.indigo.withValue(30), .coolWhite, .sky]
        case .dualStrobe: return [.red, .off, .blue]
        }
    }
}

enum LivePaletteTheme: String, CaseIterable, Identifiable {
    case rainbow = "rainbow"
    case cyberpunk = "cyberpunk"
    case fire = "fire"
    case ocean = "ocean"
    case neon = "neon"

    var id: String { rawValue }

    @MainActor
    var title: String {
        switch self {
        case .rainbow: return L("Gökkuşağı", "Rainbow")
        case .cyberpunk: return "Cyberpunk"
        case .fire: return L("Ateş", "Fire")
        case .ocean: return L("Okyanus", "Ocean")
        case .neon: return "Neon"
        }
    }

    var hues: [Double] {
        switch self {
        case .rainbow: return [0, 45, 120, 185, 240, 295]
        case .cyberpunk: return [312, 278, 190, 335]
        case .fire: return [0, 18, 34, 48]
        case .ocean: return [185, 208, 232, 160]
        case .neon: return [140, 186, 305, 55]
        }
    }
}

@MainActor
final class LiveEffectsEngine: ObservableObject {
    @Published var isRunning: Bool = false
    @Published var selectedEffect: LiveEffectKind = .elasticBounce
    @Published var speed: Double = 60        // 10...100
    @Published var brightness: Double = 92   // 10...100
    @Published var ballCount: Int = 2        // 1...3
    @Published var trailDecay: Double = 0.65 // 0.30...0.88
    @Published var theme: LivePaletteTheme = .cyberpunk
    @Published var frameBuffer: [HSVColor] = Array(repeating: .off, count: 20)
    @Published var measuredFPS: Int = 0

    private weak var ble: BLEManager?
    private var fallbackTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let ownerID = "live_fx"
    private let segmentCount = 20

    private var lastFrameTime: CFTimeInterval = 0
    private var fpsWindowStart: CFTimeInterval = 0
    private var fpsFrameCount: Int = 0

    // Internal simulation states (all time-normalized in LEDs/second)
    private struct BounceBall {
        var pos: Double
        var vel: Double // direction & relative speed multiplier
        var hue: Double
    }

    private var balls: [BounceBall] = []
    private var wallFlashLeft: Double = 0
    private var wallFlashRight: Double = 0

    // Gravity bounce state (units in LEDs and LEDs/sec)
    private var gravPos: Double = 18.5
    private var gravVel: Double = 0.0
    private var gravHue: Double = 186.0
    private var gravRestTime: Double = 0

    // Particle collider state
    private var colliderPhase: Double = 0.0
    private var colliderHueA: Double = 186.0
    private var colliderHueB: Double = 315.0

    // Procedural states
    private var heat: [Double] = Array(repeating: 0, count: 20)
    private var dropLevels: [Double] = Array(repeating: 0, count: 20)
    private var dropHues: [Double] = Array(repeating: 140, count: 20)
    private var simTime: Double = 0.0
    private var strobeClock: Double = 0.0
    private var lightningFlash: Double = 0.0
    private var lightningZone: Int = 10

    private var canvasH: [Double] = Array(repeating: 185, count: 20)
    private var canvasS: [Double] = Array(repeating: 100, count: 20)
    private var canvasV: [Double] = Array(repeating: 0, count: 20)

    func attach(to ble: BLEManager) {
        self.ble = ble
        ble.modeClaimSubject
            .sink { [weak self] owner in
                guard let self, owner != self.ownerID else { return }
                self.stopSilently()
            }
            .store(in: &cancellables)
    }

    func start(_ effect: LiveEffectKind? = nil) {
        if let effect {
            selectedEffect = effect
        }
        ble?.claimExclusiveControl(owner: ownerID, mode: .liveFX)
        resetSimulation()
        isRunning = true
        lastFrameTime = CACurrentMediaTime()
        fpsWindowStart = lastFrameTime
        fpsFrameCount = 0

        fallbackTimer?.invalidate()
        fallbackTimer = nil

        if let ble, ble.status.isConnected {
            // Closed-loop BLE V-Sync: send next frame the instant hardware ACKs previous frame (~55-75ms, zero backlog)
            ble.onLiveFrameAcknowledged = { [weak self] in
                guard let self, self.isRunning else { return }
                self.stepAndTransmit()
            }
            stepAndTransmit()
        } else {
            // Offline preview mode at 16 FPS
            fallbackTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 16.0, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.stepAndTransmit()
                }
            }
            stepAndTransmit()
        }
    }

    func stop() {
        stopSilently()
        if let ble {
            ble.applySolidColor(ble.selectedColor, throttled: false)
        }
    }

    private func stopSilently() {
        fallbackTimer?.invalidate()
        fallbackTimer = nil
        if isRunning {
            ble?.onLiveFrameAcknowledged = nil
            ble?.resetLiveStreamState()
        }
        isRunning = false
        measuredFPS = 0
    }

    func resetSimulation() {
        simTime = 0
        strobeClock = 0
        wallFlashLeft = 0
        wallFlashRight = 0
        canvasV = Array(repeating: 0, count: segmentCount)
        heat = Array(repeating: 0.25, count: segmentCount)
        dropLevels = Array(repeating: 0, count: segmentCount)

        let hues = theme.hues
        balls = (0..<max(1, min(3, ballCount))).map { idx in
            let startPos = Double(idx) * (17.0 / Double(max(1, ballCount))) + 1.0
            let dir: Double = (idx % 2 == 0) ? 1.0 : -1.0
            let speedScale = 0.88 + Double(idx) * 0.24
            return BounceBall(pos: startPos, vel: dir * speedScale, hue: hues[idx % hues.count])
        }

        gravPos = 18.5
        gravVel = 0
        gravHue = hues.first ?? 186
        gravRestTime = 0

        colliderPhase = 0
        colliderHueA = hues.first ?? 186
        colliderHueB = hues.count > 1 ? hues[1] : 312
    }

    func rebuildBallsIfNeeded() {
        if isRunning && selectedEffect == .elasticBounce {
            resetSimulation()
        }
    }

    // MARK: - Closed-Loop V-Sync Frame Stepper

    private func stepAndTransmit() {
        guard isRunning else { return }
        let now = CACurrentMediaTime()
        let rawDT = now - lastFrameTime
        lastFrameTime = now
        let dt = max(0.02, min(0.16, rawDT))

        // Measure actual delivered hardware FPS every ~0.6s
        fpsFrameCount += 1
        if now - fpsWindowStart >= 0.6 {
            let fps = Int((Double(fpsFrameCount) / (now - fpsWindowStart)).rounded())
            if measuredFPS != fps { measuredFPS = fps }
            fpsWindowStart = now
            fpsFrameCount = 0
        }

        let speedFactor = 0.35 + (speed / 100.0) * 1.95
        simTime += dt * speedFactor

        switch selectedEffect {
        case .elasticBounce:
            stepElasticBounce(dt: dt, speedFactor: speedFactor)
        case .gravityBounce:
            stepGravityBounce(dt: dt, speedFactor: speedFactor)
        case .particleCollider:
            stepParticleCollider(dt: dt, speedFactor: speedFactor)
        case .proceduralFire:
            stepProceduralFire(dt: dt, speedFactor: speedFactor)
        case .matrixRain:
            stepMatrixRain(dt: dt, speedFactor: speedFactor)
        case .auroraPlasma:
            stepAuroraPlasma()
        case .heartbeat:
            stepHeartbeat()
        case .lightning:
            stepLightning(dt: dt, speedFactor: speedFactor)
        case .dualStrobe:
            stepDualStrobe(dt: dt, speedFactor: speedFactor)
        }

        if let ble, ble.status.isConnected {
            ble.streamLiveSegments(frameBuffer, brightness: brightness, paced: true)
        }
    }

    private func decayCanvas(dt: Double) {
        // Normalize decay to 15 FPS reference so trail length is identical regardless of BLE RTT
        let decayPerFrame = pow(max(0.25, min(0.90, trailDecay)), dt * 15.0)
        for i in 0..<segmentCount {
            canvasV[i] *= decayPerFrame
            if canvasV[i] < 2.0 { canvasV[i] = 0 }
        }
    }

    private func paintGaussian(pos: Double, hue: Double, sat: Double = 100, peak: Double = 100, spread: Double = 1.05) {
        for i in 0..<segmentCount {
            let d = abs(Double(i) - pos)
            if d < spread * 2.2 {
                let intensity = exp(-(d * d) / (2.0 * spread * spread)) * peak
                if intensity > canvasV[i] {
                    canvasV[i] = min(100, intensity)
                    canvasH[i] = hue
                    canvasS[i] = sat
                }
            }
        }
    }

    private func commitCanvas() {
        frameBuffer = (0..<segmentCount).map { i in
            HSVColor(hue: canvasH[i], saturation: canvasS[i], value: canvasV[i])
        }
    }

    private func stepElasticBounce(dt: Double, speedFactor: Double) {
        decayCanvas(dt: dt)
        let hues = theme.hues
        let baseSpeed = 9.5 // LEDs per second at speedFactor = 1.0

        for idx in balls.indices {
            balls[idx].pos += balls[idx].vel * baseSpeed * speedFactor * dt
            if balls[idx].pos <= 0 {
                balls[idx].pos = 0
                balls[idx].vel = abs(balls[idx].vel)
                balls[idx].hue = nextHue(after: balls[idx].hue, in: hues)
                wallFlashLeft = 100
            } else if balls[idx].pos >= Double(segmentCount - 1) {
                balls[idx].pos = Double(segmentCount - 1)
                balls[idx].vel = -abs(balls[idx].vel)
                balls[idx].hue = nextHue(after: balls[idx].hue, in: hues)
                wallFlashRight = 100
            }
            paintGaussian(pos: balls[idx].pos, hue: balls[idx].hue, sat: 100, peak: 100, spread: 1.0)
        }

        if wallFlashLeft > 5 {
            paintGaussian(pos: 0, hue: 48, sat: 25, peak: wallFlashLeft, spread: 0.85)
            wallFlashLeft *= pow(0.45, dt * 15.0)
        }
        if wallFlashRight > 5 {
            paintGaussian(pos: Double(segmentCount - 1), hue: 48, sat: 25, peak: wallFlashRight, spread: 0.85)
            wallFlashRight *= pow(0.45, dt * 15.0)
        }

        commitCanvas()
    }

    private func stepGravityBounce(dt: Double, speedFactor: Double) {
        decayCanvas(dt: dt)
        let gravity = 38.0 * speedFactor
        gravVel -= gravity * dt
        gravPos += gravVel * dt

        if gravPos <= 0 {
            gravPos = 0
            if abs(gravVel) > 4.2 {
                gravVel = abs(gravVel) * 0.78
                gravHue = nextHue(after: gravHue, in: theme.hues)
                wallFlashLeft = 100
            } else {
                gravVel = 0
                gravRestTime += dt
                if gravRestTime >= 0.45 {
                    gravRestTime = 0
                    gravVel = 36.0 * sqrt(speedFactor)
                    gravHue = nextHue(after: gravHue, in: theme.hues)
                }
            }
        } else if gravPos >= Double(segmentCount - 1) {
            gravPos = Double(segmentCount - 1)
            gravVel = -abs(gravVel) * 0.5
        }

        paintGaussian(pos: gravPos, hue: gravHue, sat: 100, peak: 100, spread: 1.05)
        if wallFlashLeft > 5 {
            paintGaussian(pos: 0, hue: 45, sat: 20, peak: wallFlashLeft, spread: 0.8)
            wallFlashLeft *= pow(0.45, dt * 15.0)
        }
        commitCanvas()
    }

    private func stepParticleCollider(dt: Double, speedFactor: Double) {
        decayCanvas(dt: dt)
        colliderPhase += 0.72 * speedFactor * dt

        if colliderPhase < 1.0 {
            let posA = colliderPhase * 9.5
            let posB = 19.0 - colliderPhase * 9.5
            paintGaussian(pos: posA, hue: colliderHueA, sat: 100, peak: 100, spread: 0.95)
            paintGaussian(pos: posB, hue: colliderHueB, sat: 100, peak: 100, spread: 0.95)
        } else if colliderPhase < 2.0 {
            let shock = colliderPhase - 1.0
            let radius = shock * 10.5
            let intensity = (1.0 - shock) * 100.0
            let sat = shock * 100.0
            let waveHue = (colliderHueA + colliderHueB) * 0.5
            paintGaussian(pos: 9.5 - radius, hue: waveHue, sat: sat, peak: intensity, spread: 1.3)
            paintGaussian(pos: 9.5 + radius, hue: waveHue, sat: sat, peak: intensity, spread: 1.3)
            if shock < 0.25 {
                paintGaussian(pos: 9.5, hue: 55, sat: 10, peak: 100 * (1.0 - shock * 4.0), spread: 1.7)
            }
        } else {
            colliderPhase = 0
            let hues = theme.hues
            colliderHueA = nextHue(after: colliderHueA, in: hues)
            colliderHueB = nextHue(after: colliderHueB, in: hues)
        }

        commitCanvas()
    }

    private func stepProceduralFire(dt: Double, speedFactor: Double) {
        let scale = dt * 15.0
        for i in 0..<segmentCount {
            let cool = Double.random(in: 0.03...0.14) * min(1.5, speedFactor) * scale
            heat[i] = max(0.08, heat[i] - cool)
        }
        let sparkCount = max(2, ballCount + 1)
        for _ in 0..<sparkCount {
            if Double.random(in: 0...1) < 0.65 {
                let idx = Int.random(in: 0..<segmentCount)
                heat[idx] = min(1.0, heat[idx] + Double.random(in: 0.35...0.75))
            }
        }
        var smoothed = heat
        for i in 1..<(segmentCount - 1) {
            smoothed[i] = heat[i - 1] * 0.22 + heat[i] * 0.56 + heat[i + 1] * 0.22
        }
        heat = smoothed

        frameBuffer = heat.map { h in
            let clamped = max(0, min(1, h))
            let hue = clamped * 44.0
            let sat = clamped > 0.85 ? (100.0 - (clamped - 0.85) * 320.0) : 100.0
            let val = 18.0 + clamped * 82.0
            return HSVColor(hue: hue, saturation: max(25, sat), value: val)
        }
    }

    private func stepMatrixRain(dt: Double, speedFactor: Double) {
        let decay = pow(max(0.55, min(0.88, trailDecay)), dt * 15.0)
        for i in 0..<segmentCount {
            dropLevels[i] *= decay
            if dropLevels[i] < 0.04 { dropLevels[i] = 0 }
        }

        let spawnProb = min(0.95, (0.28 + Double(ballCount) * 0.16) * speedFactor * dt * 15.0)
        if Double.random(in: 0...1) < spawnProb {
            let idx = Int.random(in: 0..<segmentCount)
            dropLevels[idx] = 1.0
            dropHues[idx] = theme == .fire ? Double.random(in: 10...45) : (theme == .cyberpunk ? Double.random(in: 180...310) : Double.random(in: 118...168))
        }

        frameBuffer = (0..<segmentCount).map { i in
            let lv = dropLevels[i]
            if lv <= 0.01 { return .off }
            let sat = lv > 0.82 ? 32.0 : 100.0
            return HSVColor(hue: dropHues[i], saturation: sat, value: lv * 100.0)
        }
    }

    private func stepAuroraPlasma() {
        let hues = theme.hues
        let baseHue = hues.first ?? 186
        let span: Double = (theme == .rainbow) ? 180.0 : 75.0
        frameBuffer = (0..<segmentCount).map { i in
            let x = Double(i) / Double(segmentCount - 1) * .pi * 2.0
            let w1 = sin(x * 1.4 + simTime * 2.1)
            let w2 = cos(x * 2.3 - simTime * 1.5)
            let w3 = sin((x + simTime) * 1.8)
            let norm = ((w1 + w2 + w3) / 3.0 + 1.0) * 0.5
            let hue = (baseHue + norm * span).truncatingRemainder(dividingBy: 360)
            let val = 28.0 + norm * 72.0
            return HSVColor(hue: hue < 0 ? hue + 360 : hue, saturation: 94, value: val)
        }
    }

    private func stepHeartbeat() {
        let cycle = simTime.truncatingRemainder(dividingBy: 1.5)
        let beat1 = exp(-pow((cycle - 0.22) / 0.09, 2))
        let beat2 = exp(-pow((cycle - 0.48) / 0.11, 2)) * 0.82
        let pulse = max(beat1, beat2)
        let baseHue = theme.hues.first ?? 352

        frameBuffer = (0..<segmentCount).map { i in
            let distFromCenter = abs(Double(i) - 9.5) / 9.5
            let wave = max(0, pulse - distFromCenter * 0.52)
            let val = 10.0 + min(1.0, wave * 1.35) * 90.0
            let sat = wave > 0.7 ? 72.0 : 100.0
            return HSVColor(hue: baseHue, saturation: sat, value: val)
        }
    }

    private func stepLightning(dt: Double, speedFactor: Double) {
        if lightningFlash > 0.08 {
            lightningFlash *= pow(0.45, dt * 15.0)
        } else {
            lightningFlash = 0
            if Double.random(in: 0...1) < 1.4 * speedFactor * dt {
                lightningFlash = 1.0
                lightningZone = Int.random(in: 2...(segmentCount - 3))
            }
        }

        frameBuffer = (0..<segmentCount).map { i in
            let cloud = 12.0 + 8.0 * sin(Double(i) * 0.5 + simTime)
            if lightningFlash > 0.05 {
                let dist = abs(i - lightningZone)
                let spread = max(0, 1.0 - Double(dist) / 4.5) * lightningFlash
                if spread > 0.15 {
                    return HSVColor(hue: 205, saturation: max(0, (1.0 - spread) * 65), value: min(100, cloud + spread * 100))
                }
            }
            return HSVColor(hue: 235, saturation: 90, value: cloud)
        }
    }

    private func stepDualStrobe(dt: Double, speedFactor: Double) {
        strobeClock += dt * (4.5 + speedFactor * 4.5)
        let step = Int(strobeClock) % 6
        let leftOn = (step == 0 || step == 2)
        let rightOn = (step == 3 || step == 5)
        frameBuffer = (0..<segmentCount).map { i in
            if i < 10 {
                return leftOn ? .red : .off
            } else {
                return rightOn ? .blue : .off
            }
        }
    }

    private func nextHue(after current: Double, in hues: [Double]) -> Double {
        guard !hues.isEmpty else { return (current + 47).truncatingRemainder(dividingBy: 360) }
        if let idx = hues.firstIndex(where: { abs($0 - current) < 5 }) {
            return hues[(idx + 1) % hues.count]
        }
        return hues.randomElement() ?? current
    }
}
