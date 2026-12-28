import Foundation
import Combine
import QuartzCore

enum LEDGameKind: String, CaseIterable, Identifiable {
    case pongSolo = "LED Pong (Tek)"
    case pongDuel = "LED Pong (2 Oyuncu)"
    case reflexHunter = "Refleks Avcısı"
    case tugOfWar = "Halat Çekme"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .pongSolo: return "Top yeşil alana (1-4) gelince SPACE veya A ile vur"
        case .pongDuel: return "Oyuncu 1 (A) vs Oyuncu 2 (L) · 5 puana ulaşan kazanır"
        case .reflexHunter: return "Işık imleci altın hedefin üstündeyken SPACE bas"
        case .tugOfWar: return "A ve L tuşlarına hızla basarak ışığı kendi tarafına çek"
        }
    }

    var icon: String {
        switch self {
        case .pongSolo: return "figure.table.tennis"
        case .pongDuel: return "person.2.fill"
        case .reflexHunter: return "scope"
        case .tugOfWar: return "arrow.left.and.right.circle.fill"
        }
    }

    var highScoreKey: String { "Yaldir.HighScore.\(rawValue)" }
}

enum LEDGamePhase: Equatable {
    case ready
    case playing
    case gameOver(String)
}

@MainActor
final class LEDGameEngine: ObservableObject {
    @Published var selectedGame: LEDGameKind = .pongSolo
    @Published var phase: LEDGamePhase = .ready
    @Published var scoreLeft: Int = 0
    @Published var scoreRight: Int = 0
    @Published var lives: Int = 3
    @Published var combo: Int = 0
    @Published var statusBanner: String = "Oyunu başlatmak için Başlat veya SPACE bas"
    @Published var highScore: Int = 0
    @Published var tugBotEnabled: Bool = true
    @Published var brightness: Double = 95
    @Published var stripBuffer: [HSVColor] = Array(repeating: .off, count: 20)
    @Published var measuredFPS: Int = 0

    private weak var ble: BLEManager?
    private var fallbackTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let ownerID = "led_game"
    private let segmentCount = 20

    private var lastFrameTime: CFTimeInterval = 0
    private var fpsWindowStart: CFTimeInterval = 0
    private var fpsFrameCount: Int = 0

    // Pong state (all speeds in LEDs per second!)
    private var ballPos: Double = 14.0
    private var ballDir: Double = -1.0
    private var rallySpeed: Double = 8.5 // LEDs/sec
    private var trail: [Double] = []
    private var flashUntil: CFTimeInterval = 0
    private var flashColor: HSVColor = .pureWhite
    private var leftBufferedUntil: CFTimeInterval = 0
    private var rightBufferedUntil: CFTimeInterval = 0
    private var leftPadFlashUntil: CFTimeInterval = 0
    private var rightPadFlashUntil: CFTimeInterval = 0

    // Reflex Hunter state (LEDs per second)
    private var cursorPos: Double = 0.0
    private var cursorDir: Double = 1.0
    private var cursorSpeed: Double = 9.0
    private var targetCenter: Int = 10
    private var targetRadius: Int = 1

    // Tug of war state
    private var tugPos: Double = 10.0
    private var botAccumulator: Double = 0
    private var gameOverElapsed: Double = 0

    func attach(to ble: BLEManager) {
        self.ble = ble
        ble.modeClaimSubject
            .sink { [weak self] owner in
                guard let self, owner != self.ownerID else { return }
                self.stopSilently()
            }
            .store(in: &cancellables)
        loadHighScore()
        renderPreviewIdle()
    }

    func selectGame(_ kind: LEDGameKind) {
        selectedGame = kind
        stopSilently()
        phase = .ready
        scoreLeft = 0
        scoreRight = 0
        lives = 3
        combo = 0
        loadHighScore()
        statusBanner = kind.subtitle
        renderPreviewIdle()
    }

    func startGame() {
        ble?.claimExclusiveControl(owner: ownerID, mode: .game)
        let now = CACurrentMediaTime()
        lastFrameTime = now
        fpsWindowStart = now
        fpsFrameCount = 0

        phase = .playing
        scoreLeft = 0
        scoreRight = 0
        lives = 3
        combo = 0
        flashUntil = 0
        gameOverElapsed = 0
        leftBufferedUntil = 0
        rightBufferedUntil = 0
        leftPadFlashUntil = 0
        rightPadFlashUntil = 0

        switch selectedGame {
        case .pongSolo:
            ballPos = 15.0
            rallySpeed = 8.2
            ballDir = -1.0
            trail = []
            statusBanner = "Top yeşil alana (1-4) gelince SPACE veya A bas!"
        case .pongDuel:
            ballPos = 9.5
            rallySpeed = 8.4
            ballDir = Bool.random() ? 1.0 : -1.0
            trail = []
            statusBanner = "Sol: A tuşu · Sağ: L tuşu · İlk 5 yapan kazanır!"
        case .reflexHunter:
            cursorPos = 0
            cursorDir = 1
            cursorSpeed = 8.8
            targetRadius = 1
            spawnNewTarget()
            statusBanner = "İmleç altın hedefe gelince SPACE bas!"
        case .tugOfWar:
            tugPos = 10.0
            botAccumulator = 0
            statusBanner = tugBotEnabled ? "A veya SPACE'e hızlıca bas, bota karşı çek!" : "Sol (A) vs Sağ (L) · Hızla bas!"
        }

        fallbackTimer?.invalidate()
        fallbackTimer = nil

        if let ble, ble.status.isConnected {
            // BLE V-Sync: next frame fires immediately after controller ACKs previous frame
            ble.onLiveFrameAcknowledged = { [weak self] in
                guard let self, self.phase != .ready else { return }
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
    }

    func stopGame() {
        stopSilently()
        phase = .ready
        statusBanner = selectedGame.subtitle
        renderPreviewIdle()
        if let ble {
            ble.applySolidColor(ble.selectedColor, throttled: false)
        }
    }

    private func stopSilently() {
        fallbackTimer?.invalidate()
        fallbackTimer = nil
        ble?.onLiveFrameAcknowledged = nil
        ble?.resetLiveStreamState()
        measuredFPS = 0
    }

    // MARK: - Low-Latency Input Handling

    func pressLeftOrPrimary() {
        if phase != .playing {
            startGame()
            return
        }

        let now = CACurrentMediaTime()

        switch selectedGame {
        case .pongSolo, .pongDuel:
            // Buffer input for 160ms so slightly early presses still trigger cleanly on arrival
            leftBufferedUntil = now + 0.16
            leftPadFlashUntil = now + 0.14
            tryResolveLeftPongHit(now: now)

        case .reflexHunter:
            // Extrapolate real-time cursor position to compensate for frame interval
            let elapsed = max(0, min(0.10, now - lastFrameTime))
            let liveCursor = max(0, min(Double(segmentCount - 1), cursorPos + cursorDir * cursorSpeed * elapsed))
            let dist = abs(liveCursor - Double(targetCenter))

            if dist <= Double(targetRadius) + 0.85 {
                let bullseye = dist <= 0.75
                combo += 1
                let pts = bullseye ? 3 : 1
                scoreLeft += pts
                saveHighScoreIfBeaten(scoreLeft)
                triggerFlash(bullseye ? .amber : .green, duration: 0.14, now: now)
                statusBanner = bullseye ? "TAM İSABET! +\(pts) puan (Seri x\(combo))" : "İsabet! +\(pts) puan"
                cursorSpeed = min(19.5, 8.8 + Double(scoreLeft) * 0.48)
                targetRadius = scoreLeft >= 15 ? 0 : 1
                spawnNewTarget()
            } else {
                combo = 0
                lives -= 1
                triggerFlash(.red, duration: 0.18, now: now)
                if lives <= 0 {
                    finishGame("Oyun Bitti! Skor: \(scoreLeft)")
                } else {
                    statusBanner = "Iskaladın! Kalan can: \(lives)"
                }
            }

        case .tugOfWar:
            tugPos -= 0.78
            if tugPos <= 0.5 {
                tugPos = 0
                scoreLeft += 1
                finishGame("Turkuaz (Sol) Kazandı!")
            }
        }
    }

    func pressRight() {
        guard phase == .playing else { return }
        let now = CACurrentMediaTime()

        switch selectedGame {
        case .pongDuel:
            rightBufferedUntil = now + 0.16
            rightPadFlashUntil = now + 0.14
            tryResolveRightPongHit(now: now)

        case .tugOfWar:
            tugPos += 0.78
            if tugPos >= 19.5 {
                tugPos = 20
                scoreRight += 1
                finishGame("Pembe (Sağ) Kazandı!")
            }

        case .pongSolo, .reflexHunter:
            pressLeftOrPrimary()
        }
    }

    private func tryResolveLeftPongHit(now: CFTimeInterval) {
        guard ballDir < 0, leftBufferedUntil >= now else { return }
        let elapsed = max(0, min(0.09, now - lastFrameTime))
        let livePos = ballPos + ballDir * rallySpeed * elapsed
        if livePos <= 4.1 {
            let isPerfect = livePos <= 1.4
            leftBufferedUntil = 0
            combo += 1
            if selectedGame == .pongSolo {
                scoreLeft += isPerfect ? 2 : 1
                saveHighScoreIfBeaten(scoreLeft)
            }
            rallySpeed = min(19.0, rallySpeed + (isPerfect ? 1.15 : 0.72))
            ballDir = 1.0
            ballPos = max(0.8, livePos)
            if isPerfect {
                triggerFlash(.amber, duration: 0.11, now: now)
                statusBanner = "SMASH! Müthiş zamanlama (Kombo x\(combo))"
            } else {
                statusBanner = "Vuruş! Hız artıyor (Kombo x\(combo))"
            }
        }
    }

    private func tryResolveRightPongHit(now: CFTimeInterval) {
        guard ballDir > 0, rightBufferedUntil >= now else { return }
        let elapsed = max(0, min(0.09, now - lastFrameTime))
        let livePos = ballPos + ballDir * rallySpeed * elapsed
        if livePos >= 14.9 {
            let isPerfect = livePos >= 17.6
            rightBufferedUntil = 0
            combo += 1
            rallySpeed = min(19.0, rallySpeed + (isPerfect ? 1.15 : 0.72))
            ballDir = -1.0
            ballPos = min(18.2, livePos)
            if isPerfect {
                triggerFlash(.magenta, duration: 0.11, now: now)
                statusBanner = "Sağ SMASH! (Kombo x\(combo))"
            } else {
                statusBanner = "Sağ karşıladı! (Kombo x\(combo))"
            }
        }
    }

    // MARK: - Closed-Loop Simulation Step

    private func stepAndTransmit() {
        guard phase != .ready else { return }
        let now = CACurrentMediaTime()
        let rawDT = now - lastFrameTime
        lastFrameTime = now
        let dt = max(0.02, min(0.15, rawDT))

        fpsFrameCount += 1
        if now - fpsWindowStart >= 0.6 {
            let fps = Int((Double(fpsFrameCount) / (now - fpsWindowStart)).rounded())
            if measuredFPS != fps { measuredFPS = fps }
            fpsWindowStart = now
            fpsFrameCount = 0
        }

        if case .gameOver = phase {
            stepGameOverAnimation(dt: dt)
            sendFrame()
            return
        }

        if flashUntil > now {
            stripBuffer = Array(repeating: flashColor, count: segmentCount)
            sendFrame()
            return
        }

        switch selectedGame {
        case .pongSolo:
            stepPong(isDuel: false, dt: dt, now: now)
        case .pongDuel:
            stepPong(isDuel: true, dt: dt, now: now)
        case .reflexHunter:
            stepReflexHunter(dt: dt)
        case .tugOfWar:
            stepTugOfWar(dt: dt)
        }

        sendFrame()
    }

    private func sendFrame() {
        if let ble, ble.status.isConnected {
            ble.streamLiveSegments(stripBuffer, brightness: brightness, paced: true)
        }
    }

    private func stepPong(isDuel: Bool, dt: Double, now: CFTimeInterval) {
        trail.insert(ballPos, at: 0)
        if trail.count > 4 { trail.removeLast() }

        ballPos += ballDir * rallySpeed * dt

        // Check buffered inputs immediately after stepping ball
        tryResolveLeftPongHit(now: now)
        if isDuel {
            tryResolveRightPongHit(now: now)
        }

        // Right boundary
        if ballPos >= Double(segmentCount - 1) {
            if isDuel {
                scoreLeft += 1
                combo = 0
                triggerFlash(.cyan, duration: 0.22, now: now)
                if scoreLeft >= 5 {
                    finishGame("Oyuncu 1 (Sol) Kazandı! \(scoreLeft)-\(scoreRight)")
                    return
                } else {
                    statusBanner = "Sol sayı aldı! Skor \(scoreLeft) - \(scoreRight)"
                    resetPongServe(towardRight: false)
                }
            } else {
                ballPos = Double(segmentCount - 1)
                ballDir = -1.0
                rightPadFlashUntil = now + 0.14
            }
        }

        // Left boundary (tiny grace past 0 to compensate BLE latency)
        if ballPos < -0.55 {
            if isDuel {
                scoreRight += 1
                combo = 0
                triggerFlash(.magenta, duration: 0.22, now: now)
                if scoreRight >= 5 {
                    finishGame("Oyuncu 2 (Sağ) Kazandı! \(scoreLeft)-\(scoreRight)")
                    return
                } else {
                    statusBanner = "Sağ sayı aldı! Skor \(scoreLeft) - \(scoreRight)"
                    resetPongServe(towardRight: true)
                }
            } else {
                triggerFlash(.red, duration: 0.25, now: now)
                finishGame("Kaçırdın! Skor: \(scoreLeft) · Rekor: \(highScore)")
                return
            }
        }

        var frame = Array(repeating: HSVColor.off, count: segmentCount)

        // Left strike pad (LEDs 0..3 for crisp readability on physical strip)
        let leftPadVal: Double = (leftPadFlashUntil > now) ? 100 : 28
        let leftPadColor = isDuel ? HSVColor.cyan : HSVColor.green
        for i in 0...3 { frame[i] = leftPadColor.withValue(leftPadVal) }

        if isDuel {
            let rightPadVal: Double = (rightPadFlashUntil > now) ? 100 : 28
            for i in 16...19 { frame[i] = HSVColor.magenta.withValue(rightPadVal) }
        } else {
            frame[19] = HSVColor.indigo.withValue((rightPadFlashUntil > now) ? 100 : 45)
        }

        // Ball color heats up with rally speed
        let speedNorm = max(0, min(1, (rallySpeed - 8.0) / 10.5))
        let ballHue = max(0, 190.0 - speedNorm * 190.0)
        let ballColor = HSVColor(hue: ballHue, saturation: 100, value: 100)

        for (idx, tPos) in trail.enumerated() {
            let seg = max(0, min(segmentCount - 1, Int(tPos.rounded())))
            let fade = max(14.0, 68.0 - Double(idx) * 16.0)
            frame[seg] = ballColor.withValue(fade)
        }

        let head = max(0, min(segmentCount - 1, Int(ballPos.rounded())))
        frame[head] = HSVColor(hue: ballHue, saturation: 30, value: 100)

        stripBuffer = frame
    }

    private func resetPongServe(towardRight: Bool) {
        ballPos = 9.5
        rallySpeed = 8.4
        ballDir = towardRight ? 1.0 : -1.0
        trail = []
    }

    private func stepReflexHunter(dt: Double) {
        cursorPos += cursorDir * cursorSpeed * dt
        if cursorPos >= Double(segmentCount - 1) {
            cursorPos = Double(segmentCount - 1)
            cursorDir = -1
        } else if cursorPos <= 0 {
            cursorPos = 0
            cursorDir = 1
        }

        var frame = Array(repeating: HSVColor.off, count: segmentCount)

        for i in max(0, targetCenter - targetRadius)...min(segmentCount - 1, targetCenter + targetRadius) {
            frame[i] = (i == targetCenter) ? HSVColor.amber.withValue(92) : HSVColor.green.withValue(52)
        }

        let curIdx = max(0, min(segmentCount - 1, Int(cursorPos.rounded())))
        if curIdx > 0 { frame[curIdx - 1] = HSVColor.lerp(frame[curIdx - 1], .cyan, t: 0.42) }
        if curIdx < segmentCount - 1 { frame[curIdx + 1] = HSVColor.lerp(frame[curIdx + 1], .cyan, t: 0.42) }
        frame[curIdx] = .pureWhite

        stripBuffer = frame
    }

    private func stepTugOfWar(dt: Double) {
        if tugBotEnabled {
            botAccumulator += dt
            if botAccumulator >= 0.22 {
                botAccumulator -= 0.22
                tugPos += Double.random(in: 0.42...0.76)
                if tugPos >= 19.5 {
                    tugPos = 20
                    scoreRight += 1
                    finishGame("Bot (Pembe) Kazandı! Tekrar dene.")
                    return
                }
            }
        }

        let split = max(0, min(segmentCount - 1, Int(tugPos.rounded())))
        var frame = Array(repeating: HSVColor.off, count: segmentCount)
        for i in 0..<segmentCount {
            if i < split {
                frame[i] = HSVColor.cyan.withValue(80)
            } else if i == split {
                frame[i] = .pureWhite
            } else {
                frame[i] = HSVColor.magenta.withValue(80)
            }
        }
        stripBuffer = frame
    }

    private func stepGameOverAnimation(dt: Double) {
        gameOverElapsed += dt
        let isVictory = (selectedGame == .pongDuel || selectedGame == .tugOfWar)
        if isVictory {
            let phaseShift = Int(gameOverElapsed * 220)
            stripBuffer = (0..<segmentCount).map { i in
                HSVColor(hue: Double((i * 18 + phaseShift) % 360), saturation: 100, value: 95)
            }
        } else {
            let pulse = (sin(gameOverElapsed * 8.0) + 1.0) * 0.5
            stripBuffer = Array(repeating: HSVColor.red.withValue(15 + pulse * 65), count: segmentCount)
        }
        if gameOverElapsed > 2.2 {
            stopSilently()
        }
    }

    private func spawnNewTarget() {
        let prev = targetCenter
        var next = Int.random(in: 3...(segmentCount - 4))
        if abs(next - prev) < 3 {
            next = (prev + 7) % (segmentCount - 6) + 3
        }
        targetCenter = next
    }

    private func triggerFlash(_ color: HSVColor, duration: Double, now: CFTimeInterval) {
        flashColor = color
        flashUntil = now + duration
    }

    private func finishGame(_ message: String) {
        gameOverElapsed = 0
        statusBanner = message
        phase = .gameOver(message)
    }

    private func renderPreviewIdle() {
        var frame = Array(repeating: HSVColor.off, count: segmentCount)
        switch selectedGame {
        case .pongSolo:
            for i in 0...3 { frame[i] = .green }
            frame[10] = .cyan
            frame[19] = .indigo
        case .pongDuel:
            for i in 0...3 { frame[i] = .cyan }
            frame[10] = .pureWhite
            for i in 16...19 { frame[i] = .magenta }
        case .reflexHunter:
            frame[9] = .green
            frame[10] = .amber
            frame[11] = .green
            frame[3] = .pureWhite
        case .tugOfWar:
            for i in 0..<10 { frame[i] = .cyan }
            frame[10] = .pureWhite
            for i in 11..<20 { frame[i] = .magenta }
        }
        stripBuffer = frame
    }

    private func loadHighScore() {
        highScore = UserDefaults.standard.integer(forKey: selectedGame.highScoreKey)
    }

    private func saveHighScoreIfBeaten(_ score: Int) {
        if score > highScore {
            highScore = score
            UserDefaults.standard.set(score, forKey: selectedGame.highScoreKey)
        }
    }
}
