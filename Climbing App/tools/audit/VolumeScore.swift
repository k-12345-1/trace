import Foundation
import CoreGraphics
import ImageIO

/// Scores a volume detector against the labelled walls.
///
/// Every earlier attempt was judged by eye, which is how a run that boxed two
/// black holds could look like progress. With volumes.json there is a number
/// instead: how many labelled volumes a setting finds, and how much of what it
/// returns is not one.
///
/// The hypothesis under test, corrected. A volume's face is not far from the
/// wall in lightness, it is a little off it: the facet is tilted, so it takes
/// the light at a different angle and reads a few units lighter or darker than
/// the wall behind it. The earlier probes demanded a gap of ten or more, which
/// is a dark hold, not a tilted sheet of the same stuff. So the test is a
/// band, with a floor low enough to keep a facet and a ceiling low enough to
/// drop the holds.
enum VolumeScore {
    static func simplify(_ pts: [CGPoint], _ tol: Double) -> [CGPoint] {
        guard pts.count > 3 else { return pts }
        func dist(_ a: CGPoint, _ b: CGPoint, _ p: CGPoint) -> Double {
            let dx = b.x - a.x, dy = b.y - a.y
            let len = (dx * dx + dy * dy).squareRoot()
            if len < 1e-9 { return hypot(p.x - a.x, p.y - a.y) }
            return abs(dy * p.x - dx * p.y + b.x * a.y - b.y * a.x) / len
        }
        func dp(_ s: ArraySlice<CGPoint>) -> [CGPoint] {
            guard let f = s.first, let l = s.last, s.count > 2 else { return Array(s) }
            var worst = 0.0, at = s.startIndex
            for i in (s.startIndex + 1)..<(s.endIndex - 1) {
                let d = dist(f, l, s[i]); if d > worst { worst = d; at = i }
            }
            if worst <= tol { return [f, l] }
            return dp(s[s.startIndex...at]).dropLast() + dp(s[at..<s.endIndex])
        }
        let ring = pts + [pts[0]]
        return Array(dp(ring[...]).dropLast())
    }

    struct Found { let box: CGRect }

    /// One setting of the detector, in normalised boxes.
    static func detect(_ bmp: Bitmap, lo: Double, hi: Double,
                       fill: Double, corners: Int) -> [Found] {
        let w = bmp.width, h = bmp.height, n = w * h
        let total = Double(n)
        let wallL = RouteScanner.commonColors(in: bmp, step: 12, keep: 1, apart: 1).first?.lab.l ?? 60
        var mask = [Bool](repeating: false, count: n)
        for i in 0..<n {
            let lab = bmp.lab(at: i)
            let chroma = (lab.a * lab.a + lab.b * lab.b).squareRoot()
            let d = abs(lab.l - wallL)
            mask[i] = chroma < RouteScanner.groundChroma && d > lo && d < hi
        }
        var comps = RouteScanner.components(mask: &mask, width: w, height: h,
                                            minPixels: Int(total * 0.004),
                                            maxPixels: Int(total * 0.22), outlines: true)
        var out: [Found] = []
        for k in comps.indices {
            guard comps[k].hullFill(width: w) > fill else { continue }
            let hull = RouteScanner.hull(comps[k].boundary(width: w))
            let pts = hull.map { CGPoint(x: Double($0.0), y: Double($0.1)) }
            let span = (Double(comps[k].boxWidth) * Double(comps[k].boxHeight)).squareRoot()
            guard simplify(pts, span * 0.05).count <= corners else { continue }
            out.append(Found(box: CGRect(x: Double(comps[k].minX) / Double(w),
                                         y: Double(comps[k].minY) / Double(h),
                                         width: Double(comps[k].boxWidth) / Double(w),
                                         height: Double(comps[k].boxHeight) / Double(h))))
        }
        return out
    }

    static func iou(_ a: CGRect, _ b: CGRect) -> Double {
        let i = a.intersection(b)
        if i.isNull || i.isEmpty { return 0 }
        let inter = i.width * i.height
        return inter / (a.width * a.height + b.width * b.height - inter)
    }

    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = FileManager.default.contents(atPath: dir + "volumes.json"),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let images = root["images"] as? [String: Any]
        else { print("no labels"); return }

        // Load every wall once.
        var walls: [(String, Bitmap, [CGRect])] = []
        for (name, raw) in images {
            guard let info = raw as? [String: Any],
                  let size = info["size"] as? [Double],
                  let boxes = info["volumes"] as? [[Double]],
                  let src = CGImageSourceCreateWithURL(
                    URL(fileURLWithPath: dir + name) as CFURL, nil),
                  let img = CGImageSourceCreateImageAtIndex(src, 0, nil),
                  let bmp = Bitmap(img, targetWidth: RouteScanner.workingWidth)
            else { continue }
            let truth = boxes.map {
                CGRect(x: $0[0] / size[0], y: $0[1] / size[1],
                       width: $0[2] / size[0], height: $0[3] / size[1])
            }
            walls.append((name, bmp, truth))
        }
        let labelled = walls.reduce(0) { $0 + $1.2.count }
        print("scoring against \(labelled) labelled volumes on \(walls.count) walls")
        print("the labels are read off by eye, so a hit is IoU 0.3, not 0.5\n")

        // Self-check: score the truth against itself. Anything but a clean
        // sweep means the scorer is wrong and every number below is noise.
        var selfHit = 0
        for (_, _, truth) in walls {
            for t in truth where truth.contains(where: { iou($0, t) >= 0.3 }) { selfHit += 1 }
        }
        print("scorer self-check: \(selfHit)/\(labelled) truth boxes match themselves")
        // And a shifted copy, which must NOT match, or IoU is reading as overlap.
        var shiftHit = 0
        for (_, _, truth) in walls {
            for t in truth {
                let moved = t.offsetBy(dx: 0.45, dy: 0.45)
                if truth.contains(where: { iou($0, moved) >= 0.3 }) { shiftHit += 1 }
            }
        }
        print("scorer self-check: \(shiftHit)/\(labelled) shifted boxes match (want 0)\n")

        var best = (score: -1.0, line: "")
        for lo in [1.0, 2.0, 3.0, 4.0] {
            for hi in [6.0, 8.0, 10.0, 12.0] where hi > lo + 2 {
                for fill in [0.60, 0.72, 0.82] {
                    for corners in [5, 6, 8] {
                        var hit = 0, shown = 0
                        for (_, bmp, truth) in walls {
                            let found = detect(bmp, lo: lo, hi: hi, fill: fill, corners: corners)
                            shown += found.count
                            var taken = Set<Int>()
                            for t in truth {
                                for (i, f) in found.enumerated()
                                where !taken.contains(i) && iou(f.box, t) >= 0.3 {
                                    taken.insert(i); hit += 1; break
                                }
                            }
                        }
                        let recall = Double(hit) / Double(labelled)
                        let prec = shown > 0 ? Double(hit) / Double(shown) : 0
                        let f1 = (prec + recall) > 0 ? 2 * prec * recall / (prec + recall) : 0
                        let line = String(format:
                            "lo %.0f hi %.0f fill %.2f corners %d -> found %3d, hit %2d/%d, recall %.2f, precision %.2f, F1 %.2f",
                            lo, hi, fill, corners, shown, hit, labelled, recall, prec, f1)
                        if f1 > best.score { best = (f1, line) }
                        if f1 > 0.15 { print(line) }
                    }
                }
            }
        }
        print("\nbest: \(best.line)")
    }
}
