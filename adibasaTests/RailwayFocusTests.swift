import SwiftUI
import Testing
@testable import adibasa

@MainActor
struct RailwayFocusTests {
    private func position(_ offset: CGFloat, count: Int = 5, height: CGFloat = 600) -> CGFloat? {
        let scroll = ScrollGeometry(
            contentOffset: CGPoint(x: 0, y: offset - 50),
            contentSize: CGSize(width: 360, height: CGFloat(count * 260 + 20)),
            contentInsets: EdgeInsets(top: 50, leading: 0, bottom: 80, trailing: 0),
            containerSize: CGSize(width: 360, height: height + 130)
        )
        return RailwayFocus.position(in: scroll, pitch: 260, count: count)
    }

    @Test("Scroll focus reaches both end stops and clamps overscroll")
    func edges() {
        #expect(position(-45) == 0)
        #expect(position(0) == 0)
        #expect(position(720) == 4)
        #expect(position(780) == 4)
        #expect(position(350) == 2)
        #expect(position(480) == 2.5)
    }

    @Test("The engine moves continuously along the same path in either direction")
    func continuous() throws {
        for height: CGFloat in [240, 600, 960] {
            let travel = Int(1320 - height)
            var previous: CGFloat = 0
            for offset in 0...travel {
                let current = try #require(position(CGFloat(offset), height: height))
                #expect(current >= previous && current - previous < 0.02)
                previous = current
            }
            #expect(previous == 4)
        }
    }

    @Test("Dragging again from an off-center stop starts in the direction of the gesture")
    func restart() {
        for origin: CGFloat in [1.51, 2.0, 2.49] {
            let drag = RailwayFocus(origin: origin, stop: 2)
            #expect(drag.trainPosition(at: origin) == 2)
            #expect(drag.trainPosition(at: origin - 0.01) < 2)
            #expect(drag.trainPosition(at: origin + 0.01) > 2)
            #expect(drag.trainPosition(at: 1) == 1)
            #expect(drag.trainPosition(at: 3.5) == 3.5)
        }
    }

    @Test("Keep the saved stop when all units fit or the map has only one stop")
    func shortRoute() {
        #expect(position(0, count: 1, height: 200) == nil)
        #expect(position(0, count: 2) == nil)
        #expect(position(0, count: 0) == nil)
    }

    @Test("The overhead engine turns from right to down to left and the tender follows")
    func headings() {
        let length = RailwayTrack.length
        #expect(RailwayTrack.train(at: 0).engine.heading == 0)
        let vertical = RailwayTrack.train(at: length / 2 - 20)
        #expect(abs(vertical.engine.heading - .pi / 2) < 0.001)
        #expect(vertical.tender.heading < vertical.engine.heading)
        #expect(abs(RailwayTrack.train(at: length).engine.heading - .pi) < 0.001)
        #expect(abs(RailwayTrack.train(at: 1.5 * length - 20).engine.heading - .pi / 2) < 0.001)
    }

    @Test("Both cars stay inside the map through left and right bends")
    func clearance() {
        for step in 0...1000 {
            let train = RailwayTrack.train(at: CGFloat(step) * RailwayTrack.length / 500)
            for (car, halfLength, halfWidth) in [(train.engine, 50.0, 23.0), (train.tender, 18.0, 18.0)] {
                let extent = abs(cos(car.heading)) * halfLength + abs(sin(car.heading)) * halfWidth
                #expect(car.center.x >= extent && car.center.x + extent <= RailwayTrack.width)
            }
        }
    }
}
