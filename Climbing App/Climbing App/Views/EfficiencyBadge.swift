import SwiftUI

/// The efficiency grade: five steps, worst to best.
///
/// The color never carries the meaning on its own. The word is always beside
/// it and the filled steps are always countable, so the grade survives being
/// read by someone who cannot tell the ends of the ramp apart, and survives
/// being printed in grey.
struct EfficiencyBadge: View {
    let reading: EfficiencyEngine.Reading
    var compact = false

    private var tint: Color {
        Theme.efficiency[min(max(reading.grade.rawValue - 1, 0), Theme.efficiency.count - 1)]
    }

    var body: some View {
        if compact {
            HStack(spacing: 7) {
                steps(height: 12, width: 5)
                Text(reading.grade.label)
                    .font(Theme.ui(12.5, .semibold))
                    .foregroundStyle(tint)
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(reading.grade.label)
                        .font(Theme.serif(22, .semibold))
                        .foregroundStyle(tint)
                    Spacer(minLength: 0)
                    Text("\(reading.grade.rawValue) of 5")
                        .font(Theme.ui(12.5, .medium)).monospacedDigit()
                        .foregroundStyle(Theme.ink3)
                }
                steps(height: 10, width: nil)
            }
        }
    }

    /// Five blocks, the first N filled. Countable, so the grade is legible
    /// without the color being legible.
    private func steps(height: CGFloat, width: CGFloat?) -> some View {
        HStack(spacing: 4) {
            ForEach(1...5, id: \.self) { i in
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(i <= reading.grade.rawValue ? tint : Theme.surface2)
                    .frame(width: width, height: height)
                    .frame(maxWidth: width == nil ? .infinity : nil)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Efficiency \(reading.grade.rawValue) of 5, \(reading.grade.label)")
    }
}

/// The grade with its working shown.
struct EfficiencyCard: View {
    let reading: EfficiencyEngine.Reading

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("How efficient it was")
            EfficiencyBadge(reading: reading)

            if let worst = reading.worst, worst.contribution > 0.02 {
                Text("Most of it was \(worst.name.lowercased()): \(worst.detail).")
                    .font(Theme.body(14))
                    .foregroundStyle(Theme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // The bars draw each part's cost: how bad that measure is on its
            // own, which is also what the line of text beside it states.
            //
            // There is a real inconsistency on this card and it is recorded
            // here rather than fixed, because fixing it is a design choice
            // and both available fixes trade one oddity for another.
            //
            // The sentence above names the largest *contribution*, which is
            // cost times weight. The bars and the text show the *cost*. On
            // katie0676 that gives "most of it was round trips" above a chart
            // whose longest bar is between moves, 0.45 against 0.33; on
            // katie0672 it names the shorter of two near-equal bars.
            //
            // Drawing the bars from the contribution instead was tried and
            // rendered. It makes the sentence and the chart agree and makes
            // the chart and its own labels disagree: round trips then has the
            // longest bar while its text reads "12% of your travel" against
            // "20% of your travel" on the bar below it, which are the same
            // units and directly comparable. One of the three always
            // disagrees, because the row is showing two quantities and the
            // bar can only be one of them.
            //
            // One fact that both earlier passes over this missed, and that
            // tilts the case: the rows are already ordered by contribution.
            // `EfficiencyEngine.read` ends with
            // `parts.sorted { $0.contribution > $1.contribution }`. So the
            // list is ranked by one quantity and drawn by another, and on
            // katie0676 the first row's bar is visibly shorter than the
            // second's. A bar chart contradicting its own sort order is a
            // plainer fault than two rows that happen to share units showing
            // a smaller percentage with a longer bar, which is what the
            // contribution version produces.
            //
            // So contribution bars are probably the right answer: order, bar
            // and sentence would all agree, and the labels would stay what
            // they are, facts in mixed units rather than a ranked series.
            //
            // So the bars draw the contribution. Order, bar and sentence all
            // say the same thing, and the labels stay what they are.
            //
            // The one cost of it, which was found by rendering and not by
            // reasoning: where two rows happen to share units, the smaller
            // number can carry the longer bar. On katie0676 round trips reads
            // "12% of your travel" above between moves at "20% of your
            // travel". That is real and it is narrower than a ranked list
            // whose ranking its own bars contradict, which is what the cost
            // version does on the same clip.
            let largestPart = reading.components.map(\.contribution).max() ?? 0
            VStack(spacing: 7) {
                ForEach(reading.components) { part in
                    HStack(spacing: 10) {
                        Text(part.name)
                            .font(Theme.ui(13))
                            .foregroundStyle(Theme.ink2)
                            .frame(width: 106, alignment: .leading)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.surface2).frame(height: 6)
                                Capsule().fill(Theme.ink3)
                                    .frame(width: max(2, geo.size.width
                                        * (largestPart > 0 ? part.contribution / largestPart : 0)),
                                           height: 6)
                            }
                            .frame(height: geo.size.height, alignment: .center)
                        }
                        .frame(height: 14)
                        Text(part.detail)
                            .font(Theme.ui(11.5))
                            .foregroundStyle(Theme.ink3)
                            .frame(width: 112, alignment: .trailing)
                            .lineLimit(2)
                    }
                }
            }

            Text(EfficiencyEngine.caveat)
                .font(Theme.ui(12))
                .foregroundStyle(Theme.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .card()
    }
}
