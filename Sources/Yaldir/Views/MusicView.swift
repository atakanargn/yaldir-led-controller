import SwiftUI

struct MusicView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var macAudio: MacAudioReactiveEngine
    @EnvironmentObject var lang: LanguageManager
    @State private var sourceTab: Int = 0 // 0 = Mac Desktop Mic VU, 1 = Controller Hardware Mic (E1 05)

    var body: some View {
        VStack(spacing: 16) {
            // Audio source picker: Mac Studio Mic vs Controller Built-in Mic
            HStack(spacing: 6) {
                sourcePill(
                    title: L("Mac Mikrofonu (Canlı VU · E5 03)", "Mac Microphone (Live VU · E5 03)"),
                    icon: "desktopcomputer",
                    idx: 0
                )
                sourcePill(
                    title: L("Kontrolcü Mikrofonu (Donanım · E1 05)", "Controller Mic (Hardware · E1 05)"),
                    icon: "wave.3.right",
                    idx: 1
                )
            }
            .padding(4)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.05)))

            if sourceTab == 0 {
                macMicSection
            } else {
                hardwareMicSection
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }

    private func sourcePill(title: String, icon: String, idx: Int) -> some View {
        let active = (sourceTab == idx)
        return Button {
            withAnimation(.easeOut(duration: 0.16)) { sourceTab = idx }
        } label: {
            Label(title, systemImage: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(active ? .black : .white.opacity(0.75))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(active ? Color.white : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private var macMicSection: some View {
        VStack(spacing: 16) {
            // Hero bar
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: macAudio.isRunning ? [.cyan, .purple, .pink] : [Color.white.opacity(0.1), Color.white.opacity(0.05)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 52, height: 52)
                        .shadow(color: macAudio.isRunning ? .cyan.opacity(0.5) : .clear, radius: 12)

                    Image(systemName: macAudio.isRunning ? "waveform.circle.fill" : "mic.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(L("Mac Mikrofon Canlı Ses Görselleştirici", "Mac Microphone Live Visualizer"))
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundStyle(.white)
                    Text(L("Bilgisayarındaki ses ve müziği gerçek zamanlı 20-bölge VU metre ve bas dalgasına çevirir.", "Drives 20-zone VU meters and bass pulses directly from your Mac's microphone over BLE V-Sync."))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.58))
                }

                Spacer()

                Button {
                    if macAudio.isRunning { macAudio.stop() } else { macAudio.start() }
                } label: {
                    Text(macAudio.isRunning ? L("Durdur", "Stop") : L("Başlat", "Start"))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(macAudio.isRunning ? .white : .black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(macAudio.isRunning ? Color.pink : Color.white))
                }
                .buttonStyle(.plain)
            }
            .padding(15)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Color.white.opacity(0.055))
                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Color.white.opacity(0.09), lineWidth: 1))
            )

            if let err = macAudio.permissionError {
                Text(err)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            LiveStripBar(colors: macAudio.stripBuffer, height: 28)

            // Style cards
            HStack(spacing: 10) {
                ForEach(MacAudioVisualizerStyle.allCases) { st in
                    let selected = (macAudio.style == st)
                    Button {
                        macAudio.style = st
                        if !macAudio.isRunning { macAudio.start() }
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: st.icon)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(selected ? .black : .cyan)
                            Text(st.title)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(selected ? .black : .white)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(selected ? Color.white : Color.white.opacity(0.055))
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(selected ? 0 : 0.08), lineWidth: 1))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Sliders
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label(L("Kazanç / Hassasiyet", "Gain / Sensitivity"), systemImage: "dial.medium.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                        Spacer()
                        Text("%\(Int(macAudio.sensitivity.rounded()))")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                    GradientSlider(
                        value: $macAudio.sensitivity,
                        range: 10...100,
                        gradient: LinearGradient(colors: [.cyan, .purple, .pink], startPoint: .leading, endPoint: .trailing)
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label(L("Parlaklık", "Brightness"), systemImage: "sun.max.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                        Spacer()
                        Text("%\(Int(macAudio.brightness.rounded()))")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                    GradientSlider(
                        value: $macAudio.brightness,
                        range: 15...100,
                        gradient: LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                    )
                }
            }

            Spacer(minLength: 0)
        }
    }

    private var hardwareMicSection: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: ble.isMusicActive ? [.pink, .purple, .cyan] : [Color.white.opacity(0.1), Color.white.opacity(0.05)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 52, height: 52)
                        .shadow(color: ble.isMusicActive ? .pink.opacity(0.55) : .clear, radius: 14)

                    Image(systemName: ble.isMusicActive ? "waveform.circle.fill" : "mic.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(L("Dahili Kontrolcü Mikrofonu (E1 05)", "Built-in Controller Mic (E1 05)"))
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundStyle(.white)
                    Text(ble.isMusicActive
                         ? L("Kontrolcü üzerindeki donanım mikrofonu sıfır gecikmeyle sese tepki veriyor.", "Hardware mic on the LED controller is reacting directly with zero BLE latency.")
                         : L("LED kontrolcü kutusundaki dahili mikrofonla 12 donanım ritim modunu çalıştır.", "Run 12 native controller microphone rhythm modes directly on the LED chip."))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.58))
                }

                Spacer()

                Button {
                    ble.applyMusicMode(enabled: !ble.isMusicActive)
                } label: {
                    Text(ble.isMusicActive ? L("Durdur", "Stop") : L("Başlat", "Start"))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(ble.isMusicActive ? .white : .black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(ble.isMusicActive ? Color.pink : Color.white))
                }
                .buttonStyle(.plain)
            }
            .padding(15)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Color.white.opacity(0.055))
                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Color.white.opacity(0.09), lineWidth: 1))
            )

            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label(L("Mikrofon Hassasiyeti", "Mic Sensitivity"), systemImage: "dial.medium.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                        Spacer()
                        Text("%\(Int(ble.musicSensitivity.rounded()))")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                    GradientSlider(
                        value: Binding(
                            get: { ble.musicSensitivity },
                            set: { val in
                                ble.musicSensitivity = val
                                if ble.isMusicActive { ble.applyMusicMode(enabled: true, throttled: true) }
                            }
                        ),
                        range: 1...100,
                        gradient: LinearGradient(colors: [.purple, .pink, .orange], startPoint: .leading, endPoint: .trailing)
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label(L("Parlaklık", "Brightness"), systemImage: "sun.max.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                        Spacer()
                        Text("%\(Int(ble.musicBrightness.rounded()))")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                    GradientSlider(
                        value: Binding(
                            get: { ble.musicBrightness },
                            set: { val in
                                ble.musicBrightness = val
                                if ble.isMusicActive { ble.applyMusicMode(enabled: true, throttled: true) }
                            }
                        ),
                        range: 10...100,
                        gradient: LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                    )
                }
            }

            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(HardwareMusicMode.all) { mode in
                        let selected = (ble.musicMode == mode.id && ble.isMusicActive)
                        Button {
                            ble.musicMode = mode.id
                            ble.applyMusicMode(enabled: true)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: mode.icon)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(selected ? .pink : .white.opacity(0.7))
                                    .frame(width: 24)
                                Text(LLabel(mode.name))
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.white.opacity(selected ? 0.12 : 0.05))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(selected ? Color.pink.opacity(0.75) : Color.white.opacity(0.08), lineWidth: selected ? 1.5 : 1)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
