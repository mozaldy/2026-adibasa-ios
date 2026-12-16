import CoreGraphics
import SwiftUI
import Testing
@testable import adibasa

@MainActor
struct CafeSceneryTests {
    private struct Pixel {
        let r: UInt8
        let g: UInt8
        let b: UInt8
        let a: UInt8
    }

    @Test("CafeForeground keeps uniform width/840 scaling when given extra height (840×543)")
    func foregroundUnstretchedInTallContainer() throws {
        let view = CafeForeground(sipProgress: 0, showDrink: true)
            .frame(width: 840, height: 543, alignment: .topLeading)
        let image = try render(view)
        #expect(image.width == 840)
        #expect(image.height == 543)

        // Straw tip remains at exact SVG coordinate (391, 233) with coral inner fill (#FA8058).
        let strawTip = try pixel(in: image, x: 391, y: 233)
        #expect(strawTip.a == 255)
        #expect(strawTip.r >= 235)
        #expect((110...145).contains(strawTip.g))
        #expect((70...105).contains(strawTip.b))

        // Stretched straw location (~233 * 543 / 414 = 305) stays clear.
        #expect(try pixel(in: image, x: 391, y: 305).a == 0)

        // Foreground table spans y = 333..<414 and does not spill into y >= 414.
        #expect(try pixel(in: image, x: 100, y: 320).a == 0)
        let tableUpper = try pixel(in: image, x: 100, y: 350)
        let tableLower = try pixel(in: image, x: 100, y: 400)
        let tableBottom = try pixel(in: image, x: 100, y: 413)
        #expect(tableUpper.a == 255 && tableUpper.r > tableUpper.g && tableUpper.g > tableUpper.b)
        #expect(tableLower.a == 255 && tableLower.r > tableLower.g && tableLower.g > tableLower.b)
        #expect(tableBottom.a == 255)
        #expect(try pixel(in: image, x: 100, y: 420).a == 0)
        #expect(try pixel(in: image, x: 100, y: 480).a == 0)

        // Right-side potted plant foliage remains above the table inside the 414pt stage.
        let plantLeaf = try pixel(in: image, x: 763, y: 299)
        #expect(plantLeaf.a == 255 && plantLeaf.g > plantLeaf.r && plantLeaf.g > plantLeaf.b)
    }

    @Test("CafeBackdrop stays top-aligned at 840×414 inside an over-height 840×543 frame")
    func backdropUnstretchedInTallContainer() throws {
        let view = CafeBackdrop()
            .frame(width: 840, height: 543, alignment: .topLeading)
        let image = try render(view)
        #expect(image.width == 840)
        #expect(image.height == 543)

        // Horizontal window muntin stays centered at y = 129 (#AB7149) rather than stretching down.
        let muntin = try pixel(in: image, x: 280, y: 129)
        #expect(muntin.a == 255)
        #expect((155...185).contains(muntin.r))
        #expect((98...128).contains(muntin.g))
        #expect((58...88).contains(muntin.b))

        // Backdrop fills down to y = 413 and ends cleanly at y = 414.
        #expect(try pixel(in: image, x: 420, y: 413).a == 255)
        #expect(try pixel(in: image, x: 420, y: 420).a == 0)
    }

    @Test("Over-height character sibling in topLeading ZStack preserves uniform scale at scaled widths")
    func overHeightSiblingZStackPreservesAlignment() throws {
        let scale: CGFloat = 0.5
        let stageWidth = 840 * scale
        let stageHeight = 414 * scale
        let characterSize = 512 * 1.06 * scale

        let view = ZStack(alignment: .topLeading) {
            Color.clear.frame(width: characterSize, height: characterSize)
            CafeForeground(sipProgress: 0, showDrink: true)
        }
        .frame(width: stageWidth, height: stageHeight, alignment: .topLeading)
        .clipped()

        let image = try render(view)
        #expect(image.width == Int(stageWidth))
        #expect(image.height == Int(stageHeight))

        // Straw tip scales uniformly to (391 * 0.5, 233 * 0.5) = (195.5, 116.5).
        let strawTip = try pixel(in: image, x: 195, y: 116)
        #expect(strawTip.a == 255)
        #expect(strawTip.r >= 220)
        #expect((100...155).contains(strawTip.g))
        #expect((65...115).contains(strawTip.b))

        // Table stays inside the clipped 207pt stage height (y = 166.5..<207).
        #expect(try pixel(in: image, x: 50, y: 160).a == 0)
        #expect(try pixel(in: image, x: 50, y: 200).a == 255)
    }

    private func render<V: View>(_ view: V) throws -> CGImage {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        return try #require(renderer.cgImage)
    }

    private func pixel(in image: CGImage, x: Int, y: Int) throws -> Pixel {
        let cropped = try #require(image.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)))
        let colorSpace = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        var rgba = [UInt8](repeating: 0, count: 4)
        try rgba.withUnsafeMutableBytes { buffer in
            let baseAddress = try #require(buffer.baseAddress)
            let context = try #require(CGContext(
                data: baseAddress,
                width: 1,
                height: 1,
                bitsPerComponent: 8,
                bytesPerRow: 4,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ))
            context.draw(cropped, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return Pixel(r: rgba[0], g: rgba[1], b: rgba[2], a: rgba[3])
    }
}
