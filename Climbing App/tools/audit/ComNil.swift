import Foundation

/// How many frames have no centre of mass, per clip, and where they are.
enum ComNil {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("clip        frames  nilCom  share   first nil at")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let nils = raw.enumerated().filter { $0.element.com == nil }
            let firsts = nils.prefix(4).map { String(format: "%.2fs", $0.element.time) }
            print(String(format: "%-10@  %6d  %6d  %5.1f%%  %@",
                         name, raw.count, nils.count,
                         100.0 * Double(nils.count) / Double(max(raw.count, 1)),
                         firsts.joined(separator: " ")))
        }
    }
}
