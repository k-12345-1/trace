import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// Which person in the clip is the climber.
///
/// The case these are written for is somebody walking between the camera and
/// the wall, which happens in every gym and on half the clips anyone will
/// film. It is worse than losing the climber for a second: deciding frame by
/// frame, the tracker took the walker for the climber, followed them out of
/// the shot, and reported their stroll as the climb.
@Suite("Picking the climber out of the room")
struct BodyPickTests {

    private let rate = 1.0 / 60

    /// A climber going up the middle of the wall at a steady size.
    private func climber(at t: Double) -> BodyTracks.Body {
        BodyTracks.Body(center: CGPoint(x: 0.5, y: 0.8 - t * 0.08),
                        width: 0.10, height: 0.26, confidence: 0.9)
    }

    /// Somebody walking across the floor in front of the camera, nearer the
    /// lens and so larger, crossing the climber's line halfway through.
    private func walker(at t: Double) -> BodyTracks.Body {
        BodyTracks.Body(center: CGPoint(x: 0.1 + t * 0.3, y: 0.72),
                        width: 0.13, height: 0.33, confidence: 0.9)
    }

    /// The clip, with the climber hidden while the walker is in front of them.
    private func shot(frames: Int, hidden: Bool = true) -> ([[BodyTracks.Body]], [Double]) {
        var bodies: [[BodyTracks.Body]] = []
        var times: [Double] = []
        for i in 0..<frames {
            let t = Double(i) * rate
            let crossing = hidden && abs(walker(at: t).center.x - 0.5) < 0.07
            bodies.append(crossing ? [walker(at: t)] : [climber(at: t), walker(at: t)])
            times.append(t)
        }
        return (bodies, times)
    }

    @Test("A walker crossing the frame is never taken for the climber")
    func theWalkerIsNotTheClimber() {
        let (bodies, times) = shot(frames: 180)
        let following = BodyTracks.follow(bodies, times: times)
        var wrong = 0, right = 0, empty = 0
        for i in bodies.indices {
            guard let k = following[i] else { empty += 1; continue }
            if bodies[i][k] == climber(at: times[i]) { right += 1 } else { wrong += 1 }
        }
        #expect(wrong == 0, "the walker was read as the climber on \(wrong) frames")
        #expect(right > 150, "the climber was only found on \(right) of \(bodies.count) frames")
        #expect(empty < 30, "\(empty) frames were given up")
    }

    /// The walker is in the shot from the first frame and is the bigger body,
    /// so whoever is biggest at the start is the wrong answer.
    @Test("The biggest body in the first frame is not the climber")
    func sizeIsNotTheTest() {
        let (bodies, times) = shot(frames: 60)
        #expect(bodies[0][1].height > bodies[0][0].height)
        let following = BodyTracks.follow(bodies, times: times)
        #expect(following[0] == 0)
    }

    /// Nobody in the room climbs: the longest track is the best guess rather
    /// than nothing at all.
    @Test("With nobody climbing, the clip still has a subject")
    func aTraverseStillHasASubject() {
        var bodies: [[BodyTracks.Body]] = []
        var times: [Double] = []
        for i in 0..<120 {
            let t = Double(i) * rate
            // One person traversing sideways at a steady height, one who
            // appears for the last ten frames.
            var frame = [BodyTracks.Body(center: CGPoint(x: 0.3 + t * 0.1, y: 0.7),
                                         width: 0.10, height: 0.26, confidence: 0.9)]
            if i >= 110 { frame.append(walker(at: t)) }
            bodies.append(frame)
            times.append(t)
        }
        let following = BodyTracks.follow(bodies, times: times)
        #expect(following.compactMap { $0 }.count >= 110)
        #expect(following[0] == 0)
    }

    /// Two people on the wall: the one who gets higher is the subject.
    @Test("The higher climber is the subject")
    func theHigherClimberWins() {
        var bodies: [[BodyTracks.Body]] = []
        var times: [Double] = []
        for i in 0..<120 {
            let t = Double(i) * rate
            bodies.append([
                // Steps up onto the first hold and stops.
                BodyTracks.Body(center: CGPoint(x: 0.25, y: 0.80 - min(t, 0.2) * 0.2),
                                width: 0.10, height: 0.26, confidence: 0.9),
                // Keeps going.
                BodyTracks.Body(center: CGPoint(x: 0.70, y: 0.80 - t * 0.2),
                                width: 0.10, height: 0.26, confidence: 0.9)
            ])
            times.append(t)
        }
        let following = BodyTracks.follow(bodies, times: times)
        #expect(following.last.flatMap { $0 } == 1)
        #expect(following[0] == 1)
    }

    /// Vision drops the climber for half a second in the middle of the
    /// climb. One track, not two, and the frames either side are theirs.
    @Test("A gap in the middle is bridged")
    func aGapIsBridged() {
        var bodies: [[BodyTracks.Body]] = []
        var times: [Double] = []
        for i in 0..<180 {
            let t = Double(i) * rate
            bodies.append((60..<90).contains(i) ? [] : [climber(at: t)])
            times.append(t)
        }
        let tracks = BodyTracks.tracks(of: bodies, times: times)
        #expect(tracks.count == 1, "\(tracks.count) tracks")
        let following = BodyTracks.follow(bodies, times: times)
        #expect(following[59] != nil)
        #expect(following[90] != nil)
        #expect(following[75] == nil)
    }

    /// An empty clip is empty, not a crash.
    @Test("Nobody in the room")
    func nobodyAtAll() {
        #expect(BodyTracks.follow([[], [], []], times: [0, 0.1, 0.2]) == [nil, nil, nil])
    }
}
