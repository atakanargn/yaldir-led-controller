import SwiftUI

struct ColorControlView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var lang: LanguageManager

    private func swatch(_ tr: String, _ en: String, _ color: HSVColor) -> (name: String, color: HSVColor) {
        (name: L(tr, en), color: color)
    }

    private func white(_ tr: String, _ en: String, _ kelvin: String, _ hue: Double, _ sat: Double) -> (name: String, kelvin: String, color: HSVColor) {
        (name: L(tr, en), kelvin: kelvin, color: HSVColor(hue: hue, saturation: sat, value: 100))
    }

    private var quickSwatches: [(name: String, color: HSVColor)] {
        [
            swatch("Kırmızı", "Red", HSVColor.red),
            swatch("Turuncu", "Orange", HSVColor.orange),
            swatch("Kehribar", "Amber", HSVColor.amber),
            swatch("Sarı", "Yellow", HSVColor.yellow),
            swatch("Limon", "Lime", HSVColor.lime),
            swatch("Yeşil", "Green", HSVColor.green),
            swatch("Nane", "Mint", HSVColor.mint),
            swatch("Turkuaz", "Cyan", HSVColor.cyan),
            swatch("Gökyüzü", "Sky", HSVColor.sky),
            swatch("Mavi", "Blue", HSVColor.blue),
            swatch("Mor", "Purple", HSVColor.purple),
            swatch("Pembe", "Magenta", HSVColor.magenta)
        ]
    }

    private var whitePresets: [(name: String, kelvin: String, color: HSVColor)] {
        [
            white("Sıcak", "Warm", "2700K", 32, 58),
            white("Yumuşak", "Soft", "3500K", 36, 35),
            white("Doğal", "Natural", "4500K", 40, 14),
            white("Gün Işığı", "Daylight", "6000K", 0, 0),
            white("Soğuk", "Cool", "7500K", 205, 22)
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
                            let isClose: Bool = abs(ble.selectedColor.hue - item.color.hue) < 8 && ble.selectedColor.saturation > 75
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

