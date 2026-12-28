import SwiftUI
import AppKit

struct GamesView: View {
    @EnvironmentObject var games: LEDGameEngine
    @State private var keyMonitor: Any?

    var body: some View {
        VStack(spacing: 16) {
            // Game selector cards
            HStack(spacing: 10) {
                ForEach(LEDGameKind.allCases) { kind in
                    let active = (games.selectedGame == kind)
                    Button {
                        games.selectGame(kind)
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: kind.icon)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(active ? .black : .white.opacity(0.8))
                            Text(kind.rawValue)
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(active ? .black : .white.opacity(0.9))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(active ? Color.white : Color.white.opacity(0.06))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(Color.white.opacity(active ? 0 : 0.09), lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Arcade Arena Stage (mirrors the real 20-segment LED strip live!)
            VStack(spacing: 16) {
                // Scoreboard row
                HStack(spacing: 16) {
                    if games.selectedGame == .pongDuel || games.selectedGame == .tugOfWar {
                        scorePill(title: "SOL (A)", value: "\(games.scoreLeft)", color: .cyan)
                        Spacer()
                        if games.selectedGame == .tugOfWar {
                            Toggle("Bot Rakip", isOn: $games.tugBotEnabled)
                                .toggleStyle(.switch)
                                .controlSize(.small)
                                .font(.system(size: 11.5, weight: .medium))
                        } else {
                            scorePill(title: "KOMBO", value: "x\(games.combo)", color: .orange)
                        }
                        Spacer()
                        scorePill(title: "SAĞ (L)", value: "\(games.scoreRight)", color: .pink)
                    } else {
                        scorePill(title: "SKOR", value: "\(games.scoreLeft)", color: .cyan)
                        scorePill(title: "REKOR", value: "\(games.highScore)", color: .yellow)
                        if games.selectedGame == .reflexHunter {
                            scorePill(title: "CAN", value: String(repeating: "●", count: max(0, games.lives)), color: .pink)
                        } else {
                            scorePill(title: "KOMBO", value: "x\(games.combo)", color: .green)
                        }
                        Spacer()
                        if games.phase == .playing && games.measuredFPS > 0 {
                            Text("BLE V-SYNC · \(games.measuredFPS) FPS")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(Color.cyan))
                        }
                    }
                }

                // Giant live LED strip arena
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

                // Tactile arcade action buttons + keyboard hints
                HStack(spacing: 14) {
                    if games.selectedGame == .pongDuel || (games.selectedGame == .tugOfWar && !games.tugBotEnabled) {
                        Button {
                            games.pressLeftOrPrimary()
                        } label: {
                            HStack(spacing: 8) {
                                Text("A")
                                    .font(.system(size: 13, weight: .black, design: .monospaced))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.28)))
                                Text(games.selectedGame == .tugOfWar ? "SOL ÇEK" : "SOL VUR")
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
                                Text(games.selectedGame == .tugOfWar ? "SAĞ ÇEK" : "SAĞ VUR")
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
                }

                // Bottom start/stop & brightness bar
                HStack(spacing: 16) {
                    Button {
                        if games.phase == .playing {
                            games.stopGame()
                        } else {
                            games.startGame()
                        }
                    } label: {
                        Label(
                            games.phase == .playing ? "Oyunu Bitir" : "Yeni Oyun Başlat",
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

            // Tip card
            HStack(spacing: 10) {
                Image(systemName: "keyboard.fill")
                    .foregroundStyle(.cyan)
                Text("Klavye Kısayolları: SPACE veya A (Sol / Vuruş) · L veya Sağ Ok (2. Oyuncu) · Oyun doğrudan odandaki gerçek LED şeritte canlı oynanır.")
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
        if games.phase != .playing { return "BAŞLAT" }
        switch games.selectedGame {
        case .pongSolo: return "VUR!"
        case .reflexHunter: return "YAKALA!"
        case .tugOfWar: return "ÇEK!"
        case .pongDuel: return "SOL VUR"
        }
    }

    private var leftZoneCaption: String {
        switch games.selectedGame {
        case .pongSolo: return "VURUŞ ALANI (1-4)"
        case .pongDuel: return "OYUNCU 1 (A)"
        case .reflexHunter: return "LED 1"
        case .tugOfWar: return "SOL TAKIM (A)"
        }
    }

    private var rightZoneCaption: String {
        switch games.selectedGame {
        case .pongSolo: return "DUVAR"
        case .pongDuel: return "OYUNCU 2 (L)"
        case .reflexHunter: return "LED 20"
        case .tugOfWar: return games.tugBotEnabled ? "BOT" : "SAĞ TAKIM (L)"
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
            // Ignore when typing in a text field
            if NSApp.keyWindow?.firstResponder is NSTextView {
                return event
            }
            let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""
            if event.keyCode == 49 || chars == "a" || event.keyCode == 123 { // Space, A, Left Arrow
                Task { @MainActor in
                    games.pressLeftOrPrimary()
                }
                return nil
            } else if chars == "l" || event.keyCode == 124 { // L, Right Arrow
                Task { @MainActor in
                    games.pressRight()
                }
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
