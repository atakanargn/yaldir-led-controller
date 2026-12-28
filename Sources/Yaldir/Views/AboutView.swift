import SwiftUI

struct AboutView: View {
    @EnvironmentObject var lang: LanguageManager
    @Environment(\.dismiss) private var dismiss

    static let repoURL = URL(string: "https://github.com/atakanargn/yaldir-led-controller")!
    static let versionString = "1.0.0"

    var showCloseButton: Bool = false

    var body: some View {
        VStack(spacing: 18) {
            if showCloseButton {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                }
            }

            YaldirEmblem(isLit: true, size: 78)

            VStack(spacing: 5) {
                Text("Yaldır")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text("yaldir-led-controller · v\(Self.versionString)")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.22, green: 0.90, blue: 0.96))
            }

            Text(L(
                "Zengge E5 adreslenebilir Bluetooth RGB LED şeritleri için ultra hafif, doğrudan CoreBluetooth tabanlı macOS ve iOS kontrol stüdyosu, canlı fizik motoru ve 1D LED oyun merkezi.",
                "Ultra-lightweight native macOS & iOS studio, BLE V-Sync physics engine, and 1D LED arcade built directly on CoreBluetooth for Zengge E5 addressable RGB LED strips."
            ))
            .font(.system(size: 12.5))
            .foregroundStyle(.white.opacity(0.72))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)

            // Tech spec pills
            VStack(spacing: 8) {
                infoRow(L("Geliştirici", "Developer"), "Atakan Argın")
                infoRow(L("Protokol", "Protocol"), "Zengge BLE v7 · E5 / E0 / E1 / EA 81")
                infoRow(L("Lisans", "License"), "MIT License")
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Color.white.opacity(0.055))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
            )

            // Clickable GitHub Repository button
            Link(destination: Self.repoURL) {
                HStack(spacing: 9) {
                    Image(systemName: "link")
                        .font(.system(size: 13, weight: .bold))
                    Text("github.com/atakanargn/yaldir-led-controller")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 4)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 11.5, weight: .bold))
                }
                .foregroundStyle(.black)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.24, green: 0.94, blue: 0.98), Color(red: 0.95, green: 0.78, blue: 0.42)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                )
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)
        }
        .padding(22)
        .background(Color(red: 0.045, green: 0.052, blue: 0.072))
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
            Spacer()
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.9))
        }
    }
}
