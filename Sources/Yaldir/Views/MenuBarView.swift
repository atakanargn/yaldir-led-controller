import SwiftUI
import AppKit

struct MenuBarView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var liveFX: LiveEffectsEngine
    @EnvironmentObject var sceneStore: SavedSceneStore
    @EnvironmentObject var lang: LanguageManager
    @Environment(\.openWindow) private var openWindow

    private let miniSwatches: [HSVColor] = [
        .warmWhite, .red, .orange, .yellow, .green, .cyan, .blue, .purple
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                HStack(spacing: 7) {
                    Circle()
                        .fill(ble.status.isConnected ? Color.green : Color.orange)
                        .frame(width: 8, height: 8)
                    Text("Yaldır")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }

                Spacer()

                Toggle("", isOn: Binding(
                    get: { ble.deviceState.isPowerOn },
                    set: { ble.setPower($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(!ble.status.isConnected)
            }

            Text(ble.status.label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Divider()

            // Quick Brightness
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(L("Parlaklık", "Brightness"))
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    Text("%\(ble.selectedColor.clampedValue)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                GradientSlider(
                    value: Binding(
                        get: { ble.selectedColor.value },
                        set: { newVal in
                            var c = ble.selectedColor
                            c.value = newVal
                            ble.applySolidColor(c, throttled: true)
                        }
                    ),
                    range: 5...100,
                    gradient: LinearGradient(colors: [.black, ble.selectedColor.withValue(100).swiftUIColor], startPoint: .leading, endPoint: .trailing)
                )
            }

            // Quick colors
            HStack(spacing: 8) {
                ForEach(miniSwatches, id: \.self) { swatch in
                    Button {
                        ble.applySolidColor(swatch.withValue(max(30, ble.selectedColor.value)), throttled: false)
                    } label: {
                        Circle()
                            .fill(swatch.swiftUIColor)
                            .frame(width: 22, height: 22)
                            .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }

            // Quick Bounce Mode toggle
            Button {
                if liveFX.isRunning && liveFX.selectedEffect == .elasticBounce {
                    liveFX.stop()
                } else {
                    liveFX.start(.elasticBounce)
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "circle.dotted.and.circle")
                        .foregroundStyle(.cyan)
                    Text(L("Bounce Modu", "Bounce Mode"))
                        .font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Text(liveFX.isRunning && liveFX.selectedEffect == .elasticBounce ? L("AÇIK", "ON") : L("Başlat", "Start"))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(liveFX.isRunning && liveFX.selectedEffect == .elasticBounce ? .cyan : .secondary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)

            // Quick Saved Scenes
            if !sceneStore.scenes.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Sahneler", "Scenes"))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    ForEach(sceneStore.scenes.prefix(3)) { scene in
                        Button {
                            ble.applySavedScene(scene)
                        } label: {
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(LinearGradient(colors: scene.previewSwatches.map(\.swiftUIColor), startPoint: .leading, endPoint: .trailing))
                                    .frame(width: 26, height: 8)
                                Text(scene.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                Spacer()
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4.5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Color.white.opacity(0.05)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Divider()

            HStack {
                Button(L("Stüdyoyu Aç", "Open Studio")) {
                    NSApp.activate(ignoringOtherApps: true)
                    if let win = NSApp.windows.first(where: { $0.title == "Yaldır" || $0.canBecomeMain }) {
                        win.makeKeyAndOrderFront(nil)
                    } else {
                        openWindow(id: "main")
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Spacer()

                Button(L("Çıkış", "Quit")) {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(width: 270)
    }
}
