import SwiftUI

struct ColorControlView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var lang: LanguageManager

    private var quickSwatches: [(name: String, color: HSVColor)] {
        [
            (L("Kırmızı", "Red"), .red),
            (L("Turuncu", "Orange"), .orange),
            (L("Kehribar", "Amber"), .amber),
            (L("Sarı", "Yellow"), .yellow),
            (L("Limon", "Lime"), .lime),
            (L("Yeşil", "Green"), .green),
            (L("Nane", "Mint"), .mint),
            (L("Turkuaz", "Cyan"), .cyan),
            (L("Gökyüzü", "Sky"), .sky),
            (L("Mavi", "Blue"), .blue),
            (L("Mor", "Purple"), .purple),
            (L("Pembe", "Magenta"), .magenta)
        ]
    }

    private var whitePresets: [(name: String, kelvin: String, color: HSVColor)] {
        [
            (L("Sıcak", "Warm"), "2700K", HSVColor(hue: 32, saturation: 58, value: 100)),
            (L("Yumuşak", "Soft"), "3500K", HSVColor(hue: 36, saturation: 35, value: 100)),
            (L("Doğal", "Natural"), "4500K", HSVColor(hue: 40, saturation: 14, value: 100)),
            (L("Gün Işığı", "Daylight"), "6000K", HSVColor(hue: 0, saturation: 0, value: 100)),
            (L("Soğuk", "Cool"), "7500K", HSVColor(hue: 205, saturation: 22, value: 100))
        ]
    }

    var body: some View {
        HStack(spacing: 26) {
            // Left: Interactive Color Wheel
            VStack(spacing: 16) {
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
                .frame(width: 270, height: 270)

                // Live readout badge
                HStack(spacing: 12) {
                    Circle()
                        .fill(ble.selectedColor.swiftUIColor)
                        .frame(width: 24, height: 24)
                        .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1.5))
                        .shadow(color: ble.selectedColor.vividSwiftUIColor.opacity(0.75), radius: 8)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(ble.selectedColor.hexString)
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                        Text("H \(ble.selectedColor.clampedHue)° · S \(ble.selectedColor.clampedSaturation)% · V \(ble.selectedColor.clampedValue)%")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.055))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
                )
                .frame(width: 270)
            }

            // Right: Sliders, Whites & Swatches
            VStack(alignment: .leading, spacing: 20) {
                // Brightness Slider
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label(L("Parlaklık", "Brightness"), systemImage: "sun.max.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                        Spacer()
                        Text("%\(ble.selectedColor.clampedValue)")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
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
                        range: 1...100,
                        gradient: LinearGradient(
                            colors: [
                                Color.black,
                                ble.selectedColor.withValue(100).swiftUIColor
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                }

                // Saturation Slider
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label(L("Doygunluk", "Saturation"), systemImage: "drop.halffull")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                        Spacer()
                        Text("%\(ble.selectedColor.clampedSaturation)")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                    }

                    GradientSlider(
                        value: Binding(
                            get: { ble.selectedColor.saturation },
                            set: { newSat in
                                var c = ble.selectedColor
                                c.saturation = newSat
                                ble.applySolidColor(c, throttled: true)
                            }
                        ),
                        range: 0...100,
                        gradient: LinearGradient(
                            colors: [
                                .white,
                                HSVColor(hue: ble.selectedColor.hue, saturation: 100, value: 100).swiftUIColor
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                }

                // White Temperatures
                VStack(alignment: .leading, spacing: 9) {
                    Text(L("Beyaz Tonları", "White Temperatures"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))

                    HStack(spacing: 8) {
                        ForEach(whitePresets, id: \.name) { preset in
                            Button {
                                let target = preset.color.withValue(ble.selectedColor.value)
                                ble.applySolidColor(target, throttled: false)
                            } label: {
                                VStack(spacing: 4) {
                                    Circle()
                                        .fill(preset.color.swiftUIColor)
                                        .frame(width: 22, height: 22)
                                        .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 1))
                                    Text(preset.name)
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.85))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color.white.opacity(0.055))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Quick Vivid Swatches
                VStack(alignment: .leading, spacing: 9) {
                    Text(L("Hızlı Renkler", "Quick Swatches"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 10) {
                        ForEach(quickSwatches, id: \.name) { item in
                            let isClose = abs(ble.selectedColor.hue - item.color.hue) < 8 && ble.selectedColor.saturation > 75
                            Button {
                                let target = item.color.withValue(max(20, ble.selectedColor.value))
                                ble.applySolidColor(target, throttled: false)
                            } label: {
                                Circle()
                                    .fill(item.color.swiftUIColor)
                                    .frame(width: 34, height: 34)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.white, lineWidth: isClose ? 2.5 : 0.8)
                                            .opacity(isClose ? 1 : 0.25)
                                    )
                                    .shadow(color: item.color.swiftUIColor.opacity(isClose ? 0.7 : 0.25), radius: isClose ? 8 : 3)
                            }
                            .buttonStyle(.plain)
                            .help(item.name)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 22)
    }
}

