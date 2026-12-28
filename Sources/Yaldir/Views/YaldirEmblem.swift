import SwiftUI

/// Lightweight vector Seljuk 8-point Turkic star emblem ("Yaldır" Turkuaz + Gold spark).
/// Drawn in a single opaque Canvas pass for zero offscreen blur overhead.
struct YaldirEmblem: View {
    var isLit: Bool = true
    var size: CGFloat = 34

    var body: some View {
        Canvas { ctx, canvasSize in
            let s = min(canvasSize.width, canvasSize.height)
            let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
            let bgRect = CGRect(x: 0.5, y: 0.5, width: s - 1, height: s - 1)
            let bgPath = Path(roundedRect: bgRect, cornerRadius: s * 0.26, style: .continuous)

            ctx.fill(
                bgPath,
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.08, green: 0.10, blue: 0.16),
                        Color(red: 0.04, green: 0.05, blue: 0.09)
                    ]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: s, y: s)
                )
            )

            ctx.stroke(
                bgPath,
                with: .color(Color.white.opacity(isLit ? 0.18 : 0.08)),
                lineWidth: 0.8
            )

            let side = s * 0.44
            let corner = side * 0.1
            let strokeW = max(1.2, s * 0.055)

            // Square 1 (0 deg) - Turkuaz
            let sq1Rect = CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
            let sq1 = Path(roundedRect: sq1Rect, cornerRadius: corner, style: .continuous)
            ctx.stroke(
                sq1,
                with: .linearGradient(
                    Gradient(colors: isLit
                        ? [Color(red: 0.24, green: 0.94, blue: 0.98), Color(red: 0.06, green: 0.62, blue: 0.78)]
                        : [Color.white.opacity(0.28), Color.white.opacity(0.14)]),
                    startPoint: CGPoint(x: sq1Rect.minX, y: sq1Rect.minY),
                    endPoint: CGPoint(x: sq1Rect.maxX, y: sq1Rect.maxY)
                ),
                lineWidth: strokeW
            )

            // Square 2 (45 deg) - Yaldız Gold
            let rot = CGAffineTransform(translationX: center.x, y: center.y)
                .rotated(by: .pi / 4)
                .translatedBy(x: -center.x, y: -center.y)
            let sq2 = sq1.applying(rot)
            ctx.stroke(
                sq2,
                with: .linearGradient(
                    Gradient(colors: isLit
                        ? [Color(red: 1.0, green: 0.90, blue: 0.60), Color(red: 0.84, green: 0.58, blue: 0.22)]
                        : [Color.white.opacity(0.22), Color.white.opacity(0.10)]),
                    startPoint: CGPoint(x: sq1Rect.minX, y: sq1Rect.minY),
                    endPoint: CGPoint(x: sq1Rect.maxX, y: sq1Rect.maxY)
                ),
                lineWidth: strokeW
            )

            // Central curved 4-point Yaldır gleam spark
            let sparkR = s * 0.16
            let cOff = sparkR * 0.14
            var spark = Path()
            let top = CGPoint(x: center.x, y: center.y - sparkR)
            let right = CGPoint(x: center.x + sparkR, y: center.y)
            let bottom = CGPoint(x: center.x, y: center.y + sparkR)
            let left = CGPoint(x: center.x - sparkR, y: center.y)
            spark.move(to: top)
            spark.addQuadCurve(to: right, control: CGPoint(x: center.x + cOff, y: center.y - cOff))
            spark.addQuadCurve(to: bottom, control: CGPoint(x: center.x + cOff, y: center.y + cOff))
            spark.addQuadCurve(to: left, control: CGPoint(x: center.x - cOff, y: center.y + cOff))
            spark.addQuadCurve(to: top, control: CGPoint(x: center.x - cOff, y: center.y - cOff))
            spark.closeSubpath()
            ctx.fill(
                spark,
                with: .color(isLit ? Color(red: 1.0, green: 0.97, blue: 0.84) : Color.white.opacity(0.25))
            )
        }
        .frame(width: size, height: size)
    }
}
