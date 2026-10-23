import Testing
import Foundation
import UIKit
@testable import ClimbingApp

private final class WallToken {}

/// What is true of every route on every real wall, whatever the wall.
@Suite("Scanner invariants on real walls")
struct ScanInvariantTests {
    private func wall(_ name: String) throws -> (CGImage, Bitmap) {
        let url = try #require(Bundle(for: WallToken.self).url(forResource: name, withExtension: "jpg"))
        let image = try #require(UIImage(data: Data(contentsOf: url))?.upright.cgImage)
        return (image, try #require(Bitmap(image, targetWidth: RouteScanner.workingWidth)))
    }

    @Test(arguments: ["gymwall", "wall2", "wall3", "wall4", "wall5", "wall6"])
    func everyRouteIsWellFormed(_ name: String) throws {
        let (image, bmp) = try wall(name)
        let reading = FaceEngine.read(in: bmp)
        let routes = RouteScanner.onTheWall(RouteScanner.palette(in: image), reading: reading, width: bmp.width, height: bmp.height)
        #expect(routes.count >= 4, "\(name): \(routes.count) routes")
        for r in routes {
            #expect(r.holds.count >= RouteScanner.minimumHolds, "\(name) \(r.hex)")
            for h in r.holds {
                // On the picture, hold sized, with a closed outline in its box.
                #expect(h.rect.minX >= 0 && h.rect.minY >= 0 && h.rect.maxX <= 1.001 && h.rect.maxY <= 1.001, "\(name) \(r.hex) \(h.rect)")
                #expect(h.area <= RouteScanner.maxAreaFraction * 2.5, "\(name) \(r.hex) area \(h.area)")
                #expect(h.outline.count >= 3, "\(name) \(r.hex) outline")
                for p in h.outline {
                    #expect(h.rect.insetBy(dx: -0.01, dy: -0.01).contains(p), "\(name) \(r.hex) outline point off its box")
                    #expect(!p.x.isNaN && !p.y.isNaN)
                }
                // On the wall: not above the top, not below the mat.
                #expect(reading.onTheWall(CGPoint(x: h.rect.midX, y: h.rect.midY), width: bmp.width, height: bmp.height), "\(name) \(r.hex) off the wall")
            }
            // No hold drawn twice: a small hold may sit inside a big one's
            // box, a hold in the bay of a snake or on a volume's face, but
            // not on the same centre.
            for (i, a) in r.holds.enumerated() {
                for b in r.holds[(i + 1)...] where i + 1 < r.holds.count {
                    let apart = hypot(a.rect.midX - b.rect.midX, a.rect.midY - b.rect.midY)
                    let nested = a.rect.contains(b.rect) || b.rect.contains(a.rect)
                    #expect(!(nested && apart < RouteScanner.shardCentre), "\(name) \(r.hex) two holds on one spot at \(a.rect.midX), \(a.rect.midY)")
                }
            }
        }
        // Every route's outlines are traced on the photograph, not on the
        // scan. A hold the retrace cannot make out keeps the scan's own
        // outline, which is right but coarse; that has to stay the
        // exception. Measured on the holds, across every colour the wall
        // offers, because the defect it guards against showed up on the
        // dark, the cream and the muted routes while the pink ones were
        // already crisp.
        let wall = RouteScanner.groundColors(in: bmp)
        var refined = 0, total = 0
        for r in routes {
            let crisp = RouteScanner.sharpened(r.holds, in: image, color: r.lab,
                                               against: routes.map(\.lab) + wall)
            refined += zip(r.holds, crisp).filter { $0.outline != $1.outline }.count
            total += r.holds.count
            for (rough, sharp) in zip(r.holds, crisp) {
                // A retrace never moves a hold: it is the same hold, traced
                // closer.
                let apart = hypot(rough.rect.midX - sharp.rect.midX, rough.rect.midY - sharp.rect.midY)
                #expect(apart < max(rough.rect.width, rough.rect.height),
                        "\(name) \(r.hex) a retraced hold moved \(apart)")
                for p in sharp.outline { #expect(!p.x.isNaN && !p.y.isNaN) }
            }
        }
        #expect(Double(refined) / Double(max(total, 1)) >= 0.8,
                "\(name): only \(refined) of \(total) holds were traced on the photograph")

        // The figure stands on the route it is drawn over.
        //
        // The planner puts limbs on holds; the silhouette draws a body. If
        // those two disagree the picture is of somebody climbing a different
        // problem. Measured on these walls a hand is always on its hold and
        // a planted foot always on one; the thing that was wrong was the
        // hold each foot claimed, which is why the claim is gone.
        for r in routes.prefix(2) {
            let crisp = RouteScanner.sharpened(r.holds, in: image, color: r.lab,
                                               against: routes.map(\.lab) + wall)
            guard let line = LineEngine.read(holds: crisp.map(\.rect), starts: [], finishes: [],
                                             outlines: crisp.map(\.outline)),
                  let seq = BetaEngine.read(line: line, shape: .average) else { continue }
            func onAHold(_ p: CGPoint) -> Bool {
                crisp.contains { h in
                    let reach = max(h.rect.width, h.rect.height) * 0.75 + seq.span * 0.04
                    return hypot(p.x - h.rect.midX, p.y - h.rect.midY) <= reach
                }
            }
            // And the body is a body. A limb drawn longer than that limb
            // is is the figure stretching to reach something it cannot,
            // which is the opposite of showing how the route is done.
            // Before the reach check on handed-in feet, legs on these walls
            // came out up to four and a half times a leg.
            let legLength = seq.shape.leg * seq.span
            for (i, pose) in seq.stances.enumerated() {
                for (foot, side) in [(pose.leftFoot, "left"), (pose.rightFoot, "right")] {
                    let reach = hypot(pose.hips.x - foot.x, pose.hips.y - foot.y) / legLength
                    #expect(reach <= 2.0, "\(name) \(r.hex) stance \(i): \(side) leg drawn \(String(format: "%.1f", reach)) times a leg")
                }
                // Arms are bounded rather than enforced: the hands are on
                // their holds by construction and the body is solved from
                // them, so a stance that puts the shoulders too far from a
                // hand draws the arm long. Rejecting those in the search
                // made the plans worse. This holds the worst where it is so
                // it cannot quietly get further.
                let armLength = seq.shape.arm * seq.span
                for (shoulder, hand, side) in [(pose.leftShoulder, pose.leftHand, "left"),
                                               (pose.rightShoulder, pose.rightHand, "right")] {
                    let reach = hypot(shoulder.x - hand.x, shoulder.y - hand.y) / armLength
                    #expect(reach <= BetaEngine.armStretchSeen,
                            "\(name) \(r.hex) stance \(i): \(side) arm drawn \(String(format: "%.1f", reach)) times an arm")
                }
            }
            for (i, pose) in seq.stances.enumerated() {
                #expect(onAHold(pose.leftHand), "\(name) \(r.hex) stance \(i): left hand off the route")
                #expect(onAHold(pose.rightHand), "\(name) \(r.hex) stance \(i): right hand off the route")
                if pose.leftFootOnHold {
                    #expect(onAHold(pose.leftFoot), "\(name) \(r.hex) stance \(i): left foot said to be on a hold is not on one")
                }
                if pose.rightFootOnHold {
                    #expect(onAHold(pose.rightFoot), "\(name) \(r.hex) stance \(i): right foot said to be on a hold is not on one")
                }
            }
        }

        // Two offered colours are not shades of one hue.
        for (i, a) in routes.enumerated() {
            for b in routes[(i + 1)...] where i + 1 < routes.count {
                #expect(a.lab.distance(to: b.lab) > 12, "\(name): \(a.hex) and \(b.hex) are one colour")
            }
        }
    }
}
