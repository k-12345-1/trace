import Foundation
import CoreGraphics

/// The climber's body, as paths, with no view attached.
///
/// It lived inside `BetaFigure` and could only be looked at by running the
/// app. It is here so the audit harness draws the same body the app does,
/// because the figure was wrong in ways that only showed at real size on a
/// real wall and a port of it would have drifted.
///
/// ## Why it read as a blob
///
/// Three faults, all structural rather than a matter of proportion: the
/// lengths were already close to a real body, arm 0.38 of a span, thigh
/// 0.245, torso 0.30.
///
/// Both thighs were drawn from `pose.hips`, one point, so the pelvis had no
/// width and the two legs left the trunk from the same vertex, which fuses
/// them into a tent. A body has two hip joints about a hip's width apart,
/// and the shoulders were already done that way.
///
/// The head sat half a neck above the shoulder line, so with the arms up it
/// was swallowed by them.
///
/// And every part's white casing was stroked before any part was filled, so
/// the casing survived only on the outside and every boundary inside the
/// figure was painted over: an arm crossing the chest vanished into it. The
/// outline is what separates a limb from the body it lies on, which is what
/// a traced climber has and this did not.
enum FigureGeometry {

    /// One part of the body, with the order to draw it in.
    struct Part {
        let path: CGPath
        /// Parts further from the viewer are drawn first.
        let depth: Int
    }

    static func parts(_ pose: BetaEngine.Pose, rect: CGRect, span: Double,
                      shape: BetaEngine.Shape) -> [Part] {
        func at(_ p: CGPoint) -> CGPoint {
            CGPoint(x: rect.minX + p.x * rect.width, y: rect.minY + p.y * rect.height)
        }
        let unit = rect.width * span
        let build = shape.shoulderWidth / 0.22

        func capsule(_ p: CGPoint, _ q: CGPoint, _ wa: Double, _ wb: Double) -> CGPath {
            let dx = q.x - p.x, dy = q.y - p.y
            let len = max(hypot(dx, dy), 0.001)
            let nx = -dy / len, ny = dx / len
            let ra = max(2, unit * wa * build), rb = max(1.5, unit * wb * build)
            let path = CGMutablePath()
            path.move(to: CGPoint(x: p.x + nx * ra, y: p.y + ny * ra))
            path.addLine(to: CGPoint(x: q.x + nx * rb, y: q.y + ny * rb))
            path.addArc(center: q, radius: rb, startAngle: atan2(ny, nx),
                        endAngle: atan2(ny, nx) + .pi, clockwise: true)
            path.addLine(to: CGPoint(x: p.x - nx * ra, y: p.y - ny * ra))
            path.addArc(center: p, radius: ra, startAngle: atan2(-ny, -nx),
                        endAngle: atan2(-ny, -nx) + .pi, clockwise: true)
            path.closeSubpath()
            return path
        }
        /// A limb segment with a belly: widest a third of the way down the
        /// muscle and narrowing into the joint. A capsule of two widths is a
        /// tube, and a row of tubes is what made this read as machinery
        /// rather than as a leg.
        func limb(_ p: CGPoint, _ q: CGPoint, _ wa: Double, _ wm: Double, _ wb: Double,
                  belly: Double = 0.36) -> CGPath {
            let dx = q.x - p.x, dy = q.y - p.y
            let len = max(hypot(dx, dy), 0.001)
            let nx = -dy / len, ny = dx / len
            let ra = max(1.5, unit * wa * build)
            let rm = max(1.5, unit * wm * build)
            let rb = max(1.2, unit * wb * build)
            let m = CGPoint(x: p.x + dx * belly, y: p.y + dy * belly)
            let path = CGMutablePath()
            path.move(to: CGPoint(x: p.x + nx * ra, y: p.y + ny * ra))
            path.addQuadCurve(to: CGPoint(x: q.x + nx * rb, y: q.y + ny * rb),
                              control: CGPoint(x: m.x + nx * rm * 1.22, y: m.y + ny * rm * 1.22))
            path.addArc(center: q, radius: rb, startAngle: atan2(ny, nx),
                        endAngle: atan2(ny, nx) + .pi, clockwise: true)
            path.addQuadCurve(to: CGPoint(x: p.x - nx * ra, y: p.y - ny * ra),
                              control: CGPoint(x: m.x - nx * rm * 1.22, y: m.y - ny * rm * 1.22))
            path.addArc(center: p, radius: ra, startAngle: atan2(-ny, -nx),
                        endAngle: atan2(-ny, -nx) + .pi, clockwise: true)
            path.closeSubpath()
            return path
        }
        /// A hand or a shoe: its own form, carrying on past the joint in the
        /// limb's direction and turned by `turn` radians, so a foot points
        /// along the floor rather than along the shin.
        func extremity(_ from: CGPoint, _ joint: CGPoint, length: Double,
                       width: Double, turn: Double) -> CGPath {
            let dx = joint.x - from.x, dy = joint.y - from.y
            let len = max(hypot(dx, dy), 0.001)
            let c = cos(turn), s = sin(turn)
            let ux = (dx / len) * c - (dy / len) * s
            let uy = (dx / len) * s + (dy / len) * c
            let end = CGPoint(x: joint.x + ux * unit * length, y: joint.y + uy * unit * length)
            return limb(joint, end, width * 0.85, width, width * 0.62, belly: 0.45)
        }
        func disc(_ c: CGPoint, _ r: CGFloat) -> CGPath {
            CGPath(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2), transform: nil)
        }
        /// A hand or a shoe: a short capsule carrying on past the joint.
        func tip(_ from: CGPoint, _ joint: CGPoint, _ length: Double, _ width: Double) -> CGPath {
            let dx = joint.x - from.x, dy = joint.y - from.y
            let len = max(hypot(dx, dy), 0.001)
            let end = CGPoint(x: joint.x + dx / len * unit * length, y: joint.y + dy / len * unit * length)
            return capsule(joint, end, width, width * 0.8)
        }

        let ls = at(pose.leftShoulder), rs = at(pose.rightShoulder), hp = at(pose.hips)
        let neckMid = CGPoint(x: (ls.x + rs.x) / 2, y: (ls.y + rs.y) / 2)
        let across = CGPoint(x: rs.x - ls.x, y: rs.y - ls.y)
        let acrossLen = max(hypot(across.x, across.y), 0.001)
        let ax = across.x / acrossLen, ay = across.y / acrossLen

        // The two hip joints come from the pose now. They used to be worked
        // out again here, which meant the thigh was drawn from one point and
        // solved from another, and the drawn bone was not the solved one.
        let lHip = at(pose.leftHip), rHip = at(pose.rightHip)
        let hipHalf = max(4, CGFloat(hypot(rHip.x - lHip.x, rHip.y - lHip.y) / 2))

        var out: [Part] = []
        // Legs, each from its own hip.
        for (hip, knee, foot, side) in [(lHip, at(pose.leftKnee), at(pose.leftFoot), -1.0),
                                        (rHip, at(pose.rightKnee), at(pose.rightFoot), 1.0)] {
            // Thigh: thickest at the hip, narrowing into the knee.
            out.append(Part(path: limb(hip, knee, 0.050, 0.052, 0.034, belly: 0.30), depth: 0))
            // Calf: the belly sits high on the shin and runs down to a thin
            // ankle, which is the shape that reads as a lower leg.
            out.append(Part(path: limb(knee, foot, 0.034, 0.040, 0.019, belly: 0.28), depth: 0))
            out.append(Part(path: disc(knee, max(2, unit * 0.034 * build)), depth: 0))
            // The shoe turns off the shin, the way a foot stands on a hold.
            out.append(Part(path: extremity(knee, foot, length: 0.075, width: 0.024,
                                            turn: side * 0.95), depth: 0))
        }

        // The trunk, as two forms rather than one slab: a chest from the
        // shoulders to the waist and a pelvis from the waist to the hips.
        //
        // One quadrilateral with a straight edge across the shoulders and
        // another across the hips is a box, and it read as one. Two forms
        // give the waist an edge of its own, which is where a body narrows
        // and what makes a torso legible as a torso.
        //
        // The trunk spans from outside one shoulder to outside the other, so
        // its top is `shoulderWidth` plus two of these. At 0.04 that came to
        // 0.30 of a span across, against a real shoulder breadth over the
        // deltoids of about 0.24, and it put the top of the disc above the
        // underside of the head, which sank the head into the chest.
        let shoulderR = max(3, unit * 0.022 * build)
        let down = CGPoint(x: hp.x - neckMid.x, y: hp.y - neckMid.y)
        let waistAt = 0.58
        let waist = CGPoint(x: neckMid.x + down.x * waistAt, y: neckMid.y + down.y * waistAt)
        let waistHalf = hipHalf * 0.74
        let shoulderHalf = max(hipHalf, CGFloat(unit * shape.shoulderWidth / 2)) + shoulderR
        let flank = CGPoint(x: neckMid.x + down.x * waistAt * 0.55,
                            y: neckMid.y + down.y * waistAt * 0.55)
        func sideways(_ v: CGPoint, _ half: CGFloat, _ sign: CGFloat) -> CGPoint {
            CGPoint(x: v.x + ax * half * sign, y: v.y + ay * half * sign)
        }
        // Chest: across the shoulders with a slight crown, down each flank
        // into the waist.
        let chest = CGMutablePath()
        chest.move(to: sideways(ls, shoulderR, -1))
        chest.addQuadCurve(to: sideways(rs, shoulderR, 1),
                           control: CGPoint(x: neckMid.x - down.x * 0.10, y: neckMid.y - down.y * 0.10))
        chest.addQuadCurve(to: sideways(waist, waistHalf, 1), control: sideways(flank, shoulderHalf * 0.92, 1))
        chest.addLine(to: sideways(waist, waistHalf, -1))
        chest.addQuadCurve(to: sideways(ls, shoulderR, -1), control: sideways(flank, shoulderHalf * 0.92, -1))
        chest.closeSubpath()
        out.append(Part(path: chest, depth: 1))

        // Pelvis: the waist flaring into the two hips, rounded under.
        let pelvis = CGMutablePath()
        pelvis.move(to: sideways(waist, waistHalf, -1))
        pelvis.addLine(to: sideways(waist, waistHalf, 1))
        pelvis.addQuadCurve(to: rHip, control: sideways(waist, hipHalf * 1.06, 1))
        pelvis.addQuadCurve(to: lHip,
                            control: CGPoint(x: hp.x + down.x * 0.18, y: hp.y + down.y * 0.18))
        pelvis.addQuadCurve(to: sideways(waist, waistHalf, -1), control: sideways(waist, hipHalf * 1.06, -1))
        pelvis.closeSubpath()
        out.append(Part(path: pelvis, depth: 1))

        out.append(Part(path: disc(ls, shoulderR * 1.35), depth: 1))
        out.append(Part(path: disc(rs, shoulderR * 1.35), depth: 1))

        // Neck and head, clear of the shoulder line so raised arms cannot
        // swallow them.
        let hd = at(pose.head)
        let headR = max(4.5, unit * shape.headRadius)
        // The neck reaches the head rather than most of the way to it.
        // Drawn to 0.72 of the distance it left a gap whenever the shoulders
        // sat low, and the head floated off the body on a thread.
        out.append(Part(path: limb(neckMid, hd, 0.028, 0.026, 0.024, belly: 0.5), depth: 1))
        // Lifted clear of the shoulders. A head's top sits about 0.18 of a
        // span above the shoulder line on a real body; drawn where the pose
        // put it, it reached 0.146 and the shoulders ate the rest.
        let lift = headR * 0.55
        let hc = CGPoint(x: hd.x + (hd.x - neckMid.x) / max(hypot(hd.x - neckMid.x, hd.y - neckMid.y), 0.001) * lift,
                         y: hd.y + (hd.y - neckMid.y) / max(hypot(hd.x - neckMid.x, hd.y - neckMid.y), 0.001) * lift)
        out.append(Part(path: CGPath(ellipseIn: CGRect(x: hc.x - headR * 0.88, y: hc.y - headR * 1.08,
                                                       width: headR * 1.76, height: headR * 2.16),
                                     transform: nil), depth: 2))

        // Arms last: in front of the chest, which is where they are.
        for (shoulder, elbow, hand) in [(ls, at(pose.leftElbow), at(pose.leftHand)),
                                        (rs, at(pose.rightElbow), at(pose.rightHand))] {
            // Upper arm: the deltoid near the shoulder, into a narrow elbow.
            out.append(Part(path: limb(shoulder, elbow, 0.032, 0.036, 0.022, belly: 0.26), depth: 3))
            // Forearm: full below the elbow, thin at the wrist.
            out.append(Part(path: limb(elbow, hand, 0.022, 0.028, 0.014, belly: 0.25), depth: 3))
            out.append(Part(path: disc(elbow, max(1.8, unit * 0.022 * build)), depth: 3))
            // The hand, on past the wrist and square to the hold.
            out.append(Part(path: extremity(elbow, hand, length: 0.052, width: 0.019,
                                            turn: 0), depth: 3))
        }
        return out.sorted { $0.depth < $1.depth }
    }
}
