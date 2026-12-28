import SwiftUI
import AppKit

@main
struct YaldirApp: App {
    @StateObject private var ble = BLEManager()
    @StateObject private var liveFX = LiveEffectsEngine()
    @StateObject private var games = LEDGameEngine()
    @StateObject private var focus = FocusTimerEngine()
    @StateObject private var smart = SmartModesEngine()
    @StateObject private var macAudio = MacAudioReactiveEngine()
    @StateObject private var apiServer = LocalAPIServer()
    @StateObject private var sceneStore = SavedSceneStore()
    @StateObject private var lang = LanguageManager.shared
    @State private var enginesAttached = false

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        WindowGroup("Yaldır", id: "main") {
            MainView()
                .environmentObject(ble)
                .environmentObject(liveFX)
                .environmentObject(games)
                .environmentObject(focus)
                .environmentObject(smart)
                .environmentObject(macAudio)
                .environmentObject(apiServer)
                .environmentObject(sceneStore)
                .environmentObject(lang)
                .preferredColorScheme(.dark)
                .frame(minWidth: 880, idealWidth: 960, minHeight: 640, idealHeight: 710)
                .onAppear {
                    attachEnginesIfNeeded()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .commands {
            CommandMenu("LED") {
                Button(lang.text("Gücü Aç / Kapat", "Toggle Power")) {
                    ble.togglePower()
                }
                .keyboardShortcut("p", modifiers: [.command])

                Button(lang.text("Bounce Modunu Başlat / Durdur", "Toggle Bounce Mode")) {
                    attachEnginesIfNeeded()
                    if liveFX.isRunning && liveFX.selectedEffect == .elasticBounce {
                        liveFX.stop()
                    } else {
                        liveFX.start(.elasticBounce)
                    }
                }
                .keyboardShortcut("b", modifiers: [.command])

                Button(lang.text("Dil Değiştir (TR / EN)", "Switch Language (TR / EN)")) {
                    lang.toggle()
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])
            }
        }

        MenuBarExtra {
            MenuBarView()
                .environmentObject(ble)
                .environmentObject(liveFX)
                .environmentObject(sceneStore)
                .environmentObject(lang)
                .preferredColorScheme(.dark)
                .onAppear {
                    attachEnginesIfNeeded()
                }
        } label: {
            Image(systemName: ble.deviceState.isPowerOn && ble.status.isConnected ? "lightbulb.led.wide.fill" : "lightbulb.led.wide")
        }
        .menuBarExtraStyle(.window)
    }

    private func attachEnginesIfNeeded() {
        guard !enginesAttached else { return }
        enginesAttached = true
        liveFX.attach(to: ble)
        games.attach(to: ble)
        focus.attach(to: ble)
        smart.attach(to: ble)
        macAudio.attach(to: ble)
        apiServer.attach(ble: ble, liveFX: liveFX)
    }
}
