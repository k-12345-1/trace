import Foundation
import CoreGraphics

/// The flared-elbow finding never fires on this footage. Its silence has been
/// explained, but the reading underneath it has never been looked at, which
/// is a different thing: a detector that is silent for the right reason and a
/// detector whose measurement is wrong both look the same from outside.
///
/// This finds the single most elbow-out moment on each clip, by the engine's
/// own geometry, so it can be filmed and the number held against the picture.
enum FlarePeak {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── the most elbow-out moment on each clip ──")
        print(String(format: "   the finding wants off-line >= %.2f torsos with the elbow bent below %.0f degrees, held %.1fs",
                     TechniqueEngine.flareAbove, TechniqueEngine.flareBentBelow,
                     TechniqueEngine.flareHeld))
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { continue }
            var best = (off: 0.0, angle: 0.0, time: 0.0, side: "")
            var qualifying = 0
            for fr in f {
                for (sh, el, wr, tag) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist, "left"),
                                          (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist, "right")] {
                    guard let s = fr.pt(sh), let e = fr.pt(el), let w = fr.pt(wr) else { continue }
                    let a = MetricsEngine.angle(at: e, from: s, to: w)
                    guard a >= MetricsEngine.plausibleElbow, a < TechniqueEngine.flareBentBelow
                    else { continue }
                    let off = TechniqueEngine.elbowOffLine(shoulder: s, elbow: e, wrist: w) / torso
                    if off >= TechniqueEngine.flareAbove { qualifying += 1 }
                    if off > best.off { best = (off, a, fr.time, tag) }
                }
            }
            print(String(format: "  %-11@ worst %.2f torsos off the line, elbow %.0f degrees, %@ arm at %.2fs; %d frames clear the geometry",
                         name, best.off, best.angle, best.side, best.time, qualifying))
        }
    }
}
