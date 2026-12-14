import CoreGraphics
import Foundation

/// Fits the hold prototypes to the labelled holds and scores the fit honestly.
///
/// The shipped prototypes were written by hand and never checked against a
/// photograph. HoldScore shows where that leaves them: `fill` is guessed at
/// 0.60 to 0.78 when real holds run 0.16 to 0.79 with a median of 0.46, so
/// every hold reads as low-fill, the median hold sits nearest pinches, and
/// the classifier answers pinches 12 times on a set holding 2. It scores 35%
/// where always saying "jugs" scores 38%.
///
/// A prototype is the middle of its class, so the fix is to put it there.
/// Scored leave-one-out: each hold is classified by prototypes fitted to the
/// other 25, because a centroid scored on the holds that formed it tells you
/// nothing you can ship.
enum Refit {
    typealias F = HoldShapeEngine.Features
    typealias HoldType = ClimbNotes.HoldType

    static func run(_ names: [String]) {
        let p = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/holdtypes.json"
        guard let data = FileManager.default.contents(atPath: p),
              let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let routes = top["routes"] as? [[String: Any]]
        else { print("no holdtypes.json"); return }

        // Gather every labelled hold's features once.
        var set: [(f: F, label: HoldType)] = []
        for r in routes {
            guard let wall = r["wall"] as? String,
                  let tap = r["tap"] as? [Double], tap.count == 2,
                  let labels = r["holds"] as? [[String: Any]],
                  let img = WallOutline.image(wall),
                  let bmp = Bitmap(img, targetWidth: RouteScanner.workingWidth)
            else { continue }
            let point = CGPoint(x: tap[0], y: tap[1])
            let (holds, _) = RouteScanner.detectHolds(in: img, sample: point)
            guard holds.count == labels.count else {
                print("\(wall) finds \(holds.count), labels describe \(labels.count): skipped")
                continue
            }
            let sx = Int((Double(bmp.width) * tap[0]).rounded())
            let sy = Int((Double(bmp.height) * tap[1]).rounded())
            let target = bmp.averageLab(around: (sx, sy), radius: 2)
            let feats = HoldShapeEngine.features(of: holds.map(\.rect), colour: target, in: img)
            for (i, lab) in labels.enumerated() {
                guard let raw = lab["type"] as? String,
                      let kind = HoldType(rawValue: raw),
                      i < feats.count, let f = feats[i] else { continue }
                set.append((f, kind))
            }
        }
        guard set.count > 4 else { print("only \(set.count) labelled holds"); return }

        let kinds = Array(Set(set.map(\.label))).sorted { $0.rawValue < $1.rawValue }
        print("\(set.count) labelled holds across \(kinds.count) types")
        for k in kinds { print("   \(k.rawValue): \(set.filter { $0.label == k }.count)") }

        // The baseline to beat is not chance, it is the commonest label.
        let commonest = kinds.max { a, b in
            set.filter { $0.label == a }.count < set.filter { $0.label == b }.count }!
        let alwaysSame = set.filter { $0.label == commonest }.count
        print("\nalways answering \(commonest.rawValue): \(alwaysSame)/\(set.count) "
              + "\(pct(alwaysSame, set.count))")

        // The shipped prototypes, for comparison.
        var shipped = 0
        for h in set where HoldShapeEngine.classify(h.f, prototypes: HoldShapeEngine.defaultPrototypes) == h.label {
            shipped += 1
        }
        print("shipped prototypes:            \(shipped)/\(set.count) \(pct(shipped, set.count))")

        // Fitted, leave-one-out.
        var loo = 0
        for i in set.indices {
            let rest = set.enumerated().filter { $0.offset != i }.map(\.element)
            guard let protos = centroids(rest, kinds) else { continue }
            if HoldShapeEngine.classify(set[i].f, prototypes: protos) == set[i].label { loo += 1 }
        }
        print("fitted, leave-one-out:         \(loo)/\(set.count) \(pct(loo, set.count))")

        // A label on every hold is only worth drawing if it is usually right.
        // The margin between the nearest prototype and the next one says how
        // close the call was, so sweeping it trades how many holds get a
        // label against how often that label is correct.
        print("\nleave-one-out, labelling only when the call is not close:")
        print("  margin  labelled  right  accuracy")
        for cut in [0.0, 0.1, 0.2, 0.3, 0.4, 0.6, 0.8] {
            var shown = 0, correct = 0
            for i in set.indices {
                let rest = set.enumerated().filter { $0.offset != i }.map(\.element)
                guard let protos = centroids(rest, kinds) else { continue }
                let sorted = kinds.compactMap { k -> (HoldType, Double)? in
                    protos[k].map { (k, $0.distance(to: set[i].f)) }
                }.sorted { $0.1 < $1.1 }
                guard sorted.count >= 2, sorted[0].1 > 0 else { continue }
                let margin = (sorted[1].1 - sorted[0].1) / sorted[0].1
                guard margin >= cut else { continue }
                shown += 1
                if sorted[0].0 == set[i].label { correct += 1 }
            }
            print(String(format: "  %.1f     %2d of %d    %2d     %@",
                         cut, shown, set.count, correct, pct(correct, shown) as NSString))
        }

        // The prototypes a fit on everything gives, which is what would ship.
        if let all = centroids(set, kinds) {
            print("\nfitted prototypes:")
            for k in kinds {
                guard let f = all[k] else { continue }
                print(String(format: "   %-8@ size %+.2f  stretch %+.2f  lip %.2f  fill %.2f",
                             k.rawValue as NSString, f.size, f.stretch, f.lip, f.fill))
            }
        }
    }

    private static func pct(_ a: Int, _ b: Int) -> String {
        String(format: "%.0f%%", 100 * Double(a) / Double(max(b, 1)))
    }

    /// The middle of each class. A class with nothing in it gets no prototype,
    /// so it is never guessed, which is right: a type we have no example of
    /// is one we cannot recognise.
    private static func centroids(_ xs: [(f: F, label: HoldType)],
                                  _ kinds: [HoldType]) -> [HoldType: F]? {
        var out: [HoldType: F] = [:]
        for k in kinds {
            let mine = xs.filter { $0.label == k }.map(\.f)
            guard !mine.isEmpty else { continue }
            let n = Double(mine.count)
            out[k] = F(size: mine.reduce(0) { $0 + $1.size } / n,
                       stretch: mine.reduce(0) { $0 + $1.stretch } / n,
                       lip: mine.reduce(0) { $0 + $1.lip } / n,
                       fill: mine.reduce(0) { $0 + $1.fill } / n)
        }
        return out.isEmpty ? nil : out
    }
}
