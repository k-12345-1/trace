import Foundation

/// The five weights are inherited numbers like the cut points, and unlike the
/// cut points they have never been looked at. They decide the cost before it
/// ever reaches a cut, so if the ranking of these climbs is not robust to
/// them, the ordering check that the footage did support means less than it
/// seems to.
///
/// This recomputes every clip's cost under the components the engine produced
/// but with the weights replaced, keeping the engine's own rule that
/// components sharing a family are charged once at the worst of them.
enum Weights {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        var parts: [(clip: String, comps: [EfficiencyEngine.Component], cost: Double)] = []
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let m = MetricsEngine.compute(frames: raw)
            guard m.isTrustworthy else { continue }
            let climbing = MetricsEngine.ascent(raw)
            let f = FindingEngine.findings(from: m, frames: climbing)
            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: name, metrics: m, findings: f, frames: raw)
            guard let eff = EfficiencyEngine.read(climb) else { continue }
            parts.append((name, eff.components, eff.cost))
        }
        func cost(_ comps: [EfficiencyEngine.Component], _ w: [String: Double]) -> Double {
            let byFamily = Dictionary(grouping: comps, by: { $0.family }).values
            let total = byFamily.reduce(0.0) { $0 + ($1.map { w[$0.name] ?? $0.weight }.max() ?? 0) }
            let charged = byFamily.reduce(0.0) {
                $0 + ($1.map { $0.cost * (w[$0.name] ?? $0.weight) }.max() ?? 0)
            }
            return total > 0 ? charged / total : 0
        }
        let names5 = parts.first?.comps.map(\.name) ?? []
        // The card says "Most of it was X". If X moves with the weights then
        // a sentence a climber reads is as unsettled as the ranking.
        print("\n── which component the card names as the largest ──")
        func worstName(_ comps: [EfficiencyEngine.Component], _ w: [String: Double]) -> String {
            comps.max { ($0.cost * (w[$0.name] ?? $0.weight)) < ($1.cost * (w[$1.name] ?? $1.weight)) }?
                .name ?? "-"
        }
        var schemes: [(String, [String: Double])] = [("as they are", [:])]
        var flat0: [String: Double] = [:]
        for n in names5 { flat0[n] = 0.2 }
        schemes.append(("all equal", flat0))
        for n in names5 {
            var w: [String: Double] = [:]
            for other in names5 { w[other] = other == n ? 0.40 : 0.15 }
            schemes.append((String(n.prefix(9)) + " heavy", w))
        }
        for p in parts {
            let named = schemes.map { worstName(p.comps, $0.1) }
            let distinct = Set(named)
            print(String(format: "  %-11@ %@%@", p.clip,
                         named.joined(separator: " | "),
                         distinct.count == 1 ? "   STABLE" : "   MOVES"))
        }
        // The grade is what a climber actually reads. A ranking that moves
        // only matters to them if the band moves with it.
        func band(_ c: Double) -> String {
            for (i, cut) in EfficiencyEngine.cuts.enumerated() where c < cut {
                return EfficiencyEngine.Grade(rawValue: 5 - i)?.label ?? "?"
            }
            return "Very inefficient"
        }
        print("\n── the grade each clip is given under different weights ──")
        var schemes2: [(String, [String: Double])] = [("as they are", [:])]
        var flat2: [String: Double] = [:]
        for n in names5 { flat2[n] = 0.2 }
        schemes2.append(("all equal", flat2))
        for n in names5 {
            var w: [String: Double] = [:]
            for other in names5 { w[other] = other == n ? 0.40 : 0.15 }
            schemes2.append((String(n.prefix(13)) + " heavy", w))
        }
        for p in parts {
            let grades = schemes2.map { band(cost(p.comps, $0.1)) }
            let distinct = Set(grades)
            print(String(format: "  %-11@ %-16@ %@", p.clip, grades[0],
                         distinct.count == 1 ? "same under every weighting"
                             : "also: " + Set(grades.dropFirst()).subtracting([grades[0]])
                                 .sorted().joined(separator: ", ")))
        }
        print("\n── the ranking under different weights ──")
        print("  as it is:        " + parts.sorted { $0.cost < $1.cost }
                .map { String(format: "%@ %.2f", String($0.clip.suffix(4)), $0.cost) }.joined(separator: "  "))
        // Every weight equal, which is the most neutral alternative there is.
        var flat: [String: Double] = [:]
        for n in names5 { flat[n] = 0.2 }
        print("  all equal:       " + parts.map { ($0.clip, cost($0.comps, flat)) }
                .sorted { $0.1 < $1.1 }
                .map { String(format: "%@ %.2f", String($0.0.suffix(4)), $0.1) }.joined(separator: "  "))
        // One weight doubled at a time, to see whether any single one can
        // reorder the set on its own.
        for n in names5 {
            var w: [String: Double] = [:]
            for other in names5 { w[other] = other == n ? 0.40 : 0.15 }
            let order = parts.map { ($0.clip, cost($0.comps, w)) }.sorted { $0.1 < $1.1 }
            print(String(format: "  %-15@ ", n + " heavy:")
                  + order.map { String(format: "%@ %.2f", String($0.0.suffix(4)), $0.1) }.joined(separator: "  "))
        }
    }
}
