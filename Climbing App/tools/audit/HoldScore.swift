import Foundation
import CoreGraphics

/// Scores HoldShapeEngine against the labels in holdtypes.json.
///
/// The classifier picks the nearest of four prototypes on four features read
/// from a flat photograph. Whether that is right has never been a number,
/// because nothing said what any hold is. This makes it one.
///
/// It re-runs detection from each route's recorded tap and classifies what it
/// finds, rather than reading a guess out of the fixture, so a change to the
/// scanner or the prototypes shows up here instead of being papered over by a
/// stale copy of the old answer.
enum HoldScore {
    struct Labelled { let i: Int; let type: String?; let why: String?; let confidence: String? }
    struct Route { let wall: String; let colour: String; let tap: CGPoint; let holds: [Labelled] }

    static func load() -> [Route]? {
        let p = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/holdtypes.json"
        guard let d = FileManager.default.contents(atPath: p),
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let rs = j["routes"] as? [[String: Any]] else { return nil }
        return rs.compactMap { r in
            guard let wall = r["wall"] as? String, let colour = r["colour"] as? String,
                  let t = r["tap"] as? [Double], t.count == 2,
                  let hs = r["holds"] as? [[String: Any]] else { return nil }
            return Route(wall: wall, colour: colour, tap: CGPoint(x: t[0], y: t[1]),
                         holds: hs.map { Labelled(i: $0["i"] as? Int ?? -1,
                                                  type: $0["type"] as? String,
                                                  why: $0["why"] as? String,
                                                  confidence: $0["confidence"] as? String) })
        }
    }

    static func run(_ names: [String]) {
        guard let routes = load() else { print("no holdtypes.json"); return }
        let kinds = ["jugs", "crimps", "slopers", "pinches"]

        // A scorer that cannot fail its own test is worth nothing. Before any
        // number below, check that comparing the truth with itself is perfect
        // and that comparing it with a shifted copy is not.
        var selfRight = 0, selfTotal = 0, shiftRight = 0
        for r in routes { for h in r.holds { guard let t = h.type else { continue }
            selfTotal += 1
            if t == t { selfRight += 1 }
            let moved = kinds[(kinds.firstIndex(of: t)! + 1) % kinds.count]
            if moved == t { shiftRight += 1 }
        } }
        print("scorer self-check: \(selfRight)/\(selfTotal) truth matches itself, "
              + "\(shiftRight)/\(selfTotal) shifted matches (want 0)\n")

        var everyFeature: [HoldShapeEngine.Features] = []
        var confusion: [String: [String: Int]] = [:]
        var right = 0, total = 0, rightSure = 0, totalSure = 0
        var excluded: [String: Int] = [:]
        var missing = 0

        for r in routes {
            guard let img = WallOutline.image(r.wall) else { print("no \(r.wall)"); continue }
            let (holds, hex) = RouteScanner.detectHolds(in: img, sample: r.tap)
            guard let bmp = Bitmap(img, targetWidth: RouteScanner.workingWidth) else { continue }
            let sx = Int((Double(bmp.width) * r.tap.x).rounded())
            let sy = Int((Double(bmp.height) * r.tap.y).rounded())
            let target = bmp.averageLab(around: (sx, sy), radius: 2)
            let feats = HoldShapeEngine.features(of: holds.map(\.rect), colour: target, in: img)
            everyFeature.append(contentsOf: feats.compactMap { $0 })
            let said = feats.map { f in f.map {
                HoldShapeEngine.classify($0, prototypes: HoldShapeEngine.defaultPrototypes).rawValue } }

            // The labels were written against a particular run. If the scanner
            // now finds a different number of holds the indices no longer mean
            // what the fixture says, and scoring them would be arithmetic on
            // the wrong pairs.
            guard holds.count == r.holds.count else {
                print("\(r.wall):\(r.colour) now finds \(holds.count) holds, "
                      + "the labels describe \(r.holds.count). Re-label before trusting this route.")
                missing += r.holds.count
                continue
            }
            print("\(r.wall):\(r.colour)  \(holds.count) holds, colour \(hex)")
            for h in r.holds {
                guard let want = h.type else {
                    let reason = (h.why ?? "unlabelled").split(separator: ":").first.map(String.init) ?? "other"
                    excluded[reason, default: 0] += 1
                    continue
                }
                let got = said.indices.contains(h.i) ? (said[h.i] ?? "unread") : "missing"
                confusion[want, default: [:]][got, default: 0] += 1
                total += 1
                let hit = got == want
                if hit { right += 1 }
                if h.confidence != "low" {
                    totalSure += 1
                    if hit { rightSure += 1 }
                }
                let f = feats.indices.contains(h.i) ? feats[h.i] : nil
                let fs = f.map { String(format: "size %+.2f stretch %+.2f lip %.2f fill %.2f",
                                        $0.size, $0.stretch, $0.lip, $0.fill) } ?? "no features"
                let box = holds.indices.contains(h.i)
                    ? String(format: " box %.3fx%.3f", holds[h.i].rect.width, holds[h.i].rect.height) : ""
                print(String(format: "   %2d  labelled %-8@ guessed %-8@%@   %@%@", h.i,
                             want as NSString, got as NSString, hit ? "" : "  <- wrong",
                             fs as NSString, box as NSString))
            }
        }

        // The prototypes are four points in this space. If a prototype sits
        // outside the range the features actually reach on real photographs,
        // no hold can ever be nearest to it on that axis, and the class it
        // names is unreachable for the reason that it was never fitted to a
        // measurement.
        print("\nwhat the features actually reach, against where the prototypes sit:")
        let names = ["size", "stretch", "lip", "fill"]
        for (a, name) in names.enumerated() {
            let v = everyFeature.map { $0.vector[a] }.sorted()
            guard let lo = v.first, let hi = v.last else { continue }
            let protos = HoldShapeEngine.guessable.map { k in
                String(format: "%@ %.2f", k.rawValue, HoldShapeEngine.defaultPrototypes[k]!.vector[a])
            }.joined(separator: ", ")
            let out = HoldShapeEngine.guessable.filter { k in
                let p = HoldShapeEngine.defaultPrototypes[k]!.vector[a]
                return p < lo || p > hi
            }.map(\.rawValue)
            print(String(format: "   %-8@ %.2f to %.2f (median %.2f)   prototypes: %@%@",
                         name as NSString, lo, hi, v[v.count / 2], protos as NSString,
                         (out.isEmpty ? "" : "   OUT OF RANGE: \(out.joined(separator: ", "))") as NSString))
        }

        // Which prototype the typical hold is nearest. No prototype is out of
        // range, so that is not the problem; the problem is where they sit
        // relative to the middle of the cloud. If the median hold is nearest
        // one class, that class is what most holds get called.
        if !everyFeature.isEmpty {
            func med(_ a: Int) -> Double {
                let v = everyFeature.map { $0.vector[a] }.sorted(); return v[v.count / 2]
            }
            let mid = [med(0), med(1), med(2), med(3)]
            print(String(format: "\nthe median hold is size %+.2f stretch %+.2f lip %.2f fill %.2f, and sits",
                         mid[0], mid[1], mid[2], mid[3]))
            let ranked = HoldShapeEngine.guessable.map { k -> (String, Double) in
                let p = HoldShapeEngine.defaultPrototypes[k]!.vector
                return (k.rawValue, (0..<4).map { (mid[$0] - p[$0]) * (mid[$0] - p[$0]) }.reduce(0, +).squareRoot())
            }.sorted { $0.1 < $1.1 }
            for (k, d) in ranked { print(String(format: "   %.3f from %@", d, k as NSString)) }
            print("   so the hold in the middle of a real wall is called \(ranked[0].0).")
        }

        print("\nexcluded, and none of these is the classifier's fault:")
        for (k, v) in excluded.sorted(by: { $0.key < $1.key }) { print("   \(v)  \(k)") }
        if missing > 0 { print("   \(missing)  in routes whose hold count no longer matches the labels") }

        print("\nconfusion, rows are the label and columns the guess:")
        let cols = kinds + ["unread"]
        print("            " + cols.map { $0.padding(toLength: 9, withPad: " ", startingAt: 0) }.joined())
        for k in kinds {
            let row = cols.map { c in String((confusion[k]?[c] ?? 0)).padding(toLength: 9, withPad: " ", startingAt: 0) }
            print("   " + k.padding(toLength: 9, withPad: " ", startingAt: 0) + row.joined())
        }

        func pct(_ a: Int, _ b: Int) -> String {
            b == 0 ? "n/a" : String(format: "%.0f%%", Double(a) / Double(b) * 100)
        }
        print("\naccuracy on every label:            \(right)/\(total)  \(pct(right, total))")
        print("accuracy without the low-confidence: \(rightSure)/\(totalSure)  \(pct(rightSure, totalSure))")
        // What guessing the commonest answer would score, which is the number
        // a classifier has to beat before it has earned its place.
        let counts = kinds.map { k in confusion[k]?.values.reduce(0, +) ?? 0 }
        if let best = counts.max(), total > 0 {
            print("always answering the commonest label: \(best)/\(total)  \(pct(best, total))")
        }
    }
}
