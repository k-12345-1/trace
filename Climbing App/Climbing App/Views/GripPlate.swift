import SwiftUI

/// A hold, drawn.
///
/// The one part of the climb report that is a picture rather than a number,
/// because what a hold asks of a hand is a shape and a shape is not a thing
/// prose is good at. A technical manual would draw it, so Trace draws it: the
/// wall hatched, the hold filled, the hand outlined on the paper, and exactly
/// one thing in the accent, which is whatever the tip is about.
///
/// The drawings themselves live in GripPlateData.swift and are generated,
/// along with the same six plates on the website, from one file. Two versions
/// of a diagram drift, and a diagram that means one thing in the app and
/// another on the site is worse than no diagram at all.
enum GripPlate {

    enum Ink {
        case ground, surface2, ink, ink3, accent
        var color: Color {
            switch self {
            case .ground:   return Theme.ground
            case .surface2: return Theme.surface2
            case .ink:      return Theme.ink
            case .ink3:     return Theme.ink3
            case .accent:   return Theme.accent
            }
        }
    }

    /// One drawn thing, in a hundred by a hundred box.
    struct Mark {
        let d: String
        let fill: Ink?
        let stroke: Ink?
        let width: CGFloat
        init(_ d: String, fill: Ink? = nil, stroke: Ink? = nil, width: CGFloat = 0) {
            self.d = d; self.fill = fill; self.stroke = stroke; self.width = width
        }
    }

    /// Enough of SVG path data to draw these plates and no more: move, line,
    /// the two axis-aligned lines, a quadratic curve and close, all absolute.
    /// Arcs are deliberately absent. The generator samples them into lines so
    /// that neither this nor the browser has to agree on arc maths.
    static func path(_ d: String) -> Path {
        var tokens: [Substring] = []
        var start = d.startIndex
        var i = d.startIndex
        func flush() {
            if start < i { tokens.append(d[start..<i]) }
            start = d.index(after: i)
        }
        while i < d.endIndex {
            let c = d[i]
            if c.isLetter {
                if start < i { tokens.append(d[start..<i]) }
                tokens.append(d[i...i])
                start = d.index(after: i)
            } else if c == " " || c == "," {
                flush()
            }
            i = d.index(after: i)
        }
        if start < d.endIndex { tokens.append(d[start...]) }

        var p = Path()
        var at = CGPoint.zero
        var sub = CGPoint.zero
        var command: Character = "M"
        var n = 0
        func next() -> CGFloat {
            while n < tokens.count, let v = Double(tokens[n]) { n += 1; return CGFloat(v) }
            return 0
        }
        while n < tokens.count {
            if let c = tokens[n].first, c.isLetter {
                command = c
                n += 1
                if command == "Z" || command == "z" {
                    p.closeSubpath(); at = sub; continue
                }
            }
            // A command letter followed by nothing numeric is a malformed
            // string; stop rather than spin.
            guard n < tokens.count, Double(tokens[n]) != nil else { break }
            switch command {
            case "M":
                at = CGPoint(x: next(), y: next()); sub = at; p.move(to: at)
                // Repeated pairs after an M are line segments, as in SVG.
                command = "L"
            case "L":
                at = CGPoint(x: next(), y: next()); p.addLine(to: at)
            case "H":
                at = CGPoint(x: next(), y: at.y); p.addLine(to: at)
            case "V":
                at = CGPoint(x: at.x, y: next()); p.addLine(to: at)
            case "Q":
                let c = CGPoint(x: next(), y: next())
                at = CGPoint(x: next(), y: next())
                p.addQuadCurve(to: at, control: c)
            default:
                n += 1
            }
        }
        return p
    }
}

/// The plate itself, square, scaled to whatever it is given.
struct GripDiagram: View {
    let hold: ClimbNotes.HoldType

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height) / 100
            let t = CGAffineTransform(translationX: (size.width - 100 * s) / 2,
                                      y: (size.height - 100 * s) / 2)
                .scaledBy(x: s, y: s)
            for mark in GripPlate.marks(for: hold) {
                let p = GripPlate.path(mark.d).applying(t)
                if let fill = mark.fill { ctx.fill(p, with: .color(fill.color)) }
                if let stroke = mark.stroke {
                    ctx.stroke(p, with: .color(stroke.color),
                               style: StrokeStyle(lineWidth: mark.width * s,
                                                  lineCap: .round, lineJoin: .round))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

// MARK: - A tech tip

/// The drawing, what it shows, and then the instruction and the reason.
///
/// In that order on purpose. A climber looking back at a problem they just
/// failed on reads the picture first, and the picture is the part they can
/// act on between burns.
struct TechTipCard: View {
    let note: GripEngine.Note

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 0) {
                GripDiagram(hold: note.hold)
                    .frame(maxWidth: 240)
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .background(Theme.surface)
                Hairline(color: Theme.lineStrong.opacity(0.6))
                Text(GripPlate.caption(for: note.hold))
                    .font(Theme.ui(12.5))
                    .foregroundStyle(Theme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 11)
                    .background(Theme.ground)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Theme.lineStrong, lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 8) {
                MicroLabel(text: note.hold.label)
                Text(note.grip)
                    .font(Theme.serif(17.5, .semibold))
                    .foregroundStyle(Theme.ink)
                Text(note.body)
                    .font(Theme.ui(14))
                    .foregroundStyle(Theme.ink2)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// What a section is and is not, said before it rather than after it.
///
/// Folded shut, because a climber who has read it once should not have to
/// scroll past it every time, and open is one tap away.
struct CautionNote: View {
    let title: String
    let points: [String]
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy(duration: 0.22)) { open.toggle() }
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 12, weight: .semibold))
                    MicroLabel(text: title, color: Theme.accent)
                    Spacer(minLength: 12)
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .semibold))
                        .rotationEffect(.degrees(open ? 45 : 0))
                }
                .foregroundStyle(Theme.accent)
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(open ? "Hide \(title)" : title)

            if open {
                VStack(alignment: .leading, spacing: 11) {
                    ForEach(points, id: \.self) { point in
                        HStack(alignment: .top, spacing: 10) {
                            Circle()
                                .fill(Theme.ink3)
                                .frame(width: 4, height: 4)
                                .padding(.top, 7)
                            Text(point)
                                .font(Theme.ui(13.5))
                                .foregroundStyle(Theme.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.bottom, 16)
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface2)
        .overlay(alignment: .leading) { Rectangle().fill(Theme.accent).frame(width: 3) }
        .clipShape(RoundedRectangle(cornerRadius: Theme.r, style: .continuous))
    }
}
