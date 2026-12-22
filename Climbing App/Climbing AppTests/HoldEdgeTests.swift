import Testing
import CoreGraphics
@testable import ClimbingApp

/// What is done to a lifted shape before it is drawn. The lifting itself is
/// Vision's and does not run in the simulator; these are the rules round it.
@Suite("Hold edge")
struct HoldEdgeTests {
    typealias Mask = HoldEdgeEngine.Mask

    private func disc(_ cx: Double, _ cy: Double, _ r: Double, in m: Mask? = nil) -> Mask {
        var out = m ?? Mask(on: [Bool](repeating: false, count: 120 * 60), width: 120, height: 60)
        for i in out.on.indices {
            let dx = Double(i % 120) - cx, dy = Double(i / 120) - cy
            if dx * dx + dy * dy <= r * r { out.on[i] = true }
        }
        return out
    }

    @Test("Two holds that touch are parted at the neck")
    func touchingHoldsPart() {
        let left = disc(35, 30, 24), right = disc(80, 30, 24)
        let both = disc(80, 30, 24, in: left)
        let mine = HoldEdgeEngine.parted(both, hold: left, near: [right])
        #expect(mine.on[30 * 120 + 35] && !mine.on[30 * 120 + 80])
        #expect(abs(Double(mine.count) - Double(left.count)) < 0.05 * Double(left.count))
    }

    @Test("Two pieces of one hold are not")
    func piecesStayTogether() {
        let whole = disc(60, 30, 28)
        let out = HoldEdgeEngine.parted(whole, hold: disc(48, 30, 12), near: [disc(74, 30, 12)])
        #expect(out.on == whole.on)
    }

    @Test("A sticker comes off the hold it is stuck on, and one beside it is left alone")
    func stickersPeel() {
        let hold = disc(40, 30, 24)
        var on = disc(70, 30, 12, in: hold)
        HoldEdgeEngine.peel(&on, x: 70, y: 30, r: 13)
        #expect(!on.on[30 * 120 + 75] && on.on[30 * 120 + 40])
        var beside = hold
        HoldEdgeEngine.peel(&beside, x: 100, y: 30, r: 13)
        #expect(beside.on == hold.on)
    }

    @Test("A piece inside the whole is known to be, and a neighbour is not")
    func piecesInside() {
        func box(_ x: Double, _ y: Double, _ s: Double) -> [CGPoint] {
            [CGPoint(x: x, y: y), CGPoint(x: x + s, y: y), CGPoint(x: x + s, y: y + s), CGPoint(x: x, y: y + s)]
        }
        #expect(HoldEdgeEngine.inside(box(0.4, 0.4, 0.1), box(0.3, 0.3, 0.3)))
        #expect(!HoldEdgeEngine.inside(box(0.55, 0.4, 0.1), box(0.3, 0.3, 0.3)))
    }

    @Test("A red sticker comes off a green hold, and a green hold is not a red route's")
    func anotherColourPeels() throws {
        let c = try #require(CGContext(data: nil, width: 120, height: 60, bitsPerComponent: 8, bytesPerRow: 0,
                                       space: CGColorSpaceCreateDeviceRGB(),
                                       bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        c.setFillColor(red: 0.2, green: 0.5, blue: 0.2, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: 90, height: 60))
        c.setFillColor(red: 0.8, green: 0.1, blue: 0.1, alpha: 1); c.fill(CGRect(x: 90, y: 0, width: 30, height: 60))
        let image = try #require(c.makeImage())
        let bmp = try #require(Bitmap(image, targetWidth: 120))
        let all = Mask(on: [Bool](repeating: true, count: 120 * 60), width: 120, height: 60)
        var green = all, red = all
        #expect(HoldEdgeEngine.peelOther(&green, than: Lab(r: 51, g: 128, b: 51), in: bmp))
        #expect(green.on[30 * 120 + 40] && !green.on[30 * 120 + 100])
        #expect(!HoldEdgeEngine.peelOther(&red, than: Lab(r: 204, g: 26, b: 26), in: bmp))
    }

    private func picture(_ draw: (CGContext) -> Void) throws -> Bitmap {
        let c = try #require(CGContext(data: nil, width: 120, height: 60, bitsPerComponent: 8, bytesPerRow: 0,
                                       space: CGColorSpaceCreateDeviceRGB(),
                                       bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        c.setFillColor(gray: 0.5, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: 120, height: 60))
        draw(c)
        let image = try #require(c.makeImage())
        return try #require(Bitmap(image, targetWidth: 120))
    }

    @Test("Two holds of one colour in one shape are cut where they meet, and one hold is not cut")
    func seams() throws {
        let plain = try picture { _ in }
        let two = disc(82, 30, 24, in: disc(37, 30, 24))
        let (a, b) = try #require(HoldEdgeEngine.seam(in: two, plain))
        #expect(abs(a.x - 59.5) < 5 && abs(b.x - 59.5) < 5)
        var cut = two
        HoldEdgeEngine.part(&cut, from: a, to: b)
        #expect(!cut.on[30 * 120 + 59] && !cut.on[30 * 120 + 60] || !cut.on[30 * 120 + 60] && !cut.on[30 * 120 + 61])
        #expect(HoldEdgeEngine.seam(in: disc(60, 30, 26), plain) == nil)
    }

    @Test("A tag nobody could read comes off by its look, and a plain round hold does not")
    func unreadTags() throws {
        let navy = CGColor(red: 0.08, green: 0.1, blue: 0.4, alpha: 1), green = CGColor(red: 0.2, green: 0.5, blue: 0.2, alpha: 1)
        let bmp = try picture { c in
            c.setFillColor(green); c.fillEllipse(in: CGRect(x: 16, y: 6, width: 48, height: 48))
            c.setFillColor(navy); c.fillEllipse(in: CGRect(x: 60, y: 18, width: 24, height: 24))
            c.setFillColor(gray: 1, alpha: 1); c.fill(CGRect(x: 66, y: 27, width: 12, height: 6))
        }
        var both = disc(72, 30, 12, in: disc(40, 30, 24))
        HoldEdgeEngine.untag(&both, radius: 12, in: bmp)
        #expect(!both.on[30 * 120 + 75] && !both.on[24 * 120 + 72] && both.on[30 * 120 + 40])
        let blank = try picture { c in c.setFillColor(green); c.fillEllipse(in: CGRect(x: 48, y: 18, width: 24, height: 24)) }
        var hold = disc(60, 30, 12)
        HoldEdgeEngine.untag(&hold, radius: 12, in: blank)
        #expect(hold.on == disc(60, 30, 12).on)
    }

    @Test("A shape that runs off the crop is known to, unless the picture ends there")
    func runsOffTheCrop() {
        let cut = disc(0, 30, 20)
        #expect(HoldEdgeEngine.leaves(cut, open: (true, true, true, true)))
        #expect(!HoldEdgeEngine.leaves(cut, open: (false, true, true, true)))
        #expect(!HoldEdgeEngine.leaves(disc(60, 30, 20), open: (true, true, true, true)))
    }

    @Test("A drawn outline lands the right way up")
    func drawnTheRightWayUp() {
        let m = HoldEdgeEngine.drawn([CGPoint(x: 10, y: 5), CGPoint(x: 30, y: 5), CGPoint(x: 30, y: 15), CGPoint(x: 10, y: 15)],
                                     width: 120, height: 60)
        #expect(m.on[10 * 120 + 20] && !m.on[50 * 120 + 20])
        #expect(m.count == 200)
    }
}
