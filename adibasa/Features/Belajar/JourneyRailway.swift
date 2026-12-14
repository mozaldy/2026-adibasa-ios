import SwiftUI
import UIKit

struct JourneyRailway: View {
    let unitCount: Int
    let currentIndex: Int
    @Binding var position: CGFloat?
    let moving: Bool

    var body: some View {
        if unitCount > 0 {
            let index = min(max(position ?? CGFloat(currentIndex), 0), CGFloat(unitCount - 1))
            Color.clear
                .aspectRatio(RailwayTrack.width / (RailwayTrack.pitch * CGFloat(unitCount)), contentMode: .fit)
                .overlay {
                    GeometryReader { proxy in
                        let scale = proxy.size.width / RailwayTrack.width
                        Canvas { context, _ in
                            context.scaleBy(x: scale, y: scale)
                            RailwayTrack.draw(in: &context, count: unitCount)
                        }

                        TravelingEngine(index: index, scale: scale, moving: moving)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

struct JourneyLocomotive: View {
    let moving: Bool
    let facingRight: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !moving)) { frame in
            Canvas { context, _ in
                let time = frame.date.timeIntervalSinceReferenceDate
                let bounce = moving ? 0.65 * sin(time * 3.2) : 0
                if moving { context.steam(from: CGPoint(x: 90, y: 41 + bounce), time: time) }
                context.draw(Image(uiImage: EngineArt.emptyCab), at: CGPoint(x: 0, y: bounce), anchor: .topLeading)
                for x: CGFloat in [22, 54, 86] {
                    context.draw(Image(uiImage: EngineArt.wheel), at: CGPoint(x: x, y: 90))
                }
                context.draw(Image(uiImage: EngineArt.rod), at: CGPoint(x: 58, y: 90))
            }
        }
        .frame(width: EngineArt.size.width, height: EngineArt.size.height)
        .background(alignment: .bottom) {
            Ellipse().fill(Color(ink(0x4E2E30)).opacity(0.28))
                .frame(width: 110, height: 13).offset(y: 4)
        }
        .scaleEffect(x: facingRight ? 1 : -1, y: 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

enum RailwayTrack {
    static let width: CGFloat = 360
    static let pitch: CGFloat = 260
    static let firstY: CGFloat = 218
    static let edge: CGFloat = 32
    static let radius: CGFloat = 94
    static let straight = width / 2 - edge - radius
    static let length = 2 * straight + .pi * radius + pitch - 2 * radius

    static func draw(in context: inout GraphicsContext, count: Int) {
        var path = Path()
        path.move(to: CGPoint(x: -14, y: firstY))
        var y = firstY
        for row in 0..<(count - 1) {
            let x = row.isMultiple(of: 2) ? width - edge : edge
            let next = y + pitch
            path.addArc(tangent1End: CGPoint(x: x, y: y),
                        tangent2End: CGPoint(x: x, y: next), radius: radius)
            path.addArc(tangent1End: CGPoint(x: x, y: next),
                        tangent2End: CGPoint(x: width / 2, y: next), radius: radius)
            y = next
        }
        let end = count.isMultiple(of: 2) ? 94.0 : width - 94
        path.addLine(to: CGPoint(x: end, y: y))

        func stroke(_ color: Int, _ width: CGFloat, ties: Bool = false, alpha: Double = 1) {
            context.stroke(path, with: .color(Color(ink(color)).opacity(alpha)),
                           style: StrokeStyle(lineWidth: width, dash: ties ? [4, 5] : []))
        }
        stroke(0x5A442D, 23, alpha: 0.31)
        stroke(0x744831, 20, ties: true)
        stroke(0x354A47, 14)
        stroke(0xFFF0BA, 11)
        stroke(0x564434, 7)
        stroke(0xBD8655, 7, ties: true)

        let buffer = Path(roundedRect: CGRect(x: end - 3, y: y - 15, width: 6, height: 30),
                          cornerRadius: 2)
        context.fill(buffer, with: .color(Color(ink(0x803F27))))
    }

    // Distance is in artboard points along the centerline, measured from Unit 1.
    static func point(at distance: CGFloat) -> CGPoint {
        if distance <= 0 { return CGPoint(x: width / 2 + distance, y: firstY) }
        let row = Int(distance / length)
        let local = distance - CGFloat(row) * length
        let approach = min(local, length - local)
        let arc = max(0, approach - straight)
        let angle = min(.pi / 2, arc / radius)
        let x = min(approach, straight) + radius * sin(angle)
        let y = radius * (1 - cos(angle)) + max(0, arc - .pi / 2 * radius)
        return CGPoint(x: width / 2 + (row.isMultiple(of: 2) ? x : -x),
                       y: firstY + CGFloat(row) * pitch + (local > length / 2 ? pitch - y : y))
    }

    struct Pose {
        let center: CGPoint
        let heading: CGFloat

        func point(_ offset: CGFloat) -> CGPoint {
            CGPoint(x: center.x + cos(heading) * offset, y: center.y + sin(heading) * offset)
        }
    }

    // Each car spans its own pair of axles. A long engine sits a little
    // inside the bend while the short tender can still be on the straight.
    private static func pose(at distance: CGFloat, wheelbase: CGFloat) -> Pose {
        let a = point(at: distance - wheelbase / 2)
        let b = point(at: distance + wheelbase / 2)
        return Pose(center: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2),
                    heading: atan2(b.y - a.y, b.x - a.x))
    }

    static func train(at distance: CGFloat) -> (engine: Pose, tender: Pose) {
        (pose(at: distance + 20, wheelbase: 58), pose(at: distance - 59, wheelbase: 22))
    }
}

private struct TravelingEngine: View, Animatable {
    var index: CGFloat
    let scale: CGFloat
    let moving: Bool

    var animatableData: CGFloat {
        get { index }
        set { index = newValue }
    }

    var body: some View {
        let distance = index * RailwayTrack.length
        let anchor = RailwayTrack.point(at: distance)
        let (engine, tender) = RailwayTrack.train(at: distance)
        ZStack {
            Canvas { context, size in
                context.translateBy(x: size.width / 2, y: size.height / 2)
                context.scaleBy(x: scale, y: scale)
                context.translateBy(x: -anchor.x, y: -anchor.y)
                var link = Path()
                link.move(to: tender.point(12))
                link.addLine(to: engine.point(-44))
                context.stroke(link, with: .color(Color(ink(0x19323A))), lineWidth: 6)
                context.stroke(link, with: .color(Color(ink(0xB69162))), lineWidth: 2)

                context.car(EngineArt.tender, at: tender)
                context.car(EngineArt.overhead, at: engine)
                var drive = context
                drive.translateBy(x: engine.center.x, y: engine.center.y)
                drive.rotate(by: .radians(engine.heading))
                for side: CGFloat in [-1, 1] {
                    let phase = distance / 7 + (side > 0 ? .pi / 2 : 0)
                    for axle: CGFloat in [7, 25, 38] {
                        let tread = CGRect(x: axle + 4 * sin(phase) - 1, y: side * 20 - 1, width: 2, height: 2)
                        drive.fill(Path(tread), with: .color(.white.opacity(0.5)))
                    }
                    drive.draw(Image(uiImage: EngineArt.rod),
                               in: CGRect(x: 2 + 2.2 * cos(phase), y: side * 18 - 2 + sin(phase),
                                          width: 34, height: 4))
                }
            }
            // Keep the passenger upright as the cab rotates around each bend.
            let cab = engine.point(-26)
            JourneyCharacter(role: .passenger, state: .riding, moving: moving, size: 30 * scale)
                .offset(x: (cab.x - anchor.x) * scale, y: (cab.y - anchor.y) * scale)

            if moving {
                let stack = engine.point(27)
                TimelineView(.animation(minimumInterval: 1 / 30)) { frame in
                    Canvas { context, _ in
                        context.steam(from: CGPoint(x: 36, y: 48), time: frame.date.timeIntervalSinceReferenceDate)
                    }
                }
                .frame(width: 72, height: 96)
                .scaleEffect(scale)
                .offset(x: (stack.x - anchor.x) * scale, y: (stack.y - anchor.y) * scale)
            }
        }
        .frame(width: 210 * scale, height: 210 * scale)
        .position(x: anchor.x * scale, y: anchor.y * scale)
        .transaction { $0.animation = nil }
    }
}

private extension GraphicsContext {
    mutating func car(_ image: UIImage, at pose: RailwayTrack.Pose) {
        var layer = self
        layer.addFilter(.shadow(color: .black.opacity(0.32), radius: 1.5, x: 1, y: 3))
        layer.translateBy(x: pose.center.x, y: pose.center.y)
        layer.rotate(by: .radians(pose.heading))
        layer.draw(Image(uiImage: image), at: .zero)
    }

    mutating func steam(from stack: CGPoint, time: TimeInterval) {
        for i in 0..<4 {
            let t = (time / 3.6 + Double(i) / 4).truncatingRemainder(dividingBy: 1)
            let size = 7 + 17 * t
            var puff = self
            puff.opacity = min(1, t * 7) * (1 - t) * 0.95
            puff.draw(Image(uiImage: EngineArt.puff),
                      in: CGRect(x: stack.x - 21 * t * t - size / 2, y: stack.y - 33 * t - size * 0.4,
                                 width: size, height: size * 0.8))
        }
    }
}

private func ink(_ rgb: Int) -> UIColor {
    UIColor(red: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: 1)
}

// Cache the artwork at high resolution for both map and platform views.
private enum EngineArt {
    static let size = CGSize(width: 120, height: 100)
    private static func art(_ size: CGSize = size, _ draw: () -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 4
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in draw() }
    }

    private static func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                            _ r: CGFloat, _ color: Int) {
        ink(color).setFill()
        UIBezierPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r).fill()
    }

    private static func disk(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Int) {
        ink(color).setFill()
        UIBezierPath(ovalIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)).fill()
    }

    private static func stack(_ x: CGFloat) {
        box(x - 6, 42, 12, 18, 2, 0x203840)
        box(x - 3, 44, 3, 13, 1, 0x4D7473)
        box(x - 8, 43, 16, 3, 1, 0xEDA544)
        box(x - 10, 37, 20, 7, 2, 0x1C343C)
        box(x - 9, 38, 18, 2, 1, 0x527E79)
    }

    private static func roof(_ x: CGFloat, width: CGFloat) {
        box(x, 33, width, 8, 4, 0x19323A)
        box(x + 1, 33, width - 2, 5, 2.5, 0x315A5D)
        box(x + 3, 33.5, width - 6, 1.5, 0.75, 0x6C9D8E)
    }

    static let emptyCab = art {
        box(7, 74, 101, 16, 5, 0x203A40)
        box(3, 81, 7, 6, 2, 0x182D38)
        // Empty cab at the platform
        box(7, 37, 61, 43, 5, 0x652822)
        box(9, 38, 57, 41, 4, 0xB13224)
        box(12, 41, 50, 36, 5, 0x7F2823)
        box(13, 42, 48, 34, 4, 0xEFA445)
        box(14, 43, 46, 32, 3, 0xFFEDAE)
        box(15, 44, 44, 30, 2, 0x396466)
        box(11, 75, 51, 3, 1.5, 0xE5582D)
        roof(2, width: 69)

        // Steam dome, stack, boiler and bands
        box(67, 49, 13, 11, 5, 0xAC3722)
        box(68, 49, 11, 7, 3, 0xFFC459)
        stack(90)
        box(59, 56, 50, 26, 6, 0x862B24)
        box(61, 57, 43, 21, 4, 0xE74F2C)
        box(62, 72, 41, 6, 2, 0xC13724)
        for x: CGFloat in [66, 94] {
            box(x, 58, 3, 21, 1, 0xFFAC40)
        }
        box(58, 55, 45, 5, 2, 0xFF9E37)
        box(60, 55.5, 40, 1.5, 0.75, 0xFFDA77)
        box(100, 56, 10, 26, 4, 0x203A40)
        box(101, 58, 3, 19, 1, 0x456A68)
        disk(108, 65, 7.5, 0x783721)
        disk(108, 65, 6.5, 0xFFBD42)
        disk(109, 64.5, 4, 0xFFF7D5)

        // Cowcatcher and running board
        let pilot = UIBezierPath()
        pilot.move(to: CGPoint(x: 100, y: 82))
        pilot.addLine(to: CGPoint(x: 111, y: 82))
        pilot.addLine(to: CGPoint(x: 118, y: 94))
        pilot.addLine(to: CGPoint(x: 104, y: 94))
        pilot.close()
        ink(0xBD3925).setFill()
        pilot.fill()
        box(103, 92, 16, 3, 1.5, 0x782C24)
        box(4, 78, 109, 6, 2, 0x9A4824)
        box(4, 78, 109, 4.5, 2, 0xFFBD4E)
        box(6, 78, 105, 1.5, 0.75, 0xFFE28B)
    }

    // Overhead locomotive faces right. The brass skylight and chimney sit
    // on the centerline, 26 points behind and 27 ahead of the body center.
    static let overhead = art(CGSize(width: 100, height: 46)) {
        box(2, 5, 92, 36, 6, 0x192F36)
        for y: CGFloat in [1, 37] {
            for x: CGFloat in [10, 30, 51, 69, 82] {
                box(x, y, 12, 8, 3, 0x19323A)
                box(x + 2, y + 2, 8, 4, 1, 0x526D6B)
            }
        }
        // Flared pilot and central lamp.
        box(87, 3, 11, 40, 4, 0x752E23)
        box(90, 5, 6, 36, 2, 0xEE562C)
        for y in stride(from: 8, through: 38, by: 5) {
            box(91, CGFloat(y), 6, 2, 1, 0x943125)
        }
        box(86, 3, 4, 40, 2, 0xFFC55E)
        box(89, 16, 11, 14, 5, 0x73361E)
        box(91, 17, 8, 12, 4, 0xFFB743)
        box(95, 19, 4, 8, 2, 0xFFFAD6)

        // Enamel boiler with rounded shading, brass bands and steam dome.
        box(36, 7, 56, 32, 6, 0x702C20)
        box(39, 9, 50, 28, 4, 0xB73423)
        box(40, 10, 48, 24, 4, 0xEA4C27)
        box(40, 13, 48, 15, 4, 0xFF6F32)
        box(41, 14, 45, 3, 1.5, 0xFFAE55)
        for x: CGFloat in [48, 66, 84] {
            box(x, 8, 4, 30, 1, 0xB75B21)
            box(x, 9, 3, 27, 1, 0xFFB231)
            box(x, 12, 3, 8, 1, 0xFFE598)
        }
        box(87, 8, 5, 30, 2, 0x203A40)
        disk(58, 24, 7, 0x9B3622)
        disk(58, 22.5, 6, 0xFFB334)
        disk(57, 21, 3.5, 0xFFE997)
        disk(77, 24, 10.5, 0x832D21)
        disk(77, 22.5, 10, 0x192F36)
        disk(77, 22, 8, 0x527D79)
        disk(77, 23, 6, 0x11242C)
        disk(77, 24, 4, 0x314448)

        // Deep teal roof around an open, brass-rimmed cab.
        box(0, 0, 47, 46, 8, 0x172F36)
        box(2, 2, 43, 40, 6, 0x37706D)
        box(4, 3, 39, 3, 1.5, 0x83B0A1)
        box(4, 37, 39, 4, 2, 0x234D51)
        for x: CGFloat in [5, 42] {
            for y: CGFloat in [8, 37] { disk(x, y, 1.4, 0xFFCE6A) }
        }
        disk(24, 23, 19.5, 0x19323A)
        disk(24, 23, 18, 0xD37A27)
        disk(24, 22, 17, 0xFFD062)
        disk(24, 23, 15, 0xFFF1BE)
    }

    static let tender = art(CGSize(width: 36, height: 36)) {
        box(2, 0, 32, 36, 5, 0x19323A)
        box(0, 2, 36, 32, 5, 0x7B2B22)
        box(1.5, 3.5, 33, 28, 4, 0xED532D)
        box(3, 5, 30, 25, 3, 0xFFB545)
        box(5, 7, 26, 21, 2, 0x162E35)
        for i in 0..<12 {
            let x = CGFloat(9 + i % 4 * 6 + i / 4 % 2)
            let y = CGFloat(11 + i / 4 * 6 + i % 3)
            disk(x, y, 3.7, 0x0F212B)
            disk(x, y - 1, 3, 0x35484B)
            disk(x - 1, y - 2, 1.2, 0x617573)
        }
        for y: CGFloat in [7, 28] { disk(2, y, 2, 0xFFEA91) }
    }

    static let wheel = art(CGSize(width: 20, height: 20)) {
        disk(10, 10, 10, 0x182D38)
        disk(10, 10, 7.5, 0xE49C4A)
        disk(10, 10, 6, 0x853E29)
        for i in 0..<6 {
            let angle = CGFloat(i) * .pi / 3
            disk(10 + 4.5 * cos(angle), 10 + 4.5 * sin(angle), 1.35, 0xE99E4F)
        }
        disk(10, 10, 3, 0xFFD87B)
    }

    static let rod = art(CGSize(width: 70, height: 6)) {
        box(2, 1, 66, 4, 2, 0x93532D)
        box(2, 1, 66, 2.5, 1, 0xFFF0CA)
        for x: CGFloat in [3, 35, 67] {
            disk(x, 3, 3, 0xFFF0CA)
            disk(x, 3, 1.5, 0x78442A)
        }
    }

    static let puff = art(CGSize(width: 20, height: 16)) {
        disk(6, 9, 5.5, 0xFFF9E6)
        disk(13, 9, 6.5, 0xFFF9E6)
        disk(9, 6, 6, 0xFFF9E6)
    }
}
