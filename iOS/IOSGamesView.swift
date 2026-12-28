import SwiftUI

struct IOSGamesView: View {
    @EnvironmentObject var games: LEDGameEngine
    @EnvironmentObject var lang: LanguageManager

    var body: some View {
        VStack(spacing: 14) {
            // Game selector horizontal pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(LEDGameKind.allCases) { kind in
                        let active = (games.selectedGame == kind)
                        Button {
                            IOSHaptics.selection()
                            games.selectGame(kind)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: kind.icon)
                                    .font(.system(size: 13, weight: .semibold))
                                Text(kind.title)
                                    .font(.system(size: 12.5, weight: .bold))
                            }
                            .foregroundStyle(active ? .black : .white.opacity(0.85))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(active ? Color.white : Color.white.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }

            // Scoreboard
            HStack(spacing: 10) {
                if games.selectedGame == .pongDuel || games.selectedGame == .tugOfWar {
                    scoreChip(L("SOL", "LEFT"), "\(games.scoreLeft)", .cyan)
                    if games.selectedGame == .tugOfWar {
                        Toggle("Bot", isOn: $games.tugBotEnabled)
                            .labelsHidden()
                        Text(games.tugBotEnabled ? "vs Bot" : "2P")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white.opacity(0.75))
                    } else {
                        scoreChip(L("KOMBO", "COMBO"), "x\(games.combo)", .orange)
                    }
                    Spacer()
                    scoreChip(L("SAĞ", "RIGHT"), "\(games.scoreRight)", .pink)
                } else {
                    scoreChip(games.selectedGame == .colorMemory ? L("SEVİYE", "LVL") : L("SKOR", "SCORE"), "\(games.scoreLeft)", .cyan)
                    scoreChip(L("REKOR", "BEST"), "\(games.highScore)", .yellow)
                    if games.selectedGame == .reflexHunter {
                        scoreChip(L("CAN", "LIVES"), String(repeating: "●", count: max(0, games.lives)), .pink)
                    }
                    Spacer()
                }
            }
            .padding(.horizontal, 16)

            // Live LED strip mirror
            VStack(spacing: 8) {
                LiveStripBar(colors: games.stripBuffer, height: 38)
                Text(games.statusBanner)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .padding(.horizontal, 16)

            // Giant Thumb-Friendly Arcade Controls
            Group {
                if games.selectedGame == .colorMemory {
                    let labels = [L("Kırmızı", "Red"), L("Yeşil", "Green"), L("Mavi", "Blue"), L("Sarı", "Yellow")]
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(0..<4, id: \.self) { idx in
                            let col = LEDGameEngine.memoryZoneColors[idx]
                            let lit = (games.memoryActivePad == idx)
                            Button {
                                IOSHaptics.medium()
                                games.pressMemoryPad(idx)
                            } label: {
                                Text(labels[idx])
                                    .font(.system(size: 17, weight: .black))
                                    .foregroundStyle(idx == 3 ? .black : .white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 88)
                                    .background(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .fill(col.swiftUIColor.opacity(lit ? 1.0 : 0.48))
                                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(.white, lineWidth: lit ? 3 : 1).opacity(lit ? 1 : 0.25))
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(games.phase == .playing && games.memoryShowingSequence)
                        }
                    }
                } else if games.selectedGame == .pongDuel || (games.selectedGame == .tugOfWar && !games.tugBotEnabled) {
                    // 2-Player split-thumb arcade pads!
                    HStack(spacing: 12) {
                        Button {
                            IOSHaptics.medium()
                            games.pressLeftOrPrimary()
                        } label: {
                            VStack(spacing: 6) {
                                Text(L("OYUNCU 1", "PLAYER 1"))
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                Text(games.selectedGame == .tugOfWar ? L("ÇEK!", "PULL!") : L("VUR!", "HIT!"))
                                    .font(.system(size: 24, weight: .black))
                            }
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 160)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.cyan))
                        }
                        .buttonStyle(.plain)

                        Button {
                            IOSHaptics.medium()
                            games.pressRight()
                        } label: {
                            VStack(spacing: 6) {
                                Text(L("OYUNCU 2", "PLAYER 2"))
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                Text(games.selectedGame == .tugOfWar ? L("ÇEK!", "PULL!") : L("VUR!", "HIT!"))
                                    .font(.system(size: 24, weight: .black))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 160)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.pink))
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    Button {
                        IOSHaptics.medium()
                        games.pressLeftOrPrimary()
                    } label: {
                        Text(primaryTitle)
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 155)
                            .background(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .fill(games.phase == .playing ? Color.cyan : Color.white)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)

            // Start / Stop button
            Button {
                IOSHaptics.light()
                if games.phase == .playing { games.stopGame() } else { games.startGame() }
            } label: {
                Label(
                    games.phase == .playing ? L("Oyunu Bitir", "Stop Game") : L("Yeni Oyun Başlat", "Start New Game"),
                    systemImage: games.phase == .playing ? "stop.circle.fill" : "play.circle.fill"
                )
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(Capsule().fill(Color.white.opacity(0.11)))
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)
        }
        .background(Color(red: 0.04, green: 0.048, blue: 0.068))
    }

    private var primaryTitle: String {
        if games.phase != .playing { return L("BAŞLAT", "START") }
        switch games.selectedGame {
        case .pongSolo: return L("VUR!", "HIT!")
        case .reflexHunter: return L("YAKALA!", "CATCH!")
        case .tugOfWar: return L("ÇEK!", "PULL!")
        default: return L("BAŞLAT", "START")
        }
    }

    private func scoreChip(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.system(size: 9.5, weight: .bold, design: .monospaced)).foregroundStyle(.white.opacity(0.5))
            Text(value).font(.system(size: 18, weight: .black, design: .rounded)).foregroundStyle(color)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))
    }
}
