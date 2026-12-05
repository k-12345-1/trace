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

        // Two hip joints, a hip's width apart, square to the shoulders. The
        // legs hang off these and not off the midpoint between them.
        let hipHalf = max(4, unit * shape.hipWidth / 2)
        let lHip = CGPoint(x: hp.x - ax * hipHalf, y: hp.y - ay * hipHalf)
        let rHip = CGPoint(x: hp.x + ax * hipHalf, y: hp.y + ay * hipHalf)

        var out: [Part] = []
        // Legs, each from its own hip.
        for (hip, knee, foot) in [(lHip, at(pose.leftKnee), at(pose.leftFoot)),
                                  (rHip, at(pose.rightKnee), at(pose.rightFoot))] {
            out.append(Part(path: capsule(hip, knee, 0.050, 0.036), depth: 0))
            out.append(Part(path: capsule(knee, foot, 0.036, 0.025), depth: 0))
            out.append(Part(path: disc(knee, max(2.5, unit * 0.036 * build)), depth: 0))
            out.append(Part(path: tip(knee, foot, 0.045, 0.024), depth: 0))
        }

        // The trunk: shoulders, a waist, and a pelvis with width.
        //
        // The trunk runs from outside one shoulder to outside the other, so
        // its top is `shoulderWidth` plus two of these. At 0.04 that came to
        // 0.30 of a span across, against a real shoulder breadth over the
        // deltoids of about 0.24, and the figure read as a slab. It also put
        // the top of the disc above the underside of the head, which is what
        // sank the head into the chest.
        let shoulderR = max(3, unit * 0.022 * build)
        let down = CGPoint(x: hp.x - neckMid.x, y: hp.y - neckMid.y)
        let waist = CGPoint(x: neckMid.x + down.x * 0.62, y: neckMid.y + down.y * 0.62)
        let waistHalf = hipHalf * 0.78
        let trunk = CGMutablePath()
        trunk.move(to: CGPoint(x: ls.x - ax * shoulderR, y: ls.y - ay * shoulderR))
        trunk.addLine(to: CGPoint(x: rs.x + ax * shoulderR, y: rs.y + ay * shoulderR))
        trunk.addCurve(to: rHip,
                       control1: CGPoint(x: rs.x + ax * shoulderR * 0.8 + down.x * 0.35,
                                         y: rs.y + ay * shoulderR * 0.8 + down.y * 0.35),
                       control2: CGPoint(x: waist.x + ax * waistHalf, y: waist.y + ay * waistHalf))
        trunk.addLine(to: lHip)
        trunk.addCurve(to: CGPoint(x: ls.x - ax * shoulderR, y: ls.y - ay * shoulderR),
                       control1: CGPoint(x: waist.x - ax * waistHalf, y: waist.y - ay * waistHalf),
                       control2: CGPoint(x: ls.x - ax * shoulderR * 0.8 + down.x * 0.35,
                                         y: ls.y - ay * shoulderR * 0.8 + down.y * 0.35))
        trunk.closeSubpath()
        out.append(Part(path: trunk, depth: 1))
        out.append(Part(path: disc(ls, shoulderR), depth: 1))
        out.append(Part(path: disc(rs, shoulderR), depth: 1))

        // Neck and head, clear of the shoulder line so raised arms cannot
        // swallow them.
        let hd = at(pose.head)
        let headR = max(4.5, unit * shape.headRadius)
        let neckTop = CGPoint(x: neckMid.x + (hd.x - neckMid.x) * 0.72,
                              y: neckMid.y + (hd.y - neckMid.y) * 0.72)
        out.append(Part(path: capsule(neckMid, neckTop, 0.024, 0.022), depth: 1))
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
            out.append(Part(path: capsule(shoulder, elbow, 0.035, 0.027), depth: 3))
            out.append(Part(path: capsule(elbow, hand, 0.027, 0.019), depth: 3))
            out.append(Part(path: disc(elbow, max(2, unit * 0.027 * build)), depth: 3))
            out.append(Part(path: tip(elbow, hand, 0.030, 0.020), depth: 3))
        }
        return out.sorted { $0.depth < $1.depth }
    }
}
