import Testing
import Foundation
import CoreGraphics
import UIKit
@testable import ClimbingApp

/// A hold's outline hugs the hold, where a box only contains it.
@Suite("Hold outlines")
struct OutlineTests {
    /// A grey wall with one round red hold on it.
    private func wall(radius: Double) -> CGImage {
        let size = 200
        let r = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return r.image { ctx in
            UIColor(white: 0.55, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
            UIColor.red.setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 100 - radius, y: 100 - radius, width: radius * 2, height: radius * 2))
        }.cgImage!
    }

    private func area(_ poly: [CGPoint]) -> Double {
        guard poly.count >= 3 else { return 0 }
        var a = 0.0
        for i in poly.indices {
            let p = poly[i], q = poly[(i + 1) % poly.count]
            a += p.x * q.y - q.x * p.y
        }
        return abs(a) / 2
    }

    @Test func aRoundHoldGetsARoundOutline() throws {
        let holds = RouteScanner.detectHolds(in: wall(radius: 20), color: Lab(r: 255, g: 0, b: 0))
        let hold = try #require(holds.first)
        #expect(hold.outline.count >= 8, "\(hold.outline.count) points")
        // Inside the box, and well under its area: a circle is 79% of its square.
        for p in hold.outline { #expect(hold.rect.insetBy(dx: -0.01, dy: -0.01).contains(p)) }
        let boxArea = Double(hold.rect.width * hold.rect.height)
        #expect(area(hold.outline) < boxArea * 0.9)
        #expect(area(hold.outline) > boxArea * 0.6)
    }

    /// A small hold gets its real shape, not a circle.
    ///
    /// The scan reads the wall at `workingWidth`, where a hold this size is
    /// ten pixels across and traces as a disc whatever shape it is. The
    /// outline is traced again on the photograph itself, where it is forty,
    /// so a square hold comes back square.
    @Test func aSmallHoldKeepsItsShape() throws {
        let side = 1680
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: f).image { ctx in
            UIColor(white: 0.55, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
            UIColor.red.setFill()
            // Forty pixels of photograph, ten of scan.
            ctx.fill(CGRect(x: 800, y: 800, width: 40, height: 40))
        }.cgImage!
        let hold = try #require(RouteScanner.detectHolds(in: image, color: Lab(r: 255, g: 0, b: 0)).first)
        let boxArea = Double(hold.rect.width * hold.rect.height)
        #expect(boxArea > 0)
        // A square fills its box; the disc the scan alone traced filled 0.79.
        #expect(area(hold.outline) > boxArea * 0.88, "\(area(hold.outline) / boxArea)")
    }

    @Test func aTappedHoldHasAnOutlineToo() throws {
        let hold = try #require(RouteScanner.hold(in: wall(radius: 20), at: CGPoint(x: 0.5, y: 0.5)))
        #expect(hold.outline.count >= 8)
    }

    @Test func theHullIsConvexAndOrdered() {
        let square = [(0, 0), (10, 0), (10, 10), (0, 10), (5, 5), (2, 7)]
        let h = RouteScanner.hull(square)
        #expect(h.count == 4)
        #expect(!h.contains { $0 == (5, 5) || $0 == (2, 7) })
    }

    /// A route saved as boxes gets its outlines traced back out of the photo,
    /// and a box with nothing of the route under it stays a box.
    @Test func anOldRouteIsRetracedFromItsPhoto() throws {
        let image = wall(radius: 20)
        let box = CGRect(x: 80.0 / 200, y: 80.0 / 200, width: 40.0 / 200, height: 40.0 / 200)
        let empty = CGRect(x: 0.05, y: 0.05, width: 0.2, height: 0.2)
        let traced = RouteScanner.retrace(holds: [box, empty], in: image, color: Lab(r: 255, g: 0, b: 0))
        #expect(traced.count == 2)
        #expect(traced[0].count >= 8)
        // A circle is 79% of its box: the trace hugs the hold, the box does not.
        #expect(area(traced[0]) < Double(box.width * box.height) * 0.9)
        #expect(area(traced[0]) > Double(box.width * box.height) * 0.5)
        #expect(traced[1].isEmpty)
    }

    /// Chalk on a hold is part of the hold.
    ///
    /// Chalk is the colour of the wall and of nothing else on the route, so
    /// read by colour alone a chalked hold comes back with a bite out of its
    /// edge where the hands have been, and the outline follows the bite. On a
    /// well used jug that is most of the top of it.
    @Test func chalkOnAHoldIsInsideTheOutline() throws {
        let side = 1680
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        func wall(chalked: Bool) -> CGImage {
            UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: f).image { ctx in
                UIColor(white: 0.55, alpha: 1).setFill()
                ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
                UIColor(red: 0.93, green: 0.30, blue: 0.56, alpha: 1).setFill()
                ctx.cgContext.fillEllipse(in: CGRect(x: 740, y: 760, width: 200, height: 160))
                guard chalked else { return }
                // A hand's worth of chalk across the top of it, running off
                // the hold's own edge the way chalk does.
                UIColor(white: 0.93, alpha: 1).setFill()
                ctx.cgContext.fillEllipse(in: CGRect(x: 800, y: 740, width: 150, height: 90))
            }.cgImage!
        }
        let pink = Lab(r: 237, g: 77, b: 143)
        let clean = try #require(RouteScanner.detectHolds(in: wall(chalked: false), color: pink).first)
        let used = try #require(RouteScanner.detectHolds(in: wall(chalked: true), color: pink).first)
        // The chalked hold is the same hold: its outline covers at least as
        // much as the clean one's, give or take a pixel of edge.
        #expect(area(used.outline) > area(clean.outline) * 0.92,
                "\(area(used.outline) / area(clean.outline)) of the unchalked hold")
        #expect(used.rect.width > clean.rect.width * 0.92, "\(used.rect) against \(clean.rect)")
    }

    /// A route saved before outlines existed still opens and draws boxes.
    @Test func anOldRouteDecodesWithoutOutlines() throws {
        let json = """
        {"id":"\(UUID().uuidString)","gymID":"\(UUID().uuidString)","name":"r","grade":"","colorHex":"#FF0000",
         "photoFilename":"p.jpg","holds":[[[0.1,0.1],[0.05,0.05]]],"scannedAt":0,"sent":false,"note":""}
        """.data(using: .utf8)!
        let route = try JSONDecoder().decode(Route.self, from: json)
        #expect(route.outlines == nil)
        #expect(route.outline(at: 0) == nil)
    }
}

/// A photograph taken on its side is read the way up it is shown.
@Suite("Upright photographs")
struct UprightTests {
    @Test func aSidewaysStillComesUpright() {
        let w = 300, h = 200
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let r = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: f)
        let raw = r.image { ctx in
            UIColor.gray.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            UIColor.red.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 60, height: 60))
        }.cgImage!
        // Stored sideways: the pixels are 300 by 200, the picture is shown 200 by 300.
        let sideways = UIImage(cgImage: raw, scale: 1, orientation: .right)
        #expect(sideways.cgImage!.width == 300)
        let up = sideways.upright
        #expect(up.cgImage!.width == 200 && up.cgImage!.height == 300)
        #expect(up.imageOrientation == .up)
        // The red square was top-left in the buffer; rotated right it is top-right.
        let hold = RouteScanner.hold(in: up.cgImage!, at: CGPoint(x: 0.9, y: 0.1))
        #expect(hold != nil)
        #expect(RouteScanner.hold(in: up.cgImage!, at: CGPoint(x: 0.1, y: 0.1)) == nil)
    }

    @Test func anUprightPhotoIsLeftAlone() {
        let r = UIGraphicsImageRenderer(size: CGSize(width: 50, height: 50), format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }())
        let ui = r.image { ctx in UIColor.gray.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 50, height: 50)) }
        #expect(ui.upright === ui)
    }
}

/// What is not a hold, and what shape a hold has.
@Suite("Hold shapes and patches")
struct HoldShapeRuleTests {
    private func canvas(_ draw: (CGContext) -> Void) -> CGImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 240, height: 240), format: f).image { ctx in
            UIColor(white: 0.55, alpha: 1).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 240, height: 240))
            draw(ctx.cgContext)
        }.cgImage!
    }
    private func area(_ poly: [CGPoint]) -> Double {
        guard poly.count >= 3 else { return 0 }
        var a = 0.0
        for i in poly.indices { let p = poly[i], q = poly[(i + 1) % poly.count]; a += p.x * q.y - q.x * p.y }
        return abs(a) / 2
    }

    /// The outline follows a U into its bend. The defect: a hull bridged it.
    @Test func aUShapedHoldKeepsItsBend() throws {
        let image = canvas { c in
            c.setFillColor(UIColor.red.cgColor)
            // Under the sheet limit: a hold is a small share of a wall.
            c.fill(CGRect(x: 90, y: 90, width: 12, height: 44))
            c.fill(CGRect(x: 128, y: 90, width: 12, height: 44))
            c.fill(CGRect(x: 90, y: 122, width: 50, height: 12))
        }
        let hold = try #require(RouteScanner.detectHolds(in: image, color: Lab(r: 255, g: 0, b: 0)).first)
        let traced = area(hold.outline)
        let boxArea = Double(hold.rect.width * hold.rect.height)
        // The U covers 48% of its box; a hull would cover nearly all of it.
        #expect(traced < boxArea * 0.7, "\(traced / boxArea)")
        #expect(traced > boxArea * 0.3)
    }

    /// A ring is not a lump.
    @Test func aRingOfGlareIsNotAHold() {
        let image = canvas { c in
            c.setFillColor(UIColor.red.cgColor)
            c.fillEllipse(in: CGRect(x: 70, y: 70, width: 100, height: 100))
            c.setFillColor(UIColor(white: 0.55, alpha: 1).cgColor)
            c.fillEllipse(in: CGRect(x: 77, y: 77, width: 86, height: 86))
        }
        #expect(RouteScanner.detectHolds(in: image, color: Lab(r: 255, g: 0, b: 0)).isEmpty)
    }

    /// Chalk on a green hold is not a white hold.
    @Test func aPatchOnAnotherRoutesHoldIsNotAHold() throws {
        let image = canvas { c in
            c.setFillColor(UIColor(red: 0.2, green: 0.6, blue: 0.2, alpha: 1).cgColor)
            c.fillEllipse(in: CGRect(x: 60, y: 60, width: 100, height: 100))
            c.setFillColor(UIColor.white.cgColor)
            c.fillEllipse(in: CGRect(x: 95, y: 95, width: 30, height: 30))   // chalk on the green
            c.fillEllipse(in: CGRect(x: 180, y: 180, width: 30, height: 30)) // a white hold on the wall
        }
        let bmp = try #require(Bitmap(image, targetWidth: 240))
        let green = Lab(r: 51, g: 153, b: 51), white = Lab(r: 255, g: 255, b: 255)
        var labels = RouteScanner.segment(bmp, colors: [green, white], tolerance: 30)
        let whites = RouteScanner.holds(in: bmp, labels: &labels, index: 1, colors: [green, white])
        #expect(whites.count == 1, "\(whites.count)")
        #expect(whites.first.map { $0.rect.midX > 0.6 } == true)
    }

    /// Chalk on the lip of a green hold is part of the green hold: the
    /// hold's box reaches round the chalk, and a white hold on the wall is
    /// left alone.
    @Test func chalkOnAHoldIsPartOfTheHold() throws {
        let image = canvas { c in
            c.setFillColor(UIColor(red: 0.2, green: 0.6, blue: 0.2, alpha: 1).cgColor)
            c.fillEllipse(in: CGRect(x: 60, y: 60, width: 60, height: 60))
            c.setFillColor(UIColor.white.cgColor)
            c.fillEllipse(in: CGRect(x: 100, y: 78, width: 30, height: 24))   // chalk over the right lip
            c.fillEllipse(in: CGRect(x: 180, y: 180, width: 30, height: 30))  // a white hold on the wall
        }
        let bmp = try #require(Bitmap(image, targetWidth: 240))
        let green = Lab(r: 51, g: 153, b: 51), white = Lab(r: 255, g: 255, b: 255)
        var labels = RouteScanner.segment(bmp, colors: [green, white], tolerance: 30)
        let greens = RouteScanner.holds(in: bmp, labels: &labels, index: 0, colors: [green, white])
        #expect(greens.count == 1, "\(greens.count)")
        let g = try #require(greens.first)
        // The chalk runs to x = 130 of 240; without it the green stops at 120.
        #expect(g.rect.maxX > 126.0 / 240, "\(g.rect.maxX * 240)")
        #expect(g.rect.maxX < 134.0 / 240)
        var labels2 = RouteScanner.segment(bmp, colors: [green, white], tolerance: 30)
        let whites = RouteScanner.holds(in: bmp, labels: &labels2, index: 1, colors: [green, white])
        #expect(whites.count == 1, "\(whites.count)")
        #expect(whites.first.map { $0.rect.midX > 0.6 } == true)
    }

    /// A smoothed outline has no pixel staircase: points are not all on
    /// integer pixel centres, and the loop closes.
    @Test func outlinesAreSmooth() throws {
        let image = canvas { c in
            c.setFillColor(UIColor.red.cgColor)
            c.fillEllipse(in: CGRect(x: 60, y: 60, width: 60, height: 44))
        }
        let holds = RouteScanner.detectHolds(in: image, color: Lab(r: 255, g: 0, b: 0))
        let outline = try #require(holds.first?.outline)
        #expect(outline.count >= 20)
        let offGrid = outline.filter { abs($0.x * 240 - 0.5 - ($0.x * 240 - 0.5).rounded()) > 0.05 }
        #expect(offGrid.count > outline.count / 4)
    }

    /// Writing on a hold means it is not a hold, and a colour that was only
    /// stickers is not a route.
    @Test func stickersAreNotHolds() {
        func hold(_ x: Double, _ y: Double) -> RouteScanner.Hold {
            RouteScanner.Hold(rect: CGRect(x: x, y: y, width: 0.04, height: 0.03), area: 0.0012)
        }
        let yellow = RouteScanner.Swatch(hex: "#FFFF00", lab: Lab(r: 255, g: 255, b: 0),
                                         holds: [hold(0.1, 0.1), hold(0.5, 0.5), hold(0.8, 0.8)], score: 1)
        let green = RouteScanner.Swatch(hex: "#00AA00", lab: Lab(r: 0, g: 170, b: 0),
                                        holds: [hold(0.2, 0.2), hold(0.3, 0.3), hold(0.4, 0.4), hold(0.6, 0.6)], score: 1)
        let text = [CGRect(x: 0.1, y: 0.1, width: 0.04, height: 0.03), CGRect(x: 0.5, y: 0.5, width: 0.04, height: 0.03),
                    CGRect(x: 0.8, y: 0.8, width: 0.04, height: 0.03), CGRect(x: 0.6, y: 0.6, width: 0.03, height: 0.02)]
        let kept = RouteScanner.withoutStickers([yellow, green], text: text)
        #expect(kept.count == 1)
        #expect(kept.first?.hex == "#00AA00")
        #expect(kept.first?.holds.count == 3)
    }
}

/// What a dark blob is, and when a muted colour is the wall.
@Suite("Shadows, panels and glare")
struct DarkAndGlareTests {
    private func canvas(_ draw: (CGContext) -> Void) -> CGImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 240, height: 240), format: f).image { ctx in
            UIColor(white: 0.55, alpha: 1).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 240, height: 240))
            draw(ctx.cgContext)
        }.cgImage!
    }

    /// A dark crescent under a red hold is its shadow.
    @Test func theShadowUnderAHoldIsNotAHold() throws {
        let image = canvas { c in
            c.setFillColor(UIColor(white: 0.12, alpha: 1).cgColor)
            c.fillEllipse(in: CGRect(x: 96, y: 112, width: 48, height: 14))   // the shadow
            c.setFillColor(UIColor.red.cgColor)
            c.fillEllipse(in: CGRect(x: 95, y: 90, width: 50, height: 30))    // the hold above it
            c.setFillColor(UIColor(white: 0.12, alpha: 1).cgColor)
            c.fillEllipse(in: CGRect(x: 40, y: 180, width: 30, height: 24))   // a black hold on the wall
        }
        let bmp = try #require(Bitmap(image, targetWidth: 240))
        let red = Lab(r: 255, g: 0, b: 0), black = Lab(r: 30, g: 30, b: 30)
        var labels = RouteScanner.segment(bmp, colors: [red, black], tolerance: 30)
        let blacks = RouteScanner.holds(in: bmp, labels: &labels, index: 1, colors: [red, black])
        #expect(blacks.count == 1, "\(blacks.count)")
        #expect(blacks.first.map { $0.rect.midY > 0.6 } == true)
    }

    /// A dark blob bigger than any hold is panel.
    @Test func aDarkSheetIsNotAHold() throws {
        let image = canvas { c in
            c.setFillColor(UIColor(white: 0.12, alpha: 1).cgColor)
            c.fill(CGRect(x: 20, y: 20, width: 90, height: 60))   // 9.4% of the picture
        }
        let bmp = try #require(Bitmap(image, targetWidth: 240))
        let black = Lab(r: 30, g: 30, b: 30)
        var labels = RouteScanner.segment(bmp, colors: [black], tolerance: 30)
        #expect(RouteScanner.holds(in: bmp, labels: &labels, index: 0, colors: [black]).isEmpty)
    }

    /// Glare a little pinker than the wall is the wall; a muted blue well
    /// away from it is a route.
    @Test func mutedColoursMustStandClearOfTheWall() throws {
        let image = canvas { c in
            // three glare patches, faintly pink
            c.setFillColor(UIColor(red: 0.62, green: 0.53, blue: 0.54, alpha: 1).cgColor)
            for (x, y) in [(30, 30), (120, 60), (60, 150)] { c.fillEllipse(in: CGRect(x: x, y: y, width: 26, height: 20)) }
            // three muted blue holds
            c.setFillColor(UIColor(red: 0.2, green: 0.32, blue: 0.45, alpha: 1).cgColor)
            for (x, y) in [(170, 40), (180, 110), (150, 190)] { c.fillEllipse(in: CGRect(x: x, y: y, width: 26, height: 20)) }
        }
        let found = RouteScanner.palette(in: image)
        let blue = Lab(r: 51, g: 82, b: 115), glare = Lab(r: 158, g: 135, b: 138)
        #expect(found.contains { $0.lab.distance(to: blue) < 20 })
        #expect(!found.contains { $0.lab.distance(to: glare) < 15 }, "\(found.map(\.hex))")
    }
}

/// A tap lands near a hold, not on a pixel.
@Suite("Tapping a hold")
struct TapTests {
    private func canvas(_ draw: (CGContext) -> Void) -> CGImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 240, height: 240), format: f).image { ctx in
            UIColor(white: 0.55, alpha: 1).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 240, height: 240))
            draw(ctx.cgContext)
        }.cgImage!
    }

    /// A tap a little off a small red hold, given the route is red, traces
    /// the hold rather than growing the wall; a tap far from any red
    /// finds nothing of the route.
    @Test func aTapSnapsToTheRoute() throws {
        let image = canvas { c in
            c.setFillColor(UIColor.red.cgColor)
            c.fillEllipse(in: CGRect(x: 100, y: 100, width: 16, height: 12))
            c.setFillColor(UIColor.white.cgColor)
            c.fillEllipse(in: CGRect(x: 106, y: 100, width: 12, height: 8))  // chalk on its lip
        }
        let red = Lab(r: 255, g: 0, b: 0)
        let hold = try #require(RouteScanner.hold(in: image, at: CGPoint(x: 96.0 / 240, y: 112.0 / 240), route: red))
        #expect(hold.outline.count >= 8)
        #expect(hold.rect.minX > 95.0 / 240 && hold.rect.minX < 103.0 / 240, "\(hold.rect)")
        #expect(hold.rect.maxX > 117.0 / 240, "chalk on the lip is the hold's: \(hold.rect)")
        #expect(RouteScanner.hold(in: image, at: CGPoint(x: 0.2, y: 0.8), route: red) == nil)
    }

    /// A black hold with chalk rubbed into it is one hold, box and all.
    @Test func aChalkedBlackHoldIsOneHold() throws {
        let image = canvas { c in
            c.setFillColor(UIColor(white: 0.08, alpha: 1).cgColor)
            c.fillEllipse(in: CGRect(x: 90, y: 90, width: 30, height: 20))
            c.setFillColor(UIColor(white: 0.75, alpha: 1).cgColor)
            c.fillEllipse(in: CGRect(x: 98, y: 94, width: 14, height: 10))   // the chalk and gloss
        }
        let bmp = try #require(Bitmap(image, targetWidth: 240))
        let black = Lab(r: 20, g: 20, b: 20)
        var labels = RouteScanner.segment(bmp, colors: [black], tolerance: 30, ground: RouteScanner.groundColors(in: bmp))
        let holds = RouteScanner.holds(in: bmp, labels: &labels, index: 0, colors: [black])
        #expect(holds.count == 1, "\(holds.count)")
        let h = try #require(holds.first)
        #expect(h.rect.width > 28.0 / 240 && h.rect.height > 18.0 / 240, "\(h.rect)")
    }
}

/// A black hold whose lit face is wall grey is still one hold.
@Suite("Black holds with a grey face")
struct BlackBayTests {
    @Test func theBayInsideTheRimIsTheHold() throws {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 240, height: 240), format: f).image { ctx in
            UIColor(white: 0.55, alpha: 1).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 240, height: 240))
            let c = ctx.cgContext
            // A dark rim, open at the top right, round a wall-grey face.
            c.setFillColor(UIColor(white: 0.08, alpha: 1).cgColor)
            c.fillEllipse(in: CGRect(x: 90, y: 90, width: 40, height: 30))
            c.setFillColor(UIColor(white: 0.55, alpha: 1).cgColor)
            c.fillEllipse(in: CGRect(x: 100, y: 96, width: 26, height: 18))
            c.fill(CGRect(x: 112, y: 88, width: 16, height: 10))
        }.cgImage!
        let bmp = try #require(Bitmap(image, targetWidth: 240))
        let black = Lab(r: 20, g: 20, b: 20)
        var labels = RouteScanner.segment(bmp, colors: [black], tolerance: 30, ground: RouteScanner.groundColors(in: bmp))
        let holds = RouteScanner.holds(in: bmp, labels: &labels, index: 0, colors: [black])
        let h = try #require(holds.first)
        #expect(holds.count == 1)
        // Filled, the hold covers most of its box rather than a rim's share.
        #expect(h.area * 240 * 240 > 40 * 30 * 0.6, "\(h.area * 240 * 240)")
    }
}
