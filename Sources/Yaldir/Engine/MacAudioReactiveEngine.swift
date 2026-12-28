import Foundation
import AVFoundation
import Combine
import QuartzCore

enum MacAudioVisualizerStyle: String, CaseIterable, Identifiable {
    case vuMeter
    case centerBass
    case rainbowBeat
    case fireEnergy

    var id: String { rawValue }

    @MainActor
    var title: String {
        switch self {
        case .vuMeter: return L("VU Metre", "VU Meter")
        case .centerBass: return L("Merkez Bas", "Center Bass")
        case .rainbowBeat: return L("Gökkuşağı Ritim", "Rainbow Beat")
        case .fireEnergy: return L("Ateş Enerjisi", "Fire Energy")
        }
    }

    var icon: String {
        switch self {
        case .vuMeter: return "chart.bar.fill"
        case .centerBass: return "waveform.badge.magnifyingglass"
        case .rainbowBeat: return "sparkles"
        case .fireEnergy: return "flame.fill"
        }
    }
}

@MainActor
final class MacAudioReactiveEngine: ObservableObject {
    @Published var isRunning: Bool = false
    @Published var style: MacAudioVisualizerStyle = .centerBass
    @Published var sensitivity: Double = 72 // 10...100
    @Published var brightness: Double = 95  // 10...100
    @Published var levelNormalized: Double = 0.0
    @Published var stripBuffer: [HSVColor] = Array(repeating: .off, count: 20)
    @Published var permissionError: String? = nil

    private weak var ble: BLEManager?
    private var audioEngine: AVAudioEngine?
    private var fallbackTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let ownerID = "mac_audio_mic"
    private let segmentCount = 20

    // Thread-safe audio meter shared from audio tap thread
    private let levelLock = NSLock()
    private var latestRMS: Float = 0.0
    private var smoothedLevel: Double = 0.0
    private var peakHoldPos: Double = 0.0
    private var hueShift: Double = 185.0
    private var lastFrameTime: CFTimeInterval = 0

    func attach(to ble: BLEManager) {
        self.ble = ble
        ble.modeClaimSubject
            .sink { [weak self] owner in
                guard let self, owner != self.ownerID else { return }
                self.stopSilently()
            }
            .store(in: &cancellables)
    }

    func start() {
        permissionError = nil
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        switch session.recordPermission {
        case .granted:
            beginAudioCapture()
        case .undetermined:
            session.requestRecordPermission { [weak self] granted in
                Task { @MainActor in
                    if granted {
                        self?.beginAudioCapture()
                    } else {
                        self?.permissionError = L(
                            "Mikrofon izni reddedildi. Ayarlar > Gizlilik > Mikrofon'dan Yaldır'a izin ver.",
                            "Microphone permission denied. Enable Yaldır in Settings > Privacy > Microphone."
                        )
                    }
                }
            }
        default:
            permissionError = L(
                "Mikrofon izni kapalı. Ayarlar > Gizlilik > Mikrofon'dan Yaldır'ı aç.",
                "Microphone access disabled. Allow Yaldır in Settings > Privacy > Microphone."
            )
        }
        #else
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            beginAudioCapture()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                Task { @MainActor in
                    if granted {
                        self?.beginAudioCapture()
                    } else {
                        self?.permissionError = L(
                            "Mikrofon izni reddedildi. Sistem Ayarları > Gizlilik > Mikrofon'dan Yaldır'a izin ver.",
                            "Microphone permission denied. Enable Yaldır in System Settings > Privacy > Microphone."
                        )
                    }
                }
            }
        default:
            permissionError = L(
                "Mikrofon izni kapalı. Sistem Ayarları > Gizlilik > Mikrofon'dan Yaldır'ı aç.",
                "Microphone access disabled. Allow Yaldır in System Settings > Privacy > Microphone."
            )
        }
        #endif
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
        if let engine = audioEngine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            audioEngine = nil
        }
        if isRunning {
            ble?.onLiveFrameAcknowledged = nil
            ble?.resetLiveStreamState()
        }
        isRunning = false
        levelNormalized = 0
    }

    private func beginAudioCapture() {
        ble?.claimExclusiveControl(owner: ownerID, mode: .music)
        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .mixWithOthers])
            try session.setActive(true)
        } catch {
            permissionError = error.localizedDescription
            return
        }
        #endif
        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        guard format.channelCount > 0 else {
            permissionError = L("Aktif mikrofon girişi bulunamadı.", "No active microphone input found.")
            return
        }

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self, let channelData = buffer.floatChannelData?[0] else { return }
            let frameLength = Int(buffer.frameLength)
            guard frameLength > 0 else { return }
            var sumSq: Float = 0
            for i in 0..<frameLength {
                let s = channelData[i]
                sumSq += s * s
            }
            let rms = sqrt(sumSq / Float(frameLength))
            self.levelLock.lock()
            self.latestRMS = max(rms, self.latestRMS * 0.72)
            self.levelLock.unlock()
        }

        do {
            try engine.start()
            audioEngine = engine
            isRunning = true
            lastFrameTime = CACurrentMediaTime()
            smoothedLevel = 0
            peakHoldPos = 0

            if let ble, ble.status.isConnected {
                ble.onLiveFrameAcknowledged = { [weak self] in
                    guard let self, self.isRunning else { return }
                    self.stepAndTransmit()
                }
                stepAndTransmit()
            } else {
                fallbackTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 16.0, repeats: true) { [weak self] _ in
                    Task { @MainActor in
                        self?.stepAndTransmit()
                    }
                }
                stepAndTransmit()
            }
        } catch {
            permissionError = error.localizedDescription
            stopSilently()
        }
    }

    private func stepAndTransmit() {
        guard isRunning else { return }
        let now = CACurrentMediaTime()
        let dt = max(0.02, min(0.15, now - lastFrameTime))
        lastFrameTime = now

        levelLock.lock()
        let rms = Double(latestRMS)
        latestRMS *= 0.65
        levelLock.unlock()

        // Scale RMS dynamically by sensitivity (10...100)
        let gain = 2.0 + (sensitivity / 100.0) * 16.0
        let rawLevel = max(0.0, min(1.0, rms * gain))
        if rawLevel > smoothedLevel {
            smoothedLevel = smoothedLevel * 0.25 + rawLevel * 0.75
        } else {
            smoothedLevel = max(0, smoothedLevel - dt * 2.1)
        }
        levelNormalized = smoothedLevel

        if smoothedLevel > 0.55 {
            hueShift = (hueShift + dt * 110.0).truncatingRemainder(dividingBy: 360)
        } else {
            hueShift = (hueShift + dt * 20.0).truncatingRemainder(dividingBy: 360)
        }

        switch style {
        case .vuMeter:
            renderVUMeter(level: smoothedLevel, dt: dt)
        case .centerBass:
            renderCenterBass(level: smoothedLevel)
        case .rainbowBeat:
            renderRainbowBeat(level: smoothedLevel)
        case .fireEnergy:
            renderFireEnergy(level: smoothedLevel)
        }

        if let ble, ble.status.isConnected {
            ble.streamLiveSegments(stripBuffer, brightness: brightness, paced: true)
        }
    }

    private func renderVUMeter(level: Double, dt: Double) {
        let lit = level * Double(segmentCount)
        if lit > peakHoldPos {
            peakHoldPos = lit
        } else {
            peakHoldPos = max(0, peakHoldPos - dt * 12.0)
        }
        let peakIdx = min(segmentCount - 1, Int(peakHoldPos.rounded()))

        stripBuffer = (0..<segmentCount).map { i in
            if Double(i) < lit {
                let ratio = Double(i) / Double(segmentCount - 1)
                let hue = max(0, 140.0 - ratio * 140.0) // green -> yellow -> red
                return HSVColor(hue: hue, saturation: 100, value: 96)
            } else if i == peakIdx && peakHoldPos > 1.0 {
                return .pureWhite
            } else {
                return .off
            }
        }
    }

    private func renderCenterBass(level: Double) {
        let halfSpan = level * 10.2
        stripBuffer = (0..<segmentCount).map { i in
            let d = abs(Double(i) - 9.5)
            if d <= halfSpan {
                let ratio = d / max(1, halfSpan)
                let hue = (hueShift + ratio * 75.0).truncatingRemainder(dividingBy: 360)
                let val = 35.0 + (1.0 - ratio * 0.45) * 65.0
                return HSVColor(hue: hue, saturation: 96, value: val)
            }
            return HSVColor(hue: hueShift, saturation: 90, value: 5)
        }
    }

    private func renderRainbowBeat(level: Double) {
        let val = 8.0 + level * 92.0
        let sat = level > 0.85 ? 45.0 : 100.0
        stripBuffer = (0..<segmentCount).map { i in
            let hue = (hueShift + Double(i) * 18.0).truncatingRemainder(dividingBy: 360)
            return HSVColor(hue: hue, saturation: sat, value: val)
        }
    }

    private func renderFireEnergy(level: Double) {
        let lit = max(1, Int((level * Double(segmentCount)).rounded()))
        stripBuffer = (0..<segmentCount).map { i in
            if i < lit {
                let ratio = Double(i) / Double(max(1, lit))
                let hue = (1.0 - ratio) * 46.0
                return HSVColor(hue: hue, saturation: 100, value: 95)
            }
            return HSVColor(hue: 4, saturation: 100, value: 6)
        }
    }
}
