import SwiftUI

struct AnimationView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var lang: LanguageManager
    @State private var selectedCategory: String = "Tümü"

    private let categories = ["Tümü", "Atmosfer", "Dinamik", "Efekt", "Parti", "Özel Stüdyo"]

    private var paletteColors: [Color] {
        let palette: [HSVColor] = ble.animationPalette.isEmpty ? [HSVColor.cyan, HSVColor.purple] : ble.animationPalette
        return palette.map { $0.swiftUIColor }
    }

    private func categoryLabel(_ cat: String) -> String {
        switch cat {
        case "Tümü": return L("Tümü", "All")
        case "Atmosfer": return L("Atmosfer", "Ambient")
        case "Dinamik": return L("Dinamik", "Dynamic")
        case "Efekt": return L("Efekt", "Effects")
        case "Parti": return L("Parti", "Party")
        case "Özel Stüdyo": return L("Özel Stüdyo", "Custom Studio")
        default: return cat
        }
    }

    private var filteredPresets: [AnimationPreset] {
        if selectedCategory == "Tümü" {
            return AnimationPreset.catalog
        }
        return AnimationPreset.catalog.filter { $0.category == selectedCategory }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Category filter pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(categories, id: \.self) { cat in
                        let active = (selectedCategory == cat)
                        Button {
                            withAnimation(.easeOut(duration: 0.18)) {
                                selectedCategory = cat
                            }
                        } label: {
                            Text(categoryLabel(cat))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(active ? .black : .white.opacity(0.75))
                                .padding(.horizontal, 13)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(active ? Color.white : Color.white.opacity(0.075))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
            }

            if selectedCategory == "Özel Stüdyo" {
                customStudioView
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                        ForEach(filteredPresets) { preset in
                            AnimationPresetCard(
                                preset: preset,
                                isSelected: ble.activeAnimationPresetID == preset.id
                            ) {
                                ble.applyAnimationPreset(preset)
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 16)
                }
            }

            Divider()
                .overlay(Color.white.opacity(0.08))

            // Persistent live hardware control dock (speed, brightness, direction, engine)
            animationControlDock
                .padding(.horizontal, 22)
                .padding(.vertical, 14)
                .background(Color.white.opacity(0.03))
        }
    }

    private var animationControlDock: some View {
        VStack(spacing: 12) {
            HStack(spacing: 20) {
                // Speed slider
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Label(L("Hız", "Speed"), systemImage: "gauge.with.needle.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.75))
                        Spacer()
                        Text("%\(Int(ble.animationSpeed.rounded()))")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    }
                    GradientSlider(
                        value: Binding(
                            get: { ble.animationSpeed },
                            set: { val in
                                ble.animationSpeed = val
                                ble.updateActiveAnimation(throttled: true)
                            }
                        ),
                        range: 1...100,
                        gradient: LinearGradient(colors: [.blue.opacity(0.6), .cyan, .mint], startPoint: .leading, endPoint: .trailing)
                    )
                }

                // Brightness slider
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Label(L("Parlaklık", "Brightness"), systemImage: "sun.max.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.75))
                        Spacer()
                        Text("%\(Int(ble.animationBrightness.rounded()))")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    }
                    GradientSlider(
                        value: Binding(
                            get: { ble.animationBrightness },
                            set: { val in
                                ble.animationBrightness = val
                                ble.updateActiveAnimation(throttled: true)
                            }
                        ),
                        range: 5...100,
                        gradient: LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                    )
                }
            }

            HStack(spacing: 12) {
                // Direction selector (hardware E5 02 supports 1..6 including 60 FPS native Bounce!)
                HStack(spacing: 5) {
                    Text(L("Yön:", "Dir:"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))

                    directionPill(title: L("İleri", "Fwd"), icon: "arrow.right", dir: 0x01)
                    directionPill(title: L("Geri", "Rev"), icon: "arrow.left", dir: 0x02)
                    directionPill(title: "Bounce", icon: "arrow.left.and.right", dir: 0x05)
                    directionPill(title: L("Merkez", "Center"), icon: "arrow.up.left.and.arrow.down.right", dir: 0x03)
                }

                Spacer()

                // Raw E5 02 hardware engine selector
                HStack(spacing: 8) {
                    Text(L("Motor:", "Engine:"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))

                    Picker("", selection: Binding(
                        get: { ble.animationMode },
                        set: { newMode in
                            ble.animationMode = newMode
                            ble.updateActiveAnimation(throttled: false)
                        }
                    )) {
                        ForEach(HardwareEngineMode.all) { engine in
                            Text(LLabel(engine.name)).tag(engine.id)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 190)
                }
            }
        }
    }

    private func directionPill(title: String, icon: String, dir: UInt8) -> some View {
        let active = (ble.animationDirection == dir)
        return Button {
            ble.animationDirection = dir
            ble.updateActiveAnimation(throttled: false)
        } label: {
            Label(title, systemImage: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(active ? .black : .white.opacity(0.75))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(active ? Color.white : Color.white.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
    }

    private var customStudioView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(L("Kendi Donanım Animasyonunu Tasarla (E5 02)", "Design Custom Hardware Animation (E5 02)"))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)

                // Pattern style picker
                VStack(alignment: .leading, spacing: 8) {
                    Text(L("Desen Tipi", "Pattern Style"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.65))

                    HStack(spacing: 8) {
                        styleOption(L("Akıcı Geçiş", "Smooth Flow"), idx: 0)
                        styleOption(L("Meteor Kuyruğu", "Meteor Tail"), idx: 1)
                        styleOption(L("Renk Takibi", "Color Chase"), idx: 2)
                        styleOption(L("Gökkuşağı", "Rainbow"), idx: 3)
                    }
                }

                // Palette picker (3 customizable color slots)
                VStack(alignment: .leading, spacing: 10) {
                    Text(L("Palet Renkleri (Tıklayıp Değiştir)", "Palette Colors (Click to Pick)"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.65))

                    let paletteOptions: [HSVColor] = [.red, .orange, .amber, .yellow, .green, .mint, .cyan, .sky, .blue, .purple, .magenta, .pureWhite]

                    ForEach(0..<3, id: \.self) { slot in
                        let current: HSVColor = slot < ble.animationPalette.count ? ble.animationPalette[slot] : .cyan
                        HStack(spacing: 10) {
                            Text("\(L("Renk", "Color")) \(slot + 1)")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.7))
                                .frame(width: 52, alignment: .leading)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 7) {
                                    ForEach(paletteOptions, id: \.self) { opt in
                                        let picked = (current == opt)
                                        Button {
                                            while ble.animationPalette.count <= slot {
                                                ble.animationPalette.append(.cyan)
                                            }
                                            ble.animationPalette[slot] = opt
                                            ble.applyCustomAnimation()
                                        } label: {
                                            Circle()
                                                .fill(opt.swiftUIColor)
                                                .frame(width: 24, height: 24)
                                                .overlay(
                                                    Circle().stroke(Color.white, lineWidth: picked ? 2.5 : 0.7)
                                                        .opacity(picked ? 1 : 0.3)
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                }

                // Strip preview bar
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: paletteColors,
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 18)
                    .shadow(color: (ble.animationPalette.first ?? .cyan).vividSwiftUIColor.opacity(0.5), radius: 10)

                Button {
                    ble.applyCustomAnimation()
                } label: {
                    Label(L("Özel Animasyonu LED'e Gönder", "Send Custom Animation to LED"), systemImage: "paperplane.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.white))
                }
                .buttonStyle(.plain)
            }
            .padding(22)
        }
    }

    private func styleOption(_ title: String, idx: Int) -> some View {
        let active = (ble.animationStyleIndex == idx)
        return Button {
            ble.animationStyleIndex = idx
            ble.applyCustomAnimation()
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(active ? .black : .white.opacity(0.75))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(active ? Color.white : Color.white.opacity(0.075))
                )
        }
        .buttonStyle(.plain)
    }
}

struct AnimationPresetCard: View {
    let preset: AnimationPreset
    let isSelected: Bool
    let action: () -> Void

    private var ribbonColors: [Color] {
        preset.previewColors.map { (c: HSVColor) -> Color in
            c.value == 0 ? Color.black.opacity(0.6) : c.swiftUIColor
        }
    }

    private var glowColor: Color {
        let base: Color = preset.previewColors.first?.vividSwiftUIColor ?? Color.cyan
        return base.opacity(isSelected ? 0.85 : 0.35)
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                // Virtual LED strip preview ribbon
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: ribbonColors,
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 10)
                    .shadow(color: glowColor, radius: isSelected ? 8 : 4)

                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(LLabel(preset.name))
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(.white)
                        Text(LLabel(preset.subtitle))
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.58))
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(LLabel(preset.category))
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(isSelected ? 0.11 : 0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(
                                isSelected ? Color.white.opacity(0.65) : Color.white.opacity(0.08),
                                lineWidth: isSelected ? 1.5 : 1
                            )
                    )
            )
        }
        .buttonStyle(.plain)
    }
}
