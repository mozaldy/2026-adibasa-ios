import SwiftUI

/// Native SwiftUI vector scenery matching the 840×414 cafe lesson stage
/// (`docs/learning/cafe.template.html`).
///
/// Both `CafeBackdrop` and `CafeForeground` fill the proposed 840×414 aspect
/// rectangle edge-to-edge without padding, corner radius, text, or controls,
/// preserving exact SVG coordinates (including the straw tip at `(391, 233)`).
struct CafeBackdrop: View {
    init() {}

    var body: some View {
        Canvas(opaque: true) { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let scale = size.width / CafeArt.canvasSize.width
            context.scaleBy(x: scale, y: scale)
            CafeArt.drawBackdrop(&context)
        }
        .aspectRatio(CafeArt.canvasSize, contentMode: .fit)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Foreground table, animated iced-tea glass (straw tip at `(391, 233)`), and
/// potted plant matching the 840×414 cafe lesson stage.
struct CafeForeground: View, Animatable {
    var sipProgress: Double
    var showDrink: Bool

    init(sipProgress: Double = 0, showDrink: Bool = true) {
        self.sipProgress = sipProgress
        self.showDrink = showDrink
    }

    nonisolated var animatableData: Double {
        get { sipProgress }
        set { sipProgress = newValue }
    }

    var body: some View {
        let level = min(max(sipProgress, 0), 1)
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let scale = size.width / CafeArt.canvasSize.width
            context.scaleBy(x: scale, y: scale)
            CafeArt.drawForeground(&context, sipProgress: level, showDrink: showDrink)
        }
        .aspectRatio(CafeArt.canvasSize, contentMode: .fit)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Vector Art Primitives

private enum CafeArt {
    static let canvasSize = CGSize(width: 840, height: 414)

    // MARK: Gradients

    private static let wallGradient = Gradient(colors: [
        hex(0xEDB97B),
        hex(0xFFE9B4)
    ])

    private static let skyGradient = Gradient(colors: [
        hex(0x90CFC9),
        hex(0xFFF4C1)
    ])

    private static let woodGradient = Gradient(colors: [
        hex(0xA7603A),
        hex(0x753D2C)
    ])

    private static let glowGradient = Gradient(colors: [
        hex(0xFFF2A6),
        hex(0xFFE98B, opacity: 0)
    ])

    private static let tableGradient = Gradient(colors: [
        hex(0xE4A05D),
        hex(0xFFCE82)
    ])

    private static let glassGradient = Gradient(stops: [
        .init(color: hex(0xFFFBDF, opacity: 0.92), location: 0.0),
        .init(color: hex(0xFDF8DB, opacity: 0.53), location: 0.4),
        .init(color: hex(0xF7EFF1, opacity: 0.87), location: 1.0)
    ])

    private static let teaGradient = Gradient(colors: [
        hex(0xFFC232),
        hex(0xEB6B1F)
    ])

    // MARK: Precomputed Reusable Paths

    private static let windowArchPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 26, y: 285))
        path.addLine(to: CGPoint(x: 26, y: 123))
        // In SwiftUI's y-down coordinates, clockwise: false sweeps upward from 180° through 270° (y = -25) to 360°.
        path.addArc(
            center: CGPoint(x: 174, y: 123),
            radius: 148,
            startAngle: .degrees(180),
            endAngle: .degrees(360),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: 322, y: 285))
        path.closeSubpath()
        return path
    }()

    private static let hillsPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 32, y: 202))
        path.addQuadCurve(to: CGPoint(x: 137, y: 155), control: CGPoint(x: 86, y: 112))
        path.addQuadCurve(to: CGPoint(x: 245, y: 154), control: CGPoint(x: 188, y: 198))
        path.addQuadCurve(to: CGPoint(x: 314, y: 123), control: CGPoint(x: 302, y: 110))
        path.addLine(to: CGPoint(x: 314, y: 283))
        path.addLine(to: CGPoint(x: 32, y: 283))
        path.closeSubpath()
        return path
    }()

    private static let houseBodyPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 33, y: 211))
        path.addLine(to: CGPoint(x: 106, y: 152))
        path.addLine(to: CGPoint(x: 172, y: 211))
        path.addLine(to: CGPoint(x: 162, y: 211))
        path.addLine(to: CGPoint(x: 162, y: 260))
        path.addLine(to: CGPoint(x: 33, y: 260))
        path.closeSubpath()
        return path
    }()

    private static let houseRoofPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 30, y: 210))
        path.addLine(to: CGPoint(x: 100, y: 149))
        path.addLine(to: CGPoint(x: 120, y: 149))
        path.addLine(to: CGPoint(x: 187, y: 210))
        path.closeSubpath()
        return path
    }()

    private static let foliagePath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 32, y: 252))
        path.addQuadCurve(to: CGPoint(x: 82, y: 214), control: CGPoint(x: 43, y: 176))
        path.addQuadCurve(to: CGPoint(x: 131, y: 201), control: CGPoint(x: 93, y: 172))
        path.addQuadCurve(to: CGPoint(x: 177, y: 228), control: CGPoint(x: 166, y: 181))
        path.addQuadCurve(to: CGPoint(x: 242, y: 190), control: CGPoint(x: 207, y: 164))
        path.addQuadCurve(to: CGPoint(x: 315, y: 144), control: CGPoint(x: 253, y: 125))
        path.addLine(to: CGPoint(x: 315, y: 274))
        path.addLine(to: CGPoint(x: 32, y: 274))
        path.closeSubpath()
        return path
    }()

    private static let windowMuntinsPath: Path = {
        var path = Path()
        path.addRect(CGRect(x: 164, y: 0, width: 13, height: 269))
        path.addRect(CGRect(x: 26, y: 124, width: 292, height: 10))
        return path
    }()

    private static let sunbeamsPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 153, y: 4))
        path.addLine(to: CGPoint(x: 167, y: 4))
        path.addLine(to: CGPoint(x: 63, y: 278))
        path.addLine(to: CGPoint(x: 33, y: 278))
        path.addLine(to: CGPoint(x: 33, y: 220))
        path.closeSubpath()

        path.move(to: CGPoint(x: 193, y: 0))
        path.addLine(to: CGPoint(x: 226, y: 0))
        path.addLine(to: CGPoint(x: 127, y: 273))
        path.addLine(to: CGPoint(x: 91, y: 273))
        path.closeSubpath()
        return path
    }()

    private static let tilePetalsPath: Path = {
        var path = Path()
        // Top-left petal
        path.move(to: CGPoint(x: 0, y: 0))
        path.addQuadCurve(to: CGPoint(x: 24, y: 24), control: CGPoint(x: 24, y: 0))
        path.addQuadCurve(to: CGPoint(x: 0, y: 0), control: CGPoint(x: 0, y: 24))
        // Top-right petal
        path.move(to: CGPoint(x: 48, y: 0))
        path.addQuadCurve(to: CGPoint(x: 24, y: 24), control: CGPoint(x: 24, y: 0))
        path.addQuadCurve(to: CGPoint(x: 48, y: 0), control: CGPoint(x: 48, y: 24))
        // Bottom-left petal
        path.move(to: CGPoint(x: 0, y: 48))
        path.addQuadCurve(to: CGPoint(x: 24, y: 24), control: CGPoint(x: 24, y: 48))
        path.addQuadCurve(to: CGPoint(x: 0, y: 48), control: CGPoint(x: 0, y: 24))
        // Bottom-right petal
        path.move(to: CGPoint(x: 48, y: 48))
        path.addQuadCurve(to: CGPoint(x: 24, y: 24), control: CGPoint(x: 24, y: 48))
        path.addQuadCurve(to: CGPoint(x: 48, y: 48), control: CGPoint(x: 48, y: 24))
        return path
    }()

    private static let tileDotPath = Path(ellipseIn: CGRect(x: 21, y: 21, width: 6, height: 6))

    private static let leafDarkPath: Path = {
        var path = Path()
        path.move(to: .zero)
        path.addQuadCurve(to: CGPoint(x: -4, y: -86), control: CGPoint(x: -36, y: -32))
        path.addQuadCurve(to: .zero, control: CGPoint(x: 23, y: -48))
        path.closeSubpath()
        return path
    }()

    private static let leafLightPath: Path = {
        var path = Path()
        path.move(to: .zero)
        path.addQuadCurve(to: CGPoint(x: -4, y: -86), control: CGPoint(x: -5, y: -45))
        path.addQuadCurve(to: .zero, control: CGPoint(x: 23, y: -48))
        path.closeSubpath()
        return path
    }()

    private static let potBodyPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: -37, y: -12))
        path.addLine(to: CGPoint(x: 37, y: -12))
        path.addLine(to: CGPoint(x: 28, y: 42))
        path.addLine(to: CGPoint(x: -28, y: 42))
        path.closeSubpath()
        return path
    }()

    private static let potHighlightPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: -24, y: -10))
        path.addLine(to: CGPoint(x: 14, y: -10))
        path.addLine(to: CGPoint(x: 12, y: 41))
        path.addLine(to: CGPoint(x: -17, y: 41))
        path.closeSubpath()
        return path
    }()

    private static let potRimPath = Path(
        roundedRect: CGRect(x: -42, y: -15, width: 84, height: 14),
        cornerRadius: 5,
        style: .circular
    )

    private static let mugHandlePath = Path(ellipseIn: CGRect(x: 8, y: -8, width: 20, height: 20))

    private static let mugBodyPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: -20, y: -11))
        path.addLine(to: CGPoint(x: 20, y: -11))
        path.addQuadCurve(to: CGPoint(x: 7, y: 19), control: CGPoint(x: 20, y: 19))
        path.addLine(to: CGPoint(x: -7, y: 19))
        path.addQuadCurve(to: CGPoint(x: -20, y: -11), control: CGPoint(x: -20, y: 19))
        path.closeSubpath()
        return path
    }()

    private static let mugShadePath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: -20, y: -11))
        path.addLine(to: CGPoint(x: -13, y: -11))
        path.addQuadCurve(to: CGPoint(x: -4, y: 19), control: CGPoint(x: -11, y: 9))
        path.addQuadCurve(to: CGPoint(x: -20, y: -11), control: CGPoint(x: -20, y: 20))
        path.closeSubpath()
        return path
    }()

    private static let mugSaucerPath = Path(
        roundedRect: CGRect(x: -26, y: 18, width: 52, height: 5),
        cornerRadius: 2,
        style: .circular
    )

    private static let lightCordPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: -110))
        path.addLine(to: CGPoint(x: 0, y: -25))
        return path
    }()

    private static let lightShadePath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: -52, y: 13))
        path.addQuadCurve(to: CGPoint(x: 0, y: -25), control: CGPoint(x: -42, y: -25))
        path.addQuadCurve(to: CGPoint(x: 52, y: 13), control: CGPoint(x: 42, y: -25))
        path.closeSubpath()
        return path
    }()

    private static let lightBandsPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: -41, y: 0))
        path.addQuadCurve(to: CGPoint(x: 41, y: 0), control: CGPoint(x: 0, y: -14))
        path.move(to: CGPoint(x: -30, y: -13))
        path.addQuadCurve(to: CGPoint(x: 30, y: -13), control: CGPoint(x: 0, y: -21))
        return path
    }()

    private static let shelfShadowLinesPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 540, y: 115))
        path.addLine(to: CGPoint(x: 840, y: 115))
        path.move(to: CGPoint(x: 540, y: 210))
        path.addLine(to: CGPoint(x: 840, y: 210))
        return path
    }()

    private static let shelfLipLinesPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 536, y: 106))
        path.addLine(to: CGPoint(x: 840, y: 106))
        path.move(to: CGPoint(x: 536, y: 202))
        path.addLine(to: CGPoint(x: 840, y: 202))
        return path
    }()

    private static let boothLinesPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 301))
        path.addLine(to: CGPoint(x: 840, y: 301))
        path.move(to: CGPoint(x: 0, y: 336))
        path.addLine(to: CGPoint(x: 840, y: 336))
        return path
    }()

    private static let tableLinesPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 333))
        path.addLine(to: CGPoint(x: 840, y: 333))
        path.move(to: CGPoint(x: 0, y: 367))
        path.addLine(to: CGPoint(x: 840, y: 367))
        path.move(to: CGPoint(x: 0, y: 408))
        path.addLine(to: CGPoint(x: 840, y: 408))
        return path
    }()

    private static let glassShadowPath = Path(ellipseIn: CGRect(x: 252, y: 373, width: 142, height: 22))
    private static let coasterPath = Path(ellipseIn: CGRect(x: 268, y: 369, width: 110, height: 20))

    private static let glassBodyPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 279, y: 265))
        path.addLine(to: CGPoint(x: 367, y: 265))
        path.addLine(to: CGPoint(x: 358, y: 374))
        path.addQuadCurve(to: CGPoint(x: 288, y: 374), control: CGPoint(x: 323, y: 386))
        path.closeSubpath()
        return path
    }()

    /// Straw path ending at exact tip `(391, 233)`.
    private static let strawPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 313, y: 359))
        path.addLine(to: CGPoint(x: 344, y: 251))
        path.addQuadCurve(to: CGPoint(x: 350, y: 245), control: CGPoint(x: 345, y: 246))
        path.addLine(to: CGPoint(x: 391, y: 233))
        return path
    }()

    private static let teaSurfacePath = Path(ellipseIn: CGRect(x: 285, y: 278, width: 76, height: 12))

    private static let iceCubeLeftPath = Path(
        roundedRect: CGRect(x: 294, y: 280, width: 20, height: 21),
        cornerRadius: 5,
        style: .circular
    )

    private static let iceCubeRightPath = Path(
        roundedRect: CGRect(x: 323, y: 282, width: 17, height: 17),
        cornerRadius: 4,
        style: .circular
    )

    private static let glassHighlightPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 293, y: 279))
        path.addLine(to: CGPoint(x: 299, y: 358))
        return path
    }()

    private static let glassRimPath = Path(ellipseIn: CGRect(x: 279, y: 259, width: 88, height: 12))
    private static let lemonCirclePath = Path(ellipseIn: CGRect(x: 263, y: 243, width: 42, height: 42))

    private static let lemonSegmentsPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 269, y: 264))
        path.addLine(to: CGPoint(x: 299, y: 264))
        path.move(to: CGPoint(x: 284, y: 249))
        path.addLine(to: CGPoint(x: 284, y: 279))
        path.move(to: CGPoint(x: 273, y: 253))
        path.addLine(to: CGPoint(x: 295, y: 275))
        path.move(to: CGPoint(x: 273, y: 275))
        path.addLine(to: CGPoint(x: 295, y: 253))
        return path
    }()

    // MARK: Backdrop Drawing

    static func drawBackdrop(_ context: inout GraphicsContext) {
        // Wall
        context.fill(
            Path(CGRect(origin: .zero, size: canvasSize)),
            with: .linearGradient(wallGradient, startPoint: .zero, endPoint: CGPoint(x: 0, y: 414))
        )

        // Arched window & exterior landscape
        let windowBounds = windowArchPath.boundingRect
        context.fill(
            windowArchPath,
            with: .linearGradient(
                skyGradient,
                startPoint: CGPoint(x: windowBounds.minX, y: windowBounds.minY),
                endPoint: CGPoint(x: windowBounds.minX, y: windowBounds.maxY)
            )
        )
        context.stroke(windowArchPath, with: .color(hex(0xA0663E)), style: svgStroke(16))

        context.fill(Path(ellipseIn: CGRect(x: 204, y: 38, width: 58, height: 58)), with: .color(hex(0xFFF5B2)))
        context.fill(hillsPath, with: .color(hex(0x7BB09B)))
        context.fill(houseBodyPath, with: .color(hex(0xF4DA9D)))
        context.fill(houseRoofPath, with: .color(hex(0xBF694A)))
        context.fill(foliagePath, with: .color(hex(0x7CA351)))
        context.fill(windowMuntinsPath, with: .color(hex(0xAB7149)))
        context.fill(sunbeamsPath, with: .color(hex(0xFFFAD5, opacity: 0.31)))

        // Right-side shelving unit
        context.fill(Path(CGRect(x: 535, y: 0, width: 305, height: 272)), with: .color(hex(0x975235)))
        context.fill(
            Path(CGRect(x: 548, y: 0, width: 292, height: 255)),
            with: .linearGradient(woodGradient, startPoint: CGPoint(x: 548, y: 0), endPoint: CGPoint(x: 548, y: 255))
        )
        context.stroke(shelfShadowLinesPath, with: .color(hex(0x69392A)), style: svgStroke(21))
        context.stroke(shelfLipLinesPath, with: .color(hex(0xD39056)), style: svgStroke(12))

        // Top shelf mugs
        for x in [592.0, 656.0, 722.0, 787.0] {
            drawMug(&context, x: x, y: 77)
        }

        // Lower shelf canister, mug, and potted plant
        context.fill(
            Path(roundedRect: CGRect(x: 578, y: 141, width: 47, height: 55), cornerRadius: 9, style: .circular),
            with: .color(hex(0xC9834E))
        )
        context.fill(
            Path(roundedRect: CGRect(x: 580, y: 135, width: 43, height: 10), cornerRadius: 4, style: .circular),
            with: .color(hex(0xF6C379))
        )
        context.fill(Path(ellipseIn: CGRect(x: 588, y: 157, width: 26, height: 20)), with: .color(hex(0x6C3D2C)))
        drawMug(&context, x: 673, y: 173)
        drawPlant(&context, x: 776, y: 167, scale: 0.67)

        // Tiled wainscot & wooden rail
        drawTiles(&context, in: CGRect(x: 0, y: 255, width: 840, height: 113))
        context.fill(Path(CGRect(x: 0, y: 249, width: 840, height: 12)), with: .color(hex(0x905130)))

        // Banquette backrest
        context.fill(
            Path(roundedRect: CGRect(x: 0, y: 274, width: 840, height: 79), cornerRadius: 28, style: .circular),
            with: .color(hex(0x85462E))
        )
        context.fill(
            Path(roundedRect: CGRect(x: 0, y: 281, width: 840, height: 64), cornerRadius: 22, style: .circular),
            with: .color(hex(0xB9663D))
        )
        context.stroke(boothLinesPath, with: .color(hex(0x91452E)), style: svgStroke(4))

        // Left potted plant
        drawPlant(&context, x: 71, y: 220, scale: 1.26)

        // Hanging pendant lights (drawn last so their warm glow washes across the room)
        drawLight(&context, x: 205, y: 45)
        drawLight(&context, x: 645, y: 26)
    }

    // MARK: Foreground Drawing

    static func drawForeground(_ context: inout GraphicsContext, sipProgress: Double, showDrink: Bool) {
        // Table surface and plank lines
        let tableRect = CGRect(x: 0, y: 333, width: 840, height: 81)
        context.fill(
            Path(tableRect),
            with: svgLinearGradient(tableGradient, in: tableRect, x1: 0, y1: 0, x2: 0.1, y2: 1)
        )
        context.stroke(tableLinesPath, with: .color(hex(0xBF743D)), style: svgStroke(4))

        if showDrink {
            drawGlassGroup(&context, sipProgress: sipProgress)
        }

        // Foreground table plant on the right
        context.drawLayer { layer in
            layer.translateBy(x: 756, y: 346)
            layer.scaleBy(x: 1.12, y: 1.12)
            layer.fill(Path(ellipseIn: CGRect(x: -63, y: 20, width: 126, height: 20)), with: .color(hex(0xB26938)))
            drawPlant(&layer, x: 0, y: -4, scale: 0.84)
        }
    }

    // MARK: Subcomponents

    private static func drawTiles(_ context: inout GraphicsContext, in rect: CGRect) {
        context.drawLayer { layer in
            layer.clip(to: Path(rect))
            layer.fill(Path(rect), with: .color(hex(0x498273)))

            // patternUnits="userSpaceOnUse" anchors the 48×48 tile grid at (0, 0).
            let tileSize: CGFloat = 48
            let startCol = Int(floor(rect.minX / tileSize))
            let endCol = Int(ceil(rect.maxX / tileSize))
            let startRow = Int(floor(rect.minY / tileSize))
            let endRow = Int(ceil(rect.maxY / tileSize))

            let petalFill = GraphicsContext.Shading.color(hex(0x589582))
            let dotFill = GraphicsContext.Shading.color(hex(0xD1BB79))

            for row in startRow..<endRow {
                let ty = CGFloat(row) * tileSize
                for col in startCol..<endCol {
                    let tx = CGFloat(col) * tileSize
                    var tile = layer
                    tile.translateBy(x: tx, y: ty)
                    tile.fill(tilePetalsPath, with: petalFill)
                    tile.fill(tileDotPath, with: dotFill)
                }
            }
        }
    }

    private static func drawLight(_ context: inout GraphicsContext, x: CGFloat, y: CGFloat) {
        var c = context
        c.translateBy(x: x, y: y)

        c.stroke(lightCordPath, with: .color(hex(0x603B2A)), style: svgStroke(5))
        c.fill(
            Path(ellipseIn: CGRect(x: -86, y: -86, width: 172, height: 172)),
            with: .radialGradient(glowGradient, center: .zero, startRadius: 0, endRadius: 86)
        )
        c.fill(Path(ellipseIn: CGRect(x: -19, y: -7, width: 38, height: 38)), with: .color(hex(0xFFFAAF)))
        c.fill(
            Path(roundedRect: CGRect(x: -10, y: -36, width: 20, height: 19), cornerRadius: 5, style: .circular),
            with: .color(hex(0x643925))
        )
        c.fill(lightShadePath, with: .color(hex(0xA15330)))
        c.stroke(lightShadePath, with: .color(hex(0x743D2B)), style: svgStroke(4))
        c.stroke(lightBandsPath, with: .color(hex(0xDA8A43)), style: svgStroke(5))
        c.fill(
            Path(roundedRect: CGRect(x: -54, y: 9, width: 108, height: 8), cornerRadius: 4, style: .circular),
            with: .color(hex(0x673A28))
        )
    }

    private static func drawLeaf(_ context: inout GraphicsContext, degrees: Double, scale: CGFloat = 1) {
        var c = context
        c.rotate(by: .degrees(degrees))
        if scale != 1 {
            c.scaleBy(x: scale, y: scale)
        }
        c.fill(leafDarkPath, with: .color(hex(0x407D56)))
        c.fill(leafLightPath, with: .color(hex(0x79A557)))
    }

    private static func drawPlant(_ context: inout GraphicsContext, x: CGFloat, y: CGFloat, scale: CGFloat) {
        var c = context
        c.translateBy(x: x, y: y)
        c.scaleBy(x: scale, y: scale)

        drawLeaf(&c, degrees: -64, scale: 0.8)
        drawLeaf(&c, degrees: -27)
        drawLeaf(&c, degrees: 15, scale: 1.15)
        drawLeaf(&c, degrees: 61, scale: 0.8)

        c.fill(potBodyPath, with: .color(hex(0xB75B39)))
        c.fill(potHighlightPath, with: .color(hex(0xDB7951)))
        c.fill(potRimPath, with: .color(hex(0x93482E)))
    }

    private static func drawMug(_ context: inout GraphicsContext, x: CGFloat, y: CGFloat) {
        var c = context
        c.translateBy(x: x, y: y)

        c.stroke(mugHandlePath, with: .color(hex(0xFFF1CC)), style: svgStroke(7))
        c.fill(mugBodyPath, with: .color(hex(0xFFF4D1)))
        c.fill(mugShadePath, with: .color(hex(0xEFBF80)))
        c.fill(mugSaucerPath, with: .color(hex(0xFFF5DC)))
    }

    private static func drawGlassGroup(_ context: inout GraphicsContext, sipProgress: Double) {
        // Cast shadow & coaster
        context.fill(glassShadowPath, with: .color(hex(0xA95426, opacity: 0.5)))
        context.fill(coasterPath, with: .color(hex(0x986239)))
        context.stroke(coasterPath, with: .color(hex(0x7D492E)), style: svgStroke(3))

        // Translucent glass vessel
        context.fill(
            glassBodyPath,
            with: .linearGradient(glassGradient, startPoint: CGPoint(x: 279, y: 265), endPoint: CGPoint(x: 367, y: 265))
        )
        context.stroke(glassBodyPath, with: .color(hex(0x814F30)), style: svgStroke(4))

        // Tea liquid descending with sipProgress (0 = full, 1 = drunk)
        let dropY = CGFloat(sipProgress) * 43
        let top = 283 + dropY
        let left = 285 + CGFloat(sipProgress) * 3
        let right = 646 - left

        var drinkPath = Path()
        drinkPath.move(to: CGPoint(x: left, y: top))
        drinkPath.addLine(to: CGPoint(x: right, y: top))
        drinkPath.addLine(to: CGPoint(x: 354, y: 370))
        drinkPath.addQuadCurve(to: CGPoint(x: 292, y: 370), control: CGPoint(x: 323, y: 379))
        drinkPath.closeSubpath()

        let drinkBounds = drinkPath.boundingRect
        context.fill(
            drinkPath,
            with: .linearGradient(
                teaGradient,
                startPoint: CGPoint(x: drinkBounds.midX, y: drinkBounds.minY),
                endPoint: CGPoint(x: drinkBounds.midX, y: drinkBounds.maxY)
            )
        )

        // Straw (outer outline + inner fill)
        context.stroke(strawPath, with: .color(hex(0xA44734)), style: svgStroke(11, cap: .round))
        context.stroke(strawPath, with: .color(hex(0xFA8058)), style: svgStroke(6, cap: .round))

        // Surface meniscus and floating ice cubes translating vertically with liquid level
        var ice = context
        ice.translateBy(x: 0, y: dropY)
        ice.fill(teaSurfacePath, with: .color(hex(0xFFDA54, opacity: 0.83)))

        let iceColor = GraphicsContext.Shading.color(hex(0xFFF5BD, opacity: 0.8))
        drawRotated(&ice, degrees: 18, around: CGPoint(x: 304, y: 290)) { c in
            c.fill(iceCubeLeftPath, with: iceColor)
        }
        drawRotated(&ice, degrees: -19, around: CGPoint(x: 331, y: 291)) { c in
            c.fill(iceCubeRightPath, with: iceColor)
        }

        // Specular highlight & glass rim
        context.stroke(
            glassHighlightPath,
            with: .color(Color(.sRGB, red: 1, green: 1, blue: 1, opacity: 0.8)),
            style: svgStroke(6, cap: .round)
        )
        context.stroke(glassRimPath, with: .color(hex(0xFFF6D8)), style: svgStroke(4))

        // Citrus garnish on the left rim
        context.fill(lemonCirclePath, with: .color(hex(0xFFEE90)))
        context.stroke(lemonCirclePath, with: .color(hex(0x9AAB39)), style: svgStroke(5))
        context.stroke(lemonSegmentsPath, with: .color(hex(0xDFAD2C)), style: svgStroke(3))
    }

    private static func drawRotated(
        _ context: inout GraphicsContext,
        degrees: Double,
        around pivot: CGPoint,
        _ draw: (inout GraphicsContext) -> Void
    ) {
        var c = context
        c.translateBy(x: pivot.x, y: pivot.y)
        c.rotate(by: .degrees(degrees))
        c.translateBy(x: -pivot.x, y: -pivot.y)
        draw(&c)
    }

    private static func svgLinearGradient(
        _ gradient: Gradient,
        in rect: CGRect,
        x1: CGFloat,
        y1: CGFloat,
        x2: CGFloat,
        y2: CGFloat
    ) -> GraphicsContext.Shading {
        // SVG `gradientUnits="objectBoundingBox"` evaluates the linear gradient in
        // normalized [0, 1]² space and then stretches it to `rect`. Convert that
        // non-uniformly scaled gradient back into exact user-space endpoints.
        let du = x2 - x1
        let dv = y2 - y1
        let normSq = du * du + dv * dv
        let start = CGPoint(x: rect.minX + x1 * rect.width, y: rect.minY + y1 * rect.height)
        guard normSq > 0, rect.width > 0, rect.height > 0 else {
            return .linearGradient(gradient, startPoint: start, endPoint: start)
        }
        let a = du / (rect.width * normSq)
        let b = dv / (rect.height * normSq)
        let denom = a * a + b * b
        let end = CGPoint(x: start.x + a / denom, y: start.y + b / denom)
        return .linearGradient(gradient, startPoint: start, endPoint: end)
    }

    private static func svgStroke(_ width: CGFloat, cap: CGLineCap = .butt) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: cap, lineJoin: .miter, miterLimit: 4)
    }

    private static func hex(_ value: UInt32, opacity: Double = 1) -> Color {
        Color(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255,
            opacity: opacity
        )
    }
}

#Preview("Cafe Stage") {
    VStack(spacing: 16) {
        ZStack {
            CafeBackdrop()
            CafeForeground(sipProgress: 0, showDrink: true)
        }
        .aspectRatio(840.0 / 414.0, contentMode: .fit)

        ZStack {
            CafeBackdrop()
            CafeForeground(sipProgress: 1, showDrink: true)
        }
        .aspectRatio(840.0 / 414.0, contentMode: .fit)

        ZStack {
            CafeBackdrop()
            CafeForeground(sipProgress: 0, showDrink: false)
        }
        .aspectRatio(840.0 / 414.0, contentMode: .fit)
    }
    .padding()
}
