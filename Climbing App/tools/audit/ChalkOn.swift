import Foundation
import CoreGraphics
import ImageIO

/// What the chalk growth actually adds, measured against colour alone.
///
/// `holds(in:target:tolerance:)` grows real colour into the chalk touching it.
/// To see what that is worth, the same colours are run a second time through a
/// plain colour mask with no growth, and the two sets of blobs compared. The
/// difference is the chalk the scanner now keeps and would otherwise have cut
/// out of the hold.
enum ChalkOn {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        var gHolds = 0, gPlain = 0, gGrew = 0
        var gArea = 0.0, gPlainArea = 0.0
        for wall in ["gymwall.jpg", "wall2.jpg", "wall3.jpg", "wall4.jpg", "wall5.jpg", "wall6.jpg"] {
            guard let src = CGImageSourceCreateWithURL(
                    URL(fileURLWithPath: dir + wall) as CFURL, nil),
                  let img = CGImageSourceCreateImageAtIndex(src, 0, nil),
                  let bmp = Bitmap(img, targetWidth: RouteScanner.paletteWidth)
            else { print("\(wall): no image"); continue }
            let n = bmp.width * bmp.height
            var holds = 0, plain = 0, grew = 0
            var area = 0.0, plainArea = 0.0
            let picked = RouteScanner.palette(in: img).max { $0.score < $1.score }
            for s in [picked].compactMap({ $0 }) {
                // With the growth: what the app draws.
                let withChalk = RouteScanner.holds(in: bmp, target: s.lab, tolerance: 30)
                // Colour alone: the same mask, never grown.
                var mask = [Bool](repeating: false, count: n)
                for i in 0..<n { mask[i] = bmp.lab(at: i).distance(to: s.lab) < 30 }
                let colourOnly = RouteScanner.blobs(in: bmp, mask: &mask).filter { $0.passed }
                holds += withChalk.count
                plain += colourOnly.count
                let a = withChalk.reduce(0.0) { $0 + Double($1.rect.width * $1.rect.height) }
                let b = colourOnly.reduce(0.0) { $0 + Double($1.rect.width * $1.rect.height) }
                area += a; plainArea += b
                if a > b { grew += 1 }
            }
            gHolds += holds; gPlain += plain; gGrew += grew
            gArea += area; gPlainArea += plainArea
            print(String(format: "%-12s holds %3d (colour alone %3d)  area %.5f vs %.5f  %+.1f%%  routes grown %d",
                         (wall as NSString).utf8String!, holds, plain, area, plainArea,
                         plainArea > 0 ? (area - plainArea) / plainArea * 100 : 0, grew))
        }
        print(String(format: "TOP ROUTE ONLY: holds %d (colour alone %d)  area %+.1f%%  walls grown %d",
                     gHolds, gPlain, gPlainArea > 0 ? (gArea - gPlainArea) / gPlainArea * 100 : 0, gGrew))
    }
}
