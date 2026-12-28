import SwiftUI

struct IOSRootView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var lang: LanguageManager
    @State private var selectedTab = 0
    @State private var showDevicesSheet = false

    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 0.04, green: 0.048, blue: 0.068)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topHeader
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 10)

                TabView(selection: $selectedTab) {
                    IOSColorView()
                        .tabItem {
                            Label(L("Renk", "Color"), systemImage: "paintpalette.fill")
                        }
                        .tag(0)

                    IOSAnimationsView()
                        .tabItem {
                            Label(L("Animasyon", "Scenes"), systemImage: "sparkles")
                        }
                        .tag(1)

                    IOSLiveAndMotionView()
                        .tabItem {
                            Label("Bounce", systemImage: "circle.dotted.and.circle")
                        }
                        .tag(2)

                    IOSGamesView()
                        .tabItem {
                            Label(L("Oyunlar", "Games"), systemImage: "gamecontroller.fill")
                        }
                        .tag(3)

                    IOSMoreView()
                        .tabItem {
                            Label(L("Stüdyo", "Studio"), systemImage: "slider.horizontal.3")
                        }
                        .tag(4)
                }
                .tint(Color(red: 0.16, green: 0.88, blue: 0.94))
            }
        }
        .sheet(isPresented: $showDevicesSheet) {
            devicePickerSheet
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    private var topHeader: some View {
        HStack(spacing: 10) {
            YaldirEmblem(isLit: ble.deviceState.isPowerOn, size: 34)

            VStack(alignment: .leading, spacing: 1) {
                Text("Yaldır")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Button {
                    showDevicesSheet = true
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 7, height: 7)
                        Text(ble.status.label)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
            }

            Spacer()

            // Live TR / EN pill
            Button {
                IOSHaptics.selection()
                lang.toggle()
            } label: {
                Text(lang.language.rawValue)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                            .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
                    )
            }
            .buttonStyle(.plain)

            // Tactile Power Pill
            Button {
                IOSHaptics.medium()
                ble.togglePower()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "power")
                        .font(.system(size: 13, weight: .bold))
                    Text(ble.deviceState.isPowerOn ? L("Açık", "On") : L("Kapalı", "Off"))
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(ble.deviceState.isPowerOn ? .black : .white.opacity(0.8))
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(
                    Capsule().fill(ble.deviceState.isPowerOn ? Color.white : Color.white.opacity(0.1))
                )
            }
            .buttonStyle(.plain)
            .disabled(!ble.status.isConnected)
            .opacity(ble.status.isConnected ? 1 : 0.45)
        }
    }

    private var statusColor: Color {
        switch ble.status {
        case .connected: return .green
        case .connecting, .scanning: return .orange
        case .idle: return .gray
        case .bluetoothUnavailable: return .red
        }
    }

    private var devicePickerSheet: some View {
        NavigationStack {
            List {
                Section(L("Yakındaki LED Cihazları", "Nearby LED Devices")) {
                    if ble.discoveredDevices.isEmpty {
                        HStack {
                            ProgressView()
                                .padding(.trailing, 8)
                            Text(L("JACK / Zengge cihazı aranıyor...", "Scanning for JACK / Zengge devices..."))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        ForEach(ble.discoveredDevices) { dev in
                            Button {
                                IOSHaptics.medium()
                                ble.connect(deviceID: dev.id)
                                showDevicesSheet = false
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(dev.name)
                                            .font(.headline)
                                            .foregroundStyle(.white)
                                        Text("\(dev.macAddress ?? "") · \(dev.rssi) dBm")
                                            .font(.caption.monospaced())
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if ble.connectedDeviceName == dev.name && ble.status.isConnected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.green)
                                    }
                                }
                            }
                        }
                    }
                }

                if ble.status.isConnected {
                    Section {
                        HStack {
                            Text("MTU")
                            Spacer()
                            Text("\(ble.negotiatedMTU) B").font(.body.monospaced()).foregroundStyle(.secondary)
                        }
                        if !ble.lastRxSummary.isEmpty {
                            Text(ble.lastRxSummary)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        Button(L("Bağlantıyı Kes", "Disconnect"), role: .destructive) {
                            ble.disconnect()
                            showDevicesSheet = false
                        }
                    }
                }
            }
            .navigationTitle(L("Bluetooth", "Bluetooth"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L("Tara", "Scan")) {
                        ble.startScanning()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L("Kapat", "Done")) {
                        showDevicesSheet = false
                    }
                }
            }
            .onAppear {
                if !ble.status.isConnected {
                    ble.startScanning()
                }
            }
        }
    }
}
