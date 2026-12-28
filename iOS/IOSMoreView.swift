import SwiftUI

struct IOSMoreView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var smart: SmartModesEngine
    @EnvironmentObject var focus: FocusTimerEngine
    @EnvironmentObject var micAudio: MacAudioReactiveEngine
    @EnvironmentObject var sceneStore: SavedSceneStore
    @EnvironmentObject var lang: LanguageManager

    var body: some View {
        NavigationStack {
            List {
                Section(L("Yaratıcı Araçlar", "Creative Tools")) {
                    NavigationLink {
                        IOSSegmentPainterView()
                    } label: {
                        Label(L("20 Bölge Parmakla Boyama", "20-Zone Finger Painter"), systemImage: "paintbrush.pointed.fill")
                    }

                    NavigationLink {
                        IOSMusicView()
                    } label: {
                        Label(L("Müzik & Mikrofon Senkronu", "Music & Mic Sync"), systemImage: "waveform")
                    }
                }

                Section(L("Akıllı Modlar & Otomasyon", "Smart Modes & Routines")) {
                    NavigationLink {
                        IOSSmartView()
                    } label: {
                        Label(L("Pil, Saat, 4-7-8 Nefes & Mors", "Battery, Clock, 4-7-8 & Morse"), systemImage: "lungs.fill")
                    }

                    NavigationLink {
                        IOSFocusAndScenesView()
                    } label: {
                        Label(L("Pomodoro, Uyku, Gün Doğumu & Sahneler", "Pomodoro, Sleep, Sunrise & Scenes"), systemImage: "timer")
                    }
                }

                Section(L("Uygulama", "Application")) {
                    NavigationLink {
                        AboutView(showCloseButton: false)
                            .navigationTitle(L("Hakkında", "About"))
                            .navigationBarTitleDisplayMode(.inline)
                    } label: {
                        Label(L("Yaldır Hakkında", "About Yaldır"), systemImage: "info.circle.fill")
                    }

                    Link(destination: AboutView.repoURL) {
                        HStack {
                            Label("GitHub · yaldir-led-controller", systemImage: "link")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color(red: 0.04, green: 0.048, blue: 0.068))
            .navigationTitle(L("Stüdyo Araçları", "Studio Tools"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - 20-Zone Finger Painter (iOS)

struct IOSSegmentPainterView: View {
    @EnvironmentObject var ble: BLEManager
    @State private var brush: HSVColor = .cyan
    @State private var eraser = false

    private let palette: [HSVColor] = [.red, .orange, .amber, .yellow, .green, .mint, .cyan, .blue, .purple, .magenta, .warmWhite, .pureWhite]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text(L("Parmağını şerit üstünde sürükleyerek 20 bölgeyi tek tek boya.", "Drag your finger across the strip to paint all 20 LED zones."))
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(maxWidth: .infinity, alignment: .leading)

                GeometryReader { geo in
                    let count = 20
                    let spacing: CGFloat = 3
                    let segW = max(8, (geo.size.width - spacing * CGFloat(count - 1)) / CGFloat(count))
                    HStack(spacing: spacing) {
                        ForEach(0..<count, id: \.self) { idx in
                            let col = idx < ble.segmentColors.count ? ble.segmentColors[idx] : .off
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(col.value <= 1 ? Color.white.opacity(0.08) : col.swiftUIColor)
                                .frame(width: segW, height: 86)
                        }
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { g in
                                let idx = Int(g.location.x / (segW + spacing))
                                guard idx >= 0 && idx < count else { return }
                                var arr = ble.segmentColors
                                while arr.count < count { arr.append(.off) }
                                let target = eraser ? .off : brush
                                if arr[idx] != target {
                                    arr[idx] = target
                                    ble.applySegmentColors(arr, throttled: true)
                                }
                            }
                    )
                }
                .frame(height: 86)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.4)))

                // Brush swatches
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                    ForEach(palette, id: \.self) { col in
                        Button {
                            IOSHaptics.selection()
                            eraser = false
                            brush = col
                        } label: {
                            Circle()
                                .fill(col.swiftUIColor)
                                .frame(height: 36)
                                .overlay(Circle().stroke(.white, lineWidth: (!eraser && brush == col) ? 2.5 : 0.8))
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 8) {
                    actionChip(L("Doldur", "Fill")) {
                        ble.applySegmentColors(Array(repeating: eraser ? .off : brush, count: 20), throttled: false)
                    }
                    actionChip(L("Ayna", "Mirror")) {
                        var m = ble.segmentColors
                        for i in 0..<10 where (19 - i) < m.count { m[19 - i] = m[i] }
                        ble.applySegmentColors(m, throttled: false)
                    }
                    actionChip(eraser ? L("Fırça", "Brush") : L("Silgi", "Eraser")) {
                        eraser.toggle()
                    }
                }

                // Multi-zone presets
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(SegmentPreset.presets) { p in
                        Button {
                            IOSHaptics.light()
                            ble.applySegmentColors(p.colors, throttled: false)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(LinearGradient(colors: [0, 6, 13, 19].map { p.colors[$0].swiftUIColor }, startPoint: .leading, endPoint: .trailing))
                                    .frame(height: 8)
                                Text(LLabel(p.name))
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 11).fill(Color.white.opacity(0.06)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
        }
        .background(Color(red: 0.04, green: 0.048, blue: 0.068))
        .navigationTitle(L("20 Bölge Boyama", "20-Zone Painter"))
    }

    private func actionChip(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            IOSHaptics.light()
            action()
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.09)))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - iPhone Mic VU & Hardware Mic (iOS)

struct IOSMusicView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var micAudio: MacAudioReactiveEngine
    @State private var source = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("", selection: $source) {
                    Text(L("iPhone Mikrofonu (VU)", "iPhone Mic (VU)")).tag(0)
                    Text(L("Kontrolcü Mic (E1 05)", "Controller Mic (E1 05)")).tag(1)
                }
                .pickerStyle(.segmented)

                if source == 0 {
                    LiveStripBar(colors: micAudio.stripBuffer, height: 28)

                    if let err = micAudio.permissionError {
                        Text(err).font(.caption).foregroundStyle(.orange)
                    }

                    Button {
                        IOSHaptics.medium()
                        if micAudio.isRunning { micAudio.stop() } else { micAudio.start() }
                    } label: {
                        Text(micAudio.isRunning ? L("Durdur", "Stop") : L("iPhone Mikrofonunu Başlat", "Start iPhone Mic VU"))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(micAudio.isRunning ? .white : .black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 12).fill(micAudio.isRunning ? Color.pink : Color.white))
                    }
                    .buttonStyle(.plain)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(MacAudioVisualizerStyle.allCases) { st in
                            Button {
                                IOSHaptics.selection()
                                micAudio.style = st
                                if !micAudio.isRunning { micAudio.start() }
                            } label: {
                                Label(st.title, systemImage: st.icon)
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundStyle(micAudio.style == st ? .black : .white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .background(RoundedRectangle(cornerRadius: 11).fill(micAudio.style == st ? Color.cyan : Color.white.opacity(0.07)))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(L("Hassasiyet", "Sensitivity")) · %\(Int(micAudio.sensitivity.rounded()))")
                            .font(.caption.bold())
                        GradientSlider(value: $micAudio.sensitivity, range: 10...100, gradient: LinearGradient(colors: [.cyan, .purple, .pink], startPoint: .leading, endPoint: .trailing))
                    }
                } else {
                    Button {
                        IOSHaptics.medium()
                        ble.applyMusicMode(enabled: !ble.isMusicActive)
                    } label: {
                        Text(ble.isMusicActive ? L("Durdur", "Stop") : L("Donanım Mikrofonunu Başlat", "Start Controller Mic"))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(ble.isMusicActive ? .white : .black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 12).fill(ble.isMusicActive ? Color.pink : Color.white))
                    }
                    .buttonStyle(.plain)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(HardwareMusicMode.all) { mode in
                            let sel = (ble.musicMode == mode.id && ble.isMusicActive)
                            Button {
                                IOSHaptics.light()
                                ble.musicMode = mode.id
                                ble.applyMusicMode(enabled: true)
                            } label: {
                                Label(LLabel(mode.name), systemImage: mode.icon)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(11)
                                    .background(RoundedRectangle(cornerRadius: 11).fill(Color.white.opacity(sel ? 0.16 : 0.06)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Color(red: 0.04, green: 0.048, blue: 0.068))
        .navigationTitle(L("Müzik Senkronu", "Music Sync"))
    }
}

// MARK: - Smart Modes (iOS)

struct IOSSmartView: View {
    @EnvironmentObject var smart: SmartModesEngine

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text(smart.liveReadout.isEmpty ? L("Bir mod seç", "Pick a mode") : smart.liveReadout)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(.cyan)
                    Spacer()
                    if smart.isRunning {
                        Button(L("Durdur", "Stop")) { smart.stop() }
                            .buttonStyle(.borderedProminent)
                            .tint(.pink)
                            .controlSize(.small)
                    }
                }

                LiveStripBar(colors: smart.stripBuffer, height: 24)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(SmartModeKind.platformModes) { m in
                        let active = (smart.activeMode == m && smart.isRunning)
                        Button {
                            IOSHaptics.medium()
                            smart.start(m)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Image(systemName: m.icon).foregroundStyle(active ? .cyan : m.accentColor.swiftUIColor)
                                Text(m.title).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                                Text(m.subtitle).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.55)).lineLimit(2)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(active ? 0.14 : 0.06)))
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Morse input
                VStack(alignment: .leading, spacing: 8) {
                    Text(L("Mors Kodu Mesajı", "Morse Message")).font(.caption.bold()).foregroundStyle(.secondary)
                    HStack {
                        TextField("SOS / YALDIR...", text: $smart.morseText)
                            .textFieldStyle(.roundedBorder)
                        Button(L("Yayınla", "Send")) {
                            IOSHaptics.medium()
                            smart.start(.morseBeacon)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.05)))
            }
            .padding(16)
        }
        .background(Color(red: 0.04, green: 0.048, blue: 0.068))
        .navigationTitle(L("Akıllı Modlar", "Smart Modes"))
    }
}

// MARK: - Focus Timers & Saved Scenes (iOS)

struct IOSFocusAndScenesView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var focus: FocusTimerEngine
    @EnvironmentObject var sceneStore: SavedSceneStore
    @State private var sceneName = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if focus.isRunning {
                    VStack(spacing: 10) {
                        HStack {
                            Text(focus.formattedRemaining).font(.system(size: 28, weight: .black, design: .monospaced))
                            Spacer()
                            Button(L("Durdur", "Stop")) { focus.stop() }
                                .buttonStyle(.borderedProminent)
                                .tint(.pink)
                        }
                        Text(focus.statusText).font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                        LiveStripBar(colors: focus.previewBuffer, height: 18)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.07)))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(L("Pomodoro Şeridi", "Pomodoro Strip")).font(.headline)
                    HStack(spacing: 8) {
                        routineBtn("10 / 2 dk") { focus.start(routine: .pomodoro, minutes: 10, breakMins: 2) }
                        routineBtn("25 / 5 dk") { focus.start(routine: .pomodoro, minutes: 25, breakMins: 5) }
                        routineBtn("50 / 10 dk") { focus.start(routine: .pomodoro, minutes: 50, breakMins: 10) }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(L("Uyku Sönümü & Gün Doğumu", "Sleep Fade & Sunrise")).font(.headline)
                    HStack(spacing: 8) {
                        routineBtn(L("Uyku 15dk", "Sleep 15m")) { focus.start(routine: .sleepFade, minutes: 15) }
                        routineBtn(L("Uyku 30dk", "Sleep 30m")) { focus.start(routine: .sleepFade, minutes: 30) }
                        routineBtn(L("Gün Doğumu 5dk", "Sunrise 5m")) { focus.start(routine: .sunrise, minutes: 5) }
                    }
                }

                Divider()

                Text(L("Kayıtlı Sahneler", "Saved Scenes")).font(.headline)
                HStack {
                    TextField(L("Sahne adı...", "Scene name..."), text: $sceneName)
                        .textFieldStyle(.roundedBorder)
                    Button(L("Kaydet", "Save")) {
                        IOSHaptics.success()
                        let name = sceneName.trimmingCharacters(in: .whitespacesAndNewlines)
                        sceneStore.add(ble.captureCurrentScene(named: name.isEmpty ? "Sahne \(sceneStore.scenes.count + 1)" : name))
                        sceneName = ""
                    }
                    .buttonStyle(.borderedProminent)
                }

                ForEach(sceneStore.scenes) { sc in
                    HStack {
                        Button {
                            IOSHaptics.light()
                            ble.applySavedScene(sc)
                        } label: {
                            HStack(spacing: 10) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(LinearGradient(colors: sc.previewSwatches.map(\.swiftUIColor), startPoint: .leading, endPoint: .trailing))
                                    .frame(width: 34, height: 12)
                                Text(sc.name).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)

                        Button(role: .destructive) {
                            sceneStore.remove(id: sc.id)
                        } label: {
                            Image(systemName: "trash").font(.caption).foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(11)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))
                }
            }
            .padding(16)
        }
        .background(Color(red: 0.04, green: 0.048, blue: 0.068))
        .navigationTitle(L("Odak & Sahneler", "Focus & Scenes"))
    }

    private func routineBtn(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            IOSHaptics.medium()
            action()
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.09)))
        }
        .buttonStyle(.plain)
    }
}
