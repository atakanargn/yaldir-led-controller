import SwiftUI
import AppKit

struct SmartModesView: View {
    @EnvironmentObject var smart: SmartModesEngine
    @EnvironmentObject var apiServer: LocalAPIServer
    @EnvironmentObject var lang: LanguageManager

    private let morsePalette: [HSVColor] = [.cyan, .red, .amber, .green, .magenta, .pureWhite]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Live strip preview + readout banner
                VStack(spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text(L("Akıllı Mac & Ortam Modları", "Smart Mac & Ambient Modes"))
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundStyle(.white)
                                if smart.isRunning && !smart.liveReadout.isEmpty {
                                    Text(smart.liveReadout)
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(Color.cyan))
                                }
                            }
                            Text(L("MacBook telemetrisi, ortam saati, 4-7-8 nefes koçu ve Mors feneri doğrudan LED şeridinde.", "Live macOS telemetry, ambient clock, 4-7-8 breathing coach, and Morse beacon on your strip."))
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.55))
                        }

                        Spacer()

                        Button {
                            if smart.isRunning { smart.stop() } else { smart.start() }
                        } label: {
                            Label(
                                smart.isRunning ? L("Durdur", "Stop") : L("Başlat", "Start"),
                                systemImage: smart.isRunning ? "stop.fill" : "play.fill"
                            )
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(smart.isRunning ? .white : .black)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(smart.isRunning ? Color.pink : Color.white))
                        }
                        .buttonStyle(.plain)
                    }

                    LiveStripBar(colors: smart.stripBuffer, height: 22)
                }

                // 6 Smart mode cards
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(SmartModeKind.allCases) { mode in
                        let active = (smart.activeMode == mode && smart.isRunning)
                        Button {
                            smart.start(mode)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: mode.icon)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(active ? .cyan : mode.accentColor.swiftUIColor)
                                    Spacer()
                                    if active {
                                        Circle()
                                            .fill(Color.cyan)
                                            .frame(width: 7, height: 7)
                                            .shadow(color: .cyan, radius: 5)
                                    }
                                }
                                Text(mode.title)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.white)
                                Text(mode.subtitle)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.white.opacity(0.56))
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(Color.white.opacity(active ? 0.11 : 0.05))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .stroke(active ? Color.cyan.opacity(0.75) : Color.white.opacity(0.08), lineWidth: active ? 1.5 : 1)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Morse Code Beacon editor panel
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label(L("Mors Kodu Feneri Ayarları", "Morse Code Beacon"), systemImage: "dot.radiowaves.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                        Spacer()
                        if !smart.morseVisualSymbol.isEmpty {
                            Text(smart.morseVisualSymbol)
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundStyle(.cyan)
                        }
                    }

                    HStack(spacing: 10) {
                        TextField(L("Mesaj yaz (ör. SOS, YALDIR)...", "Type message (e.g. SOS, YALDIR)..."), text: $smart.morseText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5, design: .monospaced))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color.white.opacity(0.07))
                                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
                            )

                        Toggle(L("Döngü", "Loop"), isOn: $smart.morseLoop)
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .font(.system(size: 11.5))

                        Button {
                            smart.start(.morseBeacon)
                        } label: {
                            Text(L("Yayınla", "Transmit"))
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white))
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(spacing: 12) {
                        HStack(spacing: 6) {
                            ForEach(morsePalette, id: \.self) { col in
                                Button {
                                    smart.morseColor = col
                                } label: {
                                    Circle()
                                        .fill(col.swiftUIColor)
                                        .frame(width: 20, height: 20)
                                        .overlay(Circle().stroke(.white, lineWidth: smart.morseColor == col ? 2 : 0.6))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        Spacer()
                        HStack(spacing: 8) {
                            Text(L("Parlaklık", "Brightness"))
                                .font(.system(size: 11))
                                .foregroundStyle(.white.opacity(0.6))
                            GradientSlider(
                                value: $smart.brightness,
                                range: 15...100,
                                gradient: LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                            )
                            .frame(width: 130)
                            Text("%\(Int(smart.brightness.rounded()))")
                                .font(.system(size: 11, design: .monospaced))
                        }
                    }
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.045))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
                )

                // Localhost HTTP REST Automation API panel
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Label(L("Yerel Otomasyon API (Shortcuts / Raycast / CI)", "Local Automation API (Shortcuts / Raycast / CI)"), systemImage: "network")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.white)
                                Text("127.0.0.1:\(apiServer.port)")
                                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(apiServer.isRunning ? .green : .white.opacity(0.45))
                            }
                            Text(L("Terminal, Apple Shortcuts veya CI build uyarıları (ör. build başarısızsa kırmızı flaş) için yerel REST sunucu.", "Loopback-only REST server for terminal scripts, Apple Shortcuts, or CI build alert flashes."))
                                .font(.system(size: 11))
                                .foregroundStyle(.white.opacity(0.55))
                        }

                        Spacer()

                        Toggle("", isOn: Binding(
                            get: { apiServer.isRunning },
                            set: { on in
                                if on { apiServer.start() } else { apiServer.stop() }
                            }
                        ))
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    }

                    if let err = apiServer.errorMessage {
                        Text(err)
                            .font(.system(size: 11))
                            .foregroundStyle(.red)
                    }

                    // Quick curl snippet + copy button
                    let sampleCurl = "curl -X POST http://127.0.0.1:\(apiServer.port)/flash -d '{\"hue\":120,\"times\":3}'"
                    HStack(spacing: 8) {
                        Text(sampleCurl)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.cyan.opacity(0.9))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(sampleCurl, forType: .string)
                        } label: {
                            Label(L("Kopyala", "Copy"), systemImage: "doc.on.doc")
                                .font(.system(size: 10.5, weight: .semibold))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.35)))

                    if !apiServer.lastRequestLog.isEmpty {
                        Text("\(L("Son istek", "Last request")): \(apiServer.lastRequestLog)")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.045))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
                )
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
        }
    }
}
