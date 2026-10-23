import SwiftUI

/// The figure on the photo.
///
/// One flat shape, the way a technical manual draws a climber: a solid body
/// in a single ink, a white casing to lift it off the photograph, and no
/// drawing inside the outline at all. The skeleton used to be laid over the
/// top, bones and joint dots, and it made the figure read as an x-ray of a
/// person rather than as a person. A reader looking at a position wants the
/// position.
///
/// The one colour on it is the contact: a filled mark where a hand or a foot
/// is on a hold, and an open dashed ring where a foot is smearing. That is
/// the whole legend, and it is the thing the picture is about.
struct BetaFigure: View {
    let pose: BetaEngine.Pose
    /// The rect the photo occupies inside the view.
    let rect: CGRect
    /// Arm span in photo units, for sizing the marks.
    let span: Double
    var shape: BetaEngine.Shape = .average

    private func at(_ p: CGPoint) -> CGPoint {
        CGPoint(x: rect.minX + p.x * rect.width, y: rect.minY + p.y * rect.height)
    }

    var body: some View {
        Canvas { ctx, _ in
            // A silhouette: one solid body, the way a climber reads as a
            // shape against a wall. Every part is drawn into the same ink
            // after every part's casing, so the casing is a single line
            // round the outside and nothing shows through inside.
            let unit = rect.width * span
            let build = shape.shoulderWidth / 0.22
            // The navy, not the ultramarine. A whole body filled with the
            // brightest colour in the palette shouts over the photograph it
            // is drawn on; the navy is this app's black and sits on footage
            // the way printed ink sits on paper.
            let ink = Theme.ink
            let casing = Theme.chalk.opacity(0.95)

            func norm(_ p: CGPoint) -> CGPoint {
                CGPoint(x: (p.x - rect.minX) / rect.width, y: (p.y - rect.minY) / rect.height)
            }
            func capsule(_ a: CGPoint, _ b: CGPoint, from wa: Double, to wb: Double) -> Path {
                let p = at(a), q = at(b)
                let dx = q.x - p.x, dy = q.y - p.y
                let len = max(hypot(dx, dy), 0.001)
                let nx = -dy / len, ny = dx / len
                let ra = max(2, unit * wa * build), rb = max(1.5, unit * wb * build)
                var path = Path()
                path.move(to: CGPoint(x: p.x + nx * ra, y: p.y + ny * ra))
                path.addLine(to: CGPoint(x: q.x + nx * rb, y: q.y + ny * rb))
                path.addArc(center: q, radius: rb, startAngle: .radians(atan2(ny, nx)),
                            endAngle: .radians(atan2(ny, nx) + .pi), clockwise: true)
                path.addLine(to: CGPoint(x: p.x - nx * ra, y: p.y - ny * ra))
                path.addArc(center: p, radius: ra, startAngle: .radians(atan2(-ny, -nx)),
                            endAngle: .radians(atan2(-ny, -nx) + .pi), clockwise: true)
                path.closeSubpath()
                return path
            }
            func disc(_ c: CGPoint, _ r: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            }
            // A hand or a shoe: a short capsule running on past the joint
            // in the limb's own direction.
            func tip(_ from: CGPoint, _ joint: CGPoint, length: Double, width: Double) -> Path {
                let f = at(from), j = at(joint)
                let dx = j.x - f.x, dy = j.y - f.y
                let len = max(hypot(dx, dy), 0.001)
                let end = CGPoint(x: j.x + dx / len * unit * length, y: j.y + dy / len * unit * length)
                return capsule(joint, norm(end), from: width, to: width * 0.8)
            }

            var parts: [Path] = []
            // Legs, with knees as joints, and shoes.
            for (knee, foot) in [(pose.leftKnee, pose.leftFoot), (pose.rightKnee, pose.rightFoot)] {
                parts.append(capsule(pose.hips, knee, from: 0.052, to: 0.038))
                parts.append(capsule(knee, foot, from: 0.038, to: 0.026))
                parts.append(disc(at(knee), max(2.5, unit * 0.038 * build)))
                parts.append(tip(knee, foot, length: 0.045, width: 0.024))
            }
            // The trunk: shoulders, a waist, hips.
            let ls = at(pose.leftShoulder), rs = at(pose.rightShoulder), hp = at(pose.hips)
            let shoulderR = max(3.5, unit * 0.04 * build)
            let hipHalf = max(4, unit * shape.hipWidth / 2)
            let neckMid = CGPoint(x: (ls.x + rs.x) / 2, y: (ls.y + rs.y) / 2)
            let down = CGPoint(x: hp.x - neckMid.x, y: hp.y - neckMid.y)
            let waist = CGPoint(x: neckMid.x + down.x * 0.62, y: neckMid.y + down.y * 0.62)
            let waistHalf = hipHalf * 0.8
            let across = CGPoint(x: rs.x - ls.x, y: rs.y - ls.y)
            let acrossLen = max(hypot(across.x, across.y), 0.001)
            let ax = across.x / acrossLen, ay = across.y / acrossLen
            var trunk = Path()
            trunk.move(to: CGPoint(x: ls.x - ax * shoulderR, y: ls.y - ay * shoulderR))
            trunk.addLine(to: CGPoint(x: rs.x + ax * shoulderR, y: rs.y + ay * shoulderR))
            trunk.addCurve(to: CGPoint(x: hp.x + ax * hipHalf, y: hp.y + ay * hipHalf),
                           control1: CGPoint(x: rs.x + ax * shoulderR * 0.8 + down.x * 0.35, y: rs.y + ay * shoulderR * 0.8 + down.y * 0.35),
                           control2: CGPoint(x: waist.x + ax * waistHalf, y: waist.y + ay * waistHalf))
            trunk.addArc(center: hp, radius: hipHalf, startAngle: .radians(atan2(ay, ax)),
                         endAngle: .radians(atan2(ay, ax) + .pi), clockwise: false)
            trunk.addCurve(to: CGPoint(x: ls.x - ax * shoulderR, y: ls.y - ay * shoulderR),
                           control1: CGPoint(x: waist.x - ax * waistHalf, y: waist.y - ay * waistHalf),
                           control2: CGPoint(x: ls.x - ax * shoulderR * 0.8 + down.x * 0.35, y: ls.y - ay * shoulderR * 0.8 + down.y * 0.35))
            trunk.closeSubpath()
            parts.append(trunk)
            parts.append(disc(ls, shoulderR))
            parts.append(disc(rs, shoulderR))
            // Arms, with elbows as joints, and hands.
            for (shoulder, elbow, hand) in [(pose.leftShoulder, pose.leftElbow, pose.leftHand),
                                            (pose.rightShoulder, pose.rightElbow, pose.rightHand)] {
                parts.append(capsule(shoulder, elbow, from: 0.036, to: 0.028))
                parts.append(capsule(elbow, hand, from: 0.028, to: 0.02))
                parts.append(disc(at(elbow), max(2, unit * 0.028 * build)))
                parts.append(tip(elbow, hand, length: 0.03, width: 0.02))
            }
            // Neck and head.
            let h = at(pose.head)
            let headR = max(4.5, unit * shape.headRadius)
            let neckTop = CGPoint(x: neckMid.x + (h.x - neckMid.x) * 0.5, y: neckMid.y + (h.y - neckMid.y) * 0.5)
            parts.append(capsule(norm(neckMid), norm(neckTop), from: 0.026, to: 0.024))
            parts.append(Path(ellipseIn: CGRect(x: h.x - headR * 0.9, y: h.y - headR * 1.05, width: headR * 1.8, height: headR * 2.1)))
            // A ponytail, as the mark has, swung to the side the body leans
            // away from: out from the back of the head, down past the neck.
            let lean: CGFloat = pose.leftHand.y < pose.rightHand.y ? 1 : -1
            let tailFrom = CGPoint(x: h.x + lean * headR * 0.55, y: h.y - headR * 0.35)
            let tailMid = CGPoint(x: h.x + lean * headR * 1.5, y: h.y + headR * 0.9)
            let tailEnd = CGPoint(x: h.x + lean * headR * 1.25, y: h.y + headR * 2.4)
            parts.append(capsule(norm(tailFrom), norm(tailMid), from: 0.02, to: 0.016))
            parts.append(capsule(norm(tailMid), norm(tailEnd), from: 0.016, to: 0.006))

            for p in parts { ctx.stroke(p, with: .color(casing), style: StrokeStyle(lineWidth: 4, lineJoin: .round)) }
            for p in parts { ctx.fill(p, with: .color(ink)) }

            // The contact points, which are the only marks on the figure.
            let contactR = max(3.5, unit * 0.026)
            var contacts: [CGPoint] = [at(pose.leftHand), at(pose.rightHand)]
            if pose.leftFootOnHold { contacts.append(at(pose.leftFoot)) }
            if pose.rightFootOnHold { contacts.append(at(pose.rightFoot)) }
            for c in contacts {
                ctx.fill(disc(c, contactR), with: .color(Theme.accent))
                ctx.stroke(disc(c, contactR), with: .color(casing), style: StrokeStyle(lineWidth: 1.5))
            }

            // A smearing foot is marked, so the difference from a foot on
            // a hold is visible without a legend.
            for (foot, onHold) in [(pose.leftFoot, pose.leftFootOnHold), (pose.rightFoot, pose.rightFootOnHold)] where !onHold {
                let r = max(5, unit * 0.035)
                ctx.stroke(disc(at(foot), r), with: .color(casing),
                           style: StrokeStyle(lineWidth: 3.5, dash: [4, 4]))
                ctx.stroke(disc(at(foot), r), with: .color(Theme.accent),
                           style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
            }
        }
        .allowsHitTesting(false)
    }
}

/// Play and scrub through the stances.
struct BetaScrubber: View {
    @Binding var t: Double
    @Binding var playing: Bool
    let stances: Int

    private var stance: Int { min(stances, Int((t * Double(max(stances - 1, 1))).rounded()) + 1) }

    var body: some View {
        HStack(spacing: 12) {
            Button {
                if t >= 0.999 { t = 0 }
                playing.toggle()
            } label: {
                Image(systemName: playing ? "pause.fill" : "play.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Theme.button, in: Circle())
            }
            .buttonStyle(.plain)

            Slider(value: $t, in: 0...1) { editing in
                if editing { playing = false }
            }
            .tint(Theme.accent)

            Text("\(stance) of \(stances)")
                .font(Theme.mono(12, weight: .medium))
                .foregroundStyle(Theme.ink2)
                .frame(minWidth: 52, alignment: .trailing)
        }
        .onReceive(Timer.publish(every: 1.0 / 30, on: .main, in: .common).autoconnect()) { _ in
            guard playing else { return }
            // About two seconds a stance.
            t += (1.0 / 30) / (2.0 * Double(max(stances - 1, 1)))
            if t >= 1 { t = 1; playing = false }
        }
    }
}
