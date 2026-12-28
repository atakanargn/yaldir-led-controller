import SwiftUI
import AppKit

@main
struct YaldirApp: App {
    @StateObject private var ble = BLEManager()
    @StateObject private var liveFX = LiveEffectsEngine()
    @StateObject private var games = LEDGameEngine()
    @StateObject private var focus = FocusTimerEngine()
    @StateObject private var sceneStore = SavedSceneStore()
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
                .environmentObject(sceneStore)
                .preferredColorScheme(.dark)
                .frame(minWidth: 840, idealWidth: 920, minHeight: 620, idealHeight: 690)
                .onAppear {
                    attachEnginesIfNeeded()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .commands {
            CommandMenu("LED Kontrol") {
                Button("Gücü Aç / Kapat") {
                    ble.togglePower()
                }
                .keyboardShortcut("p", modifiers: [.command])

                Button("Bounce Modunu Başlat / Durdur") {
                    attachEnginesIfNeeded()
                    if liveFX.isRunning && liveFX.selectedEffect == .elasticBounce {
                        liveFX.stop()
                    } else {
                        liveFX.start(.elasticBounce)
                    }
                }
                .keyboardShortcut("b", modifiers: [.command])
            }
        }

        MenuBarExtra {
            MenuBarView()
                .environmentObject(ble)
                .environmentObject(liveFX)
                .environmentObject(sceneStore)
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
    }
}
