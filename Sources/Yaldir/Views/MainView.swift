import SwiftUI

enum YaldirTab: String, CaseIterable, Identifiable {
    case color
    case animation
    case liveFX
    case games
    case segments
    case smart
    case focus
    case music

    var id: String { rawValue }

    @MainActor
    var title: String {
        switch self {
        case .color: return L("Renk", "Color")
        case .animation: return L("Animasyon", "Scenes")
        case .liveFX: return "Bounce & FX"
        case .games: return L("Oyunlar", "Games")
        case .segments: return L("Bölge", "Zones")
        case .smart: return L("Akıllı", "Smart")
        case .focus: return L("Odak", "Focus")
        case .music: return L("Müzik", "Music")
        }
    }

    var icon: String {
        switch self {
        case .color: return "paintpalette.fill"
        case .animation: return "sparkles"
        case .liveFX: return "circle.dotted.and.circle"
        case .games: return "gamecontroller.fill"
        case .segments: return "square.grid.3x1.below.line.grid.1x2"
        case .smart: return "cpu.fill"
        case .focus: return "timer"
        case .music: return "waveform"
        }
    }
}

struct MainView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var liveFX: LiveEffectsEngine
    @EnvironmentObject var games: LEDGameEngine
    @EnvironmentObject var focus: FocusTimerEngine
    @EnvironmentObject var smart: SmartModesEngine
    @EnvironmentObject var macAudio: MacAudioReactiveEngine
    @EnvironmentObject var lang: LanguageManager

    @State private var selectedTab: YaldirTab = .color
    @State private var showDevicePopover = false
    @State private var showPacketPopover = false
    @State private var showAboutSheet = false

    private var ambientColors: [Color] {
        guard ble.deviceState.isPowerOn else {
            return [Color(white: 0.14), Color(white: 0.08)]
        }
        switch selectedTab {
        case .color:
            return [ble.selectedColor.vividSwiftUIColor, ble.selectedColor.vividSwiftUIColor.opacity(0.35)]
        case .animation:
            let stops = ble.animationPalette.map(\.vividSwiftUIColor)
            return stops.count >= 2 ? stops : [.cyan, .purple]
        case .liveFX:
            return [.cyan, .purple, .pink]
        case .games:
            return [.cyan, .mint, .pink]
        case .segments:
            let picks = [0, 6, 13, 19].compactMap { idx in
                idx < ble.segmentColors.count ? ble.segmentColors[idx].vividSwiftUIColor : nil
            }
            return picks.count >= 2 ? picks : [.pink, .cyan]
        case .smart:
            return [.orange, .cyan, .indigo]
        case .focus:
            return [.cyan, .orange]
        case .music:
            return (ble.isMusicActive || macAudio.isRunning) ? [.pink, .cyan, .purple] : [ble.selectedColor.vividSwiftUIColor, .indigo]
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 0.045, green: 0.052, blue: 0.072)
                .ignoresSafeArea()

            // Zero-blur native radial aura (no offscreen Gaussian blur pass or VRAM overhead)
            RadialGradient(
                gradient: Gradient(colors: [
                    (ambientColors.first ?? .cyan).opacity(ble.deviceState.isPowerOn ? 0.24 : 0.05),
                    (ambientColors.last ?? .purple).opacity(ble.deviceState.isPowerOn ? 0.10 : 0.02),
                    Color.clear
                ]),
                center: UnitPoint(x: 0.5, y: 0.0),
                startRadius: 10,
                endRadius: 420
            )
            .frame(height: 250)
            .animation(.easeInOut(duration: 0.35), value: ambientColors)
            .ignoresSafeArea()

            VStack(spacing: 0) {
                headerBar
                    .padding(.horizontal, 22)
                    .padding(.top, 16)
                    .padding(.bottom, 12)

                tabBar
                    .padding(.horizontal, 22)
                    .padding(.bottom, 12)

                Divider()
                    .overlay(Color.white.opacity(0.07))

                Group {
                    switch selectedTab {
                    case .color:
                        ColorControlView()
                    case .animation:
                        AnimationView()
                    case .liveFX:
                        LiveFXView()
                    case .games:
                        GamesView()
                    case .segments:
                        SegmentPainterView()
                    case .smart:
                        SmartModesView()
                    case .focus:
                        FocusView()
                    case .music:
                        MusicView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                footerBar
            }
        }
        #if DEBUG
        .task { await startDemoIfRequested() }
        #endif
        .sheet(isPresented: $showAboutSheet) {
            AboutView(showCloseButton: true)
                .environmentObject(lang)
                .frame(width: 410, height: 420)
                .preferredColorScheme(.dark)
        }
    }

    #if DEBUG
    private func startDemoIfRequested() async {
        guard let name = UserDefaults.standard.string(forKey: "YaldirDemo"), let tab = YaldirTab(rawValue: name) else { return }
        try? await Task.sleep(nanoseconds: 300_000_000)
        selectedTab = tab
        switch tab {
        case .animation: ble.applyAnimationPreset(AnimationPreset.catalog[0])
        case .liveFX: liveFX.start(.elasticBounce)
        case .games: games.startGame()
        case .smart: smart.start(.ambientClock)
        case .focus: focus.start(routine: .pomodoro, minutes: 25)
        case .color, .segments, .music: break
        }
        guard let path = UserDefaults.standard.string(forKey: "YaldirShot") else { return }
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        if let view = NSApp.windows.first(where: \.canBecomeMain)?.contentView?.superview,
           let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        }
        NSApp.terminate(nil)
    }
    #endif

    private var headerBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                YaldirEmblem(isLit: ble.deviceState.isPowerOn, size: 36)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Yaldır")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    HStack(spacing: 6) {
                        Text(ble.activeMode.localizedName)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                        if focus.isRunning {
                            Text("· \(focus.formattedRemaining)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(.cyan)
                        }
                    }
                }
            }
            .padding(.leading, 56)

            Spacer()

            // Live TR / EN language toggle pill
            HStack(spacing: 2) {
                ForEach(AppLanguage.allCases) { item in
                    let active = (lang.language == item)
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) {
                            lang.language = item
                        }
                    } label: {
                        Text(item.rawValue)
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(active ? .black : .white.opacity(0.6))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4.5)
                            .background(Capsule().fill(active ? Color.white : Color.clear))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2.5)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.07))
                    .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1))
            )

            // Device switcher pill
            Button {
                showDevicePopover.toggle()
            } label: {
                HStack(spacing: 8) {
                    Circle()
                        .fill(statusDotColor)
                        .frame(width: 8, height: 8)
                        .shadow(color: statusDotColor.opacity(0.8), radius: 4)

                    Text(ble.status.label)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)

                    if ble.status.isConnected && ble.rssi != 0 {
                        Text("\(ble.rssi) dBm")
                            .font(.system(size: 10, weight: .regular, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.45))
                    }

                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white.opacity(0.45))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.07))
                        .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1))
                )
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showDevicePopover, arrowEdge: .bottom) {
                devicePopoverView
            }

            // Master Power Toggle
            Button {
                ble.togglePower()
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "power")
                        .font(.system(size: 13, weight: .bold))
                    Text(ble.deviceState.isPowerOn ? L("Açık", "On") : L("Kapalı", "Off"))
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(ble.deviceState.isPowerOn ? Color.black : Color.white.opacity(0.75))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(ble.deviceState.isPowerOn ? Color.white : Color.white.opacity(0.09))
                )
                .shadow(color: ble.deviceState.isPowerOn ? Color.white.opacity(0.28) : .clear, radius: 10)
            }
            .buttonStyle(.plain)
            .disabled(!ble.status.isConnected)
            .opacity(ble.status.isConnected ? 1 : 0.45)
        }
    }

    private var statusDotColor: Color {
        switch ble.status {
        case .connected: return .green
        case .connecting, .scanning: return .orange
        case .idle: return .gray
        case .bluetoothUnavailable: return .red
        }
    }

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(YaldirTab.allCases) { tab in
                let isSelected = (selectedTab == tab)
                let hasLiveDot = (tab == .liveFX && liveFX.isRunning)
                    || (tab == .games && games.phase == .playing)
                    || (tab == .smart && smart.isRunning)
                    || (tab == .focus && focus.isRunning)
                    || (tab == .music && (ble.isMusicActive || macAudio.isRunning))

                Button {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                        selectedTab = tab
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 11, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 11.5, weight: .semibold))
                            .lineLimit(1)
                        if hasLiveDot {
                            Circle()
                                .fill(Color.cyan)
                                .frame(width: 5, height: 5)
                        }
                    }
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.58))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isSelected ? Color.white.opacity(0.13) : Color.clear)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(isSelected ? Color.white.opacity(0.18) : Color.clear, lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.white.opacity(0.045))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(Color.white.opacity(0.07), lineWidth: 1)
                )
        )
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            if !ble.lastRxSummary.isEmpty {
                Text(ble.lastRxSummary)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.45))
            } else {
                Text(L("Zengge E5 Doğrudan BLE Kontrol", "Zengge E5 Direct BLE Control"))
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.38))
            }

            Spacer()

            // About button
            Button {
                showAboutSheet = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 10.5))
                    Text(L("Hakkında", "About"))
                        .font(.system(size: 10.5, weight: .medium))
                }
                .foregroundStyle(.white.opacity(0.55))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.white.opacity(0.06)))
            }
            .buttonStyle(.plain)
            .help(L("Yaldır Hakkında & GitHub", "About Yaldır & GitHub"))

            Button {
                showPacketPopover.toggle()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "terminal")
                        .font(.system(size: 10))
                    Text("\(L("BLE Konsol", "BLE Console")) (\(ble.packetLog.count))")
                        .font(.system(size: 10.5, design: .monospaced))
                }
                .foregroundStyle(.white.opacity(0.55))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.white.opacity(0.06)))
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showPacketPopover, arrowEdge: .top) {
                packetInspectorPopover
            }

            Text("MTU \(ble.negotiatedMTU)B")
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.white.opacity(0.38))

            if ble.status.isConnected {
                Button {
                    ble.queryState()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .buttonStyle(.plain)
                .help(L("Cihaz durumunu yenile", "Refresh device state"))
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.28))
    }

    private var packetInspectorPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L("Canlı BLE Protokol Konsolu", "Live BLE Protocol Console"))
                    .font(.system(size: 12.5, weight: .bold))
                Spacer()
                Button(L("Temizle", "Clear")) {
                    ble.clearPacketLog()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if ble.packetLog.isEmpty {
                Text(L("Henüz paket kaydı yok.", "No packets logged yet."))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(ble.packetLog) { entry in
                            HStack(alignment: .top, spacing: 8) {
                                Text(entry.direction.rawValue)
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(entry.direction == .tx ? .cyan : .green)
                                    .frame(width: 22)
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 6) {
                                        Text(entry.label)
                                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                        Text("\(entry.byteCount)B")
                                            .font(.system(size: 9.5, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Text(entry.timeString)
                                            .font(.system(size: 9, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(entry.hexPreview)
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.65))
                                        .lineLimit(1)
                                }
                            }
                            .padding(.vertical, 3)
                            .padding(.horizontal, 6)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.05)))
                        }
                    }
                }
                .frame(height: 240)
            }
        }
        .padding(12)
        .frame(width: 400)
    }

    private var devicePopoverView: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L("Bluetooth Cihazları", "Bluetooth Devices"))
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button {
                    ble.startScanning()
                } label: {
                    Label(L("Tara", "Scan"), systemImage: "antenna.radiowaves.left.and.right")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if ble.discoveredDevices.isEmpty {
                VStack(spacing: 6) {
                    Text(ble.status.isConnected ? "\(L("Bağlı", "Connected")): \(ble.connectedDeviceName)" : L("Henüz cihaz bulunamadı.", "No devices discovered yet."))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    if !ble.status.isConnected {
                        Button(L("Kayıtlı Cihaza Bağlan", "Reconnect Saved Device")) {
                            ble.connectToSavedOrScan()
                        }
                        .controlSize(.small)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                VStack(spacing: 6) {
                    ForEach(ble.discoveredDevices) { dev in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(dev.name)
                                    .font(.system(size: 12, weight: .semibold))
                                HStack(spacing: 6) {
                                    if let mac = dev.macAddress { Text(mac) }
                                    if let pid = dev.productId { Text(String(format: "0x%04X", pid)) }
                                    Text("\(dev.rssi) dBm")
                                }
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(L("Bağlan", "Connect")) {
                                ble.connect(deviceID: dev.id)
                                showDevicePopover = false
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.06)))
                    }
                }
            }

            if ble.status.isConnected {
                Divider()
                HStack {
                    Text("\(L("Bağlı", "Connected")): \(ble.connectedDeviceName)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(L("Bağlantıyı Kes", "Disconnect"), role: .destructive) {
                        ble.disconnect()
                        showDevicePopover = false
                    }
                    .controlSize(.small)
                }
            }
        }
        .padding(14)
        .frame(width: 310)
    }
}
