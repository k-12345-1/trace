import Foundation
import CoreGraphics

/// Which of the people in the clip is the climber.
///
/// Vision hands back an observation per person and no identity with it, so
/// somebody has to decide which of them to believe. A gym is a busy room:
/// people walk between the camera and the wall, warm up beside it, and stand
/// under the problem waiting their turn.
///
/// Deciding frame by frame, by who is biggest or who is nearest to the last
/// one, cannot work. On the first frame the biggest body is whoever is
/// standing closest to the lens, which is usually not the climber, and a
/// passer-by crossing in front of the wall is both bigger and, for a moment,
/// in exactly the place the climber was. Once the tracker has followed them
/// it has no way back, and it reports their stroll as the climb.
///
/// So the clip is read whole. Every person in it is followed into a track,
/// and the climber is the track that climbs: the one whose body rises
/// furthest up the frame. Somebody walking past rises not at all. It is the
/// one thing a climber does that nobody else in the room is doing.
///
/// What this is not: it does not recognise anyone. Two people climbing in the
/// same shot are two tracks, and the one that gets higher is taken to be the
/// subject.
enum BodyTracks {

    /// One person in one frame, as much of them as is worth comparing.
    struct Body: Equatable {
        /// The middle of the tracked joints, origin top left.
        var center: CGPoint
        var width: Double
        var height: Double
        var confidence: Double
    }

    /// Where one person is, frame by frame: the index of their body within
    /// that frame's bodies, for the frames they were visible in.
    typealias Track = [(frame: Int, index: Int)]

    /// How far a person may move between one frame and the next, in their own
    /// body heights. A fixed camera and a real body do not teleport.
    static let reachAtOnce = 1.15
    /// And how much further for every second they are out of sight. Somebody
    /// walking past hides the climber for most of a second, and the climber is
    /// a little further up the wall when they reappear.
    static let reachPerSecond = 0.9
    /// However long they have been gone, a body this far off is somebody
    /// else.
    static let reachAtMost = 2.5
    /// Nor is a body this much larger or smaller the same person: a passer-by
    /// between the camera and the wall is nearer the lens and reads half
    /// again as tall as the climber behind them.
    static let scaleAtMost = 1.6
    /// After this long unseen a track is closed. Past it, a body in the same
    /// place is a different go, or a different person.
    static let forgetAfter = 2.0

    /// Everybody in the clip, followed.
    static func tracks(of bodies: [[Body]], times: [Double]) -> [Track] {
        var open: [(track: Track, last: Body, at: Double)] = []
        var done: [Track] = []

        for frame in bodies.indices {
            let now = times.indices.contains(frame) ? times[frame] : Double(frame) / 30
            // Tracks nobody has carried on are closed, not left to swallow a
            // body half a clip later.
            var still: [(track: Track, last: Body, at: Double)] = []
            for o in open {
                if now - o.at > forgetAfter { done.append(o.track) } else { still.append(o) }
            }
            open = still

            // Every track against every body, cheapest pairing first. Order
            // matters and this is the whole of the fix: while somebody walks
            // in front of the wall, the only body in the frame is theirs, and
            // both their track and the climber's could carry on from it. Taken
            // in track order the climber's track sometimes claimed it and
            // followed them out of the shot. Cheapest first, the walker's own
            // track claims them, because they continue themselves perfectly,
            // and the climber's track is left with nothing, which is the
            // truth: the climber is behind them.
            var pairs: [(track: Int, body: Int, cost: Double)] = []
            for t in open.indices {
                for (i, cost) in costs(for: open[t].last, since: now - open[t].at, in: bodies[frame]) {
                    pairs.append((t, i, cost))
                }
            }
            pairs.sort { $0.cost < $1.cost }
            var taken = Set<Int>(), claimed = Set<Int>()
            for pair in pairs where !taken.contains(pair.body) && !claimed.contains(pair.track) {
                taken.insert(pair.body)
                claimed.insert(pair.track)
                open[pair.track].track.append((frame, pair.body))
                open[pair.track].last = bodies[frame][pair.body]
                open[pair.track].at = now
            }
            for (i, body) in bodies[frame].enumerated() where !taken.contains(i) {
                open.append((track: [(frame, i)], last: body, at: now))
            }
        }
        return done + open.map(\.track)
    }

    /// What it would cost each body in this frame to be the same person as
    /// `last`, leaving out the ones that plainly are not.
    private static func costs(for last: Body, since gone: Double,
                              in bodies: [Body]) -> [(index: Int, cost: Double)] {
        let span = max(last.height, 0.05)
        let gate = min(reachAtMost, reachAtOnce + reachPerSecond * max(gone, 0))
        var out: [(index: Int, cost: Double)] = []
        for (i, body) in bodies.enumerated() {
            let scale = max(body.height, 0.001) / span
            // Plainly the wrong size, whatever else matches.
            guard scale <= scaleAtMost, scale >= 1 / scaleAtMost else { continue }
            let apart = hypot(Double(body.center.x - last.center.x),
                              Double(body.center.y - last.center.y)) / span
            // Where they are dominates. Size is a second opinion: the same
            // climber reads shorter crouched on a slab than stretched on an
            // overhang.
            let cost = apart + abs(log(scale)) * 0.45 + (1 - body.confidence) * 0.15
            if cost <= gate { out.append((i, cost)) }
        }
        return out
    }

    /// How far a track rises, in its own body heights.
    static func rise(of track: Track, in bodies: [[Body]]) -> Double {
        guard let first = track.first else { return 0 }
        let start = bodies[first.frame][first.index]
        let span = max(start.height, 0.05)
        var highest = start.center.y
        for step in track { highest = min(highest, bodies[step.frame][step.index].center.y) }
        return Double(start.center.y - highest) / span
    }

    /// And how far it travels across the frame, in the same units.
    static func sweep(of track: Track, in bodies: [[Body]]) -> Double {
        guard let first = track.first else { return 0 }
        let span = max(bodies[first.frame][first.index].height, 0.05)
        var left = Double.infinity, right = -Double.infinity
        for step in track {
            let x = Double(bodies[step.frame][step.index].center.x)
            left = min(left, x); right = max(right, x)
        }
        return right < left ? 0 : (right - left) / span
    }

    /// What crossing the room counts against you. A climber works up one
    /// problem and stays on it; somebody walking past covers the width of
    /// the shot and gains no height at all. Rising is worth more than
    /// staying put, and both are worth more than crossing.
    static let crossingCounts = 0.5

    /// The climber's track: of the people who are in the clip for a decent
    /// part of it, whoever climbs most and wanders least.
    static func climber(among tracks: [Track], in bodies: [[Body]]) -> Track? {
        guard let longest = tracks.map(\.count).max(), longest > 0 else { return nil }
        // A person seen for a handful of frames is somebody passing through
        // a corner of the shot, and their track says nothing either way.
        let enough = max(8, longest / 3)
        let worth = tracks.filter { $0.count >= enough }
        func climbiness(_ t: Track) -> Double {
            rise(of: t, in: bodies) - crossingCounts * sweep(of: t, in: bodies)
        }
        return (worth.isEmpty ? tracks : worth).max { climbiness($0) < climbiness($1) }
    }

    /// Which body to read in each frame, or nil in the frames where the
    /// climber could not be seen.
    static func follow(_ bodies: [[Body]], times: [Double]) -> [Int?] {
        var out = [Int?](repeating: nil, count: bodies.count)
        guard let track = climber(among: tracks(of: bodies, times: times), in: bodies) else { return out }
        for step in track { out[step.frame] = step.index }
        return out
    }
}
