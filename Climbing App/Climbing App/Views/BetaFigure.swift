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
            let unit = rect.width * span
            // The navy, not the ultramarine. A whole body filled with the
            // brightest colour in the palette shouts over the photograph it
            // is drawn on; the navy is this app's black and sits on footage
            // the way printed ink sits on paper.
            let ink = Theme.ink
            let casing = Theme.chalk.opacity(0.95)
            // Pale enough that the outlines on it are the drawing. Filled
            // navy, the figure was one silhouette and read as a blob: an arm
            // across the chest disappeared into it.
            let wash = Theme.blueLight.opacity(0.88)

            func at(_ p: CGPoint) -> CGPoint {
                CGPoint(x: rect.minX + p.x * rect.width, y: rect.minY + p.y * rect.height)
            }
            func disc(_ c: CGPoint, _ r: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            }

            let parts = FigureGeometry.parts(pose, rect: rect, span: span, shape: shape)
            let line = max(1.2, unit * 0.007)
            // A white halo round the whole body first, to lift it off the
            // photograph, then each part filled and outlined in turn, so the
            // boundaries inside the figure survive. Stroking every casing
            // before any fill, which is what this did, leaves the casing only
            // on the outside and paints out every edge within.
            for part in parts {
                ctx.stroke(Path(part.path), with: .color(casing),
                           style: StrokeStyle(lineWidth: line * 3.4, lineCap: .round, lineJoin: .round))
            }
            for part in parts {
                let path = Path(part.path)
                ctx.fill(path, with: .color(wash))
                ctx.stroke(path, with: .color(ink),
                           style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
            }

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
