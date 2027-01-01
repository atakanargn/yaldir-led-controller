import SwiftUI

/// GPU-cached interactive HSV color wheel shared between macOS and iOS.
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

                let angleRad = hue * .pi / 180.0
                let dist = CGFloat(max(0, min(100, saturation)) / 100.0) * (radius - 13)
                let thumbX = center.x + cos(angleRad) * dist
                let thumbY = center.y + sin(angleRad) * dist

                Circle()
                    .fill(HSVColor(hue: hue, saturation: saturation, value: max(40, brightness)).swiftUIColor)
                    .frame(width: 26, height: 26)
                    .overlay(Circle().stroke(Color.white, lineWidth: 3))
                    .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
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

/// Tactile gradient-track slider shared between macOS and iOS.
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
                    .frame(width: 24, height: 24)
                    .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
                    .offset(x: clamped * (width - 24))
            }
            .frame(height: 28)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        let ratio = max(0, min(1, gesture.location.x / width))
                        value = range.lowerBound + Double(ratio) * (range.upperBound - range.lowerBound)
                    }
            )
        }
        .frame(height: 28)
    }
}

/// Strip preview that observes only its own frame.
struct LiveStripView: View {
    @ObservedObject var frame: StripFrame
    var height: CGFloat = 20

    var body: some View {
        LiveStripBar(colors: frame.colors, height: height)
    }
}

/// Status text that changes with the live frame.
struct LiveReadoutText: View {
    @ObservedObject var frame: StripFrame
    var placeholder: String = " "

    var body: some View {
        Text(frame.readout.isEmpty ? placeholder : frame.readout)
    }
}

/// Ultra-lightweight single-pass GPU Canvas 20-LED strip visualizer (zero SwiftUI view diffing).
struct LiveStripBar: View {
    let colors: [HSVColor]
    var height: CGFloat = 20

    var body: some View {
        Canvas { ctx, size in
            let count = 20
            let spacing: CGFloat = 4
            let cellWidth = max(4, (size.width - spacing * CGFloat(count - 1)) / CGFloat(count))
            let corner = min(4.5, cellWidth * 0.35)

            for idx in 0..<count {
                let col = idx < colors.count ? colors[idx] : .off
                let x = CGFloat(idx) * (cellWidth + spacing)
                let rect = CGRect(x: x, y: 0, width: cellWidth, height: size.height)
                let pill = Path(roundedRect: rect, cornerRadius: corner, style: .continuous)

                if col.value <= 1 {
                    ctx.fill(pill, with: .color(Color.white.opacity(0.06)))
                } else {
                    let swiftColor = col.swiftUIColor
                    let glowRect = rect.insetBy(dx: -2, dy: -2)
                    let glowPath = Path(roundedRect: glowRect, cornerRadius: corner + 2, style: .continuous)
                    ctx.fill(glowPath, with: .color(swiftColor.opacity(0.26)))
                    ctx.fill(pill, with: .color(swiftColor))
                }
            }
        }
        .frame(height: height)
        .padding(7)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.black.opacity(0.42))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Color.white.opacity(0.09), lineWidth: 1))
        )
    }
}
