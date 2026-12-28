import Foundation
import CoreMotion
import Combine
import QuartzCore

/// iPhone-exclusive CoreMotion engine:
/// 1) Gyro Tilt Ball (and optional Tilt Target Catch game) streaming live across all 20 LEDs via BLE V-Sync.
/// 2) Background Shake-to-Color / Shake-to-Bounce trigger.
@MainActor
final class IOSMotionEngine: ObservableObject {
    enum ShakeAction: String, CaseIterable, Identifiable {
        case randomColor
        case toggleBounce
        var id: String { rawValue }
        @MainActor var title: String {
            switch self {
            case .randomColor: return L("Rastgele Renk", "Random Color")
            case .toggleBounce: return L("Bounce Başlat/Durdur", "Toggle Bounce")
            }
        }
    }

    @Published var isTiltRunning: Bool = false
    @Published var tiltTargetGameEnabled: Bool = false
    @Published var tiltScore: Int = 0
    @Published var tiltBrightness: Double = 95
    @Published var tiltAngleNormalized: Double = 0.0 // -1...1
    @Published var stripBuffer: [HSVColor] = Array(repeating: .off, count: 20)

    @Published var shakeEnabled: Bool = false {
        didSet { updateMotionSensorState() }
    }
    @Published var shakeAction: ShakeAction = .randomColor
    @Published var lastShakeFeedback: String = ""

    private weak var ble: BLEManager?
    private weak var liveFX: LiveEffectsEngine?
    private let motionManager = CMMotionManager()
    private var fallbackTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let ownerID = "ios_tilt_motion"
    private let segmentCount = 20

    // Physics state for Gyro Tilt Ball
    private var ballPos: Double = 9.5
    private var ballVel: Double = 0.0
    private var ballHue: Double = 186.0
    private var targetIdx: Int = 15
    private var flashUntil: CFTimeInterval = 0
    private var lastFrameTime: CFTimeInterval = 0
    private var latestGravityX: Double = 0.0
    private var lastShakeTime: CFTimeInterval = 0

    func attach(ble: BLEManager, liveFX: LiveEffectsEngine) {
        self.ble = ble
        self.liveFX = liveFX
        ble.modeClaimSubject
            .sink { [weak self] owner in
                guard let self, owner != self.ownerID else { return }
                self.stopTiltSilently()
            }
            .store(in: &cancellables)
    }

    func startTilt(targetMode: Bool? = nil) {
        if let targetMode { tiltTargetGameEnabled = targetMode }
        ble?.claimExclusiveControl(owner: ownerID, mode: .liveFX)
        isTiltRunning = true
        ballPos = 9.5
        ballVel = 0
        tiltScore = 0
        flashUntil = 0
        spawnTarget()
        lastFrameTime = CACurrentMediaTime()
        updateMotionSensorState()
        IOSHaptics.medium()

        fallbackTimer?.invalidate()
        fallbackTimer = nil

        if let ble, ble.status.isConnected {
            ble.onLiveFrameAcknowledged = { [weak self] in
                guard let self, self.isTiltRunning else { return }
                self.stepTiltAndTransmit()
            }
            stepTiltAndTransmit()
        } else {
            fallbackTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 16.0, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.stepTiltAndTransmit()
                }
            }
            stepTiltAndTransmit()
        }
    }

    func stopTilt() {
        stopTiltSilently()
        if let ble {
            ble.applySolidColor(ble.selectedColor, throttled: false)
        }
    }

    private func stopTiltSilently() {
        fallbackTimer?.invalidate()
        fallbackTimer = nil
        if isTiltRunning {
            ble?.onLiveFrameAcknowledged = nil
            ble?.resetLiveStreamState()
        }
        isTiltRunning = false
        updateMotionSensorState()
    }

    private func updateMotionSensorState() {
        let needsMotion = isTiltRunning || shakeEnabled
        guard motionManager.isDeviceMotionAvailable else { return }

        if needsMotion {
            if !motionManager.isDeviceMotionActive {
                motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
                motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
                    guard let self, let motion else { return }
                    self.latestGravityX = motion.gravity.x
                    if self.isTiltRunning {
                        self.tiltAngleNormalized = max(-1, min(1, motion.gravity.x * 1.6))
                    }
                    if self.shakeEnabled {
                        let a = motion.userAcceleration
                        let mag = sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
                        let now = CACurrentMediaTime()
                        if mag > 2.25 && (now - self.lastShakeTime) > 0.75 {
                            self.lastShakeTime = now
                            self.handleShakeDetected()
                        }
                    }
                }
            }
        } else if motionManager.isDeviceMotionActive {
            motionManager.stopDeviceMotionUpdates()
        }
    }

    private func handleShakeDetected() {
        IOSHaptics.heavy()
        switch shakeAction {
        case .randomColor:
            let hue = Double.random(in: 0..<360)
            let col = HSVColor(hue: hue, saturation: 96, value: max(55, ble?.selectedColor.value ?? 95))
            ble?.applySolidColor(col, throttled: false)
            lastShakeFeedback = "\(L("Sallandı", "Shaken")) · \(col.hexString)"
        case .toggleBounce:
            if let fx = liveFX {
                if fx.isRunning && fx.selectedEffect == .elasticBounce {
                    fx.stop()
                    lastShakeFeedback = L("Bounce durduruldu", "Bounce stopped")
                } else {
                    fx.start(.elasticBounce)
                    lastShakeFeedback = L("Bounce başladı", "Bounce started")
                }
            }
        }
    }

    private func stepTiltAndTransmit() {
        guard isTiltRunning else { return }
        let now = CACurrentMediaTime()
        let dt = max(0.02, min(0.15, now - lastFrameTime))
        lastFrameTime = now

        if flashUntil > now {
            stripBuffer = Array(repeating: .amber, count: segmentCount)
            sendTiltFrame()
            return
        }

        // Apply horizontal tilt gravity + realistic damping
        let tiltAccel = latestGravityX * 68.0
        ballVel = (ballVel + tiltAccel * dt) * pow(0.86, dt * 15.0)
        ballPos += ballVel * dt

        if ballPos <= 0 {
            ballPos = 0
            if abs(ballVel) > 4.0 { IOSHaptics.light() }
            ballVel = abs(ballVel) * 0.55
            ballHue = (ballHue + 42).truncatingRemainder(dividingBy: 360)
        } else if ballPos >= Double(segmentCount - 1) {
            ballPos = Double(segmentCount - 1)
            if abs(ballVel) > 4.0 { IOSHaptics.light() }
            ballVel = -abs(ballVel) * 0.55
            ballHue = (ballHue + 42).truncatingRemainder(dividingBy: 360)
        }

        // Check tilt target catch
        if tiltTargetGameEnabled && abs(ballPos - Double(targetIdx)) <= 0.85 {
            tiltScore += 1
            IOSHaptics.success()
            flashUntil = now + 0.14
            spawnTarget()
            stripBuffer = Array(repeating: .amber, count: segmentCount)
            sendTiltFrame()
            return
        }

        var frame = Array(repeating: HSVColor.off, count: segmentCount)

        if tiltTargetGameEnabled {
            frame[targetIdx] = .amber
            if targetIdx > 0 { frame[targetIdx - 1] = HSVColor.amber.withValue(25) }
            if targetIdx < segmentCount - 1 { frame[targetIdx + 1] = HSVColor.amber.withValue(25) }
        }

        // Render glowing Gaussian ball
        for i in 0..<segmentCount {
            let d = abs(Double(i) - ballPos)
            if d < 2.4 {
                let intensity = exp(-(d * d) / 1.5) * 100.0
                if intensity > frame[i].value {
                    frame[i] = HSVColor(hue: ballHue, saturation: d < 0.45 ? 35 : 100, value: min(100, intensity))
                }
            }
        }

        stripBuffer = frame
        sendTiltFrame()
    }

    private func sendTiltFrame() {
        if let ble, ble.status.isConnected {
            ble.streamLiveSegments(stripBuffer, brightness: tiltBrightness, paced: true)
        }
    }

    private func spawnTarget() {
        var next = Int.random(in: 2...(segmentCount - 3))
        if abs(next - Int(ballPos.rounded())) < 4 {
            next = (Int(ballPos.rounded()) + 9) % (segmentCount - 4) + 2
        }
        targetIdx = next
    }
}
