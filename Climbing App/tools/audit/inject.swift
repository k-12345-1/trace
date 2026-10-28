import Foundation
import CoreGraphics

enum Inject {
    static func run() {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + "katie0673.json")),
              var fr = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        fr = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(fr)))
        var frames = MetricsEngine.ascent(fr)
        guard let t0 = frames.first?.time else { return }
        let start = t0 + 2
        var hand: Joint?, shoulder: Joint?
        var touched = 0
        for i in frames.indices where frames[i].time >= start && frames[i].time <= start + 3.5 {
            guard frames[i].pt(.leftShoulder) != nil, frames[i].pt(.leftWrist) != nil else { continue }
            if hand == nil { hand = frames[i].joints[.leftWrist]; shoulder = frames[i].joints[.leftShoulder] }
            frames[i].joints[.leftWrist] = hand
            frames[i].joints[.leftShoulder] = shoulder
            guard let s = frames[i].pt(.leftShoulder), let w = frames[i].pt(.leftWrist) else { continue }
            let mid = CGPoint(x: (s.x + w.x)/2, y: (s.y + w.y)/2)
            let dx = w.x - s.x, dy = w.y - s.y
            let len = max(hypot(dx, dy), 1e-9)
            frames[i].joints[.leftElbow] = Joint(x: Double(mid.x) + Double(-dy/len) * Double(len)/2,
                                                 y: Double(mid.y) + Double(dx/len) * Double(len)/2,
                                                 confidence: 0.9)
            if let rs = frames[i].pt(.rightShoulder), let rw = frames[i].pt(.rightWrist) {
                frames[i].joints[.rightElbow] = Joint(x: Double((rs.x+rw.x)/2), y: Double((rs.y+rw.y)/2), confidence: 0.9)
            }
            touched += 1
        }
        print("  touched \(touched) frames from \(start) to \(start + 3.5)")
        let usable = frames.filter { $0.com != nil }
        guard let torso = MetricsEngine.medianTorso(usable) else { return }
        let still = TechniqueEngine.handStillnessForTesting(.leftWrist, in: usable, torso: torso)
        let otherStill = TechniqueEngine.handStillnessForTesting(.rightWrist, in: usable, torso: torso)
        var ok = 0, failStill = 0, failAngle = 0, failOther = 0
        for (i, f) in usable.enumerated() where f.time >= start && f.time <= start + 3.5 {
            guard let s = f.pt(.leftShoulder), let e = f.pt(.leftElbow), let w = f.pt(.leftWrist) else { continue }
            let a = MetricsEngine.angle(at: e, from: s, to: w)
            if !(i < still.count && still[i]) { failStill += 1; continue }
            if !(a >= MetricsEngine.plausibleElbow && a < TechniqueEngine.lockOffAngle) { failAngle += 1; continue }
            var other = true
            if i < otherStill.count && otherStill[i] {
                if let rs = f.pt(.rightShoulder), let re = f.pt(.rightElbow), let rw = f.pt(.rightWrist) {
                    let o = MetricsEngine.angle(at: re, from: rs, to: rw)
                    other = o >= TechniqueEngine.otherArmHanging
                }
            }
            if !other { failOther += 1; continue }
            ok += 1
        }
        print("  in the window: \(ok) frames satisfy everything; rejected by hand-still \(failStill), angle \(failAngle), other arm \(failOther)")
        print("  lockOffs found: \(TechniqueEngine.read(frames: frames).lockOffs.count)")
    }
}
