import SwiftUI

enum JourneyPalette {
    static let ink = Color(red: 0.075, green: 0.24, blue: 0.225)
    static let paper = Color(red: 1, green: 0.975, blue: 0.875)
    static let amber = Color(red: 1, green: 0.80, blue: 0.36)
    static let orange = Color(red: 0.81, green: 0.29, blue: 0.11)
    static let green = Color(red: 0.105, green: 0.41, blue: 0.29)
    static let wood = Color(red: 0.40, green: 0.24, blue: 0.13)
}

extension JourneyLandscape {
    var ground: Color {
        switch self {
        case .village: Color(red: 0.66, green: 0.81, blue: 0.34)
        case .city: Color(red: 0.91, green: 0.68, blue: 0.40)
        case .river: Color(red: 0.55, green: 0.76, blue: 0.41)
        case .mountain: Color(red: 0.51, green: 0.68, blue: 0.62)
        case .beach: Color(red: 1, green: 0.86, blue: 0.57)
        }
    }
}

/// Native maps use a 360-point artboard. The illustrated hills extend 20 points
/// below each 260-point row so the next landscape overlaps without a hard seam.
struct JourneyScenery: View {
    let landscape: JourneyLandscape
    let index: Int
    let moving: Bool
    var isArrival = false

    var body: some View {
        ZStack(alignment: .top) {
            Image(decorative: "Journey/" + (isArrival ? "arrival-" : "") + landscape.rawValue)
                .resizable()
            TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !moving)) { timeline in
                Canvas { context, size in
                    let scale = size.width / 360
                    context.scaleBy(x: scale, y: scale)
                    let seconds = moving ? timeline.date.timeIntervalSinceReferenceDate : 0
                    let t = seconds + Double(index) * 7.13
                    if isArrival {
                        weather(&context, t: t, y: 34)
                    } else {
                        scenery(&context, t: t)
                    }
                }
            }
        }
        .aspectRatio(360 / (isArrival ? 225.0 : 280.0), contentMode: .fit)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func weather(_ context: inout GraphicsContext, t: Double, y: CGFloat) {
        context.sprite("cloud", 59 + 42 * sin(t / 9), y, 94, 36)
        context.sprite("cloud", 257 + 55 * sin(t / 13 + 1), y + 10, 74, 28)
    }

    private func scenery(_ c: inout GraphicsContext, t: Double) {
        switch landscape {
        case .village:
            weather(&c, t: t, y: 39)
            c.sprite("palm", 30, 116, 89, 102, angle: sin(t * 0.91) * 0.025)
            for puff in 0..<4 {
                let phase = (t / 4 + Double(puff) / 4).truncatingRemainder(dividingBy: 1)
                let r = 3 + 8 * phase
                let x = 65 + phase * 19 + sin(phase * 6) * 3
                c.fill(Path(ellipseIn: CGRect(x: x - r, y: 119 - 47 * phase - r, width: 2 * r, height: 2 * r)),
                       with: .color(.white.opacity(0.68 * sin(phase * .pi))))
            }
        case .city:
            for shift in [0.0, 8.5] {
                let x = ((t + shift) / 17).truncatingRemainder(dividingBy: 1) * 420 - 30
                c.sprite("car", x, 242, 50, 27)
            }
        case .river:
            let bridgeX = index.isMultiple(of: 2) ? 32.0 : 328.0
            for i in 0..<12 {
                let x = (Double(i * 37) + t * (7 + Double(i % 4))).truncatingRemainder(dividingBy: 380) - 10
                let y = 91 + sin((x - 150) / 70) * 19 + Double(i % 5 - 2) * 10
                c.ripple(x, y, opacity: 0.6 + 0.3 * sin(t + Double(i)))
            }
            c.fill(Path(CGRect(x: bridgeX - 18, y: 20, width: 36, height: 133)), with: .color(JourneyPalette.wood))
            for j in 0..<13 {
                c.fill(Path(CGRect(x: bridgeX - 17, y: CGFloat(22 + j * 10), width: 34, height: 8)),
                       with: .color(.orange.opacity(0.55)))
            }
            let x = index.isMultiple(of: 2) ? 112.0 : 248.0
            c.sprite("wheel", x, 126, 65, 65, angle: t / 4.7)
            c.sprite("boat", x + 12 * sin(t / 6), 72 + sin(t * 1.5) * 2, 55, 46, angle: sin(t) * 0.04)
        case .mountain:
            weather(&c, t: t, y: 62)
            for j in 0..<5 {
                let phase = (t / 1.8 + Double(j) * 0.43).truncatingRemainder(dividingBy: 1)
                c.fill(Path(roundedRect: CGRect(x: 232 + 6 * j, y: 119 + Int(phase * 47), width: 2, height: 12),
                            cornerRadius: 1), with: .color(.white.opacity(sin(phase * .pi))))
            }
        case .beach:
            c.sprite("palm", 135, 77, 92, 105, angle: 0.04 * sin(t))
            c.sprite("palm", 82, 67, 70, 80, angle: 0.04 * sin(t * 0.8))
            for j in 0..<16 {
                let x = Double(j * 53 % 360)
                c.ripple(x + sin(t + x) * 6, 254 + Double(j * 13 % 22) + 2 * cos(t),
                         opacity: 0.55 + 0.35 * sin(t + x))
            }
            c.sprite("boat", 310 + 9 * sin(t / 6), 254 + 2 * sin(t), 48, 40, angle: 0.05 * sin(t * 1.5))
        }
    }
}

extension GraphicsContext {
    func sprite(_ name: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, angle: Double = 0) {
        var c = self
        c.translateBy(x: x, y: y)
        c.rotate(by: .radians(angle))
        c.draw(Image(decorative: "Journey/" + name), in: CGRect(x: -width / 2, y: -height / 2, width: width, height: height))
    }

    func ripple(_ x: CGFloat, _ y: CGFloat, opacity: Double) {
        var path = Path()
        path.move(to: CGPoint(x: x, y: y))
        path.addQuadCurve(to: CGPoint(x: x + 15, y: y), control: CGPoint(x: x + 6, y: y + 3))
        stroke(path, with: .color(.white.opacity(opacity)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
    }
}
