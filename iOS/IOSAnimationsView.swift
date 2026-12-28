import SwiftUI

struct IOSAnimationsView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var lang: LanguageManager
    @State private var selectedCategory = "Tümü"

    private let categories = ["Tümü", "Atmosfer", "Dinamik", "Efekt", "Parti"]

    private var filtered: [AnimationPreset] {
        selectedCategory == "Tümü" ? AnimationPreset.catalog : AnimationPreset.catalog.filter { $0.category == selectedCategory }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Category pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(categories, id: \.self) { cat in
                        let active = (selectedCategory == cat)
                        Button {
                            IOSHaptics.selection()
                            selectedCategory = cat
                        } label: {
                            Text(cat == "Tümü" ? L("Tümü", "All") : LLabel(cat))
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(active ? .black : .white.opacity(0.8))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(active ? Color.white : Color.white.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }

            // 2-column preset cards
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 11), GridItem(.flexible(), spacing: 11)], spacing: 11) {
                    ForEach(filtered) { preset in
                        let active = (ble.activeAnimationPresetID == preset.id)
                        Button {
                            IOSHaptics.medium()
                            ble.applyAnimationPreset(preset)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(LinearGradient(colors: preset.previewColors.map { $0.value == 0 ? Color.black.opacity(0.6) : $0.swiftUIColor }, startPoint: .leading, endPoint: .trailing))
                                    .frame(height: 9)

                                Text(LLabel(preset.name))
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)

                                Text(LLabel(preset.subtitle))
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.white.opacity(0.55))
                                    .lineLimit(1)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(Color.white.opacity(active ? 0.13 : 0.055))
                                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(active ? Color.cyan.opacity(0.8) : Color.white.opacity(0.08), lineWidth: active ? 1.5 : 1))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }

            // Compact hardware controls dock (Speed, Brightness, 60 FPS Hardware Bounce Direction)
            VStack(spacing: 10) {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L("Hız", "Speed")).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
                            Spacer()
                            Text("%\(Int(ble.animationSpeed.rounded()))").font(.system(size: 11, weight: .bold, design: .monospaced))
                        }
                        GradientSlider(
                            value: Binding(
                                get: { ble.animationSpeed },
                                set: { v in ble.animationSpeed = v; ble.updateActiveAnimation(throttled: true) }
                            ),
                            range: 1...100,
                            gradient: LinearGradient(colors: [.blue, .cyan, .mint], startPoint: .leading, endPoint: .trailing)
                        )
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L("Parlaklık", "Bright")).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
                            Spacer()
                            Text("%\(Int(ble.animationBrightness.rounded()))").font(.system(size: 11, weight: .bold, design: .monospaced))
                        }
                        GradientSlider(
                            value: Binding(
                                get: { ble.animationBrightness },
                                set: { v in ble.animationBrightness = v; ble.updateActiveAnimation(throttled: true) }
                            ),
                            range: 5...100,
                            gradient: LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                        )
                    }
                }

                HStack(spacing: 6) {
                    dirPill(L("İleri", "Fwd"), 0x01)
                    dirPill(L("Geri", "Rev"), 0x02)
                    dirPill("Bounce", 0x05)
                    dirPill(L("Merkez", "Center"), 0x03)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.black.opacity(0.32))
        }
        .background(Color(red: 0.04, green: 0.048, blue: 0.068))
    }

    private func dirPill(_ title: String, _ dir: UInt8) -> some View {
        let active = (ble.animationDirection == dir)
        return Button {
            IOSHaptics.light()
            ble.animationDirection = dir
            ble.updateActiveAnimation(throttled: false)
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(active ? .black : .white.opacity(0.8))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(Capsule().fill(active ? Color.white : Color.white.opacity(0.08)))
        }
        .buttonStyle(.plain)
    }
}
