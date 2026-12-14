import SwiftUI

enum LessonMapLayout {
    static let pitch: CGFloat = 125
    static let firstY: CGFloat = 221

    static func pin(_ index: Int) -> CGPoint {
        CGPoint(x: index.isMultiple(of: 2) ? 106 : 254, y: firstY + CGFloat(index) * pitch)
    }

    static func landmarkY(for index: Int, height: CGFloat) -> CGFloat {
        min(pin(index).y + 95, height - 60)
    }

    static func minimumHeight(count: Int) -> CGFloat {
        // Reserve the last landmark even when the ticket grows for a locked lesson.
        pin(max(0, count - 1)).y + pitch
    }
}

/// Below the platform, every turn has a landmark opposite its lesson.
struct LessonPath: View {
    let landscape: JourneyLandscape
    let lessonCount: Int
    let moving: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 18, paused: !moving || landscape == .city)) { timeline in
            Canvas { context, size in
                let t = moving ? timeline.date.timeIntervalSinceReferenceDate : 0
                let scale = size.width / 360
                context.scaleBy(x: scale, y: scale)
                let height = size.height / scale
                guard height > LessonMapLayout.firstY else { return }
                // Fill the viewport with scenery, but connect only real stops.
                let rows = Int(ceil((height - LessonMapLayout.firstY) / LessonMapLayout.pitch))
                if landscape == .beach { beach(&context, height: height, t: t) }
                var path = Path()
                path.move(to: LessonMapLayout.pin(0))
                for i in 0..<rows {
                    let pin = LessonMapLayout.pin(i)
                    let x = pin.x, y = pin.y
                    if height - y >= 110 {
                        drawLandmark(&context, index: i, x: x < 180 ? 57 : 303,
                                     y: LessonMapLayout.landmarkY(for: i, height: height), t: t)
                    }
                    guard i + 1 < lessonCount else { continue }
                    path.addCurve(to: LessonMapLayout.pin(i + 1),
                                  control1: CGPoint(x: x, y: y + 70),
                                  control2: CGPoint(x: 360 - x, y: y + 55))
                }
                guard lessonCount > 1 else { return }
                context.stroke(path, with: .color(JourneyPalette.wood.opacity(0.7)), lineWidth: 41)
                if landscape == .river || landscape == .beach {
                    context.stroke(path, with: .color(JourneyPalette.wood), lineWidth: 34)
                    context.stroke(path, with: .color(Color(red: 0.92, green: 0.66, blue: 0.39)),
                                   style: StrokeStyle(lineWidth: 38, dash: [9, 2]))
                    return
                }
                context.stroke(path, with: .color(Color(red: 1, green: 0.88, blue: 0.62)), lineWidth: 35)
                context.stroke(path, with: .color(JourneyPalette.wood.opacity(0.55)),
                               style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [4, 10]))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func beach(_ c: inout GraphicsContext, height: CGFloat, t: Double) {
        var coast = Path()
        coast.move(to: CGPoint(x: -10, y: 364))
        coast.addCurve(to: CGPoint(x: 370, y: 260),
                       control1: CGPoint(x: 220, y: 405), control2: CGPoint(x: 192, y: 253))
        c.stroke(coast, with: .color(JourneyPalette.paper), lineWidth: 24)
        c.stroke(coast, with: .color(Color(red: 0.41, green: 0.82, blue: 0.74)), lineWidth: 15)
        coast.addLine(to: CGPoint(x: 370, y: height + 150))
        coast.addLine(to: CGPoint(x: -10, y: height + 150))
        coast.closeSubpath()
        c.fill(coast, with: .color(Color(red: 0.13, green: 0.61, blue: 0.71)))
        var sea = c
        sea.clip(to: coast)
        for i in 0..<Int((height - 220) / 6) {
            let x = CGFloat(i * 73 % 366) + 9 * cos(t / 2)
            sea.ripple(x, 275 + CGFloat(i * 6) + 2 * sin(t + x), opacity: 0.68)
        }
    }

    private func drawLandmark(_ c: inout GraphicsContext, index: Int, x: CGFloat, y: CGFloat, t: Double) {
        let inset = index.isMultiple(of: 2) ? 80.0 : -80.0
        switch landscape {
        case .village:
            for row in 0..<5 {
                var terrace = Path()
                let dy = y - 70 + CGFloat(row) * 24
                terrace.move(to: CGPoint(x: -5, y: dy))
                terrace.addCurve(to: CGPoint(x: 365, y: dy),
                                 control1: CGPoint(x: 130, y: dy + 42),
                                 control2: CGPoint(x: 240, y: dy - 42))
                c.stroke(terrace, with: .color(.yellow.opacity(0.38)), lineWidth: 6)
            }
            c.sprite("palm", x + inset * 0.59, y - 19, 89, 102, angle: sin(t + y) * 0.03)
            c.sprite(index.isMultiple(of: 2) ? "home" : "boatHouse", x, y, 110, 80)
        case .city:
            for i in 0..<4 {
                c.fill(Path(CGRect(x: 0, y: y - 68 + CGFloat(i * 31), width: 360, height: 2)),
                       with: .color(.brown.opacity(0.23)))
            }
            c.sprite(index.isMultiple(of: 2) ? "stall" : "boatHouse", x, y, 110, 92)
        case .river:
            if !index.isMultiple(of: 2) {
                c.sprite("palm", x - 37, y - 14, 83, 95, angle: sin(t) * 0.04)
                c.sprite("boatHouse", x, y + 12, 105, 76)
                return
            }
            var river = Path()
            river.move(to: CGPoint(x: 0, y: y))
            river.addQuadCurve(to: CGPoint(x: 360, y: y - 9), control: CGPoint(x: 165, y: y + 40))
            c.stroke(river, with: .color(.mint), lineWidth: 89)
            c.stroke(river, with: .color(.teal), lineWidth: 72)
            for i in 0..<11 {
                c.ripple((t * 12 + CGFloat(i * 34)).truncatingRemainder(dividingBy: 378) - 16,
                         y + CGFloat(i * 23 % 38) - 8, opacity: 0.65)
            }
            c.sprite("boat", 360 - x, y - 8 + 2 * sin(t * 2), 62, 52, angle: 0.04 * sin(t))
            c.sprite("wheel", x, y + 24, 63, 63, angle: t / 4)
        case .mountain:
            c.sprite("pines", x, y, 141, 103, angle: 0.02 * sin(t))
            c.sprite("cloud", 360 - x + 23 * sin(t / 6 + x), y - 40, 117, 43)
        case .beach:
            if index == 0 {
                c.sprite("palm", x - 22, y - 19, 96, 108, angle: sin(t) * 0.05)
                c.sprite("parasol", x + 34, y + 10, 98, 73)
            } else {
                c.sprite("boat", x + 12 * sin(t / 6), y + 2 * sin(t), 82, 69, angle: sin(t) * 0.05)
            }
        }
    }
}
