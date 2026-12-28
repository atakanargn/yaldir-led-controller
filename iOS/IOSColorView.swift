import SwiftUI

struct IOSColorView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var lang: LanguageManager

    private let quickColors: [HSVColor] = [
        .red, .orange, .amber, .yellow, .lime, .green,
        .mint, .cyan, .sky, .blue, .purple, .magenta
    ]

    private var whites: [(name: String, color: HSVColor)] {
        [
            (L("Sıcak", "Warm"), HSVColor(hue: 32, saturation: 58, value: 100)),
            (L("Yumuşak", "Soft"), HSVColor(hue: 36, saturation: 35, value: 100)),
            (L("Doğal", "Natural"), HSVColor(hue: 40, saturation: 14, value: 100)),
            (L("Gün", "Day"), HSVColor(hue: 0, saturation: 0, value: 100)),
            (L("Soğuk", "Cool"), HSVColor(hue: 205, saturation: 22, value: 100))
        ]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                // Interactive HSV Color Wheel
                HSVColorWheel(
                    hue: Binding(
                        get: { ble.selectedColor.hue },
                        set: { newHue in
                            var c = ble.selectedColor
                            c.hue = newHue
                            ble.applySolidColor(c, throttled: true)
                        }
                    ),
                    saturation: Binding(
                        get: { ble.selectedColor.saturation },
                        set: { newSat in
                            var c = ble.selectedColor
                            c.saturation = newSat
                            ble.applySolidColor(c, throttled: true)
                        }
                    ),
                    brightness: ble.selectedColor.value
                )
                .frame(width: 245, height: 245)
                .padding(.top, 4)

                // Compact live readout pill
                HStack(spacing: 10) {
                    Circle()
                        .fill(ble.selectedColor.swiftUIColor)
                        .frame(width: 20, height: 20)
                        .overlay(Circle().stroke(.white.opacity(0.35), lineWidth: 1))
                    Text(ble.selectedColor.hexString)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text("H \(ble.selectedColor.clampedHue)° S \(ble.selectedColor.clampedSaturation)% V \(ble.selectedColor.clampedValue)%")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.white.opacity(0.06)))

                // Brightness & Saturation sliders
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(L("Parlaklık", "Brightness"), systemImage: "sun.max.fill")
                                .font(.system(size: 13, weight: .semibold))
                            Spacer()
                            Text("%\(ble.selectedColor.clampedValue)")
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                        }
                        GradientSlider(
                            value: Binding(
                                get: { ble.selectedColor.value },
                                set: { v in
                                    var c = ble.selectedColor
                                    c.value = v
                                    ble.applySolidColor(c, throttled: true)
                                }
                            ),
                            range: 1...100,
                            gradient: LinearGradient(colors: [.black, ble.selectedColor.withValue(100).swiftUIColor], startPoint: .leading, endPoint: .trailing)
                        )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(L("Doygunluk", "Saturation"), systemImage: "drop.halffull")
                                .font(.system(size: 13, weight: .semibold))
                            Spacer()
                            Text("%\(ble.selectedColor.clampedSaturation)")
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                        }
                        GradientSlider(
                            value: Binding(
                                get: { ble.selectedColor.saturation },
                                set: { s in
                                    var c = ble.selectedColor
                                    c.saturation = s
                                    ble.applySolidColor(c, throttled: true)
                                }
                            ),
                            range: 0...100,
                            gradient: LinearGradient(colors: [.white, HSVColor(hue: ble.selectedColor.hue, saturation: 100, value: 100).swiftUIColor], startPoint: .leading, endPoint: .trailing)
                        )
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.05)))

                // Whites
                VStack(alignment: .leading, spacing: 8) {
                    Text(L("Beyaz Tonları", "White Temperatures"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                    HStack(spacing: 8) {
                        ForEach(whites, id: \.name) { w in
                            Button {
                                IOSHaptics.light()
                                ble.applySolidColor(w.color.withValue(max(20, ble.selectedColor.value)), throttled: false)
                            } label: {
                                VStack(spacing: 5) {
                                    Circle()
                                        .fill(w.color.swiftUIColor)
                                        .frame(width: 24, height: 24)
                                    Text(w.name)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.85))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.06)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Vivid Swatches
                VStack(alignment: .leading, spacing: 8) {
                    Text(L("Hızlı Renkler", "Quick Swatches"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 12) {
                        ForEach(quickColors, id: \.self) { col in
                            Button {
                                IOSHaptics.light()
                                ble.applySolidColor(col.withValue(max(25, ble.selectedColor.value)), throttled: false)
                            } label: {
                                Circle()
                                    .fill(col.swiftUIColor)
                                    .frame(height: 38)
                                    .overlay(Circle().stroke(.white.opacity(0.28), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .background(Color(red: 0.04, green: 0.048, blue: 0.068))
    }
}
