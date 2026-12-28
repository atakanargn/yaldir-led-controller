import Foundation

@MainActor
final class SavedSceneStore: ObservableObject {
    @Published var scenes: [SavedScene] = []

    private let storageKey = "Yaldir.SavedScenes.v1"

    init() {
        load()
    }

    func add(_ scene: SavedScene) {
        scenes.insert(scene, at: 0)
        persist()
    }

    func remove(id: UUID) {
        scenes.removeAll { $0.id == id }
        persist()
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([SavedScene].self, from: data),
           !decoded.isEmpty {
            scenes = decoded
            return
        }
        // Starter curated scenes
        scenes = [
            SavedScene(name: "Gece Çalışma", kind: .solid, solidColor: HSVColor(hue: 32, saturation: 56, value: 65)),
            SavedScene(name: "Sinema Ortamı", kind: .segments, segmentColors: SegmentPreset.gradient(from: [.indigo.withValue(55), .purple.withValue(45), .blue.withValue(55)]), segmentBrightness: 55),
            SavedScene(name: "Oyun Masası", kind: .segments, segmentColors: SegmentPreset.gradient(from: [.cyan, .purple, .magenta]), segmentBrightness: 95),
            SavedScene(name: "Kuzey Işıkları", kind: .animation, animationPresetID: "aurora_flow", animationPalette: [.cyan, .mint, .indigo])
        ]
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(scenes) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
