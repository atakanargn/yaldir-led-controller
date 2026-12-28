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

// MARK: - Custom Interactive HSV Wheel

struct HSVColorWheel: View {
    @Binding var hue: Double
    @Binding var saturation: Double
    var brightness: Double

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let radius = size / 2.0
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)

            ZStack {
                // GPU-cached static spectrum wheel (rendered once, zero redraw while dragging thumb)
                Circle()
                    .fill(
                        AngularGradient(
                            gradient: Gradient(colors: [
                                Color(hue: 0.0, saturation: 1, brightness: 1),
                                Color(hue: 1.0/6.0, saturation: 1, brightness: 1),
                                Color(hue: 2.0/6.0, saturation: 1, brightness: 1),
                                Color(hue: 3.0/6.0, saturation: 1, brightness: 1),
                                Color(hue: 4.0/6.0, saturation: 1, brightness: 1),
                                Color(hue: 5.0/6.0, saturation: 1, brightness: 1),
                                Color(hue: 1.0, saturation: 1, brightness: 1)
                            ]),
                            center: .center
                        )
                    )
                    .overlay(
                        RadialGradient(
                            gradient: Gradient(colors: [.white, .white.opacity(0)]),
                            center: .center,
                            startRadius: 0,
                            endRadius: radius
                        )
                    )
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.18), lineWidth: 1.5)
                    )
                    .drawingGroup()

                // Thumb indicator
                let angleRad = hue * .pi / 180.0
                let dist = CGFloat(max(0, min(100, saturation)) / 100.0) * (radius - 12)
                let thumbX = center.x + cos(angleRad) * dist
                let thumbY = center.y + sin(angleRad) * dist

                Circle()
                    .fill(HSVColor(hue: hue, saturation: saturation, value: max(40, brightness)).swiftUIColor)
                    .frame(width: 24, height: 24)
                    .overlay(Circle().stroke(Color.white, lineWidth: 3))
                    .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
                    .position(x: thumbX, y: thumbY)
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let dx = value.location.x - center.x
                        let dy = value.location.y - center.y
                        let distance = min(hypot(dx, dy), radius)
                        var angle = atan2(dy, dx) * 180.0 / .pi
                        if angle < 0 { angle += 360.0 }
                        hue = angle
                        saturation = Double(distance / radius) * 100.0
                    }
            )
        }
    }
}

// MARK: - Gradient Track Slider

struct GradientSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double>
    var gradient: LinearGradient

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let progress = CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound))
            let clamped = max(0, min(1, progress))

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(gradient)
                    .frame(height: 12)
                    .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 1))

                Circle()
                    .fill(.white)
                    .frame(width: 22, height: 22)
                    .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
                    .offset(x: clamped * (width - 22))
            }
            .frame(height: 24)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        let ratio = max(0, min(1, gesture.location.x / width))
                        value = range.lowerBound + Double(ratio) * (range.upperBound - range.lowerBound)
                    }
            )
        }
        .frame(height: 24)
    }
}
