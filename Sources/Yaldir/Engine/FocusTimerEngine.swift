import Foundation
import Combine

enum FocusRoutineKind: String, CaseIterable, Identifiable {
    case pomodoro = "Pomodoro Şeridi"
    case sleepFade = "Uyku Sönümü"
    case sunrise = "Gün Doğumu"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .pomodoro: return "LED şerit fiziksel ilerleme çubuğuna dönüşür, molada yeşile geçer"
        case .sleepFade: return "Süre boyunca ışığı yumuşakça kısıp otomatik kapatır"
        case .sunrise: return "Gece kızılından sıcak gün ışığına kademeli uyanış"
        }
    }

    var icon: String {
        switch self {
        case .pomodoro: return "timer"
        case .sleepFade: return "moon.stars.fill"
        case .sunrise: return "sunrise.fill"
        }
    }
}

@MainActor
final class FocusTimerEngine: ObservableObject {
    @Published var isRunning: Bool = false
    @Published var routine: FocusRoutineKind = .pomodoro
    @Published var durationMinutes: Int = 25
    @Published var breakMinutes: Int = 5
    @Published var isBreakPhase: Bool = false
    @Published var remainingSeconds: Int = 25 * 60
    @Published var totalSeconds: Int = 25 * 60
    @Published var statusText: String = "Hazır"
    @Published var previewBuffer: [HSVColor] = Array(repeating: .warmWhite, count: 20)

    private weak var ble: BLEManager?
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let ownerID = "focus_timer"
    private var tickCount: Int = 0
    private var startColor: HSVColor = .warmWhite

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return max(0, min(1, 1.0 - Double(remainingSeconds) / Double(totalSeconds)))
    }

    var formattedRemaining: String {
        let mins = remainingSeconds / 60
        let secs = remainingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    func attach(to ble: BLEManager) {
        self.ble = ble
        ble.modeClaimSubject
            .sink { [weak self] owner in
                guard let self, owner != self.ownerID else { return }
                self.stopSilently()
            }
            .store(in: &cancellables)
    }

    func start(routine: FocusRoutineKind, minutes: Int, breakMins: Int = 5) {
        self.routine = routine
        self.durationMinutes = max(1, minutes)
        self.breakMinutes = max(1, breakMins)
        self.isBreakPhase = false
        self.totalSeconds = self.durationMinutes * 60
        self.remainingSeconds = self.totalSeconds
        self.tickCount = 0
        self.startColor = ble?.selectedColor ?? .warmWhite

        ble?.claimExclusiveControl(owner: ownerID, mode: .focus)
        isRunning = true
        updateStatusLabel()

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.stepSecond()
            }
        }
        renderAndSendFrame()
    }

    func stop() {
        stopSilently()
        statusText = "Durduruldu"
    }

    private func stopSilently() {
        timer?.invalidate()
        timer = nil
        isRunning = false
    }

    private func stepSecond() {
        tickCount += 1
        if remainingSeconds > 0 {
            remainingSeconds -= 1
            renderAndSendFrame()
            updateStatusLabel()
            return
        }

        // Phase completed
        switch routine {
        case .pomodoro:
            if !isBreakPhase {
                isBreakPhase = true
                totalSeconds = breakMinutes * 60
                remainingSeconds = totalSeconds
                statusText = "Mola zamanı! (\(breakMinutes) dk)"
                renderAndSendFrame()
            } else {
                isBreakPhase = false
                totalSeconds = durationMinutes * 60
                remainingSeconds = totalSeconds
                statusText = "Yeni odak turu başladı!"
                renderAndSendFrame()
            }
        case .sleepFade:
            stopSilently()
            statusText = "Uyku zamanlayıcısı tamamlandı · LED kapatıldı"
            previewBuffer = Array(repeating: .off, count: 20)
            ble?.setPower(false)
        case .sunrise:
            stopSilently()
            statusText = "Gün doğumu tamamlandı"
            ble?.applySolidColor(HSVColor(hue: 38, saturation: 18, value: 100), throttled: false)
        }
    }

    private func updateStatusLabel() {
        switch routine {
        case .pomodoro:
            statusText = isBreakPhase ? "Mola · Dinlenme Işığı" : "Odaklanma · Şerit İlerliyor"
        case .sleepFade:
            let pct = Int(((1.0 - progress) * 100).rounded())
            statusText = "Yumuşak sönüm · Parlaklık %\(pct)"
        case .sunrise:
            let pct = Int((progress * 100).rounded())
            statusText = "Gün doğumu · %\(pct)"
        }
    }

    private func renderAndSendFrame() {
        var frame = Array(repeating: HSVColor.off, count: 20)
        switch routine {
        case .pomodoro:
            if isBreakPhase {
                // Soft emerald breathing during break
                let breath = 45.0 + 40.0 * (sin(Double(tickCount) * 0.7) + 1.0) * 0.5
                frame = Array(repeating: HSVColor.mint.withValue(breath), count: 20)
            } else {
                // Physical 20-LED progress bar: filled cyan/amber segments, gently pulsing head
                let filledFloat = progress * 20.0
                let fullCount = min(20, Int(filledFloat))
                let headPulse = 65.0 + 35.0 * (sin(Double(tickCount) * 1.4) + 1.0) * 0.5
                for i in 0..<20 {
                    if i < fullCount {
                        frame[i] = HSVColor(hue: 192, saturation: 85, value: 85)
                    } else if i == fullCount {
                        frame[i] = HSVColor(hue: 42, saturation: 75, value: headPulse)
                    } else {
                        frame[i] = HSVColor(hue: 220, saturation: 70, value: 14)
                    }
                }
            }
        case .sleepFade:
            let rem = max(0.02, 1.0 - progress)
            // Shift gradually toward deep warm amber/red as brightness fades
            let targetWarm = HSVColor(hue: 16, saturation: 92, value: 100)
            let blended = HSVColor.lerp(startColor.withValue(100), targetWarm, t: progress)
            let val = max(2.0, rem * max(20.0, startColor.value))
            frame = Array(repeating: blended.withValue(val), count: 20)
        case .sunrise:
            let p = progress
            let color: HSVColor
            if p < 0.35 {
                let t = p / 0.35
                color = HSVColor.lerp(HSVColor(hue: 4, saturation: 100, value: 12), HSVColor(hue: 20, saturation: 95, value: 45), t: t)
            } else if p < 0.75 {
                let t = (p - 0.35) / 0.40
                color = HSVColor.lerp(HSVColor(hue: 20, saturation: 95, value: 45), HSVColor(hue: 38, saturation: 55, value: 82), t: t)
            } else {
                let t = (p - 0.75) / 0.25
                color = HSVColor.lerp(HSVColor(hue: 38, saturation: 55, value: 82), HSVColor(hue: 40, saturation: 16, value: 100), t: t)
            }
            frame = Array(repeating: color, count: 20)
        }

        previewBuffer = frame
        ble?.streamLiveSegments(frame, brightness: 100.0)
    }
}
