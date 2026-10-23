import Foundation
import CoreGraphics

/// Is realclimb a tracking of a video that is here under another name?
///
/// Its duration matches nothing on the machine, but a fixture can be a track
/// of part of a longer clip, or of the same clip at a different rate, so
/// duration alone does not settle it. This compares the things that would
/// survive a re-track: the size of the body in the frame, the shape of the
/// path the centre of mass takes, and where on the wall the climb happens.
enum WhoIs {
    static func series(_ name: String) -> (torso: Double, path: [CGPoint], frames: Int, secs: Double)? {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return nil }
        let n = raw.count, secs = (raw.last?.time ?? 0) - (raw.first?.time ?? 0)
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let usable = raw.filter { $0.com != nil }
        guard let torso = MetricsEngine.medianTorso(usable), !usable.isEmpty else { return nil }
        // Resampled to a fixed length so two clips of different lengths can
        // be laid over each other.
        var path: [CGPoint] = []
        for k in 0..<200 {
            let i = min(usable.count - 1, Int(Double(k) / 199 * Double(usable.count - 1)))
            path.append(usable[i].com!)
        }
        return (torso, path, n, secs)
    }

    static func run() {
        let names = ["realclimb", "climb0514", "katie0672", "katie0673",
                     "katie0674", "katie0675", "katie0676"]
        var all: [String: (torso: Double, path: [CGPoint], frames: Int, secs: Double)] = [:]
        for n in names { if let s = series(n) { all[n] = s } }
        guard let me = all["realclimb"] else { print("no realclimb"); return }

        print("\n── the body in the frame, which a re-track would not change ──")
        for n in names {
            guard let s = all[n] else { continue }
            let xs: [Double] = s.path.map { Double($0.x) }
            let ys: [Double] = s.path.map { Double($0.y) }
            print(String(format: "  %-11@ torso %.4f  frames %4d  %5.1fs  %.0f fps  x %.2f-%.2f  y %.2f-%.2f",
                         n, s.torso, s.frames, s.secs, Double(s.frames) / max(s.secs, 0.001),
                         xs.min()!, xs.max()!, ys.min()!, ys.max()!))
        }

        print("\n── how closely realclimb's path matches each other clip ──")
        func corr(_ a: [Double], _ b: [Double]) -> Double {
            let n = Double(a.count)
            let ma = a.reduce(0, +) / n, mb = b.reduce(0, +) / n
            var num = 0.0, da = 0.0, db = 0.0
            for i in 0..<a.count {
                num += (a[i] - ma) * (b[i] - mb)
                da += (a[i] - ma) * (a[i] - ma)
                db += (b[i] - mb) * (b[i] - mb)
            }
            return (da > 0 && db > 0) ? num / (da * db).squareRoot() : 0
        }
        for n in names where n != "realclimb" {
            guard let s = all[n] else { continue }
            let ax: [Double] = me.path.map { Double($0.x) }
            let bx: [Double] = s.path.map { Double($0.x) }
            let ay: [Double] = me.path.map { Double($0.y) }
            let by: [Double] = s.path.map { Double($0.y) }
            let cx = corr(ax, bx)
            let cy = corr(ay, by)
            // Mean distance between the two paths, in realclimb's torsos.
            var d = 0.0
            for i in 0..<200 { d += hypot(me.path[i].x - s.path[i].x, me.path[i].y - s.path[i].y) }
            d /= 200 * me.torso
            print(String(format: "  %-11@ x %+.2f  y %+.2f   mean gap %.2f torsos", n, cx, cy, d))
        }
    }
}
