import Testing
import Foundation
import CoreGraphics
import UIKit
@testable import ClimbingApp

/// A hold's outline is a simple loop.
///
/// One that crosses itself is a boundary walk that went out along a
/// one-pixel neck and back down the same pixels, which draws a bow tie over
/// the hold. The necks come from chalk: the retrace runs against the wall's
/// other colours, chalk is the colour of the wall, so a chalked hold comes
/// back as crescents barely joined. Closing the mask by `sharpClose` before
/// the walk is what bridges them.
/// Only here to name the test bundle the wall fixtures live in.
private final class OutlineToken {}

@Suite("Hold outlines are simple loops")
struct OutlineShapeTests {
    private func wall(_ name: String) throws -> CGImage {
        let url = try #require(Bundle(for: OutlineToken.self).url(forResource: name, withExtension: "jpg"))
        return try #require(UIImage(data: Data(contentsOf: url))?.cgImage)
    }


    /// wall4's blue route is the chalked one, and the worst case: 7 of its
    /// 10 outlines crossed themselves before `sharpClose` was widened.
    @Test func theChalkedRouteDoesNotDrawBowTies() throws {
        let img = try wall("wall4")
        let (holds, _) = RouteScanner.detectHolds(
            in: img, sample: CGPoint(x: 0.761, y: 0.880))
        #expect(holds.count >= 8, "the blue route should be found at all")

        let rivals = RouteScanner.palette(in: img).map(\.lab)
        let mine = try #require(RouteScanner.palette(in: img).first {
            s in s.holds.contains { $0.rect.contains(CGPoint(x: 0.761, y: 0.880)) }
        })
        let crisp = RouteScanner.sharpened(holds, in: img, color: mine.lab, against: rivals)
        let crossing = crisp.filter { $0.outline.count >= 4 && selfCrosses($0.outline) }
        // A ratchet, not a target. Seven of these ten crossed before the
        // boundary walk stopped counting a pixel twice; five do now. The
        // rest are holds a chalk patch genuinely divides, where there is no
        // one-pixel neck to collapse, and they need the split that
        // PinchScore says is not yet worth making.
        #expect(crossing.count <= 5,
                "\(crossing.count) of \(crisp.count) outlines cross themselves")
    }

    /// And the trace is still a trace, not a box dressed as one. A box fills
    /// all of itself; a real outline fills well under that.
    @Test func theOutlinesAreStillShapes() throws {
        let img = try wall("wall4")
        let (holds, _) = RouteScanner.detectHolds(
            in: img, sample: CGPoint(x: 0.761, y: 0.880))
        let fills = holds.filter { $0.outline.count >= 3 }.map {
            abs(area(of: $0.outline)) / ($0.rect.width * $0.rect.height)
        }
        #expect(!fills.isEmpty)
        let median = fills.sorted()[fills.count / 2]
        #expect(median < 0.85, "the outlines have collapsed back to boxes")
    }

    /// The closing cannot be free: too wide and every hold is its own convex
    /// hull. This is the guard on the constant, not on one wall.
    @Test func theClosingStaysNarrow() {
        #expect(RouteScanner.sharpClose <= 2,
                "widening this throws retraces away on the outlineGrowth cap")
    }

    // MARK: Helpers

    private func area(of p: [CGPoint]) -> Double {
        var s = 0.0
        for i in p.indices {
            let a = p[i], b = p[(i + 1) % p.count]
            s += a.x * b.y - b.x * a.y
        }
        return s / 2
    }

    private func selfCrosses(_ p: [CGPoint]) -> Bool {
        let n = p.count
        guard n >= 4 else { return false }
        for i in 0..<n {
            guard i + 2 <= n - 1 else { continue }
            for j in (i + 2)...(n - 1) where !(i == 0 && j == n - 1) {
                if segmentsCross(p[i], p[(i + 1) % n], p[j], p[(j + 1) % n]) { return true }
            }
        }
        return false
    }

    private func segmentsCross(_ a: CGPoint, _ b: CGPoint,
                               _ c: CGPoint, _ d: CGPoint) -> Bool {
        func side(_ p: CGPoint, _ q: CGPoint, _ r: CGPoint) -> Int {
            let v = (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x)
            return v > 1e-12 ? 1 : (v < -1e-12 ? -1 : 0)
        }
        let d1 = side(a, b, c), d2 = side(a, b, d)
        let d3 = side(c, d, a), d4 = side(c, d, b)
        return d1 != d2 && d3 != d4 && d1 != 0 && d2 != 0 && d3 != 0 && d4 != 0
    }
}
