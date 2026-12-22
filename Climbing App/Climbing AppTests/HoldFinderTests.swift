import Testing
import CoreGraphics
@testable import ClimbingApp

/// What is put to Vision and what is made of a thing's looks. The looking
/// itself does not run in the simulator.
@Suite("Hold finder")
struct HoldFinderTests {
    /// A grey wall, 750 by 600, with whatever is drawn on it.
    private func wall(_ draw: (CGContext) -> Void) throws -> CGImage {
        let c = try #require(CGContext(data: nil, width: 750, height: 600, bitsPerComponent: 8, bytesPerRow: 0,
                                       space: CGColorSpaceCreateDeviceRGB(),
                                       bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        c.setFillColor(red: 0.55, green: 0.55, blue: 0.54, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: 750, height: 600))
        // Counted down from the top, as holds are.
        c.translateBy(x: 0, y: 600); c.scaleBy(x: 1, y: -1)
        draw(c)
        return try #require(c.makeImage())
    }
    private func orange(_ c: CGContext) { c.setFillColor(red: 0.85, green: 0.3, blue: 0.2, alpha: 1) }

    @Test("A small hold low on the wall is seen, and a bolt hole and a scuff are not")
    func whatStandsOut() throws {
        let image = try wall { c in
            orange(c); c.fillEllipse(in: CGRect(x: 200, y: 500, width: 26, height: 20))
            c.setFillColor(gray: 0.1, alpha: 1); c.fillEllipse(in: CGRect(x: 400, y: 300, width: 4, height: 4))
            c.setFillColor(gray: 0.59, alpha: 1); c.fill(CGRect(x: 500, y: 100, width: 60, height: 60))
        }
        let bmp = try #require(Bitmap(image, targetWidth: HoldFinder.width))
        let found = HoldFinder.blobs(in: bmp, off: [Bool](repeating: false, count: bmp.width * bmp.height))
        #expect(found.count == 1)
        let hold = try #require(found.first)
        #expect(abs(hold.rect.midX - 213.0 / 750) < 0.005 && abs(hold.rect.midY - 510.0 / 600) < 0.005)
    }

    @Test("A hold bolted to a volume is seen apart from the volume")
    func onVolume() throws {
        let image = try wall { c in
            c.setFillColor(gray: 0.32, alpha: 1); c.fill(CGRect(x: 300, y: 200, width: 120, height: 120))
            orange(c); c.fillEllipse(in: CGRect(x: 350, y: 250, width: 24, height: 20))
        }
        let bmp = try #require(Bitmap(image, targetWidth: HoldFinder.width))
        let found = HoldFinder.blobs(in: bmp, off: [Bool](repeating: false, count: bmp.width * bmp.height))
        #expect(found.contains { $0.rect.width < 0.05 && abs($0.rect.midX - 362.0 / 750) < 0.005 })
    }

    @Test("A hold in the gap between two big ones is seen, and the wall in the gap is not")
    func betweenBigHolds() throws {
        let image = try wall { c in
            c.setFillColor(red: 0.95, green: 0.7, blue: 0.1, alpha: 1)
            c.fill(CGRect(x: 0, y: 0, width: 330, height: 600)); c.fill(CGRect(x: 420, y: 0, width: 330, height: 600))
            c.setFillColor(red: 0.4, green: 0.6, blue: 0.75, alpha: 1); c.fillEllipse(in: CGRect(x: 358, y: 280, width: 34, height: 26))
        }
        let bmp = try #require(Bitmap(image, targetWidth: HoldFinder.width))
        let known = (0..<bmp.width * bmp.height).map { i in !(328...421).contains(i % bmp.width) }
        let found = HoldFinder.blobs(in: bmp, off: known)
        #expect(found.contains { $0.rect.width < 0.06 && abs($0.rect.midX - 375.0 / 750) < 0.005 && abs($0.rect.midY - 293.0 / 600) < 0.01 })
        #expect(!found.contains { $0.rect.height > 0.5 })
    }

    @Test("A patch of wall looks like the wall, and a hold does not")
    func standingOff() throws {
        let image = try wall { c in orange(c); c.fillEllipse(in: CGRect(x: 200, y: 200, width: 60, height: 40)) }
        let bmp = try #require(Bitmap(image, targetWidth: HoldFinder.width))
        func look(_ x: Double) throws -> HoldFinder.Look {
            let r = CGRect(x: x / 750, y: 200.0 / 600, width: 60.0 / 750, height: 40.0 / 600)
            return try #require(HoldFinder.Look(RouteScanner.Hold(rect: r, area: 0.005, outline: [
                CGPoint(x: r.midX, y: r.minY), CGPoint(x: r.maxX, y: r.midY), CGPoint(x: r.midX, y: r.maxY), CGPoint(x: r.minX, y: r.midY)
            ]), in: bmp))
        }
        #expect(try look(200).lab.a > 30)
        #expect(try look(500).step < HoldFinder.standsOff)
    }

    @Test("A disc with writing on it is a sticker, and a round hold with a bolt in it is not")
    func stickers() throws {
        let image = try wall { c in
            c.setFillColor(red: 0.1, green: 0.15, blue: 0.45, alpha: 1); c.fillEllipse(in: CGRect(x: 100, y: 100, width: 60, height: 60))
            c.setFillColor(gray: 1, alpha: 1); c.fill(CGRect(x: 115, y: 120, width: 30, height: 14))
            orange(c); c.fillEllipse(in: CGRect(x: 400, y: 100, width: 60, height: 60))
            c.setFillColor(gray: 0.1, alpha: 1); c.fillEllipse(in: CGRect(x: 427, y: 127, width: 6, height: 6))
        }
        let bmp = try #require(Bitmap(image, targetWidth: HoldFinder.width))
        let found = HoldFinder.blobs(in: bmp, off: [Bool](repeating: false, count: bmp.width * bmp.height)).sorted { $0.rect.minX < $1.rect.minX }
        try #require(found.count == 2)
        #expect(try #require(HoldFinder.Look(found[0], in: bmp)).isSticker)
        #expect(!(try #require(HoldFinder.Look(found[1], in: bmp)).isSticker))
    }
}
