import SwiftUI
import AppKit

struct GamesView: View {
    @EnvironmentObject var games: LEDGameEngine
    @EnvironmentObject var lang: LanguageManager
    @State private var keyMonitor: Any?

    var body: some View {
        VStack(spacing: 16) {
            // Game selector cards (5 games)
            HStack(spacing: 8) {
                ForEach(LEDGameKind.allCases) { kind in
                    let active = (games.selectedGame == kind)
                    Button {
                        games.selectGame(kind)
                    } label: {
                        VStack(spacing: 5) {
                            Image(systemName: kind.icon)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(active ? .black : .white.opacity(0.8))
                            Text(kind.title)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(active ? .black : .white.opacity(0.9))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(active ? Color.white : Color.white.opacity(0.06))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .stroke(Color.white.opacity(active ? 0 : 0.09), lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Arcade Arena Stage
            VStack(spacing: 16) {
                HStack(spacing: 14) {
                    if games.selectedGame == .pongDuel || games.selectedGame == .tugOfWar {
                        scorePill(title: L("SOL (A)", "LEFT (A)"), value: "\(games.scoreLeft)", color: .cyan)
                        Spacer()
                        if games.selectedGame == .tugOfWar {
                            Toggle(L("Bot Rakip", "Bot Opponent"), isOn: $games.tugBotEnabled)
                                .toggleStyle(.switch)
                                .controlSize(.small)
                                .font(.system(size: 11.5, weight: .medium))
                        } else {
                            scorePill(title: L("KOMBO", "COMBO"), value: "x\(games.combo)", color: .orange)
                        }
                        Spacer()
                        scorePill(title: L("SAĞ (L)", "RIGHT (L)"), value: "\(games.scoreRight)", color: .pink)
                    } else {
                        scorePill(title: games.selectedGame == .colorMemory ? L("SEVİYE", "LEVEL") : L("SKOR", "SCORE"), value: "\(games.scoreLeft)", color: .cyan)
                        scorePill(title: L("REKOR", "BEST"), value: "\(games.highScore)", color: .yellow)
                        if games.selectedGame == .reflexHunter {
                            scorePill(title: L("CAN", "LIVES"), value: String(repeating: "●", count: max(0, games.lives)), color: .pink)
                        } else if games.selectedGame == .pongSolo {
                            scorePill(title: L("KOMBO", "COMBO"), value: "x\(games.combo)", color: .green)
                        }
                        Spacer()
                    }

                    if games.phase == .playing && games.measuredFPS > 0 {
                        Text("BLE V-SYNC · \(games.measuredFPS) FPS")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(Color.cyan))
                    }
                }

                VStack(spacing: 8) {
                    LiveStripBar(colors: games.stripBuffer, height: 42)

                    HStack {
                        Text(leftZoneCaption)
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.cyan.opacity(0.85))
                        Spacer()
                        Text(games.statusBanner)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer()
                        Text(rightZoneCaption)
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.pink.opacity(0.85))
                    }
                }

                // Tactile controls per game type
                if games.selectedGame == .colorMemory {
                    HStack(spacing: 12) {
                        let padNames = [
                            L("1 · Kırmızı", "1 · Red"),
                            L("2 · Yeşil", "2 · Green"),
                            L("3 · Mavi", "3 · Blue"),
                            L("4 · Sarı", "4 · Yellow")
                        ]
                        ForEach(0..<4, id: \.self) { idx in
                            let col = LEDGameEngine.memoryZoneColors[idx]
                            let lit = (games.memoryActivePad == idx)
                            Button {
                                games.pressMemoryPad(idx)
                            } label: {
                                Text(padNames[idx])
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(idx == 3 ? .black : .white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(col.swiftUIColor.opacity(lit ? 1.0 : 0.45))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .stroke(.white, lineWidth: lit ? 2.5 : 0.8)
                                                    .opacity(lit ? 1 : 0.3)
                                            )
                                    )
                                    .shadow(color: lit ? col.vividSwiftUIColor.opacity(0.85) : .clear, radius: 12)
                            }
                            .buttonStyle(.plain)
                            .disabled(games.phase == .playing && games.memoryShowingSequence)
                        }
                    }
                } else if games.selectedGame == .pongDuel || (games.selectedGame == .tugOfWar && !games.tugBotEnabled) {
                    HStack(spacing: 14) {
                        Button {
                            games.pressLeftOrPrimary()
                        } label: {
                            HStack(spacing: 8) {
                                Text("A")
                                    .font(.system(size: 13, weight: .black, design: .monospaced))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.28)))
                                Text(games.selectedGame == .tugOfWar ? L("SOL ÇEK", "PULL LEFT") : L("SOL VUR", "HIT LEFT"))
                                    .font(.system(size: 13.5, weight: .bold))
                            }
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.cyan))
                        }
                        .buttonStyle(.plain)

                        Button {
                            games.pressRight()
                        } label: {
                            HStack(spacing: 8) {
                                Text(games.selectedGame == .tugOfWar ? L("SAĞ ÇEK", "PULL RIGHT") : L("SAĞ VUR", "HIT RIGHT"))
                                    .font(.system(size: 13.5, weight: .bold))
                                Text("L")
                                    .font(.system(size: 13, weight: .black, design: .monospaced))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.28)))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.pink))
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    Button {
                        games.pressLeftOrPrimary()
                    } label: {
                        HStack(spacing: 10) {
                            Text("SPACE")
                                .font(.system(size: 12, weight: .black, design: .monospaced))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.2)))
                            Text(primaryActionLabel)
                                .font(.system(size: 14, weight: .bold))
                        }
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(games.phase == .playing ? Color.cyan : Color.white)
                        )
                    }
                    .buttonStyle(.plain)
                }

                // Bottom start/stop & brightness bar
                HStack(spacing: 16) {
                    Button {
                        if games.phase == .playing { games.stopGame() } else { games.startGame() }
                    } label: {
                        Label(
                            games.phase == .playing ? L("Oyunu Bitir", "Stop Game") : L("Yeni Oyun Başlat", "Start New Game"),
                            systemImage: games.phase == .playing ? "stop.circle.fill" : "play.circle.fill"
                        )
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.white.opacity(0.11)))
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    HStack(spacing: 10) {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.65))
                        GradientSlider(
                            value: $games.brightness,
                            range: 20...100,
                            gradient: LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                        )
                        .frame(width: 140)
                        Text("%\(Int(games.brightness.rounded()))")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .frame(width: 38, alignment: .trailing)
                    }
                }
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white.opacity(0.045))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.09), lineWidth: 1))
            )

            HStack(spacing: 10) {
                Image(systemName: "keyboard.fill")
                    .foregroundStyle(.cyan)
                Text(L(
                    "Klavye: SPACE / A (Sol), L / Sağ Ok (2P), 1-2-3-4 (Simon Hafıza) · BLE V-Sync ile odandaki gerçek LED şeritte oynanır.",
                    "Keys: SPACE / A (Left), L / Right Arrow (2P), 1-2-3-4 (Color Memory) · Plays live on your physical LED strip via BLE V-Sync."
                ))
                .font(.system(size: 11.5))
                .foregroundStyle(.white.opacity(0.62))
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 11).fill(Color.white.opacity(0.04)))

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
        .onAppear { installKeyMonitor() }
        .onDisappear { removeKeyMonitor() }
    }

    private var primaryActionLabel: String {
        if games.phase != .playing { return L("BAŞLAT", "START") }
        switch games.selectedGame {
        case .pongSolo: return L("VUR!", "HIT!")
        case .reflexHunter: return L("YAKALA!", "CATCH!")
        case .tugOfWar: return L("ÇEK!", "PULL!")
        case .pongDuel: return L("SOL VUR", "HIT LEFT")
        case .colorMemory: return L("BAŞLAT", "START")
        }
    }

    private var leftZoneCaption: String {
        switch games.selectedGame {
        case .pongSolo: return L("VURUŞ ALANI (1-4)", "STRIKE ZONE (1-4)")
        case .pongDuel: return L("OYUNCU 1 (A)", "PLAYER 1 (A)")
        case .reflexHunter: return "LED 1"
        case .tugOfWar: return L("SOL TAKIM (A)", "LEFT TEAM (A)")
        case .colorMemory: return L("BÖLGE 1-2", "ZONES 1-2")
        }
    }

    private var rightZoneCaption: String {
        switch games.selectedGame {
        case .pongSolo: return L("DUVAR", "WALL")
        case .pongDuel: return L("OYUNCU 2 (L)", "PLAYER 2 (L)")
        case .reflexHunter: return "LED 20"
        case .tugOfWar: return games.tugBotEnabled ? "BOT" : L("SAĞ TAKIM (L)", "RIGHT TEAM (L)")
        case .colorMemory: return L("BÖLGE 3-4", "ZONES 3-4")
        }
    }

    private func scorePill(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.5))
            Text(value)
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.black.opacity(0.32))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(color.opacity(0.28), lineWidth: 1))
        )
    }

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if NSApp.keyWindow?.firstResponder is NSTextView {
                return event
            }
            let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""
            if games.selectedGame == .colorMemory {
                if let digit = Int(chars), (1...4).contains(digit) {
                    Task { @MainActor in games.pressMemoryPad(digit - 1) }
                    return nil
                }
                if event.keyCode == 49 && games.phase != .playing {
                    Task { @MainActor in games.startGame() }
                    return nil
                }
                return event
            }
            if event.keyCode == 49 || chars == "a" || event.keyCode == 123 {
                Task { @MainActor in games.pressLeftOrPrimary() }
                return nil
            } else if chars == "l" || event.keyCode == 124 {
                Task { @MainActor in games.pressRight() }
                return nil
            }
            return event
        }
    }

    private func removeKeyMonitor() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }
}
