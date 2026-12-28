import SwiftUI

struct MusicView: View {
    @EnvironmentObject var ble: BLEManager

    var body: some View {
        VStack(spacing: 18) {
            // Hero toggle banner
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
                        .frame(width: 54, height: 54)
                        .shadow(color: ble.isMusicActive ? .pink.opacity(0.55) : .clear, radius: 14)

                    Image(systemName: ble.isMusicActive ? "waveform.circle.fill" : "mic.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("Dahili Mikrofon Senkronu (E1 05)")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                    Text(ble.isMusicActive ? "LED kontrolcünün dahili mikrofonu ses ritmine tepki veriyor." : "Müzik ve ortam sesine göre anlık ritim efektlerini başlat.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.6))
                }

                Spacer()

                Button {
                    ble.applyMusicMode(enabled: !ble.isMusicActive)
                } label: {
                    Text(ble.isMusicActive ? "Durdur" : "Başlat")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(ble.isMusicActive ? .white : .black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(
                            Capsule()
                                .fill(ble.isMusicActive ? Color.pink : Color.white)
                        )
                        .shadow(color: (ble.isMusicActive ? Color.pink : Color.white).opacity(0.35), radius: 10)
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.055))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.09), lineWidth: 1))
            )

            // Sensitivity & Brightness Sliders
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("Mikrofon Hassasiyeti", systemImage: "dial.medium.fill")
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
                                if ble.isMusicActive {
                                    ble.applyMusicMode(enabled: true, throttled: true)
                                }
                            }
                        ),
                        range: 1...100,
                        gradient: LinearGradient(colors: [.purple, .pink, .orange], startPoint: .leading, endPoint: .trailing)
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("Parlaklık", systemImage: "sun.max.fill")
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
                                if ble.isMusicActive {
                                    ble.applyMusicMode(enabled: true, throttled: true)
                                }
                            }
                        ),
                        range: 10...100,
                        gradient: LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                    )
                }
            }

            // Music rhythm mode grid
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
                                Text(mode.name)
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
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
    }
}
