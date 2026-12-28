import Foundation
import Combine

enum LEDGameKind: String, CaseIterable, Identifiable {
    case pongSolo = "LED Pong (Tek)"
    case pongDuel = "LED Pong (2 Oyuncu)"
    case reflexHunter = "Refleks Avcısı"
    case tugOfWar = "Halat Çekme"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .pongSolo: return "Top yeşil alana gelince SPACE veya A ile vur"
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

    private weak var ble: BLEManager?
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let ownerID = "led_game"
    private let segmentCount = 20

    // Pong state
    private var ballPos: Double = 10.0
    private var ballVel: Double = -0.58
    private var rallySpeed: Double = 0.58
    private var trail: [Double] = []
    private var flashTicks: Int = 0
    private var flashColor: HSVColor = .pureWhite
    private var leftSwingCooldown: Int = 0
    private var rightSwingCooldown: Int = 0
    private var leftPadFlash: Int = 0
    private var rightPadFlash: Int = 0

    // Reflex Hunter state
    private var cursorPos: Double = 0.0
    private var cursorDir: Double = 1.0
    private var cursorSpeed: Double = 0.65
    private var targetCenter: Int = 10
    private var targetRadius: Int = 1

    // Tug of war state
    private var tugPos: Double = 10.0 // 0 = Left wins, 20 = Right wins
    private var botTickCounter: Int = 0
    private var celebrationTick: Int = 0

    func attach(to ble: BLEManager) {
        self.ble = ble
        ble.modeClaimSubject
            .sink { [weak self] owner in
                guard let self, owner != self.ownerID else { return }
                self.stopSilently()
            }
            .store(in: &cancellables)
        loadHighScore()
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
        phase = .playing
        scoreLeft = 0
        scoreRight = 0
        lives = 3
        combo = 0
        flashTicks = 0
        celebrationTick = 0
        leftSwingCooldown = 0
        rightSwingCooldown = 0
        leftPadFlash = 0
        rightPadFlash = 0

        switch selectedGame {
        case .pongSolo:
            ballPos = 15.0
            rallySpeed = 0.56
            ballVel = -rallySpeed
            trail = []
            statusBanner = "Top yeşil bölgeye (1-4) gelince SPACE veya A bas!"
        case .pongDuel:
            ballPos = 10.0
            rallySpeed = 0.56
            ballVel = Bool.random() ? rallySpeed : -rallySpeed
            trail = []
            statusBanner = "Sol: A tuşu · Sağ: L tuşu · İlk 5 yapan kazanır!"
        case .reflexHunter:
            cursorPos = 0
            cursorDir = 1
            cursorSpeed = 0.62
            targetRadius = 1
            spawnNewTarget()
            statusBanner = "İmleç altın hedefe gelince SPACE bas!"
        case .tugOfWar:
            tugPos = 10.0
            botTickCounter = 0
            statusBanner = tugBotEnabled ? "A veya SPACE'e hızlıca bas, bota karşı çek!" : "Sol (A) vs Sağ (L) · Hızla bas!"
        }

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.068, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.stepFrame()
            }
        }
        stepFrame()
    }

    func stopGame() {
        stopSilently()
        phase = .ready
        statusBanner = selectedGame.subtitle
        if let ble {
            ble.applySolidColor(ble.selectedColor, throttled: false)
        }
    }

    private func stopSilently() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Player Actions

    func pressLeftOrPrimary() {
        if phase != .playing {
            startGame()
            return
        }

        switch selectedGame {
        case .pongSolo, .pongDuel:
            guard leftSwingCooldown == 0 else { return }
            leftSwingCooldown = 4
            leftPadFlash = 4
            if ballVel < 0 && ballPos <= 3.6 {
                let isPerfect = ballPos <= 1.25
                combo += 1
                if selectedGame == .pongSolo {
                    scoreLeft += isPerfect ? 2 : 1
                    saveHighScoreIfBeaten(scoreLeft)
                }
                rallySpeed = min(1.38, rallySpeed + (isPerfect ? 0.09 : 0.055))
                ballVel = rallySpeed
                ballPos = max(ballPos, 0.5)
                if isPerfect {
                    triggerFlash(.amber, ticks: 3)
                    statusBanner = "SMASH! Müthiş zamanlama (Kombo x\(combo))"
                } else {
                    statusBanner = "Vuruş! Hız artıyor (Kombo x\(combo))"
                }
            } else if selectedGame == .pongSolo {
                // Early swing penalty
                combo = 0
                statusBanner = "Erken bastın! Topun yeşil bölgeye girmesini bekle."
            }

        case .reflexHunter:
            let dist = abs(cursorPos - Double(targetCenter))
            if dist <= Double(targetRadius) + 0.55 {
                let bullseye = dist <= 0.65
                combo += 1
                let pts = bullseye ? 3 : 1
                scoreLeft += pts
                saveHighScoreIfBeaten(scoreLeft)
                triggerFlash(bullseye ? .amber : .green, ticks: 4)
                statusBanner = bullseye ? "TAM İSABET! +\(pts) puan (Seri x\(combo))" : "İsabet! +\(pts) puan"
                cursorSpeed = min(1.45, 0.62 + Double(scoreLeft) * 0.032)
                targetRadius = scoreLeft >= 12 ? 0 : 1
                spawnNewTarget()
            } else {
                combo = 0
                lives -= 1
                triggerFlash(.red, ticks: 5)
                if lives <= 0 {
                    finishGame("Oyun Bitti! Skor: \(scoreLeft)")
                } else {
                    statusBanner = "Iskaladın! Kalan can: \(lives)"
                }
            }

        case .tugOfWar:
            tugPos -= 0.72
            if tugPos <= 0.5 {
                tugPos = 0
                scoreLeft += 1
                finishGame("Turkuaz (Sol) Kazandı!")
            }
        }
    }

    func pressRight() {
        guard phase == .playing else { return }

        switch selectedGame {
        case .pongDuel:
            guard rightSwingCooldown == 0 else { return }
            rightSwingCooldown = 4
            rightPadFlash = 4
            if ballVel > 0 && ballPos >= 15.4 {
                let isPerfect = ballPos >= 17.75
                combo += 1
                rallySpeed = min(1.38, rallySpeed + (isPerfect ? 0.09 : 0.055))
                ballVel = -rallySpeed
                ballPos = min(ballPos, 18.5)
                if isPerfect {
                    triggerFlash(.magenta, ticks: 3)
                    statusBanner = "Sağ SMASH! (Kombo x\(combo))"
                } else {
                    statusBanner = "Sağ karşıladı! (Kombo x\(combo))"
                }
            }

        case .tugOfWar:
            tugPos += 0.72
            if tugPos >= 19.5 {
                tugPos = 20
                scoreRight += 1
                finishGame("Pembe (Sağ) Kazandı!")
            }

        case .pongSolo, .reflexHunter:
            pressLeftOrPrimary()
        }
    }

    // MARK: - Simulation Step

    private func stepFrame() {
        if leftSwingCooldown > 0 { leftSwingCooldown -= 1 }
        if rightSwingCooldown > 0 { rightSwingCooldown -= 1 }
        if leftPadFlash > 0 { leftPadFlash -= 1 }
        if rightPadFlash > 0 { rightPadFlash -= 1 }

        if case .gameOver = phase {
            stepGameOverAnimation()
            ble?.streamLiveSegments(stripBuffer, brightness: brightness)
            return
        }

        if flashTicks > 0 {
            flashTicks -= 1
            stripBuffer = Array(repeating: flashColor, count: segmentCount)
            ble?.streamLiveSegments(stripBuffer, brightness: brightness)
            return
        }

        switch selectedGame {
        case .pongSolo:
            stepPong(isDuel: false)
        case .pongDuel:
            stepPong(isDuel: true)
        case .reflexHunter:
            stepReflexHunter()
        case .tugOfWar:
            stepTugOfWar()
        }

        ble?.streamLiveSegments(stripBuffer, brightness: brightness)
    }

    private func stepPong(isDuel: Bool) {
        trail.insert(ballPos, at: 0)
        if trail.count > 5 { trail.removeLast() }

        ballPos += ballVel

        // Right boundary
        if ballPos >= Double(segmentCount - 1) {
            if isDuel {
                // Right player missed -> Left scores
                scoreLeft += 1
                combo = 0
                triggerFlash(.cyan, ticks: 6)
                if scoreLeft >= 5 {
                    finishGame("Oyuncu 1 (Sol) Kazandı! \(scoreLeft)-\(scoreRight)")
                    return
                } else {
                    statusBanner = "Sol sayı aldı! Skor \(scoreLeft) - \(scoreRight)"
                    resetPongServe(towardRight: false)
                }
            } else {
                // Solo wall auto-bounce
                ballPos = Double(segmentCount - 1)
                ballVel = -abs(ballVel)
                rightPadFlash = 4
            }
        }

        // Left boundary
        if ballPos < -0.35 {
            if isDuel {
                scoreRight += 1
                combo = 0
                triggerFlash(.magenta, ticks: 6)
                if scoreRight >= 5 {
                    finishGame("Oyuncu 2 (Sağ) Kazandı! \(scoreLeft)-\(scoreRight)")
                    return
                } else {
                    statusBanner = "Sağ sayı aldı! Skor \(scoreLeft) - \(scoreRight)"
                    resetPongServe(towardRight: true)
                }
            } else {
                triggerFlash(.red, ticks: 6)
                finishGame("Kaçırdın! Skor: \(scoreLeft) · Rekor: \(highScore)")
                return
            }
        }

        // Render 20 segments
        var frame = Array(repeating: HSVColor.off, count: segmentCount)

        // Left strike pad (LEDs 0..2)
        let leftPadVal: Double = leftPadFlash > 0 ? 100 : 28
        let leftPadColor = isDuel ? HSVColor.cyan : HSVColor.green
        for i in 0...2 { frame[i] = leftPadColor.withValue(leftPadVal) }

        // Right pad or bounce wall (LEDs 17..19)
        if isDuel {
            let rightPadVal: Double = rightPadFlash > 0 ? 100 : 28
            for i in 17...19 { frame[i] = HSVColor.magenta.withValue(rightPadVal) }
        } else {
            frame[19] = HSVColor.indigo.withValue(rightPadFlash > 0 ? 100 : 40)
        }

        // Ball color heats up with rally speed
        let speedNorm = max(0, min(1, (rallySpeed - 0.55) / 0.8))
        let ballHue = (190.0 - speedNorm * 190.0) // cyan -> yellow -> red
        let ballColor = HSVColor(hue: max(0, ballHue), saturation: 100, value: 100)

        // Render trail
        for (idx, tPos) in trail.enumerated() {
            let seg = max(0, min(segmentCount - 1, Int(tPos.rounded())))
            let fade = max(12.0, 68.0 - Double(idx) * 14.0)
            frame[seg] = ballColor.withValue(fade)
        }

        // Render bright ball core
        let head = max(0, min(segmentCount - 1, Int(ballPos.rounded())))
        frame[head] = HSVColor(hue: max(0, ballHue), saturation: 35, value: 100)

        stripBuffer = frame
    }

    private func resetPongServe(towardRight: Bool) {
        ballPos = 9.5
        rallySpeed = 0.56
        ballVel = towardRight ? rallySpeed : -rallySpeed
        trail = []
    }

    private func stepReflexHunter() {
        cursorPos += cursorDir * cursorSpeed
        if cursorPos >= Double(segmentCount - 1) {
            cursorPos = Double(segmentCount - 1)
            cursorDir = -1
        } else if cursorPos <= 0 {
            cursorPos = 0
            cursorDir = 1
        }

        var frame = Array(repeating: HSVColor.off, count: segmentCount)

        // Target zone
        for i in max(0, targetCenter - targetRadius)...min(segmentCount - 1, targetCenter + targetRadius) {
            frame[i] = (i == targetCenter) ? HSVColor.amber.withValue(90) : HSVColor.green.withValue(50)
        }

        // Cursor glow
        let curIdx = max(0, min(segmentCount - 1, Int(cursorPos.rounded())))
        if curIdx > 0 { frame[curIdx - 1] = HSVColor.lerp(frame[curIdx - 1], .cyan, t: 0.4) }
        if curIdx < segmentCount - 1 { frame[curIdx + 1] = HSVColor.lerp(frame[curIdx + 1], .cyan, t: 0.4) }
        frame[curIdx] = .pureWhite

        stripBuffer = frame
    }

    private func stepTugOfWar() {
        if tugBotEnabled {
            botTickCounter += 1
            if botTickCounter >= 3 {
                botTickCounter = 0
                tugPos += Double.random(in: 0.45...0.78)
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
                frame[i] = HSVColor.cyan.withValue(78)
            } else if i == split {
                frame[i] = .pureWhite
            } else {
                frame[i] = HSVColor.magenta.withValue(78)
            }
        }
        stripBuffer = frame
    }

    private func stepGameOverAnimation() {
        celebrationTick += 1
        let isVictory = (selectedGame == .pongDuel || selectedGame == .tugOfWar)
        if isVictory {
            stripBuffer = (0..<segmentCount).map { i in
                let hue = Double((i * 18 + celebrationTick * 14) % 360)
                return HSVColor(hue: hue, saturation: 100, value: 95)
            }
        } else {
            let pulse = (sin(Double(celebrationTick) * 0.4) + 1.0) * 0.5
            stripBuffer = Array(repeating: HSVColor.red.withValue(15 + pulse * 65), count: segmentCount)
        }
        if celebrationTick > 36 {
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

    private func triggerFlash(_ color: HSVColor, ticks: Int) {
        flashColor = color
        flashTicks = ticks
    }

    private func finishGame(_ message: String) {
        celebrationTick = 0
        statusBanner = message
        phase = .gameOver(message)
    }

    private func renderPreviewIdle() {
        var frame = Array(repeating: HSVColor.off, count: segmentCount)
        switch selectedGame {
        case .pongSolo:
            for i in 0...2 { frame[i] = .green }
            frame[10] = .cyan
            frame[19] = .indigo
        case .pongDuel:
            for i in 0...2 { frame[i] = .cyan }
            frame[10] = .pureWhite
            for i in 17...19 { frame[i] = .magenta }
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
