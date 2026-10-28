import Foundation
import CoreGraphics

/// A body that does nothing but go out and come back, so what the round trip
/// measure charges such a body can be read off rather than guessed.
enum Lap {
    static func frames(_ reaches: [Double]) -> [PoseFrame] {
        var out: [PoseFrame] = []
        var t = 0.0
        func f(_ t: Double, _ x: Double) -> PoseFrame {
            var j: [JointID: Joint] = [:]
            // A torso of 0.20, so 0.20 in these coordinates is one torso.
            j[.leftShoulder]  = Joint(x: x - 0.04, y: 0.50, confidence: 0.9)
            j[.rightShoulder] = Joint(x: x + 0.04, y: 0.50, confidence: 0.9)
            j[.leftHip]       = Joint(x: x - 0.04, y: 0.70, confidence: 0.9)
            j[.rightHip]      = Joint(x: x + 0.04, y: 0.70, confidence: 0.9)
            return PoseFrame(time: t, joints: j, com: CGPoint(x: x, y: 0.60),
                             meanConfidence: 0.9)
        }
        for reach in reaches {
            for i in 0..<30 { out.append(f(t + Double(i) / 30, 0.4 + reach * Double(i) / 29)) }
            t += 1.0
            for i in 0..<30 { out.append(f(t + Double(i) / 30, 0.4 + reach * (1 - Double(i) / 29))) }
            t += 1.0
            for i in 0..<12 { out.append(f(t + Double(i) / 30, 0.4)) }
            t += 0.4
        }
        return out
    }

    static func run() {
        for reaches in [[0.20, 0.30, 0.17, 0.26], [0.20, 0.20, 0.20], [0.30, 0.30, 0.30, 0.30]] {
            let fs = frames(reaches)
            guard let r = WasteEngine.read(frames: fs),
                  let torso = MetricsEngine.medianTorso(fs) else { print("  no reading"); continue }
            print(String(format: "\n  laps %@ (torso %.2f): %d excursions, %.0f%% charged",
                         reaches.map { String(format: "%.2f", $0 / torso) }.joined(separator: ", "),
                         torso, r.excursions.count, r.share * 100))
            for e in r.excursions {
                print(String(format: "      %.2f-%.2fs travelled %.2f", e.start, e.end, e.travel))
            }
            print(String(format: "      everything travelled: %.2f torsos", r.total))
        }
    }
}
