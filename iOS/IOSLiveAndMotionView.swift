import SwiftUI

struct IOSLiveAndMotionView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var fx: LiveEffectsEngine
    @EnvironmentObject var motion: IOSMotionEngine
    @EnvironmentObject var lang: LanguageManager
    @State private var modeSegment = 0 // 0 = Bounce & Shaders, 1 = iPhone Gyro & Shake

    var body: some View {
        VStack(spacing: 12) {
            Picker("", selection: $modeSegment) {
                Text(L("Bounce & Efektler", "Bounce & Shaders")).tag(0)
                Text(L("Jiroskop & Salla", "Gyro & Shake")).tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.top, 6)

            if modeSegment == 0 {
                liveFXSection
            } else {
                gyroMotionSection
            }
        }
        .background(Color(red: 0.04, green: 0.048, blue: 0.068))
    }

    private var liveFXSection: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(L("Canlı 20-Bölge Motoru", "Live 20-Zone Engine"))
                                .font(.system(size: 15, weight: .bold))
                            if fx.isRunning && fx.measuredFPS > 0 {
                                Text("\(fx.measuredFPS) FPS")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(Capsule().fill(.cyan))
                            }
                        }
                        Text(L("BLE V-Sync ile sıfır kuyruklu fizik akışı", "Zero-backlog BLE V-Sync live physics"))
                            .font(.system(size: 11.5))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    Spacer()
                    Button {
                        IOSHaptics.medium()
                        if fx.isRunning { fx.stop() } else { fx.start() }
                    } label: {
                        Text(fx.isRunning ? L("Durdur", "Stop") : L("Başlat", "Start"))
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(fx.isRunning ? .white : .black)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(fx.isRunning ? Color.pink : Color.white))
                    }
                    .buttonStyle(.plain)
                }

                if fx.isRunning {
                    LiveStripView(frame: fx.frame, height: 26)
                } else {
                    LiveStripBar(colors: ble.liveStripPreview, height: 26)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(LiveEffectKind.allCases) { eff in
                        let selected = (fx.selectedEffect == eff && fx.isRunning)
                        Button {
                            IOSHaptics.medium()
                            fx.start(eff)
                        } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                HStack {
                                    Image(systemName: eff.icon)
                                        .foregroundStyle(selected ? .cyan : .white.opacity(0.8))
                                    Spacer()
                                    if selected {
                                        Circle().fill(.cyan).frame(width: 7, height: 7)
                                    }
                                }
                                Text(eff.title)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(eff.subtitle)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.white.opacity(0.55))
                                    .lineLimit(2)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(Color.white.opacity(selected ? 0.13 : 0.055))
                                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(selected ? Color.cyan : Color.white.opacity(0.08), lineWidth: selected ? 1.5 : 1))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Controls card
                VStack(spacing: 12) {
                    HStack {
                        Text(L("Hız", "Speed")).font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Text("%\(Int(fx.speed.rounded()))").font(.system(size: 12, design: .monospaced))
                    }
                    GradientSlider(value: $fx.speed, range: 10...100, gradient: LinearGradient(colors: [.blue, .cyan, .mint], startPoint: .leading, endPoint: .trailing))

                    HStack {
                        Text(L("Parlaklık", "Brightness")).font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Text("%\(Int(fx.brightness.rounded()))").font(.system(size: 12, design: .monospaced))
                    }
                    GradientSlider(value: $fx.brightness, range: 15...100, gradient: LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing))

                    // Themes
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(LivePaletteTheme.allCases) { th in
                                let active = (fx.theme == th)
                                Button {
                                    IOSHaptics.selection()
                                    fx.theme = th
                                    if fx.isRunning { fx.resetSimulation() }
                                } label: {
                                    Text(th.title)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(active ? .black : .white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Capsule().fill(active ? Color.white : Color.white.opacity(0.09)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Ball count
                    HStack {
                        Text(L("Top / Yoğunluk", "Balls / Density"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.75))
                        Spacer()
                        ForEach(1...3, id: \.self) { n in
                            Button {
                                IOSHaptics.selection()
                                fx.ballCount = n
                                fx.rebuildBallsIfNeeded()
                            } label: {
                                Text("\(n)")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundStyle(fx.ballCount == n ? .black : .white)
                                    .frame(width: 30, height: 30)
                                    .background(Circle().fill(fx.ballCount == n ? Color.white : Color.white.opacity(0.1)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Color.white.opacity(0.05)))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
    }

    private var gyroMotionSection: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Gyro Tilt Ball Card
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Label(L("Jiroskop Eğim Topu", "Gyro Tilt Ball"), systemImage: "gyroscope")
                                .font(.system(size: 15.5, weight: .bold))
                                .foregroundStyle(.white)
                            Text(L("iPhone'u sağa sola eğ, ışık topunu odandaki gerçek LED şeritte yuvarla!", "Tilt your iPhone left & right to roll a glowing ball across your physical LED strip!"))
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        Spacer()
                    }

                    LiveStripView(frame: motion.frame, height: 34)

                    // Tilt indicator bar
                    GeometryReader { geo in
                        let mid = geo.size.width / 2
                        let x = mid + CGFloat(motion.tiltAngleNormalized) * (mid - 14)
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.08)).frame(height: 8)
                            Circle().fill(Color.cyan).frame(width: 16, height: 16).offset(x: max(0, min(geo.size.width - 16, x - 8)))
                        }
                    }
                    .frame(height: 16)

                    HStack {
                        Toggle(L("Hedef Yakalama Oyunu", "Target Catch Game"), isOn: $motion.tiltTargetGameEnabled)
                            .font(.system(size: 13, weight: .semibold))
                        if motion.tiltTargetGameEnabled {
                            Text("\(L("Skor", "Score")): \(motion.tiltScore)")
                                .font(.system(size: 13, weight: .black, design: .monospaced))
                                .foregroundStyle(.yellow)
                        }
                    }

                    Button {
                        if motion.isTiltRunning {
                            motion.stopTilt()
                        } else {
                            motion.startTilt()
                        }
                    } label: {
                        Label(
                            motion.isTiltRunning ? L("Eğim Kontrolünü Durdur", "Stop Gyro Control") : L("Jiroskop Topunu Başlat", "Start Gyro Ball"),
                            systemImage: motion.isTiltRunning ? "stop.fill" : "play.fill"
                        )
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(motion.isTiltRunning ? .white : .black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(motion.isTiltRunning ? Color.pink : Color.cyan))
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.055)))

                // Shake-to-Trigger Card
                VStack(alignment: .leading, spacing: 12) {
                    Toggle(isOn: $motion.shakeEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label(L("Salla-Değiştir", "Shake Trigger"), systemImage: "iphone.gen3.radiowaves.left.and.right")
                                .font(.system(size: 15, weight: .bold))
                            Text(L("Telefonu sallayınca anında renk değiştir veya Bounce aç/kapat.", "Shake your iPhone to pop a random color or toggle Bounce mode."))
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.58))
                        }
                    }

                    Picker("", selection: $motion.shakeAction) {
                        ForEach(IOSMotionEngine.ShakeAction.allCases) { act in
                            Text(act.title).tag(act)
                        }
                    }
                    .pickerStyle(.segmented)

                    if !motion.lastShakeFeedback.isEmpty {
                        Text(motion.lastShakeFeedback)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.cyan)
                    }
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.055)))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
    }
}
