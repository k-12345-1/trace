import Foundation
import CoreGraphics
import AppKit
import ImageIO

/// Draws the planner's figure on a real scanned wall, stance by stance, so the
/// body positions can be looked at rather than taken on trust.
enum Silhouette {
    static func run(wall: String, pick: Int) throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: dir + wall + ".jpg") as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return }
        guard let bmp = Bitmap(cg, targetWidth: RouteScanner.workingWidth) else { return }
        let reading = FaceEngine.read(in: bmp)
        let routes = RouteScanner.onTheWall(RouteScanner.palette(in: cg), reading: reading,
                                            width: bmp.width, height: bmp.height)
        guard routes.indices.contains(pick) else { print("no route \(pick)"); return }
        let r = routes[pick]
        let wall0 = RouteScanner.groundColors(in: bmp)
        let holds = RouteScanner.sharpened(r.holds, in: cg, color: r.lab,
                                           against: routes.map(\.lab) + wall0)
        print("  \(wall) route \(r.hex): \(holds.count) holds")

        guard let line = LineEngine.read(holds: holds.map(\.rect), starts: [], finishes: [],
                                         outlines: holds.map(\.outline)) else {
            print("  no line"); return
        }
        let mid = Double(bmp.width) / 2, h = Double(bmp.height)
        let top = reading.top?.y(atX: mid).map { max(0, $0 / h) } ?? 0
        let floor = reading.floor?.y(atX: mid).map { min(1, $0 / h) } ?? 1
        guard let seq = BetaEngine.read(line: line, shape: BetaEngine.Shape.average,
                                        wallHeight: floor - top,
                                        mat: reading.floor != nil ? floor : nil) else {
            print("  no sequence"); return
        }
        let wallH = floor - top
        let gaps = { () -> Double in
            let hands = line.hands.map { CGPoint(x: $0.midX, y: $0.midY) }
            var g: [Double] = []
            for (a, b) in zip(hands, hands.dropFirst()) { g.append(hypot(a.x - b.x, a.y - b.y)) }
            return LineEngine.medianOf(g)
        }()
        let unclamped = gaps * BetaEngine.spansPerGap
        // How tall the drawn body is, against the wall it is drawn on.
        var tallest = 0.0
        for st in seq.stances {
            let low = max(st.leftFoot.y, st.rightFoot.y)
            tallest = max(tallest, low - st.head.y)
        }
        print(String(format: "  %d stances | wall %@ (%.3f) | span %.3f = %.2f of wall | from gaps %.3f (%.2f of wall)%@ | figure %.2f of wall",
                     seq.stances.count,
                     reading.floor != nil && reading.top != nil ? "read" : "PART-READ",
                     wallH, seq.span, seq.span / max(wallH, 1e-9),
                     unclamped, unclamped / max(wallH, 1e-9),
                     abs(unclamped - seq.span) > 1e-6 ? " CLAMPED" : "",
                     tallest / max(wallH, 1e-9)))

        let out = URL(fileURLWithPath: "/private/tmp/claude-501/-Users-katierobinson-Desktop-Lineage-Health/dfec78bb-da0f-4cc1-89f2-ee41b33963c3/scratchpad/judge/figure")
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        // A drawn limb longer than that limb is.
        var overLeg = 0, legs = 0, overArm = 0, arms = 0
        var worstLeg = 1.0, worstArm = 1.0
        let legLen = seq.shape.leg * seq.span, armLen = seq.shape.arm * seq.span
        for st in seq.stances {
            for (hip, knee, foot) in [(st.hips, st.leftKnee, st.leftFoot), (st.hips, st.rightKnee, st.rightFoot)] {
                legs += 1
                let drawn = hypot(hip.x - knee.x, hip.y - knee.y) + hypot(knee.x - foot.x, knee.y - foot.y)
                let direct = hypot(hip.x - foot.x, hip.y - foot.y)
                if direct > legLen * 1.02 { overLeg += 1; worstLeg = max(worstLeg, direct / legLen) }
                _ = drawn
            }
            for (sh, el, hand) in [(st.leftShoulder, st.leftElbow, st.leftHand), (st.rightShoulder, st.rightElbow, st.rightHand)] {
                arms += 1
                let direct = hypot(sh.x - hand.x, sh.y - hand.y)
                if direct > armLen * 1.02 { overArm += 1; worstArm = max(worstArm, direct / armLen) }
                _ = el
            }
        }
        print(String(format: "  legs stretched past a leg: %d/%d (worst %.2fx)   arms past an arm: %d/%d (worst %.2fx)",
                     overLeg, legs, worstLeg, overArm, arms, worstArm))

        // Does a hand or a foot land on a hold at all? The plan assigns
        // limbs to holds; the drawing should put them there.
        let boxes = holds.map(\.rect)
        func nearest(_ p: CGPoint) -> (Int, Double) {
            var best = (0, Double.infinity)
            for (j, b) in boxes.enumerated() {
                let d = hypot(p.x - b.midX, p.y - b.midY)
                if d < best.1 { best = (j, d) }
            }
            return best
        }
        var offHand = 0, hands = 0
        var smears = 0, placed = 0, wrongHold = 0, offItsHold = 0
        var worstHand = 0.0, worstFoot = 0.0
        for st in seq.stances {
            for p in [st.leftHand, st.rightHand] {
                hands += 1
                let (j, d) = nearest(p)
                let reach = max(boxes[j].width, boxes[j].height) * 0.75 + seq.span * 0.04
                if d > reach { offHand += 1; worstHand = max(worstHand, d / seq.span) }
            }
            // Only the feet the plan actually puts on a hold. A nil is a
            // smear, which is meant to be off the holds.
            for (p, onHold) in [(st.leftFoot, st.leftFootOnHold), (st.rightFoot, st.rightFootOnHold)] {
                guard onHold else { smears += 1; continue }
                placed += 1
                let (j, d) = nearest(p)
                let b = boxes[j]
                let reach = max(b.width, b.height) * 0.75 + seq.span * 0.04
                if d > reach { offItsHold += 1; worstFoot = max(worstFoot, d / seq.span) }
            }
        }
        print(String(format: "  hands off: %d/%d (%.0f%%, worst %.2f spans) | feet placed %d, smears %d, off its hold %d (%.0f%%, worst %.2f), nearer another hold %d",
                     offHand, hands, 100 * Double(offHand) / Double(max(hands, 1)), worstHand,
                     placed, smears, offItsHold, 100 * Double(offItsHold) / Double(max(placed, 1)), worstFoot, wrongHold))

        for (i, st) in seq.stances.enumerated() {
            try draw(cg, pose: st, holds: holds.map(\.rect),
                     to: out.appendingPathComponent(String(format: "%@-%02d.png", wall, i)))
        }
        print("  wrote \(seq.stances.count) frames")
    }

    static func draw(_ cg: CGImage, pose: BetaEngine.Pose, holds: [CGRect], to url: URL) throws {
        let W = min(cg.width, 900), H = Int(Double(cg.height) * Double(W) / Double(cg.width))
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H,
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                   isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        let ctx = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.current = ctx
        let c = ctx.cgContext
        c.draw(cg, in: CGRect(x: 0, y: 0, width: W, height: H))
        func at(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * Double(W), y: (1 - p.y) * Double(H)) }

        c.setStrokeColor(NSColor.white.withAlphaComponent(0.9).cgColor)
        c.setLineWidth(2)
        for r in holds {
            c.stroke(CGRect(x: r.minX * Double(W), y: (1 - r.maxY) * Double(H),
                            width: r.width * Double(W), height: r.height * Double(H)))
        }
        c.setLineCap(.round)
        c.setLineWidth(9); c.setStrokeColor(NSColor.white.cgColor)
        for (a, b) in pose.bones { c.move(to: at(a)); c.addLine(to: at(b)); c.strokePath() }
        c.setLineWidth(5); c.setStrokeColor(NSColor.systemBlue.cgColor)
        for (a, b) in pose.bones { c.move(to: at(a)); c.addLine(to: at(b)); c.strokePath() }
        let head = at(pose.head)
        let rad = hypot(at(pose.leftShoulder).x - at(pose.rightShoulder).x,
                        at(pose.leftShoulder).y - at(pose.rightShoulder).y) * 0.42
        c.setFillColor(NSColor.systemBlue.cgColor)
        c.setStrokeColor(NSColor.white.cgColor); c.setLineWidth(4)
        c.addEllipse(in: CGRect(x: head.x - rad, y: head.y - rad, width: rad * 2, height: rad * 2))
        c.drawPath(using: .fillStroke)
        NSGraphicsContext.current = nil
        try rep.representation(using: .png, properties: [:])!.write(to: url)
    }
}

extension Silhouette {
    /// The plan said in words, which is what a climber reads beside the
    /// picture. A sentence that does not match the drawing is as wrong as a
    /// drawing that does not match the wall.
    static func words(wall: String, pick: Int) throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: dir + wall + ".jpg") as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(src, 0, nil),
              let bmp = Bitmap(cg, targetWidth: RouteScanner.workingWidth) else { return }
        let reading = FaceEngine.read(in: bmp)
        let routes = RouteScanner.onTheWall(RouteScanner.palette(in: cg), reading: reading,
                                            width: bmp.width, height: bmp.height)
        guard routes.indices.contains(pick) else { print("no route \(pick)"); return }
        let r = routes[pick]
        let wall0 = RouteScanner.groundColors(in: bmp)
        let holds = RouteScanner.sharpened(r.holds, in: cg, color: r.lab,
                                           against: routes.map(\.lab) + wall0)
        guard let line = LineEngine.read(holds: holds.map(\.rect), starts: [], finishes: [],
                                         outlines: holds.map(\.outline)) else { print("no line"); return }
        let mid = Double(bmp.width) / 2, h = Double(bmp.height)
        let top = reading.top?.y(atX: mid).map { max(0, $0 / h) } ?? 0
        let floor = reading.floor?.y(atX: mid).map { min(1, $0 / h) } ?? 1
        guard let seq = BetaEngine.read(line: line, shape: BetaEngine.Shape.average,
                                        wallHeight: floor - top,
                                        mat: reading.floor != nil ? floor : nil),
              let plan = seq.plan else { print("no plan"); return }
        print("\n\(wall) route #\(r.hex): \(seq.stances.count) stances, \(holds.count) holds")
        for (i, line) in BetaEngine.describe(plan, line: line).enumerated() {
            print(String(format: "  %2d. %@", i + 1, line))
        }
    }
}
