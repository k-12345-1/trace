import Foundation
import CoreGraphics
import ImageIO

/// What the size ceiling throws away.
///
/// `blobs` refuses anything over `maxAreaFraction` of the picture. A volume is
/// exactly that: a wall feature far larger than a hold, bolted on and climbed
/// on. This counts the blobs that are hold-shaped and fail ONLY on size, and
/// says how big they are, so the question of whether volumes are being dropped
/// is answered by the walls rather than by assertion.
enum Volumes {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        for wall in ["gymwall.jpg", "wall2.jpg", "wall3.jpg", "wall4.jpg", "wall5.jpg", "wall6.jpg"] {
            guard let src = CGImageSourceCreateWithURL(
                    URL(fileURLWithPath: dir + wall) as CFURL, nil),
                  let img = CGImageSourceCreateImageAtIndex(src, 0, nil),
                  let bmp = Bitmap(img, targetWidth: RouteScanner.paletteWidth)
            else { print("\(wall): no image"); continue }
            let n = bmp.width * bmp.height
            let total = Double(n)
            var kept = 0, oversize = 0
            var sizes: [Double] = []
            for s in RouteScanner.palette(in: img) {
                var mask = [Bool](repeating: false, count: n)
                for i in 0..<n { mask[i] = bmp.lab(at: i).distance(to: s.lab) < 30 }
                for b in RouteScanner.blobs(in: bmp, mask: &mask) {
                    let w = Double(b.rect.width), h = Double(b.rect.height)
                    // area is already a fraction of the picture.
                    let frac = b.area
                    if b.passed { kept += 1; continue }
                    // Hold shaped, big enough, and refused only for size.
                    let shaped = RouteScanner.isHoldShaped(fill: b.fill, aspect: b.aspect)
                    if shaped && w > 2 && h > 2 && frac > RouteScanner.maxAreaFraction {
                        oversize += 1
                        sizes.append(frac)
                    }
                }
            }
            let big = sizes.sorted(by: >)
            let shown = big.prefix(4).map { String(format: "%.3f", $0) }.joined(separator: " ")
            print(String(format: "%-12@ kept %4d   oversize %3d   largest fractions: %@",
                         wall as NSString, kept, oversize, shown as NSString))
        }
        print("ceiling is maxAreaFraction = \(RouteScanner.maxAreaFraction)")
    }
}
