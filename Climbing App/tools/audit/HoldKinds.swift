import Foundation
import CoreGraphics

/// What the existing per-hold classifier says about a real wall.
///
/// HoldShapeEngine already classifies every hold on its own; the app only
/// ever shows the tally ("Mostly crimps"), so the per-hold answer has never
/// been looked at. This prints it, so it can be.
enum HoldKinds {
    static func run(_ names: [String]) {
        let name = names.first ?? "gymwall"
        guard let img = WallOutline.image(name) else { print("no image"); return }
        guard let bmp = Bitmap(img, targetWidth: RouteScanner.workingWidth) else { return }
        print("photo is \(bmp.width) x \(bmp.height), so a square hold reads as "
              + (bmp.width > bmp.height ? "TALLER than wide" : "wider than tall"))
        print("route     holds   jugs crimps slopers pinches   unread   reads as")
        for (want, hex) in WallOutline.palette.sorted(by: { $0.key < $1.key }) {
            let target = Lab(r: UInt8((hex >> 16) & 0xFF), g: UInt8((hex >> 8) & 0xFF), b: UInt8(hex & 0xFF))
            let holds = RouteScanner.detectHolds(in: img, color: target, tolerance: 30)
            guard holds.count >= 3 else { continue }
            let feats = HoldShapeEngine.features(of: holds.map(\.rect), colour: target, in: img)
            let unread = feats.filter { $0 == nil }.count
            var counts: [ClimbNotes.HoldType: Int] = [:]
            for f in feats.compactMap({ $0 }) {
                counts[HoldShapeEngine.classify(f, prototypes: HoldShapeEngine.defaultPrototypes), default: 0] += 1
            }
            let fs = feats.compactMap { $0 }
            func spread(_ v: [Double]) -> String {
                guard let lo = v.min(), let hi = v.max() else { return "-" }
                return String(format: "%.2f..%.2f (med %.2f)", lo, hi, v.sorted()[v.count / 2])
            }
            if want == "white" || want == "red" {
                print("   size   " + spread(fs.map(\.size)))
                print("   stretch " + spread(fs.map(\.stretch)))
                print("   lip    " + spread(fs.map(\.lip)))
                print("   fill   " + spread(fs.map(\.fill)))
            }
            let g = HoldShapeEngine.guess(feats, prototypes: HoldShapeEngine.defaultPrototypes)
            print(String(format: "%-8@  %5d   %4d %6d %7d %7d   %6d   %@",
                         want, holds.count, counts[.jugs] ?? 0, counts[.crimps] ?? 0,
                         counts[.slopers] ?? 0, counts[.pinches] ?? 0, unread,
                         g.sentence ?? "nothing"))
            _ = bmp
        }
    }
}
