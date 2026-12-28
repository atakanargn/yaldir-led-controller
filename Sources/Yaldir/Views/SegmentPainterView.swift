import SwiftUI

struct SegmentPainterView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var lang: LanguageManager
    @State private var brushColor: HSVColor = .cyan
    @State private var isEraser: Bool = false

    private let brushSwatches: [HSVColor] = [
        .red, .orange, .amber, .yellow, .lime, .green,
        .mint, .cyan, .sky, .blue, .purple, .magenta,
        .warmWhite, .pureWhite
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Header info
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("20 Bölge Şerit Boyama (E5 03)", "20-Zone Strip Painter (E5 03)"))
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                    Text(L("Her bölgeye tıklayarak veya sürükleyerek kendi çok renkli sabit şeridini boya.", "Click or drag across zones to paint custom multi-color static segments."))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.55))
                }
                Spacer()
            }

            // Interactive 20-segment strip canvas
            GeometryReader { geo in
                let count = 20
                let spacing: CGFloat = 5
                let totalSpacing = spacing * CGFloat(count - 1)
                let segWidth = max(10, (geo.size.width - totalSpacing) / CGFloat(count))

                HStack(spacing: spacing) {
                    ForEach(0..<count, id: \.self) { idx in
                        let col = idx < ble.segmentColors.count ? ble.segmentColors[idx] : .off
                        VStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(col.value == 0 ? Color.white.opacity(0.06) : col.swiftUIColor)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .stroke(Color.white.opacity(col.value == 0 ? 0.14 : 0.35), lineWidth: 1)
                                )
                                .shadow(color: col.value == 0 ? .clear : col.vividSwiftUIColor.opacity(0.65), radius: 8)
                                .frame(height: 82)

                            Text("\(idx + 1)")
                                .font(.system(size: 9.5, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        .frame(width: segWidth)
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            let step = segWidth + spacing
                            let idx = Int(gesture.location.x / step)
                            guard idx >= 0 && idx < count else { return }
                            var updated = ble.segmentColors
                            while updated.count < count { updated.append(.off) }
                            let targetColor = isEraser ? .off : brushColor
                            if updated[idx] != targetColor {
                                updated[idx] = targetColor
                                ble.applySegmentColors(updated, throttled: true)
                            }
                        }
                )
            }
            .frame(height: 102)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.black.opacity(0.35))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
            )

            // Brush palette + Eraser + Transform tools
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(L("Fırça Rengi", "Brush Color"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.65))
                    Spacer()

                    HStack(spacing: 6) {
                        toolButton(L("Tümünü Doldur", "Fill All"), icon: "paintbrush.fill") {
                            let target = isEraser ? .off : brushColor
                            ble.applySegmentColors(Array(repeating: target, count: 20), throttled: false)
                        }
                        toolButton(L("Kaydır", "Shift"), icon: "arrow.right.circle") {
                            var shifted = ble.segmentColors
                            if let last = shifted.popLast() {
                                shifted.insert(last, at: 0)
                                ble.applySegmentColors(shifted, throttled: false)
                            }
                        }
                        toolButton(L("Ayna", "Mirror"), icon: "arrow.left.and.right.righttriangle.left.righttriangle.right") {
                            var mirrored = ble.segmentColors
                            for i in 0..<10 where (19 - i) < mirrored.count {
                                mirrored[19 - i] = mirrored[i]
                            }
                            ble.applySegmentColors(mirrored, throttled: false)
                        }
                    }
                }

                HStack(spacing: 8) {
                    ForEach(brushSwatches, id: \.self) { swatch in
                        let selected = (!isEraser && brushColor == swatch)
                        Button {
                            isEraser = false
                            brushColor = swatch
                        } label: {
                            Circle()
                                .fill(swatch.swiftUIColor)
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Circle().stroke(.white, lineWidth: selected ? 2.5 : 0.8)
                                        .opacity(selected ? 1 : 0.3)
                                )
                                .shadow(color: selected ? swatch.vividSwiftUIColor.opacity(0.7) : .clear, radius: 6)
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    Button {
                        isEraser.toggle()
                    } label: {
                        Label(L("Silgi", "Eraser"), systemImage: "eraser.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(isEraser ? .black : .white.opacity(0.8))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(isEraser ? Color.white : Color.white.opacity(0.09)))
                    }
                    .buttonStyle(.plain)
                }
            }

            // Master Segment Brightness
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label(L("Bölge Parlaklığı", "Zone Brightness"), systemImage: "sun.max.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                    Spacer()
                    Text("%\(Int(ble.segmentBrightness.rounded()))")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                }
                GradientSlider(
                    value: Binding(
                        get: { ble.segmentBrightness },
                        set: { val in
                            ble.applySegmentColors(brightness: val, throttled: true)
                        }
                    ),
                    range: 5...100,
                    gradient: LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                )
            }

            // Multi-zone static presets
            VStack(alignment: .leading, spacing: 8) {
                Text(L("Hazır Çok Renkli Temalar", "Multi-Zone Presets"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(SegmentPreset.presets) { preset in
                        Button {
                            ble.applySegmentColors(preset.colors, throttled: false)
                        } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [0, 6, 13, 19].map { preset.colors[$0].swiftUIColor },
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(height: 8)

                                Text(LLabel(preset.name))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.9))
                            }
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(Color.white.opacity(0.055))
                                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
    }

    private func toolButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
    }
}
