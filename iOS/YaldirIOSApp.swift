import SwiftUI

@main
struct YaldirIOSApp: App {
    @StateObject private var ble = BLEManager()
    @StateObject private var liveFX = LiveEffectsEngine()
    @StateObject private var games = LEDGameEngine()
    @StateObject private var focus = FocusTimerEngine()
    @StateObject private var smart = SmartModesEngine()
    @StateObject private var micAudio = MacAudioReactiveEngine()
    @StateObject private var motion = IOSMotionEngine()
    @StateObject private var sceneStore = SavedSceneStore()
    @StateObject private var lang = LanguageManager.shared
    @State private var attached = false

    var body: some Scene {
        WindowGroup {
            IOSRootView()
                .environmentObject(ble)
                .environmentObject(liveFX)
                .environmentObject(games)
                .environmentObject(focus)
                .environmentObject(smart)
                .environmentObject(micAudio)
                .environmentObject(motion)
                .environmentObject(sceneStore)
                .environmentObject(lang)
                .preferredColorScheme(.dark)
                .onAppear {
                    attachEnginesIfNeeded()
                }
        }
    }

    private func attachEnginesIfNeeded() {
        guard !attached else { return }
        attached = true
        liveFX.attach(to: ble)
        games.attach(to: ble)
        games.onFeedback = { fb in
            switch fb {
            case .hit: IOSHaptics.medium()
            case .smash: IOSHaptics.heavy()
            case .win: IOSHaptics.success()
            case .miss: IOSHaptics.error()
            }
        }
        focus.attach(to: ble)
        smart.attach(to: ble)
        micAudio.attach(to: ble)
        motion.attach(ble: ble, liveFX: liveFX)
    }
}
