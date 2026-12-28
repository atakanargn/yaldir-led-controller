import SwiftUI

struct LiveFXView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var fx: LiveEffectsEngine
    @EnvironmentObject var lang: LanguageManager

    var body: some View {
        VStack(spacing: 0) {
            // Live 20-LED hardware mirror visualizer
            VStack(spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(L("Canlı 20-Bölge Fizik & Efekt Motoru", "Live 20-Zone Physics & FX Engine"))
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(.white)
                            if fx.isRunning {
                                Text(fx.measuredFPS > 0 ? "\(L("CANLI", "LIVE")) · \(fx.measuredFPS) FPS" : "BLE V-SYNC")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(Capsule().fill(Color.cyan))
                            }
                        }
                        Text(L("Gerçek zamanlı E5 03 BLE V-Sync akışı: Bounce fiziği, çarpışan parçacıklar, canlı şömine ve fazlası.", "Real-time E5 03 BLE V-Sync streaming: Bounce physics, particle collider, procedural fire, and more."))
                            .font(.system(size: 11.5))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    Spacer()

                    Button {
                        if fx.isRunning {
                            fx.stop()
                        } else {
                            fx.start()
                        }
                    } label: {
                        Label(fx.isRunning ? L("Durdur", "Stop") : L("Başlat", "Start"), systemImage: fx.isRunning ? "stop.fill" : "play.fill")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(fx.isRunning ? .white : .black)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(fx.isRunning ? Color.pink : Color.white))
                    }
                    .buttonStyle(.plain)
                }

                LiveStripBar(colors: fx.isRunning ? fx.frameBuffer : ble.liveStripPreview, height: 22)
            }
            .padding(.horizontal, 22)
            .padding(.top, 14)
            .padding(.bottom, 12)

            // Effects grid
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(LiveEffectKind.allCases) { effect in
                        let selected = (fx.selectedEffect == effect && fx.isRunning)
                        Button {
                            fx.start(effect)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: effect.icon)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(selected ? .cyan : .white.opacity(0.8))
                                    Spacer()
                                    if selected {
                                        Circle()
                                            .fill(Color.cyan)
                                            .frame(width: 7, height: 7)
                                            .shadow(color: .cyan, radius: 5)
                                    }
                                }

                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: effect.previewColors.map { $0.value == 0 ? Color.black.opacity(0.55) : $0.swiftUIColor },
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(height: 6)

                                Text(effect.title)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)

                                Text(effect.subtitle)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.white.opacity(0.55))
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(Color.white.opacity(selected ? 0.11 : 0.05))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .stroke(selected ? Color.cyan.opacity(0.75) : Color.white.opacity(0.08), lineWidth: selected ? 1.5 : 1)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 14)
            }

            Divider().overlay(Color.white.opacity(0.08))

            // Controls dock
            VStack(spacing: 11) {
                HStack(spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Label(L("Hız", "Speed"), systemImage: "gauge.with.needle.fill")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.75))
                            Spacer()
                            Text("%\(Int(fx.speed.rounded()))")
                                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        }
                        GradientSlider(
                            value: $fx.speed,
                            range: 10...100,
                            gradient: LinearGradient(colors: [.blue, .cyan, .mint], startPoint: .leading, endPoint: .trailing)
                        )
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Label(L("Parlaklık", "Brightness"), systemImage: "sun.max.fill")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.75))
                            Spacer()
                            Text("%\(Int(fx.brightness.rounded()))")
                                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        }
                        GradientSlider(
                            value: $fx.brightness,
                            range: 10...100,
                            gradient: LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                        )
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Label(L("İz Uzunluğu", "Trail Decay"), systemImage: "aqi.medium")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.75))
                            Spacer()
                            Text("%\(Int(((fx.trailDecay - 0.35) / 0.55) * 100))")
                                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        }
                        GradientSlider(
                            value: $fx.trailDecay,
                            range: 0.35...0.90,
                            gradient: LinearGradient(colors: [.purple.opacity(0.5), .pink], startPoint: .leading, endPoint: .trailing)
                        )
                    }
                }

                HStack(spacing: 14) {
                    // Palette selector
                    HStack(spacing: 6) {
                        Text(L("Tema:", "Theme:"))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.6))
                        ForEach(LivePaletteTheme.allCases) { theme in
                            let active = (fx.theme == theme)
                            Button {
                                fx.theme = theme
                                if fx.isRunning { fx.resetSimulation() }
                            } label: {
                                Text(theme.title)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(active ? .black : .white.opacity(0.75))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4.5)
                                    .background(Capsule().fill(active ? Color.white : Color.white.opacity(0.08)))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Spacer()

                    // Ball count selector
                    HStack(spacing: 6) {
                        Text(L("Top / Yoğunluk:", "Balls / Density:"))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.6))
                        ForEach(1...3, id: \.self) { n in
                            let active = (fx.ballCount == n)
                            Button {
                                fx.ballCount = n
                                fx.rebuildBallsIfNeeded()
                            } label: {
                                Text("\(n)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(active ? .black : .white.opacity(0.8))
                                    .frame(width: 24, height: 24)
                                    .background(Circle().fill(active ? Color.white : Color.white.opacity(0.09)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.03))
        }
    }
}

/// Ultra-lightweight single-pass GPU Canvas 20-LED strip visualizer (zero SwiftUI view diffing).
struct LiveStripBar: View {
    let colors: [HSVColor]
    var height: CGFloat = 20

    var body: some View {
        Canvas { ctx, size in
            let count = 20
            let spacing: CGFloat = 4
            let cellWidth = max(4, (size.width - spacing * CGFloat(count - 1)) / CGFloat(count))
            let corner = min(4.5, cellWidth * 0.35)

            for idx in 0..<count {
                let col = idx < colors.count ? colors[idx] : .off
                let x = CGFloat(idx) * (cellWidth + spacing)
                let rect = CGRect(x: x, y: 0, width: cellWidth, height: size.height)
                let pill = Path(roundedRect: rect, cornerRadius: corner, style: .continuous)

                if col.value <= 1 {
                    ctx.fill(pill, with: .color(Color.white.opacity(0.06)))
                } else {
                    let swiftColor = col.swiftUIColor
                    // Subtle soft halo drawn cheaply without offscreen shadow passes
                    let glowRect = rect.insetBy(dx: -2, dy: -2)
                    let glowPath = Path(roundedRect: glowRect, cornerRadius: corner + 2, style: .continuous)
                    ctx.fill(glowPath, with: .color(swiftColor.opacity(0.26)))
                    ctx.fill(pill, with: .color(swiftColor))
                }
            }
        }
        .frame(height: height)
        .padding(7)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.black.opacity(0.42))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Color.white.opacity(0.09), lineWidth: 1))
        )
    }
}
