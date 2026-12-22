import Foundation
import CoreGraphics
import Vision
import ImageIO

/// Finds a route in a photo of a wall.
///
/// Gyms mark routes by hold color, so that is what this reads. You tap one hold,
/// and every hold close enough to it in color is picked out. That is the same
/// signal a climber uses standing at the bottom of the wall, and it needs no
/// trained model, no dataset and no gym partnership: it works on the first photo
/// in any gym on earth.
///
/// What it is not: it does not recognize hold *shapes*, and it cannot tell a route
/// apart from unrelated holds that happen to share its color. The review step
/// exists so the climber can throw those out.
enum RouteScanner {

    /// A detected hold, in normalized image coordinates with the origin top left.
    struct Hold: Identifiable, Hashable {
        var id = UUID()
        var rect: CGRect
        var area: Double
        /// The hold's outline, normalised: the traced boundary of its pixels,
        /// smoothed and thinned, so a concave hold keeps its concavities. It
        /// said convex hull here for a long time after it stopped being one,
        /// and that sent a reading of the chalk problem down the wrong path.
        /// Empty for a hold placed by hand with nothing under it.
        var outline: [CGPoint] = []
    }

    struct Result {
        var holds: [Hold]
        var colorHex: String
        /// Grades read off a route tag, most plausible first.
        var grades: [String]
    }

    // Tuning. A hold is a small fraction of a wall photo, and a blob that fills
    // half the frame is a mat or a wall panel, not a hold.
    static let minAreaFraction = 0.00015
    static let maxAreaFraction = 0.06
    /// Analysis resolution. Big enough to separate holds, small enough to be instant.
    static let workingWidth = 420
    /// What is hold shaped. A hold is a lump: it fills most of its box and is
    /// not much longer than it is wide. The shadow line down an arete is
    /// neither, and at five and a half to one it was passing as a hold and
    /// being made the first move of the route.
    static let holdAspect = 3.2
    static let holdFill = 0.36
    /// A curved hold, a crescent or a snake, fills little of its box and is
    /// still a hold. Below this aspect the box is compact enough that a thin
    /// fill is a bend rather than a line, and the fill rule is eased.
    static let curvedAspect = 2.0
    static let curvedFill = 0.22

    /// A blob this many pixels thick at working width is a hold whatever
    /// its outline, up to this aspect. The orange snakes on the first wall
    /// run about twelve wide; an arete's shadow runs two.
    static let thickHold = 7.0
    static let snakeAspect = 6.0

    static func isHoldShaped(fill: Double, aspect: Double) -> Bool {
        aspect < holdAspect && (fill > holdFill || (aspect < curvedAspect && fill > curvedFill))
    }

    // MARK: Color segmentation

    /// - Parameters:
    ///   - sample: the tapped point, normalized, origin top left.
    ///   - tolerance: CIE76 color distance. Around 20 is tight, 45 is generous.
    static func detectHolds(in image: CGImage,
                            sample: CGPoint,
                            tolerance: Double = 30) -> (holds: [Hold], colorHex: String) {
        guard let bmp = Bitmap(image, targetWidth: workingWidth) else { return ([], "#888888") }

        let sx = Int((Double(bmp.width) * sample.x).rounded())
        let sy = Int((Double(bmp.height) * sample.y).rounded())
        let target = bmp.averageLab(around: (sx, sy), radius: 2)
        let hex = bmp.hex(at: (min(max(sx, 0), bmp.width - 1), min(max(sy, 0), bmp.height - 1)))
        return (sharpened(holds(in: bmp, target: target, tolerance: tolerance),
                          in: image, color: target, tolerance: tolerance), hex)
    }

    /// The same, from a color rather than from a point on the screen. This is
    /// what a tap on a chip runs when the wall's other colors are not to hand.
    static func detectHolds(in image: CGImage, color: Lab,
                            tolerance: Double = 30) -> [Hold] {
        guard let bmp = Bitmap(image, targetWidth: workingWidth) else { return [] }
        return sharpened(holds(in: bmp, target: color, tolerance: tolerance),
                         in: image, color: color, tolerance: tolerance)
    }

    /// Every blob close enough to one color to be a hold of it.
    static func holds(in bmp: Bitmap, target: Lab, tolerance: Double) -> [Hold] {
        let n = bmp.width * bmp.height
        var mask = [Bool](repeating: false, count: n)
        var chalked = [Bool](repeating: false, count: n)
        for i in 0..<n {
            let lab = bmp.lab(at: i)
            mask[i] = lab.distance(to: target) < tolerance
            if !mask[i] { chalked[i] = isChalked(lab, route: target) }
        }
        // Grow each patch of real colour into the chalk against it.
        //
        // This path is the one a tap runs and it had no notion of chalk at
        // all: a ball of colour in Lab, and a chalked lip sits outside it, so
        // a hold came back with the part a hand had touched bitten out of it.
        //
        // Grown rather than matched. Letting chalked pixels into the mask
        // outright let them form blobs of their own, and on the orange route
        // that turned ten holds into thirty-one: bare wall, the red holds and
        // chalk marks on a panel, because the line from a saturated colour to
        // white passes through a lit grey wall. A pixel only joins a hold it
        // is touching, and the growth stops after `chalkReach` steps so a
        // chalk streak cannot carry a hold across the wall.
        for _ in 0..<chalkReach {
            var added = false
            var next = mask
            for i in 0..<n where chalked[i] && !mask[i] {
                let x = i % bmp.width
                if (x > 0 && mask[i - 1]) || (x < bmp.width - 1 && mask[i + 1])
                    || (i >= bmp.width && mask[i - bmp.width])
                    || (i + bmp.width < n && mask[i + bmp.width]) {
                    next[i] = true; added = true
                }
            }
            mask = next
            if !added { break }
        }
        return holds(in: bmp, mask: &mask)
    }

    /// The hold shaped things in a mask. A wall, a mat or a floor is one
    /// enormous blob and fails the size filter, which is why no color has to be
    /// excluded by name.
    /// Every blob in a mask with its shape statistics, whether or not it passed.
    /// For looking at what the filters are throwing away.
    struct Blob {
        var rect: CGRect
        var area: Double
        var fill: Double
        var aspect: Double
        var passed: Bool
    }

    static func blobs(in bmp: Bitmap, mask: inout [Bool]) -> [Blob] {
        let total = Double(bmp.width * bmp.height)
        let minPixels = Int(total * minAreaFraction)
        let maxPixels = Int(total * maxAreaFraction)
        var out: [Blob] = []
        for c in components(mask: &mask, width: bmp.width, height: bmp.height,
                            minPixels: max(minPixels, 8), maxPixels: Int(total)) {
            let w = Double(c.maxX - c.minX + 1), h = Double(c.maxY - c.minY + 1)
            let fill = Double(c.count) / (w * h)
            let aspect = max(w / h, h / w)
            out.append(Blob(
                rect: CGRect(x: Double(c.minX) / Double(bmp.width),
                             y: Double(c.minY) / Double(bmp.height),
                             width: w / Double(bmp.width), height: h / Double(bmp.height)),
                area: Double(c.count) / total,
                fill: fill, aspect: aspect,
                passed: w > 2 && h > 2 && isHoldShaped(fill: fill, aspect: aspect) && c.count <= maxPixels))
        }
        return out.sorted { $0.area > $1.area }
    }

    /// - Parameters:
    ///   - labels: which candidate each pixel went to, for the patch rule.
    ///   - colors: the candidates, so the rule knows which labels are coloured
    ///     routes. The dark candidate claims the shadowed rim of every hold,
    ///     and counted as "another route" it made every hold a patch.
    static func holds(in bmp: Bitmap, mask: inout [Bool],
                      labels: [Int8]? = nil, index: Int = -1, colors: [Lab] = [],
                      ground: [Lab] = []) -> [Hold] {
        let wall = ground.isEmpty ? groundColors(in: bmp) : ground
        let isWall: (Int) -> Bool = { i in i < bmp.width * bmp.height && isGround(bmp.lab(at: i), wall) }
        let colored = colors.map { ($0.a * $0.a + $0.b * $0.b).squareRoot() >= groundChroma }
        // A dark candidate is black holds, and also every shadow a hold
        // throws and every piece of dark panel. Two more rules for it.
        let dark = colors.indices.contains(index) && colors[index].l < darkHold
        // Only a pale candidate can be a patch: chalk is white, and a cream
        // route is where chalk lands. A coloured hold's shaded rim can fall to
        // a candidate outside its hue family, and judged for enclosure every
        // yellow hold on the first wall became a patch on its own shadow.
        let pale = colors.indices.contains(index) && isPale(colors[index])
        let total = Double(bmp.width * bmp.height)
        let minPixels = Int(total * minAreaFraction)
        let maxPixels = Int(total * maxAreaFraction)

        // Chalk. A hold that has been climbed is white where hands went,
        // and read by colour that white is a hole in it or a bite out of
        // its edge. Any bright, colourless pixel not already another
        // route's is chalk a coloured hold can take back, below, when it
        // sits against it. Wall is not excluded here: once a white route
        // and its chalk cover enough of the picture white is called wall,
        // and the chalk on every hold with it. The size cap in adoptChalk
        // is what keeps a hold from flooding into a white panel.
        var chalk: [Bool] = []
        if colors.indices.contains(index), colored[index] || dark, let labels {
            chalk = adoptable(in: bmp, labels: labels, colored: colored, route: colors[index], dark: dark, wall: wall)
        }

        var blobs = components(mask: &mask, width: bmp.width, height: bmp.height,
                               minPixels: max(minPixels, 8), maxPixels: maxPixels,
                               outlines: true)
        if !chalk.isEmpty {
            // Chalk across the middle of a hold splits it into two blobs
            // of colour. Each takes the chalk it touches; put together
            // again they are one blob, and found again as one.
            //
            // A dark route grows by steps instead of flooding. Its chalk
            // set is every neutral pixel lighter than the hold, which on a
            // wall with a painted mural is a fifth of the picture: one
            // flood runs the length of it, trips the touch test, and the
            // whole patch is thrown away, chalked lip and all.
            var union = [Bool](repeating: false, count: bmp.width * bmp.height)
            // Growth that pushed the hold's box outward went onto the wall
            // around it; growth that stayed inside the box filled the hold
            // in. Only the first disagrees with the bay rule below.
            var spread = [Bool](repeating: false, count: bmp.width * bmp.height)
            for i in blobs.indices {
                let box = (blobs[i].minX, blobs[i].minY, blobs[i].maxX, blobs[i].maxY)
                adoptChalk(into: &blobs[i], chalk: &chalk, width: bmp.width, height: bmp.height,
                           reach: dark ? chalkReach * bmp.width / paletteWidth : 0)
                if blobs[i].minX < box.0 || blobs[i].minY < box.1
                    || blobs[i].maxX > box.2 || blobs[i].maxY > box.3 {
                    for p in blobs[i].pixels { spread[Int(p)] = true }
                }
                for p in blobs[i].pixels { union[Int(p)] = true }
            }
            blobs = components(mask: &union, width: bmp.width, height: bmp.height,
                               minPixels: max(minPixels, 8), maxPixels: maxPixels * 2,
                               outlines: true)
            // A black hold's lit face is the grey of the wall, so what the
            // colour read is a dark rim open on one side, and the trace
            // ran into the bay and drew a loop inside the hold. The bay
            // inside the rim's hull is the hold: filled, for the dark
            // route only, with whatever neutral pixels lie there.
            if dark, let labels {
                for i in blobs.indices {
                    // A hold the chalk pass grew outward has its edge
                    // already drawn. Filling its hull on top of that takes
                    // the wall the growth stopped at, and a tight black
                    // hold came back as a smooth bag with wall inside it.
                    if blobs[i].pixels.contains(where: { spread[Int($0)] }) { continue }
                    fillBay(of: &blobs[i], in: bmp, labels: labels, colored: colored, index: index, width: bmp.width)
                }
            }
        }

        // A shard of a hold, cut off from the rest by chalk or shade that
        // nothing adopted, lies inside the hold's box at the same centre
        // and was drawn twice. It goes back into the hold.
        blobs = absorbingShards(blobs, width: bmp.width, height: bmp.height)
        blobs = splittingTouching(blobs, width: bmp.width, height: bmp.height,
                                  minPixels: max(minPixels, 8))

        var found: [Hold] = []
        for var component in blobs {
            let w = Double(component.maxX - component.minX + 1)
            let h = Double(component.maxY - component.minY + 1)
            guard w > 2, h > 2 else { continue }

            // Reject stringy shapes: floor seams, tape lines, wall edges.
            // Unless the string is thick: a snake of a hold is as tall and
            // as thin in its box as a shadow line, and many pixels wide
            // where the shadow is one or two.
            let fill = Double(component.count) / (w * h)
            let aspect = max(w / h, h / w)
            let thick = component.thickness(width: bmp.width) >= thickHold && aspect < snakeAspect
            guard isHoldShaped(fill: fill, aspect: aspect) || thick else { continue }
            // And hollow ones: a ring of glare round a panel encloses a
            // hole. A snake of a hold does not, however little of its hull
            // it fills, and the orange route on the first wall is snakes.
            guard component.holeShare(width: bmp.width, isWall: isWall) < hollow,
                  component.hullFill(width: bmp.width) >= lumpFill else { continue }
            // And patches on another route's hold.
            // A white blob is held to a lower line: chalk on the lip of a
            // hold runs past the hold's edge, and the coloured hold has
            // already taken it in above.
            if pale, let labels, isPatch(component, labels: labels, index: index, colored: colored,
                                         width: bmp.width, height: bmp.height,
                                         share: isChalk(colors[index]) ? chalkPatchShare : patchShare) {
                continue
            }
            // A hold stands clear of the wall. A lit panel is wall that
            // has drifted a shade toward cream, a chalk streak is wall gone
            // a shade whiter, and either can read as a muted route's
            // colour blob by blob. Their pixels sit a little way from the
            // wall's colours; a hold's sit far. A dark candidate is held
            // to it too: the wall colours within `groundReach` of the route
            // are dropped from the comparison, so a black hold on a black
            // panel is measured against the grey it is not and clears the
            // line easily. What does not clear it is paint. The mural on
            // the fourth wall of the pictures sent in is a slate figure
            // nineteen from the wall, under the line, and five pieces of it
            // were drawn as holds.
            if colors.indices.contains(index),
               clearance(of: component, in: bmp, wall: wallApart(from: colors[index], wall),
                         labels: labels, index: index) < holdClearance { continue }
            if dark {
                // A dark blob bigger than any black hold is a panel: by its
                // own dark pixels, not the chalk and the bay it took in.
                let own = labels.map { l in component.pixels.reduce(0) { $0 + (l[Int($1)] == Int8(index) ? 1 : 0) } } ?? component.count
                guard Double(own) / total <= darkSheet else { continue }
                // And a dark blob with a coloured hold sitting on top of it
                // is that hold's shadow: light comes from above. A shadow
                // is a thin crescent; a black volume under a blue hold is a
                // hold, however much blue sits above it.
                let small = Double(component.count) / total <= shadowSize
                if small, let labels, isShadow(component, labels: labels, colored: colored, width: bmp.width) { continue }
                // And a dark blob that is wall in shade: the wedge under a
                // ceiling beam, the seam down a panel's edge. Neutral,
                // clearly lighter than the black route that claimed it,
                // and still darker than the wall it lies on.
                let big = Double(own) / total > bigDark
                if isShade(component, in: bmp, route: colors[index], wall: wall, labels: labels, index: index,
                           lift: big ? bigDarkLift : shadeLift,
                           floor: big ? bigDarkFloor : shadeFloor) { continue }
            }

            found.append(Hold(
                rect: CGRect(x: Double(component.minX) / Double(bmp.width),
                             y: Double(component.minY) / Double(bmp.height),
                             width: w / Double(bmp.width),
                             height: h / Double(bmp.height)),
                area: Double(component.count) / total,
                outline: component.outline(width: bmp.width, height: bmp.height)
            ))
        }
        // Biggest first, so the review list leads with the holds that matter.
        return found.sorted { $0.area > $1.area }
    }

    /// How far, in Lab, a hold's own pixels sit from the wall on median.
    /// The lit panel on the fifth wall sat at 18.4 and the chalk streak
    /// on it at 15.4; the cream volumes on that wall at 31 and more.
    static let holdClearance = 22.0

    /// The wall colours that are not the candidate's own. A white route
    /// on a wall where white has been called scenery would otherwise be
    /// judged against itself and lose every hold.
    private static func wallApart(from color: Lab, _ wall: [Lab]) -> [Lab] {
        wall.filter { $0.distance(to: color) >= groundReach }
    }

    /// The median distance of a blob's pixels from the nearest wall colour,
    /// over a sample of them. Only the blob's own pixels, the ones the
    /// segmentation gave this candidate: adopted chalk is far from a grey
    /// wall by nature, and counted it carried the lit panel on the fifth
    /// wall, with the pale fringe it had taken, past the line.
    private static func clearance(of component: Component, in bmp: Bitmap, wall: [Lab],
                                  labels: [Int8]? = nil, index: Int = -1) -> Double {
        guard !wall.isEmpty, !component.pixels.isEmpty else { return .infinity }
        let step = max(1, component.pixels.count / 400)
        var ds: [Double] = []
        var i = 0
        while i < component.pixels.count {
            let p = Int(component.pixels[i])
            i += step
            if let labels, labels[p] != Int8(index) { continue }
            let lab = bmp.lab(at: p)
            ds.append(wall.map { $0.distance(to: lab) }.min() ?? .infinity)
        }
        guard !ds.isEmpty else { return .infinity }
        ds.sort()
        return ds[ds.count / 2]
    }

    /// How much lighter than its black route a dark blob has to be before
    /// it is shade rather than hold, and how much darker than the wall.
    /// On the third wall the black holds sat within a few points of the
    /// route's lightness, the shadow wedge under the beam fourteen above
    /// it, and the seam shadow ten; the grey wall sat thirty above those.
    static let shadeLift = 8.0
    /// And shade is never darker than this, whatever the route. A black
    /// route read as near black makes a chalk-dusted black hold at 13 to
    /// 18 look lifted; the dimmest shade on any wall sat at 27.
    static let shadeFloor = 27.0

    /// Whether a dark blob is wall in shadow rather than a black hold.
    ///
    /// Three things have to hold at once. The blob has no colour, so a
    /// dark purple hold in good light is not shade. It is clearly lighter
    /// than the route's own colour, so a black hold is not. And it is
    /// clearly darker than the wall round it, so a dark hold on a black
    /// panel, which is lighter than the panel, is not. The wall round it
    /// is whatever lies in a band just outside the blob, not the wall
    /// colour nearest the blob in Lab and not only the wall-coloured
    /// pixels in the band: the black overhang on the first wall is no
    /// wall colour at all, and judged against the chalk-dusted patches
    /// of it that pass for grey, every hold on it was called shade.
    private static func isShade(_ c: Component, in bmp: Bitmap, route: Lab, wall: [Lab],
                                labels: [Int8]? = nil, index: Int = -1,
                                lift: Double = shadeLift, floor: Double = shadeFloor) -> Bool {
        guard !c.pixels.isEmpty, !wall.isEmpty else { return false }
        let step = max(1, c.pixels.count / 400)
        var ls: [Double] = [], chromas: [Double] = []
        var i = 0
        // The blob's own pixels: a black hold that has taken in its gloss
        // and chalk is lighter for it, and is not shade for it.
        while i < c.pixels.count {
            let p = Int(c.pixels[i])
            i += step
            if let labels, labels[p] != Int8(index) { continue }
            let lab = bmp.lab(at: p)
            ls.append(lab.l); chromas.append((lab.a * lab.a + lab.b * lab.b).squareRoot())
        }
        guard !ls.isEmpty else { return false }
        ls.sort(); chromas.sort()
        let l = ls[ls.count / 2], chroma = chromas[chromas.count / 2]
        guard chroma < groundChroma, l >= route.l + lift, l >= floor else { return false }
        guard let around = surroundLightness(of: c, in: bmp) else { return false }
        return l <= around - lift
    }

    /// How wide a band round a blob to read the wall from, in pixels.
    static let surroundBand = 4

    /// The median lightness of the pixels in a band just outside a blob,
    /// or nil when there are too few to read.
    private static func surroundLightness(of c: Component, in bmp: Bitmap) -> Double? {
        let (m, w, h) = c.local(width: bmp.width)
        var ls: [Double] = []
        let x0 = c.minX - 1 - surroundBand, y0 = c.minY - 1 - surroundBand
        for y in 0..<(h + 2 * surroundBand) {
            for x in 0..<(w + 2 * surroundBand) {
                let px = x0 + x, py = y0 + y
                guard px >= 0, py >= 0, px < bmp.width, py < bmp.height else { continue }
                // Inside the local box, and on the blob: skip.
                let lx = x - surroundBand, ly = y - surroundBand
                if lx >= 0, ly >= 0, lx < w, ly < h, m[ly * w + lx] { continue }
                ls.append(bmp.lab(at: py * bmp.width + px).l)
            }
        }
        guard ls.count >= 8 else { return nil }
        ls.sort()
        return ls[ls.count / 2]
    }

    /// The largest a black hold is, as a share of the picture. The black
    /// panel on the first wall came in pieces of several per cent each.
    static let darkSheet = 0.012
    /// A dark blob this big is rarely a hold and often a wall face in
    /// shadow: the shaded side of a volume, the dark half of a panel. It
    /// is held to a looser shade line than a hold-sized blob, because at
    /// that size being a little lighter than the route and a lot darker
    /// than the wall round it is enough. The shaded face of the volume on
    /// the first wall sat three points over the black route and fifty
    /// under the wall beside it, and was drawn as a hold.
    static let bigDark = 0.004
    static let bigDarkLift = 3.0
    static let bigDarkFloor = 20.0
    /// A dark blob whose top edge is this much under a coloured route's
    /// pixels is a shadow the hold throws, not a hold.
    static let shadowShare = 0.4
    /// And it has to be the size of one: no bigger than this share of the
    /// picture. A black volume under a blue hold is a hold.
    static let shadowSize = 0.003

    /// Whether a dark blob is the shadow under a coloured hold: along its
    /// top edge, the pixels just above it are mostly another route's.
    private static func isShadow(_ c: Component, labels: [Int8], colored: [Bool], width: Int) -> Bool {
        var top: [Int: Int] = [:]
        for p in c.pixels {
            let i = Int(p), x = i % width, y = i / width
            if let t = top[x] { if y < t { top[x] = y } } else { top[x] = y }
        }
        var over = 0, n = 0
        for (x, y) in top where y >= 2 {
            n += 1
            for dy in 1...2 {
                let l = labels[(y - dy) * width + x]
                if l >= 0, Int(l) < colored.count, colored[Int(l)] { over += 1; break }
            }
        }
        return n > 0 && Double(over) / Double(n) >= shadowShare
    }

    /// Whether a blob sits on another route's hold rather than on the wall.
    private static func isPatch(_ c: Component, labels: [Int8], index: Int, colored: [Bool],
                                width: Int, height: Int, share: Double = patchShare) -> Bool {
        var other = 0, free = 0
        for p in c.pixels {
            let i = Int(p), x = i % width, y = i / width
            for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                let nx = x + dx, ny = y + dy
                guard nx >= 0, ny >= 0, nx < width, ny < height else { continue }
                let l = labels[ny * width + nx]
                if l == Int8(index) { continue }
                if l < 0 { free += 1 }
                else if Int(l) < colored.count, colored[Int(l)] { other += 1 }
                // A neighbour on a grey or dark candidate is a shadow or the
                // wall under another name, and says nothing.
            }
        }
        return other + free > 0 && Double(other) / Double(other + free) > share
    }

    // MARK: Same-colour routes

    /// A gym can set two problems in one colour. Colour alone cannot tell
    /// them apart, so the split rests on the stickers: two tagged starts,
    /// or two tagged finishes, far enough apart to be two routes. With
    /// less evidence than that the colour stays one route; guessing a
    /// boundary is worse than offering one chip with both on it.
    static func splitSameColorRoutes(_ swatches: [Swatch], tags: [Tag]) -> [Swatch] {
        var out: [Swatch] = []
        for swatch in swatches {
            let starts = taggedIndices(.start, holds: swatch.holds, tags: tags)
            let finishes = taggedIndices(.finish, holds: swatch.holds, tags: tags)
            let clusters = routeClusters(swatch.holds, starts: starts, finishes: finishes)
            guard clusters.count > 1 else {
                out.append(swatch)
                continue
            }

            var kept = 0
            for cluster in clusters {
                guard cluster.count >= minimumHolds else { continue }
                var copy = swatch
                copy.id = UUID()
                copy.holds = cluster.map { swatch.holds[$0] }
                kept += 1
                copy.variant = kept
                copy.score = score(copy.holds)
                out.append(copy)
            }
            if kept == 0 { out.append(swatch) }
        }
        return out
    }

    private static func taggedIndices(_ kind: Tag.Kind, holds: [Hold], tags: [Tag]) -> [Int] {
        var result: [Int] = []
        for tag in tags where tag.kind == kind {
            var best: (index: Int, gap: Double)?
            for (i, hold) in holds.enumerated() {
                guard hold.area >= CoverageEngine.tagHold,
                      hold.rect.minY <= tag.point.y + CoverageEngine.tagBelowHold else { continue }
                let gap = Double(max(0, hypot(hold.rect.midX - tag.point.x,
                                              hold.rect.midY - tag.point.y) - max(hold.rect.width, hold.rect.height) / 2))
                if best == nil || gap < best!.gap { best = (index: i, gap: gap) }
            }
            if let best, best.gap <= CoverageEngine.tagReach, !result.contains(best.index) {
                result.append(best.index)
            }
        }
        return result
    }

    private static func routeClusters(_ holds: [Hold], starts: [Int], finishes: [Int]) -> [[Int]] {
        guard holds.count >= minimumHolds else { return [Array(holds.indices)] }

        // Multiple labelled starts are the strongest signal. Partition the
        // colour by shortest graph distance from each start, then use the
        // finish anchors only to reject a partition that never reaches its
        // corresponding end. This keeps secondary holds that sit beside the
        // setter's main hand sequence instead of throwing them away.
        let startAnchors = anchorRepresentatives(starts, holds: holds)
        let finishAnchors = anchorRepresentatives(finishes, holds: holds)

        if startAnchors.count >= 2 {
            let distances = startAnchors.map { graphDistances(from: $0, holds: holds) }
            var groups = Array(repeating: [Int](), count: startAnchors.count)
            for i in holds.indices {
                // By the climbing graph where it reaches; a hold it does not
                // reach, a foot hold below a start, goes to the nearest
                // anchor as the crow flies rather than to nobody.
                if let best = distances.indices.min(by: { distances[$0][i] < distances[$1][i] }),
                   distances[best][i].isFinite {
                    groups[best].append(i)
                } else if let near = startAnchors.indices.min(by: {
                    hypot(holds[startAnchors[$0]].rect.midX - holds[i].rect.midX, holds[startAnchors[$0]].rect.midY - holds[i].rect.midY)
                        < hypot(holds[startAnchors[$1]].rect.midX - holds[i].rect.midX, holds[startAnchors[$1]].rect.midY - holds[i].rect.midY)
                }) {
                    groups[near].append(i)
                }
            }
            let meaningful = groups.filter { $0.count >= minimumHolds }
            if meaningful.count > 1 {
                return meaningful
            }
        }

        // Multiple finishes are the same evidence from the other end.
        if finishAnchors.count >= 2 {
            let distances = finishAnchors.map { graphDistances(from: $0, holds: holds) }
            var groups = Array(repeating: [Int](), count: finishAnchors.count)
            for i in holds.indices {
                // By the climbing graph where it reaches; a hold it does not
                // reach, a foot hold below a start, goes to the nearest
                // anchor as the crow flies rather than to nobody.
                if let best = distances.indices.min(by: { distances[$0][i] < distances[$1][i] }),
                   distances[best][i].isFinite {
                    groups[best].append(i)
                } else if let near = finishAnchors.indices.min(by: {
                    hypot(holds[finishAnchors[$0]].rect.midX - holds[i].rect.midX, holds[finishAnchors[$0]].rect.midY - holds[i].rect.midY)
                        < hypot(holds[finishAnchors[$1]].rect.midX - holds[i].rect.midX, holds[finishAnchors[$1]].rect.midY - holds[i].rect.midY)
                }) {
                    groups[near].append(i)
                }
            }
            let meaningful = groups.filter { $0.count >= minimumHolds }
            if meaningful.count > 1 {
                return meaningful
            }
        }

        // If there are both ends but only one of each, there is no evidence of
        // multiple same-colour routes. Do not manufacture a split.
        if startAnchors.count == 1 && finishAnchors.count == 1 {
            return [Array(holds.indices)]
        }

        // Without two tagged starts or two tagged finishes there is no
        // evidence of a second route in this colour, and the holds stay
        // together. A spatial split was tried here and cut nearly every
        // real route on the six fixture walls in two: a boulder's holds
        // are not evenly spread, and a gap in them is a long move, not a
        // second problem.
        return [Array(holds.indices)]
    }

    private static func anchorRepresentatives(_ anchors: [Int], holds: [Hold]) -> [Int] {
        guard !anchors.isEmpty else { return [] }
        let threshold = 0.16
        var groups: [[Int]] = []
        for anchor in anchors {
            if let i = groups.firstIndex(where: { group in
                group.contains { other in
                    hypot(holds[anchor].rect.midX - holds[other].rect.midX,
                          holds[anchor].rect.midY - holds[other].rect.midY) <= threshold
                }
            }) {
                groups[i].append(anchor)
            } else {
                groups.append([anchor])
            }
        }
        return groups.map { group in
            group.min { a, b in
                let da = group.reduce(0.0) { total, other in
                    total + hypot(holds[a].rect.midX - holds[other].rect.midX,
                                  holds[a].rect.midY - holds[other].rect.midY)
                }
                let db = group.reduce(0.0) { total, other in
                    total + hypot(holds[b].rect.midX - holds[other].rect.midX,
                                  holds[b].rect.midY - holds[other].rect.midY)
                }
                return da < db
            }!
        }
    }

    private static func graphDistances(from source: Int, holds: [Hold]) -> [Double] {
        let n = holds.count
        var cost = Array(repeating: Double.infinity, count: n)
        var open: Set<Int> = [source]
        cost[source] = 0
        let maxStep = 0.30
        let maxDown = 0.12
        while !open.isEmpty {
            guard let current = open.min(by: { cost[$0] < cost[$1] }) else { break }
            open.remove(current)
            for next in 0..<n where next != current {
                let a = holds[current].rect, b = holds[next].rect
                let d = hypot(a.midX - b.midX, a.midY - b.midY)
                let down = b.midY - a.midY
                guard d <= maxStep, down <= maxDown else { continue }
                let edge = d + max(0, down) * 1.5
                let candidate = cost[current] + edge
                if candidate < cost[next] {
                    cost[next] = candidate
                    open.insert(next)
                }
            }
        }
        return cost
    }



    // MARK: Stickers

    /// The holds that are stickers, taken out.
    ///
    /// A start, a finish, a grade: the setters' tags are coloured, and every
    /// one came back as a hold of its colour, the yellow ones as a route of
    /// their own. Writing on a hold means it is not a hold. `text` is where
    /// the photograph had writing, normalised, from `readTags`.
    static func withoutStickers(_ swatches: [Swatch], text: [CGRect]) -> [Swatch] {
        guard !text.isEmpty else { return swatches }
        return swatches.compactMap { s in
            var copy = s
            copy.holds = s.holds.filter { h in
                let area = h.rect.width * h.rect.height
                return !text.contains { t in
                    let overlap = h.rect.intersection(t)
                    guard !overlap.isNull else { return false }
                    let shared = overlap.width * overlap.height
                    if shared >= 0.3 * area { return true }
                    // Or the writing is wholly inside something barely
                    // bigger than the writing, which is a disc.
                    let writing = t.width * t.height
                    return writing > 0 && shared >= stickerWriting * writing
                        && area <= stickerBulk * writing
                }
            }
            return copy.holds.count >= minimumHolds ? copy : nil
        }
    }

    /// How much of a piece of writing must lie inside a hold's box before the
    /// writing is on the hold rather than beside it.
    static let stickerWriting = 0.9
    /// How many times the size of its own writing a sticker may be.
    ///
    /// The rule above asks how much of the hold the writing covers and wants
    /// three tenths. A gym's discs are a good deal wider than the word
    /// printed on them, so on the seventh wall a red Start, a Finish and a
    /// grade disc all came in under that and were drawn as holds of the red
    /// route.
    ///
    /// Asked the other way round the two kinds come apart cleanly. On the
    /// four traced walls every shape whose box holds a whole word and is
    /// under six times the size of that word is a sticker, six of them, and
    /// the smallest real hold with a word inside its box is eight times.
    static let stickerBulk = 6.5

    /// The holds that are on the wall, between the mat and the top.
    static func onTheWall(_ swatches: [Swatch], reading: FaceEngine.Reading, width: Int, height: Int) -> [Swatch] {
        guard reading.floor != nil || reading.top != nil else { return swatches }
        return swatches.compactMap { s in
            var copy = s
            copy.holds = s.holds.filter {
                reading.onTheWall(CGPoint(x: $0.rect.midX, y: $0.rect.midY), width: width, height: height)
            }
            return copy.holds.count >= minimumHolds ? copy : nil
        }
    }

    // MARK: Reading the wall's colors

    /// One color on the wall, and the route it picks out.
    struct Swatch: Identifiable, Equatable {
        var id = UUID()
        /// For drawing the chip.
        var hex: String
        /// The color itself, for finding these holds again at full resolution.
        var lab: Lab
        /// The route, found when the wall was read. This is what gets drawn:
        /// there is no second pass to disagree with it.
        var holds: [Hold]
        /// How much this color looks like a route rather than like scenery.
        var score: Double
        /// When one colour is two routes, told apart by their stickers,
        /// each chip carries its number. Nil for a colour that is one route.
        var variant: Int? = nil

        static func == (a: Swatch, b: Swatch) -> Bool { a.id == b.id }
    }

    /// Reading the whole wall happens at the same resolution as everything
    /// else.
    ///
    /// It used to be coarser, on the reasoning that counting holds needs less
    /// detail than drawing boxes round them. On a real photograph the two
    /// resolutions disagree: blobs that merge at two hundred and forty split at
    /// four hundred and twenty, so a chip said twelve and five boxes appeared.
    /// One pass, one answer, and choosing a colour is now instant because the
    /// holds were found when the wall was read.
    static let paletteWidth = workingWidth
    /// Fewer blobs than this is not a route, it is three holds that happen to
    /// match, or a logo on the mat.
    static let minimumHolds = 3
    /// The share of a colour's pixels that have to sit in hold-sized blobs,
    /// neither speckle nor sheet, for the colour to be a route. On the two
    /// real walls every route is at 0.73 or above and every shade of wall and
    /// shadow at 0.47 or below.
    static let routePurity = 0.6

    /// Every route color Trace can see on this wall, best first.
    ///
    /// This is the way round that matches how a gym works. Routes are set in a
    /// color, the colors are the first thing you see standing at the bottom of
    /// the wall, and asking somebody to tap one hold precisely enough to sample
    /// it, then work a tolerance slider when the tap landed on a shadow, is
    /// asking them to do the computer's job. Trace reads the colors itself and
    /// offers them.
    ///
    /// The wall does not have to be excluded by hand. Wall, mats and floor are
    /// the most common colors in any photograph of a wall, and they come out as
    /// single enormous blobs, which the size filter throws away: a color that
    /// leaves nothing hold shaped behind leaves no swatch.
    /// - Parameter excluding: pixels at `paletteWidth` to read nothing
    ///   from, the people in the shot. See `PeopleEngine`.
    static func palette(in image: CGImage, tolerance: Double = 30,
                        limit: Int = 10, excluding: [Bool]? = nil) -> [Swatch] {
        guard var bmp = Bitmap(image, targetWidth: paletteWidth) else { return [] }
        if let excluding, excluding.count == bmp.width * bmp.height { bmp.excluded = excluding }

        // What the wall is made of, taken out first.
        //
        // Ranking colours by how many pixels they cover finds the wall, the
        // mats, the ceiling and the shadows, every time, because that is what a
        // photograph of a wall is mostly made of. On a flat synthetic wall that
        // did no harm: one colour, one enormous blob, thrown out by the size
        // filter. A real wall is textured, lit unevenly and full of seams, bolt
        // holes and trusses, so it breaks into thousands of small blobs that
        // are exactly hold shaped, and the scan comes back with six shades of
        // grey and no routes.
        let ground = groundColors(in: bmp)
        // A grey that is not quite the wall's grey is still the wall: a shadow,
        // a seam, a panel in different light. Neutral candidates have to stand
        // well clear of every ground colour or they are dropped, which is what
        // keeps a route of white holds and loses the 41 boxes of panel shade
        // that led the list once shading was allowed for.
        let candidates = commonColors(in: bmp, apart: tolerance * 0.6, ground: ground)
            .filter { c in
                let chroma = (c.lab.a * c.lab.a + c.lab.b * c.lab.b).squareRoot()
                // A grey, and a muted colour too, has to stand clear of the
                // wall. Glare on a grey-blue panel comes back faintly pink
                // and a lit slab faintly cream, each a shade of the wall
                // with a little colour in it, and each was offered as a
                // route of forty holds.
                guard chroma < mutedChroma else { return true }
                let nearest = ground.map { $0.distance(to: c.lab) }.min() ?? .infinity
                if nearest >= neutralClearance { return true }
                // A muted colour that is clearly its own hue and clearly
                // lighter or darker than the wall is a route: the blue on
                // the second wall is both. Glare is the wall's own
                // lightness with a little colour in it, and is neither.
                guard chroma >= mutedFloor else { return false }
                return ground.allSatisfy { g in
                    let hueDistance = ((g.a - c.lab.a) * (g.a - c.lab.a) + (g.b - c.lab.b) * (g.b - c.lab.b)).squareRoot()
                    return hueDistance >= mutedHueClearance && abs(g.l - c.lab.l) >= mutedLightnessClearance
                }
            }
        // One hue, one route. A yellow hold in the light, the same hold in
        // shadow and the same hold under chalk sit far apart in Lab, and the
        // histogram keeps them as three colours; each then got a third of the
        // route and the rest of its boxes went to its neighbours. Shades of
        // one hue are joined here and their holds pooled.
        let families = hueFamilies(candidates)
        var labels = segment(bmp, colors: candidates.map(\.lab), tolerance: tolerance,
                             ground: ground)
        var family = [Int8](repeating: -1, count: candidates.count)
        for (f, members) in families.enumerated() { for m in members { family[m] = Int8(f) } }
        for i in labels.indices where labels[i] >= 0 { labels[i] = family[Int(labels[i])] }
        let joined = families.map { members in
            members.map { candidates[$0] }.max { $0.count < $1.count }!
        }
        var swatches: [Swatch] = []
        let total = Double(bmp.width * bmp.height)
        for (i, candidate) in joined.enumerated() {
            // A route is made of holds. A shade of the wall that happens to
            // leave a few hold-shaped scraps behind has most of its pixels in
            // speckle too small to be anything and in panels too big to be a
            // hold. On a wall of grey-blue panels in uneven light two such
            // shades led the list, boxed the wall, and were called routes.
            // Judged on size alone, not shape: the orange route on the first
            // wall is long curvy holds that fail the shape test and are holds.
            var mask = [Bool](repeating: false, count: labels.count)
            var labelled = 0
            for j in labels.indices where labels[j] == Int8(i) { mask[j] = true; labelled += 1 }
            let sized = blobs(in: bmp, mask: &mask)
                .filter { $0.area <= maxAreaFraction }
                .reduce(0.0) { $0 + $1.area } * total
            guard labelled > 0, sized / Double(labelled) >= routePurity else { continue }
            let found = holds(in: bmp, labels: &labels, index: i, colors: joined.map(\.lab), ground: ground)
            guard found.count >= minimumHolds else { continue }
            swatches.append(Swatch(hex: candidate.hex, lab: candidate.lab,
                                   holds: found,
                                   score: score(found)
                                        * distinctness(candidate.lab, from: ground)))
        }
        return Array(swatches.sorted { $0.score > $1.score }.prefix(limit))
    }

    /// Every blob of one color, where a pixel belongs to whichever of the
    /// wall's colors is nearest to it.
    ///
    /// A plain distance mask cannot separate a red route from an orange one:
    /// widen it enough to find the shaded side of a red hold and it has taken
    /// in the orange route too. Letting every pixel go to its nearest color
    /// instead means the two routes divide the wall between them, which is what
    /// the eye does standing in front of it.
    static func holds(in bmp: Bitmap, colors: [Lab], index: Int,
                      tolerance: Double) -> [Hold] {
        guard colors.indices.contains(index) else { return [] }
        let ground = groundColors(in: bmp)
        var labels = segment(bmp, colors: colors, tolerance: tolerance, ground: ground)
        return holds(in: bmp, labels: &labels, index: index, colors: colors, ground: ground)
    }

    // MARK: Shades of one hue

    /// How far apart in hue two colours can be and still be one route, in
    /// radians. About twenty degrees: orange and pink on the third wall are
    /// twenty-six apart, the two pinks ten.
    static let familyHue = 0.35
    /// And how much more saturated one can be than the other. A yellow hold
    /// in shadow keeps about three quarters of its chroma; a cream hold has
    /// under half of a yellow one's, and is a different route.
    static let familyChroma = 1.6
    /// And how much more, when the shade is the darker of the two. Shadow
    /// takes a hold's colour down with the light, not only its lightness:
    /// the orange snake at the foot of the first wall keeps three fifths of
    /// its chroma in the shade there, and held to the same line as a pale
    /// colour that shaded half was offered as a route of its own. The hold
    /// was then two slivers, each too thin to be hold shaped, and the scan
    /// drew neither.
    static let shadeFamilyChroma = 1.8
    /// Below this chroma a colour has no hue worth grouping on.
    static let familyMinChroma = 20.0

    /// Candidates grouped by hue, each group led by its most common member.
    /// Membership is judged against the leader, not the last member joined,
    /// so a chain cannot walk from orange through yellow into green.
    static func hueFamilies(_ candidates: [Candidate]) -> [[Int]] {
        func chroma(_ l: Lab) -> Double { (l.a * l.a + l.b * l.b).squareRoot() }
        func hue(_ l: Lab) -> Double { atan2(l.b, l.a) }
        var families: [[Int]] = []
        for i in candidates.indices.sorted(by: { candidates[$0].count > candidates[$1].count }) {
            let c = candidates[i].lab
            var joined = false
            if chroma(c) >= familyMinChroma {
                for f in families.indices {
                    let lead = candidates[families[f][0]].lab
                    guard chroma(lead) >= familyMinChroma else { continue }
                    var dh = abs(hue(c) - hue(lead))
                    if dh > .pi { dh = 2 * .pi - dh }
                    let ratio = max(chroma(c), chroma(lead)) / min(chroma(c), chroma(lead))
                    // A cream is paler than the yellow it is not, a shaded
                    // face darker than the lit one it is. Only the darker
                    // side is given the longer line.
                    let limit = c.l < lead.l ? shadeFamilyChroma : familyChroma
                    if dh < familyHue, ratio <= limit { families[f].append(i); joined = true; break }
                }
            }
            if !joined { families.append([i]) }
        }
        return families
    }

    // MARK: What the wall is made of

    /// How close to a wall colour a pixel has to be before it is wall.
    ///
    /// Tight on purpose. A white hold on a grey wall and a cream hold on a
    /// concrete panel are both real routes, and a generous reach around the
    /// wall's own grey swallows them.
    static let groundReach = 13.0
    /// A colour covering this much of the photograph is scenery, not a route.
    ///
    /// The separation is not close. On a real wall the panels, the ceiling, the
    /// mats and the shadowed overhang each run from a few per cent of the
    /// picture into the tens, while the busiest route colour on a wall covered
    /// in holds came to a little over half of one per cent. Two per cent sits
    /// in the gap with room on both sides.
    ///
    /// This replaced a rule that took the most common colours until they
    /// covered some share of the picture, which is the same thing said in a way
    /// that breaks: on a wall with less scenery in the frame, the running total
    /// keeps going and eats the route.
    static let groundShare = 0.02
    static let groundLimit = 12

    /// Below this chroma a colour is a grey, a beige or a shadow: the stuff
    /// walls, mats and ceilings are made of. Above it, covering a lot of the
    /// picture is not enough on its own to be called scenery.
    static let groundChroma = 16.0
    /// How far a neutral colour has to sit from the wall's own colours before
    /// it can be a route rather than a shade of the wall.
    static let neutralClearance = 25.0
    /// Below this chroma a candidate is muted enough to be a shade of the
    /// wall, and is held to the same clearance as a grey. A real muted
    /// route, the blue on the second wall at 21, stands thirty from its
    /// wall; glare stands under twenty.
    static let mutedChroma = 28.0
    /// How little colour a route may have and still be let through on its
    /// hue and lightness alone. Below `groundChroma` a colour is treated as
    /// a grey everywhere else, and a grey held to that line loses the dusty
    /// purple route on the second wall of the pictures sent in: its holds
    /// read at a chroma of 15, one unit under, so eleven holds were filed as
    /// a shade of concrete. They stand twenty from the wall in hue and
    /// thirteen in lightness, which glare never does.
    static let mutedFloor = 14.0
    static let mutedHueClearance = 18.0
    static let mutedLightnessClearance = 8.0
    /// A pixel this faintly coloured, and darker than a route, can still be
    /// that route's hold in deep shadow. Below it there is no hue to read.
    static let shadowChroma = 7.0
    /// Only a clearly coloured route claims shadow pixels by hue alone; a
    /// muted one would claim the wall.
    static let shadowCandidateChroma = 24.0
    /// Hue agreement for a shadow pixel, in radians. About thirty degrees.
    static let shadowHue = 0.5
    /// How far, in pixels at working width, a route may grow into its shadow.
    static let shadowGrow = 10

    /// The colours of the wall, the mats, the ceiling and the shadows.
    ///
    /// Share alone was the rule, and on the second real wall it threw the
    /// routes away: a blue route with two big volumes covered 2.2% of the
    /// photograph and a yellow one 2.4%, both past the line, and both were
    /// removed as scenery before the palette was read. So a colour past the
    /// line is scenery only if it comes as a sheet: its biggest piece is
    /// bigger than any hold could be. A blue route is not, whatever it covers.
    ///
    /// Greys used to skip that test and be called scenery outright, which cost
    /// a whole route. The cream holds on the third wall of the pictures sent
    /// in cover 8% of the photograph, past the line, and at a chroma of 15
    /// they read as grey, so the colour of the three largest holds on the wall
    /// was filed as a shade of concrete and every cream pixel was then struck
    /// out of the segmentation. Held to the sheet test instead, the cream's
    /// biggest piece is 2.5% and the concrete's is 32%, and the route comes
    /// back. The cost is one route of chalk glare on the second wall, whose
    /// smears are as hold shaped as the holds they sit on: nothing measured
    /// here tells the two apart.
    static func groundColors(in bmp: Bitmap) -> [Lab] {
        let total = Double(bmp.width * bmp.height)
        return commonColors(in: bmp, step: 12, keep: groundLimit, apart: groundReach)
            .filter { Double($0.count) / total >= groundShare }
            .filter { isScenery($0.lab, in: bmp) }
            .map(\.lab)
    }

    /// A neutral this dark is not a wall: walls are mid grey, and what is near
    /// black on one is a black route, a shadow under a volume, or a bolt
    /// hole. Those are told apart by shape below, not written off here. On
    /// the fourth wall the black route and its shadows together covered five
    /// per cent of the picture and the route was never offered.
    static let darkHold = 35.0

    static func isScenery(_ lab: Lab, in bmp: Bitmap) -> Bool {
        let total = bmp.width * bmp.height
        var mask = [Bool](repeating: false, count: total)
        for i in 0..<total { mask[i] = bmp.lab(at: i).distance(to: lab) < groundReach }
        let biggest = components(mask: &mask, width: bmp.width, height: bmp.height,
                                 minPixels: 8, maxPixels: total).map(\.count).max() ?? 0
        return Double(biggest) / Double(total) > maxAreaFraction
    }

    static func isGround(_ lab: Lab, _ ground: [Lab]) -> Bool {
        ground.contains { $0.distance(to: lab) < groundReach }
    }

    /// Which of the wall's colors each pixel belongs to, or -1 for none of them.
    ///
    /// Done once for the whole palette rather than once per color. The naive
    /// version rebuilt this for every candidate, which is the same work
    /// fourteen times over and turns reading a wall from a moment into a wait.
    static func segment(_ bmp: Bitmap, colors: [Lab], tolerance: Double,
                        ground: [Lab] = []) -> [Int8] {
        var labels = [Int8](repeating: -1, count: bmp.width * bmp.height)
        var shadow = [Int8](repeating: -1, count: bmp.width * bmp.height)
        guard !colors.isEmpty, colors.count < 127 else { return labels }
        for i in 0..<(bmp.width * bmp.height) {
            if bmp.isExcluded(i) { continue }
            let lab = bmp.lab(at: i)
            // Wall is wall, however close it happens to sit to a route colour.
            if isGround(lab, ground) { continue }
            // A pixel with colour in it may be a shaded face of a hold, so
            // lightness counts for less. A grey pixel has no shaded face to be:
            // it is wall, and it has to match a candidate outright, and closely.
            let chroma = (lab.a * lab.a + lab.b * lab.b).squareRoot()
            let shaded = chroma >= groundChroma
            var nearest: Int8 = -1
            var best = shaded ? tolerance : tolerance * 0.6
            for (j, color) in colors.enumerated() {
                let d = shaded ? lab.shadeDistance(to: color) : lab.distance(to: color)
                if d < best { best = d; nearest = Int8(j) }
            }
            labels[i] = nearest

            // Deep shadow. A small hold under a volume keeps its hue and loses
            // nearly everything else: chroma falls under the grey line and
            // every distance above fails. What survives is the direction of
            // the colour. A dim pixel still faintly the route's hue, and darker
            // than the route, is noted here and adopted below, but only next to
            // a pixel already the route's: a shaded face touches a lit one. By
            // hue alone, without that, the dark panel on the first wall came
            // back as thirty boxes of yellow.
            if nearest < 0, chroma >= shadowChroma, chroma < groundChroma {
                let hue = atan2(lab.b, lab.a)
                for (j, color) in colors.enumerated() {
                    let cChroma = (color.a * color.a + color.b * color.b).squareRoot()
                    guard cChroma >= shadowCandidateChroma, lab.l < color.l else { continue }
                    var dh = abs(hue - atan2(color.b, color.a))
                    if dh > .pi { dh = 2 * .pi - dh }
                    if dh < shadowHue { shadow[i] = Int8(j); break }
                }
            }
        }

        // Grow the routes into their own shadows, a ring at a time.
        let w = bmp.width, h = bmp.height
        for _ in 0..<shadowGrow {
            var adopted: [(Int, Int8)] = []
            for i in 0..<(w * h) where labels[i] < 0 && shadow[i] >= 0 {
                let x = i % w, y = i / w, want = shadow[i]
                if (x > 0 && labels[i - 1] == want) || (x < w - 1 && labels[i + 1] == want)
                    || (y > 0 && labels[i - w] == want) || (y < h - 1 && labels[i + w] == want) {
                    adopted.append((i, want))
                }
            }
            if adopted.isEmpty { break }
            for (i, j) in adopted { labels[i] = j }
        }
        return labels
    }

    static func holds(in bmp: Bitmap, labels: inout [Int8], index: Int, colors: [Lab] = [],
                      ground: [Lab] = []) -> [Hold] {
        var mask = [Bool](repeating: false, count: labels.count)
        for i in labels.indices { mask[i] = labels[i] == Int8(index) }
        return holds(in: bmp, mask: &mask, labels: labels, index: index, colors: colors, ground: ground)
    }

    /// A lump fills this much of its own convex hull. A crescent fills about
    /// half, a chalked black hold with the chalk read as cream about a third;
    /// a ring of glare round a panel, under a quarter.
    static let lumpFill = 0.1
    /// A blob enclosing this much background, against its own pixels, is a
    /// ring: the ring on the fourth wall enclosed several times its own
    /// area.
    static let hollow = 0.5
    /// A blob whose edge touches another route's pixels more than it touches
    /// wall is a patch on that route's hold: chalk on a green sloper read as
    /// a white hold, the lit face of a red hold read as orange.
    static let patchShare = 0.5
    /// Below this chroma a candidate is white, cream, grey or black: the
    /// colours chalk and shadow come in, and the only ones the patch rule
    /// is applied to.
    static let paleChroma = 40.0
    static let paleLightness = 70.0
    /// And a white blob is a patch when this much of its edge is on a
    /// coloured route: chalk on a lip hangs over the edge of the hold.
    static let chalkPatchShare = 0.25

    /// White, cream, grey or black: chalk and shadow come in these, and a
    /// muted blue does not.
    static func isPale(_ c: Lab) -> Bool {
        let chroma = (c.a * c.a + c.b * c.b).squareRoot()
        return chroma < groundChroma || (c.l >= paleLightness && chroma < paleChroma)
    }

    /// Chalk is bright and has little hue: lighter than this and under the
    /// pale line in chroma. Not the grey line: where chalk meets the hold's
    /// colour the pixels blend, and judged by the grey line that blended
    /// rim walled the chalk off from the hold it sits on.
    static let chalkLightness = 62.0
    /// How much of a chalk patch's edge has to lie against the hold for
    /// the patch to be the hold's. Chalk on a hold borders the hold along
    /// most of its edge, and chalk in a bay or a hole along all of it; a
    /// white hold leaning on a green one touches it along a sliver.
    static let chalkTouch = 0.35
    /// And a runaway: a patch past this many times the hold's own size
    /// is a white panel, whatever it touches.
    static let chalkRunaway = 4.0

    /// The pixels a route's holds may take in as chalk: white ones, not
    /// already another coloured route's. For a black route the gloss and
    /// grey of a chalk-rubbed hold count too, any neutral pixel lighter
    /// than the route that is not the wall; a black hold read by colour
    /// alone came back as its darkest streak, a thin loop inside the hold.
    static func adoptable(in bmp: Bitmap, labels: [Int8], colored: [Bool], route: Lab,
                          dark: Bool, wall: [Lab]) -> [Bool] {
        var out = [Bool](repeating: false, count: bmp.width * bmp.height)
        for i in out.indices {
            if bmp.isExcluded(i) { continue }
            let j = Int(labels[i])
            if j >= 0, colored.indices.contains(j), colored[j] { continue }
            let lab = bmp.lab(at: i)
            if dark {
                let chroma = (lab.a * lab.a + lab.b * lab.b).squareRoot()
                out[i] = chroma < paleChroma && lab.l > route.l + shadeLift && !isGround(lab, wall)
            } else {
                // Chalk proper, or the hold's colour with chalk over it. The
                // second is held off the wall's own colours, because the line
                // to white passes through pale grey and a gym wall is pale
                // grey.
                out[i] = isChalk(lab) || (isChalked(lab, route: route) && !isGround(lab, wall))
            }
        }
        return out
    }

    /// How deep a blob may be pared back, in scan pixels, looking for two
    /// holds inside it. Past this the waist is not a waist, it is two parts
    /// of one hold that happen to be joined narrowly.
    static let splitDepth = 3
    /// How much of the blob each side of a split must carry. A hold pared
    /// back to nothing beside a hold pared back to most of itself is one
    /// hold with a lump on it.
    static let splitShare = 0.35

    /// Two holds of one colour, touching, told apart.
    ///
    /// Colour alone cannot see where one pink hold stops and the pink hold
    /// leaning on it starts: they arrive as one blob and are drawn as one
    /// shape with a waist. Two touching holds still have two bodies, and a
    /// body survives being pared back where a waist does not. So pare the
    /// blob back a pixel at a time, and the first depth at which two
    /// substantial pieces fall apart is the waist. Every pixel then goes to
    /// whichever piece is nearer through the blob, which puts the waist
    /// itself back along the line where the two holds meet.
    ///
    /// Nothing is split that does not fall apart within `splitDepth`, and
    /// nothing where one piece carries almost everything, so a hold with a
    /// lump on its side stays one hold.
    private static func splittingTouching(_ blobs: [Component], width: Int, height: Int,
                                          minPixels: Int) -> [Component] {
        var out: [Component] = []
        for blob in blobs {
            guard blob.keepsPixels, blob.count >= minPixels * 2 else { out.append(blob); continue }
            var (m, w, h) = blob.local(width: width)
            let floor = max(minPixels, Int(Double(blob.count) * splitShare))

            // Pared back until it falls apart.
            var cores: [[Int]] = []
            var pared = m
            for _ in 1...splitDepth {
                var next = pared
                for i in pared.indices where pared[i] {
                    let x = i % w, y = i / w
                    if x == 0 || y == 0 || x == w - 1 || y == h - 1 { next[i] = false; continue }
                    if !pared[i - 1] || !pared[i + 1] || !pared[i - w] || !pared[i + w] { next[i] = false }
                }
                pared = next
                var seen = [Bool](repeating: false, count: w * h)
                var parts: [[Int]] = []
                for start in pared.indices where pared[start] && !seen[start] {
                    var part: [Int] = [], stack = [start]
                    seen[start] = true
                    while let i = stack.popLast() {
                        part.append(i)
                        let x = i % w, y = i / w
                        for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] {
                            guard nx >= 0, ny >= 0, nx < w, ny < h else { continue }
                            let j = ny * w + nx
                            if pared[j], !seen[j] { seen[j] = true; stack.append(j) }
                        }
                    }
                    parts.append(part)
                }
                let big = parts.filter { $0.count >= floor }
                if big.count >= 2 { cores = big; break }
                if parts.isEmpty { break }
            }
            guard cores.count >= 2 else { out.append(blob); continue }

            // Every pixel to the nearer body, measured through the blob.
            var owner = [Int](repeating: -1, count: w * h)
            var queue: [Int] = []
            for (n, core) in cores.enumerated() {
                for i in core { owner[i] = n; queue.append(i) }
            }
            var head = 0
            while head < queue.count {
                let i = queue[head]; head += 1
                let x = i % w, y = i / w
                for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] {
                    guard nx >= 0, ny >= 0, nx < w, ny < h else { continue }
                    let j = ny * w + nx
                    if m[j], owner[j] < 0 { owner[j] = owner[i]; queue.append(j) }
                }
            }
            var pieces = [Component](repeating: Component(), count: cores.count)
            for n in pieces.indices { pieces[n].keepsPixels = true }
            for p in blob.pixels {
                let gx = Int(p) % width, gy = Int(p) / width
                let i = (gy - blob.minY + 1) * w + (gx - blob.minX + 1)
                let n = owner[i]
                guard n >= 0 else { continue }
                pieces[n].add(gx, gy, index: Int(p))
            }
            out += pieces.filter { $0.count >= minPixels }
        }
        return out
    }

    /// How near two blobs' centres sit, as a share of the picture, for the
    /// smaller to be a shard of the larger.
    static let shardCentre = 0.012

    /// Blobs with any shard folded into the hold it belongs to: a smaller
    /// blob whose box lies inside a larger one's and whose centre sits on
    /// the larger one's.
    private static func absorbingShards(_ blobs: [Component], width: Int, height: Int) -> [Component] {
        var out = blobs.sorted { $0.count > $1.count }
        var dropped = Set<Int>()
        for i in out.indices {
            for j in out.indices where j > i && !dropped.contains(j) {
                let a = out[i], b = out[j]
                guard b.minX >= a.minX, b.maxX <= a.maxX, b.minY >= a.minY, b.maxY <= a.maxY else { continue }
                let dx = Double((a.minX + a.maxX) - (b.minX + b.maxX)) / 2 / Double(width)
                let dy = Double((a.minY + a.maxY) - (b.minY + b.maxY)) / 2 / Double(height)
                guard (dx * dx + dy * dy).squareRoot() < shardCentre else { continue }
                for p in b.pixels { out[i].add(Int(p) % width, Int(p) / width, index: Int(p)) }
                dropped.insert(j)
            }
        }
        return out.enumerated().filter { !dropped.contains($0.offset) }.map(\.element)
    }

    /// A rim this far from filling its own hull has a bay worth filling,
    /// and a blob under `bayRim` is not a rim at all: two black holds on
    /// a thread of shade, whose hull is mostly the wall between them.
    static let bayFill = 0.85
    static let bayRim = 0.55
    /// And a bay is smaller than the rim round it, by this much. A black
    /// hold's grey face is about half its rim; the wall between two holds
    /// is as big as both of them.
    static let bayShare = 0.8

    /// Fill the bays of a dark blob: every pixel inside its convex hull
    /// that is neutral and not another coloured route's joins it. A black
    /// hold's lit face is wall grey, and read as a rim it had its middle
    /// missing.
    private static func fillBay(of c: inout Component, in bmp: Bitmap, labels: [Int8], colored: [Bool],
                                index: Int, width: Int) {
        let fill = c.hullFill(width: width)
        guard fill < bayFill, fill >= bayRim else { return }
        let hull = RouteScanner.hull(c.boundary(width: width))
        guard hull.count >= 3 else { return }
        let mine = Set<Int32>(c.pixels)
        var taken: [Int] = []
        for y in c.minY...c.maxY {
            for x in c.minX...c.maxX {
                let i = y * width + x
                if mine.contains(Int32(i)) || bmp.isExcluded(i) { continue }
                var inside = true
                for k in hull.indices {
                    let p = hull[k], q = hull[(k + 1) % hull.count]
                    if (q.0 - p.0) * (y - p.1) - (q.1 - p.1) * (x - p.0) < 0 { inside = false; break }
                }
                guard inside else { continue }
                let j = Int(labels[i])
                if j >= 0, colored.indices.contains(j), colored[j] { continue }
                // Another blob of this route, sitting in the bay, stays
                // its own hold rather than being drawn twice.
                if j == index { continue }
                let lab = bmp.lab(at: i)
                if (lab.a * lab.a + lab.b * lab.b).squareRoot() < paleChroma { taken.append(i) }
            }
        }
        // A bay as big as its rim is the wall between two holds, not a bay:
        // the hull of two black holds on a thread of shade is mostly the
        // wall they sit either side of, and filling it drew one polygon
        // over both of them and the panel between.
        guard Double(taken.count) <= Double(c.count) * bayShare else { return }
        for i in taken { c.add(i % width, i / width, index: i) }
    }

    /// White pixels, the colour chalk comes in.
    static func isChalk(_ c: Lab) -> Bool {
        c.l >= chalkLightness && (c.a * c.a + c.b * c.b).squareRoot() < paleChroma
    }

    /// How much lighter than its hold a pixel must be before chalk is the
    /// explanation rather than the light.
    static let chalkLift = 6.0
    /// A route with less colour than this is not given the chalk test at all.
    static let chalkMinChroma = 25.0
    /// How far a hold may grow into the chalk touching it, in scan pixels.
    /// Far enough to take a chalked lip, short enough that a chalk streak
    /// across a panel cannot drag the hold along it.
    static let chalkReach = 4
    /// How far off the line from the hold's colour to white a pixel may sit
    /// and still be that colour under chalk. Wide enough for the hue to
    /// wander as the dusting thickens, tight enough that another hold's
    /// colour is not on it.
    static let chalkTube = 14.0
    /// Chalk thick enough to be past this share of the way to white is
    /// simply white, and `isChalk` already has it. Stopping short keeps the
    /// test off the pale grey the wall is made of.
    static let chalkMostlyWhite = 0.85

    /// A pixel of the hold's own colour with chalk on it.
    ///
    /// Chalk is a white layer over the hold, so a chalked pixel sits on the
    /// line from the hold's colour toward white. `isChalk` wants a pale
    /// neutral and the route's own test wants the colour itself, and a thin
    /// dusting over a saturated hold is neither: lighter than the hold, still
    /// far too colourful to be called chalk. Those pixels belonged to nothing
    /// and the traced boundary walked around them into the hold, which is why
    /// a chalked lip came out bitten off.
    static func isChalked(_ c: Lab, route: Lab) -> Bool {
        // Only for a hold with a colour. On a black, white or grey route the
        // line to white is the grey axis itself, and a gym wall is grey: the
        // test cannot tell the hold from the panel behind it, so it does not
        // try.
        guard (route.a * route.a + route.b * route.b).squareRoot() >= chalkMinChroma else { return false }
        guard c.l > route.l + chalkLift else { return false }
        let wl = 100.0 - route.l, wa = -route.a, wb = -route.b
        let len2 = wl * wl + wa * wa + wb * wb
        guard len2 > 1e-9 else { return false }
        let t = ((c.l - route.l) * wl + (c.a - route.a) * wa + (c.b - route.b) * wb) / len2
        guard t > 0, t < chalkMostlyWhite else { return false }
        let pl = route.l + wl * t, pa = route.a + wa * t, pb = route.b + wb * t
        let dl = c.l - pl, da = c.a - pa, db = c.b - pb
        return (dl * dl + da * da + db * db).squareRoot() < chalkTube
    }

    /// Give a coloured blob the chalk sitting on it: every chalk pixel
    /// reached from its edge, so long as the patch lies against the blob
    /// along enough of the patch's own edge. Judged by size instead, a
    /// sloper that is mostly chalk lost its top half, and a chalk bay
    /// left a crescent.
    private static func adoptChalk(into component: inout Component, chalk: inout [Bool],
                                   width: Int, height: Int, reach: Int = 0) {
        let cap = Int(Double(component.count) * chalkRunaway)
        guard cap > 0 else { return }
        var mine = Set<Int32>(component.pixels)
        var taken: [Int] = []
        var stack: [Int] = []
        // Seeds within two pixels of the hold, not one: where chalk meets
        // a red hold the pixels blend to pink, neither red nor chalk, and
        // a ring of that walled the chalk off from the hold it sits on.
        for p in component.pixels {
            let i = Int(p), x = i % width, y = i / width
            for dy in -2...2 { for dx in -2...2 where dx != 0 || dy != 0 {
                let nx = x + dx, ny = y + dy
                guard nx >= 0, ny >= 0, nx < width, ny < height else { continue }
                if chalk[ny * width + nx] { stack.append(ny * width + nx) }
            } }
        }
        if reach > 0 {
            var level = stack
            for _ in 0..<reach {
                var next: [Int] = []
                for i in level where chalk[i] {
                    chalk[i] = false
                    taken.append(i)
                    let x = i % width, y = i / width
                    if x > 0, chalk[i - 1] { next.append(i - 1) }
                    if x < width - 1, chalk[i + 1] { next.append(i + 1) }
                    if y > 0, chalk[i - width] { next.append(i - width) }
                    if y < height - 1, chalk[i + width] { next.append(i + width) }
                }
                if next.isEmpty { break }
                level = next
            }
        } else {
            while let i = stack.popLast() {
                guard chalk[i] else { continue }
                chalk[i] = false
                taken.append(i)
                if taken.count > cap { break }
                let x = i % width, y = i / width
                if x > 0, chalk[i - 1] { stack.append(i - 1) }
                if x < width - 1, chalk[i + 1] { stack.append(i + 1) }
                if y > 0, chalk[i - width] { stack.append(i - width) }
                if y < height - 1, chalk[i + width] { stack.append(i + width) }
            }
        }
        var keep = taken.count <= cap
        if keep, reach == 0 {
            // The patch's edge: every non-patch neighbour of a patch
            // pixel, counted as hold or as something else.
            let patch = Set<Int32>(taken.map { Int32($0) })
            // A neighbour is the hold's if it is a hold pixel or sits
            // against one: the blend between chalk and colour is neither,
            // and counted as something else it refused every patch.
            func isHold(_ j: Int) -> Bool {
                if mine.contains(Int32(j)) { return true }
                let x = j % width, y = j / width
                for dy in -1...1 { for dx in -1...1 {
                    let nx = x + dx, ny = y + dy
                    guard nx >= 0, ny >= 0, nx < width, ny < height else { continue }
                    if mine.contains(Int32(ny * width + nx)) { return true }
                } }
                return false
            }
            var hold = 0, other = 0
            for i in taken {
                let x = i % width, y = i / width
                for j in [x > 0 ? i - 1 : -1, x < width - 1 ? i + 1 : -1, y > 0 ? i - width : -1, y < height - 1 ? i + width : -1] where j >= 0 {
                    if patch.contains(Int32(j)) { continue }
                    if isHold(j) { hold += 1 } else { other += 1 }
                }
            }
            keep = hold + other > 0 && Double(hold) / Double(hold + other) >= chalkTouch
        }
        if !keep {
            for i in taken { chalk[i] = true }
            return
        }
        for i in taken { component.add(i % width, i / width, index: i); mine.insert(Int32(i)) }
    }


    /// How much a set of blobs looks like a route.
    ///
    /// A route is several holds spread up the wall. Six holds from the floor to
    /// the top beats twenty scattered across one corner, which is a bank of
    /// volumes or a pattern in the flooring.
    static func score(_ holds: [Hold]) -> Double {
        guard !holds.isEmpty else { return 0 }
        let ys = holds.map { Double($0.rect.midY) }
        let spread = (ys.max() ?? 0) - (ys.min() ?? 0)
        return Double(min(holds.count, 25)) * (0.35 + spread)
    }

    /// How far a colour stands out from the wall it is on.
    ///
    /// Whatever scenery survives being called ground is, by construction, the
    /// stuff that sits closest to the wall's own colour: the ceiling a shade
    /// bluer than the panels, the seam a shade darker. A route is the opposite,
    /// and it is the opposite whether it stands out by hue or by lightness,
    /// which is why this measures distance from the wall rather than
    /// saturation. A white route on grey panels is as distinct as a yellow one,
    /// and a saturation rule would have thrown it away.
    static let distinctFull = 35.0

    static func distinctness(_ lab: Lab, from ground: [Lab]) -> Double {
        guard let nearest = ground.map({ $0.distance(to: lab) }).min() else { return 1 }
        return min(1, max(0.25, nearest / distinctFull))
    }

    struct Candidate {
        var lab: Lab
        var hex: String
        var count: Int
    }

    /// The colors a photograph is actually made of, coarsely.
    ///
    /// A histogram in Lab rather than clustering: k-means on a quarter of a
    /// million pixels is slower and no better at this, because the question is
    /// only "which colors are there enough of to be worth a mask".
    static func commonColors(in bmp: Bitmap, step: Double = 12,
                             keep: Int = 20, apart: Double = 18,
                             ground: [Lab] = []) -> [Candidate] {
        struct Bin { var l = 0.0, a = 0.0, b = 0.0, r = 0.0, g = 0.0, bl = 0.0, n = 0.0 }
        var bins: [Int: Bin] = [:]

        for i in 0..<(bmp.width * bmp.height) {
            if bmp.isExcluded(i) { continue }
            let lab = bmp.lab(at: i)
            if isGround(lab, ground) { continue }
            let key = (Int(lab.l / step) &* 73856093)
                ^ (Int((lab.a + 128) / step) &* 19349663)
                ^ (Int((lab.b + 128) / step) &* 83492791)
            var bin = bins[key] ?? Bin()
            let rgb = bmp.rgb(at: i)
            bin.l += lab.l; bin.a += lab.a; bin.b += lab.b
            bin.r += Double(rgb.0); bin.g += Double(rgb.1); bin.bl += Double(rgb.2)
            bin.n += 1
            bins[key] = bin
        }

        // Bins are a grid laid over a continuous space, so one hold color
        // usually straddles several of them. Merged, largest first: a bin that
        // is not far enough from a color already accepted joins it rather than
        // becoming a rival for its own pixels.
        var merged: [Bin] = []
        for bin in bins.values.filter({ $0.n >= 12 }).sorted(by: { $0.n > $1.n }) {
            let lab = Lab(l: bin.l / bin.n, a: bin.a / bin.n, b: bin.b / bin.n)
            let near = merged.firstIndex {
                Lab(l: $0.l / $0.n, a: $0.a / $0.n, b: $0.b / $0.n).shadeDistance(to: lab) < apart
            }
            if let near {
                merged[near].l += bin.l; merged[near].a += bin.a; merged[near].b += bin.b
                merged[near].r += bin.r; merged[near].g += bin.g; merged[near].bl += bin.bl
                merged[near].n += bin.n
            } else if merged.count < keep {
                merged.append(bin)
            }
        }

        return merged.map { bin in
            Candidate(lab: Lab(l: bin.l / bin.n, a: bin.a / bin.n, b: bin.b / bin.n),
                      hex: String(format: "#%02X%02X%02X",
                                  Int((bin.r / bin.n).rounded()),
                                  Int((bin.g / bin.n).rounded()),
                                  Int((bin.bl / bin.n).rounded())),
                      count: Int(bin.n))
        }
    }

    // MARK: One hold, tapped

    /// The hold under a finger.
    ///
    /// Colour segmentation misses holds: one in shadow, one half behind a
    /// volume, one whose plastic is a shade off the rest of the set. The answer
    /// is not a tolerance slider, which asks the climber to solve a colour
    /// science problem to get their own route back. It is to let them point at
    /// the hold that was missed.
    ///
    /// This grows a blob out from the tapped pixel rather than dropping a fixed
    /// square there, so a hold added by hand has the same outline as a hold
    /// found by the scan and can be told apart from its neighbours.
    ///
    /// Nil when the tap grew into something that is not a hold: the wall, a
    /// mat, the whole panel. The caller puts a plain box there instead, because
    /// a tap that does nothing is indistinguishable from a tap that missed.
    /// How far a tap may land from the route's colour and still be a tap
    /// on that hold, as a share of the picture's width. A finger on a
    /// phone covers a few per cent of a wall photograph.
    static let tapSnap = 0.03

    /// - Parameter route: the colour of the route being scanned. Given,
    ///   the tap snaps to the nearest pixel of that colour within reach
    ///   and the hold is traced from there, taking its chalk with it. A
    ///   tap that lands a little off a small hold used to grow the wall
    ///   under the finger and come back as nothing, which the screen then
    ///   drew as a box.
    /// How much finer than the scan a hold's outline is traced. The scan
    /// reads the wall at `workingWidth`, where a small hold is nine pixels
    /// across and comes out a circle whatever shape it is. Traced again on
    /// a crop of the photograph itself, at four times that, it comes out
    /// the shape it is, which is the difference between an outline that
    /// hugs the plastic and a blob sitting over it.
    /// Gaps in the colour narrower than twice this are closed before the
    /// hold is traced: the gloss streak across a sloper, the chalk line
    /// through the middle of a crimp.
    ///
    /// Two. Widening this to bridge chalk looked like the fix for the bow
    /// ties described on `fullBoundary`, and is not: closing dilates before
    /// it erodes, so the traced component grows past the `outlineGrowth` cap
    /// below, the retrace is thrown away, and the hold keeps the boxy
    /// outline the scan gave it. At three the share of holds traced on the
    /// photograph fell to 0.76 on wall4, under the 0.8 ScanInvariantTests
    /// holds it to. The spur is removed in the walk instead.
    static let sharpClose = 2

    static let outlineDetail = 4
    /// And no crop is read wider than this, so a big volume costs no more
    /// than a crimp.
    static let outlineCrop = 320
    /// How much larger than the scan's own box a retraced outline may be.
    /// A pixel of the scan is four of the retrace, so a true edge moves a
    /// little; a trace that has jumped to something else moves a lot. Half
    /// again rather than a third, because the retrace takes in the chalk on
    /// a hold and the scan did not always: on a well used jug that is most
    /// of the top of it, and held to a third the right answer was thrown
    /// away for being too big. Two and a half rather than half again, now
    /// that a near palette colour no longer cuts a hold in two: the scan
    /// still hands over half a green hold, the retrace rightly returns the
    /// whole of it, and held to half again that right answer was thrown
    /// away on a fifth of the holds.
    static let outlineGrowth = 2.5

    /// The holds with their outlines retraced on the photograph itself.
    /// A hold whose retrace comes back the wrong size keeps the outline the
    /// scan gave it: the scan knows which pixels are the route, and this
    /// only knows where an edge is.
    /// - Parameter against: the other colours on the wall, the wall's own
    ///   among them. A pixel joins the hold only when the route's colour is
    ///   the nearest of all of them, the same rule the scan segments by.
    ///   Without it a dark hold's trace ran out into the shadow beside it
    ///   and a cream hold's into the panel, and the retrace was thrown away
    ///   on two holds in three.
    static func sharpened(_ holds: [Hold], in image: CGImage, color: Lab,
                          against: [Lab] = [], wall: [Lab] = [], tolerance: Double = 30,
                          close: Int = sharpClose) -> [Hold] {
        let rivals = against.filter { $0.distance(to: color) > 0.001 }
        return holds.map { hold in
            guard let outline = sharpOutline(of: hold, in: image, color: color,
                                             rivals: rivals, wall: wall, tolerance: tolerance,
                                             close: close)
                                ?? snapped(hold, in: image, color: color, rivals: rivals, wall: wall),
                  let xs = outline.map(\.x).min(), let ys = outline.map(\.y).min(),
                  let xe = outline.map(\.x).max(), let ye = outline.map(\.y).max()
            else { return hold }
            var out = hold
            out.outline = outline
            // The box follows the outline. A hold's box is where its pixels
            // are, and the retrace knows that better than the scan does.
            out.rect = CGRect(x: xs, y: ys, width: xe - xs, height: ye - ys)
            return out
        }
    }

    /// Gaps narrower than twice `by` filled in: a dilation, then an erosion.
    private static func closed(_ mask: [Bool], width: Int, height: Int, by: Int) -> [Bool] {
        guard by > 0 else { return mask }
        func pass(_ m: [Bool], grow: Bool) -> [Bool] {
            var out = m
            for i in m.indices where m[i] == grow {
                let x = i % width, y = i / width
                for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] {
                    if nx < 0 || ny < 0 || nx >= width || ny >= height {
                        if !grow { out[i] = false }
                        continue
                    }
                    if m[ny * width + nx] != grow { out[ny * width + nx] = grow }
                }
            }
            return out
        }
        var m = mask
        for _ in 0..<by { m = pass(m, grow: true) }
        for _ in 0..<by { m = pass(m, grow: false) }
        return m
    }

    /// How wide the mouth of a dent in a hold may be, in scan pixels, for
    /// the dent to be the hold's own face rather than the wall beside it.
    /// Twice this, since the seal closes from both walls of the mouth.
    static let bayMouth = 3

    /// A dent in the blob, sealed and then filled.
    ///
    /// Colour alone leaves the washed left end of the salmon rail on the
    /// fourth wall outside the blob, joined to the wall by a gap a few
    /// pixels across. `fillHoles` only takes a gap closed all the way
    /// round, so the trace walked in along one wall of the dent, round the
    /// end and back out, and drew a second line looped inside the hold.
    /// That is the hole in the middle of the hold.
    ///
    /// Closing the blob seals a mouth narrower than twice `by`, which turns
    /// the dent into a hole. Only what the seal encloses is added, never the
    /// seal itself, so the hold's own edge does not move: on that rail the
    /// dent is nine hundred and eighty four pixels and the closing would
    /// otherwise have added twenty elsewhere.
    private static func fillingBays(into component: inout Component,
                                    width: Int, height: Int, by: Int) {
        guard by > 0, component.count > 0 else { return }
        var on = [Bool](repeating: false, count: width * height)
        for p in component.pixels { on[Int(p)] = true }
        let sealed = closed(on, width: width, height: height, by: by)
        var outside = [Bool](repeating: false, count: width * height)
        var stack: [Int] = []
        func reach(_ x: Int, _ y: Int) {
            let i = y * width + x
            guard !sealed[i], !outside[i] else { return }
            outside[i] = true
            stack.append(i)
        }
        for x in 0..<width { reach(x, 0); reach(x, height - 1) }
        for y in 0..<height { reach(0, y); reach(width - 1, y) }
        while let i = stack.popLast() {
            let x = i % width, y = i / width
            for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] {
                guard nx >= 0, ny >= 0, nx < width, ny < height else { continue }
                reach(nx, ny)
            }
        }
        for i in 0..<(width * height) where !on[i] && !sealed[i] && !outside[i] {
            component.add(i % width, i / width, index: i)
        }
    }

    /// Two palette colours closer than this are the same plastic under two
    /// lights, while one hold already known to be this route is retraced.
    ///
    /// A green hold lit from one side reads as two greens: far enough apart
    /// that the palette keeps both, near enough that each then claims half
    /// of every green hold. Measured against a hand tracing of a real wall,
    /// both greens came back at about half the plastic, and every pixel
    /// they dropped was dropped for being nearer the other green.
    ///
    /// Those two greens sit twenty-five apart, further than some pairs that
    /// really are two routes: a purple and a blue on the same wall sit
    /// twenty-three apart. Forgiving both is still right here, because this
    /// is not segmentation. The flood starts on a pixel already known to be
    /// this hold and reaches only what touches it, so forgiving a rival
    /// lets a hold finish itself; it cannot carry the trace off to a
    /// different hold elsewhere on the wall. Where two routes' holds touch,
    /// the scan already drew them as one.
    static let oneColour = 27.0

    /// How near in hue two colours must sit, in radians, to be the same
    /// plastic worn to two shades, however far apart they otherwise read.
    ///
    /// Twenty-seven left no room. On the fourth wall of the pictures sent in
    /// a single salmon hold is washed pale at its rim and deep in its scoop,
    /// and the two read as colours twenty-nine and a half apart: each claimed
    /// a crescent of the hold and the line was drawn twice, once round the
    /// outside and once round the middle. Raising the number for everyone
    /// merged pairs on other walls that really are two routes. What tells
    /// wear apart from a second route is that wear takes the colour out and
    /// leaves the hue where it was: those two salmons sit seven degrees
    /// apart, while a purple and a blue that read twenty-three apart do not.
    static let oneHue = 0.21

    /// How far apart two colours of one hue may still read, past which they
    /// are two routes that happen to share a hue rather than one worn hold.
    static let oneHueReach = 40.0

    /// The rivals that can stop this colour's trace: the wall, and the
    /// routes that are a different colour rather than the same one in
    /// another light. Worked out once a hold, not once a pixel.
    private static func blockers(of colour: Lab, among rivals: [Lab]) -> [Lab] {
        rivals.filter { other in
            let chroma = (other.a * other.a + other.b * other.b).squareRoot()
            guard chroma >= groundChroma else { return true }
            let apart = colour.shadeDistance(to: other)
            var hue = abs(atan2(colour.b, colour.a) - atan2(other.b, other.a))
            if hue > .pi { hue = 2 * .pi - hue }
            return !(apart < oneColour || (hue <= oneHue && apart < oneHueReach))
        }
    }

    /// How far a point of the scan's outline may be moved when it is snapped
    /// to the edge in the photograph, in pixels of the scan.
    static let snapReach = 2.0

    /// The same palette read again at twice the detail, for the holds too small
    /// to survive the first pass.
    ///
    /// The whole-wall read works at 420 pixels across, where a foot chip is a
    /// dozen pixels and falls under the smallest area a hold may have. Read at
    /// 840 the same chip is four times the area and clears it. The colours are
    /// not re-chosen: these are the routes already found, segmented together so
    /// they still compete, with the same wall, shadow and clearance rules.
    ///
    /// What it does not do is lower the bar. Letting a recovered hold be a
    /// quarter of the usual minimum found five more of the holds in the traced
    /// walls and drew ninety more shapes on bare concrete, half of everything
    /// on the fourth wall. At the usual minimum it finds three of those five
    /// for fifteen, which is a trade worth making. The gain is the resolution,
    /// not the threshold.
    /// The largest thing this pass may hand back, against the whole picture.
    /// It is called the small-hold pass because the extra resolution is what
    /// finds small holds, not because what it finds is always small: the two
    /// purple volumes on the eighth wall are chalked to within a shade of the
    /// concrete, read as wall at the palette's width, and found here at a
    /// hundred and seventy thousandths of the picture. Four times the minimum
    /// area, where this stood, is a third of what they need. Nothing new
    /// appears between twelve times and thirty, so the lower one is kept.
    static let recoverMax = minAreaFraction * 12

    static func recoveringSmallHolds(_ coarse: [Swatch], in image: CGImage,
                                     excluding: [Bool]? = nil) -> [Swatch] {
        guard !coarse.isEmpty, var low = Bitmap(image, targetWidth: paletteWidth),
              var detail = Bitmap(image, targetWidth: min(840, image.width)),
              detail.width > low.width else { return coarse }
        if let excluding, excluding.count == low.width * low.height {
            low.excluded = excluding
            detail.excluded = (0..<(detail.width * detail.height)).map { i in
                let x = (i % detail.width) * low.width / detail.width
                let y = (i / detail.width) * low.height / detail.height
                return excluding[y * low.width + x]
            }
        }
        let colors = coarse.map(\.lab)
        let ground = groundColors(in: low)
        let labels = segment(detail, colors: colors, tolerance: 30, ground: ground)
        var result = coarse
        let existing = coarse.flatMap(\.holds)
        for i in coarse.indices {
            // A tiny neutral mark may be a bolt hole. Only recover small
            // saturated instances without a second, competing color claim.
            let c = colors[i]
            guard hypot(c.a, c.b) >= groundChroma else { continue }
            var mask = labels.map { $0 == Int8(i) }
            let found = holds(in: detail, mask: &mask, labels: labels, index: i,
                              colors: colors, ground: ground)
            for candidate in found {
                guard candidate.area <= recoverMax,
                      !existing.contains(where: { sameInstance($0.rect, candidate.rect) }),
                      !result[i].holds.contains(where: { sameInstance($0.rect, candidate.rect) })
                else { continue }
                result[i].holds.append(candidate)
            }
        }
        return result
    }

    static func sameInstance(_ a: CGRect, _ b: CGRect) -> Bool {
        let overlap = a.intersection(b)
        guard !overlap.isNull else { return false }
        let area = overlap.width * overlap.height
        let smaller = min(a.width * a.height, b.width * b.height)
        return smaller > 0 && area / smaller >= 0.35
    }

    /// The scan's own outline, pulled onto the colour edge in the photograph.
    ///
    /// This is the fallback for a hold the retrace could not make out: a dark
    /// hold whose shadow it ran into, a cream one against a lit panel. It
    /// keeps every decision the scan made about which pixels are the route
    /// and only moves the boundary, point by point, onto the edge it can see
    /// at four times the detail. It cannot lose a hold, so it always applies.
    /// Whether a pixel belongs to a route of this colour: its own colour, or
    /// the chalk on it. Chalk is the colour of the wall and of nothing else on
    /// the route, so read by colour alone a chalked hold comes back with a
    /// bite out of its edge where the hands have been. It is still the hold.
    /// The size checks on a retrace are what stop a hold flooding out into a
    /// white panel on the strength of this.
    private static func onTheRoute(_ lab: Lab, colour: Lab, rivals: [Lab],
                                   coloured: [Lab], tolerance: Double,
                                   withChalk: Bool = true) -> Bool {
        // The same measure the scan segments by. A pixel with colour in it
        // may be the shaded face of a hold, so lightness counts for less; a
        // grey pixel has no shaded face to be and has to match outright.
        // Read with plain distance the shaded half of a hold is nearer the
        // grey wall beside it than its own lit half, so the retrace handed
        // that half away and came back with the lit part only.
        let chroma = (lab.a * lab.a + lab.b * lab.b).squareRoot()
        let shaded = chroma >= groundChroma
        func apart(_ other: Lab) -> Double {
            shaded ? lab.shadowDistance(to: other) : lab.distance(to: other)
        }
        let d = apart(colour)
        if d < tolerance, !rivals.contains(where: { apart($0) < d }) { return true }
        guard withChalk else { return false }
        let chalky = (colour.a * colour.a + colour.b * colour.b).squareRoot() >= groundChroma
        guard chalky, isChalk(lab) else { return false }
        // Which route a pale pixel belongs to is a question about hue, not
        // distance. Chalk is nearly grey, so the nearest saturated colour to
        // it is whichever one has the least colour in it: the worn right end
        // of a green hold on the fourth wall came out three units nearer the
        // salmon route than the green it is sitting on, and was struck out.
        // What little colour chalk leaves is the hold's own, so ask the
        // colour it still has which way it points.
        func hue(_ c: Lab) -> Double { atan2(c.b, c.a) }
        func turn(_ c: Lab) -> Double {
            var t = abs(hue(lab) - hue(c))
            if t > .pi { t = 2 * .pi - t }
            return t
        }
        let mine = turn(colour)
        return !coloured.contains { turn($0) < mine }
    }

    /// The rivals that are routes in their own right rather than the wall.
    ///
    /// Chroma alone was the test, and on the fourth wall of the pictures sent
    /// in the lit concrete is a cream at a chroma of seventeen: a wall colour
    /// that counted as a route, and every chalked lip on that wall was handed
    /// to it. The caller knows which of the rivals are the wall, so ask.
    private static func colouredRivals(_ rivals: [Lab], wall: [Lab]) -> [Lab] {
        rivals.filter { rival in
            guard (rival.a * rival.a + rival.b * rival.b).squareRoot() >= groundChroma else { return false }
            return !wall.contains { $0.distance(to: rival) < 0.001 }
        }
    }

    private static func snapped(_ hold: Hold, in image: CGImage, color: Lab,
                                rivals: [Lab], wall: [Lab] = []) -> [CGPoint]? {
        guard hold.outline.count >= 8 else { return nil }
        let pad = max(hold.rect.width, hold.rect.height) * 0.5
        let box = CGRect(x: hold.rect.minX - pad, y: hold.rect.minY - pad,
                         width: hold.rect.width + pad * 2, height: hold.rect.height + pad * 2)
            .intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        guard box.width > 0, box.height > 0 else { return nil }
        let crop = CGRect(x: (Double(box.minX) * Double(image.width)).rounded(.down),
                          y: (Double(box.minY) * Double(image.height)).rounded(.down),
                          width: max(4, (Double(box.width) * Double(image.width)).rounded()),
                          height: max(4, (Double(box.height) * Double(image.height)).rounded()))
        guard let cut = image.cropping(to: crop) else { return nil }
        let want = min(outlineCrop, Int(Double(box.width) * Double(workingWidth * outlineDetail)))
        guard want > 16, let bmp = Bitmap(cut, targetWidth: want), bmp.width > 8, bmp.height > 8
        else { return nil }

        // How many pixels of this crop go to one pixel of the scan.
        let detail = Double(bmp.width) / (Double(box.width) * Double(workingWidth))
        let reach = max(2, Int((snapReach * detail).rounded()))

        let coloured = colouredRivals(rivals, wall: wall)
        let blocking = blockers(of: color, among: rivals)
        func routeish(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, y >= 0, x < bmp.width, y < bmp.height else { return false }
            // No tolerance here, only "nearer this route than anything else":
            // the snap is looking for where the hold stops, and a shaded rim
            // is still the hold. Chalk is left out of this one: on a wall with
            // chalk all over it there is then no edge to find, and the snap
            // gives up on holds it used to place. The retrace above is what
            // takes the chalk in, and it is the one that runs on the big
            // chalked holds this matters on.
            return onTheRoute(bmp.lab(at: y * bmp.width + x), colour: color, rivals: blocking,
                              coloured: coloured, tolerance: .infinity, withChalk: false)
        }
        func at(_ p: CGPoint) -> (Double, Double) {
            ((Double(p.x) - Double(box.minX)) / Double(box.width) * Double(bmp.width),
             (Double(p.y) - Double(box.minY)) / Double(box.height) * Double(bmp.height))
        }

        let pts = hold.outline.map(at)
        let n = pts.count
        // Which way is out. A loop wound one way has its outward normal on
        // one side of the tangent, the other way on the other.
        var twice = 0.0
        for i in 0..<n {
            let a = pts[i], b = pts[(i + 1) % n]
            twice += a.0 * b.1 - b.0 * a.1
        }
        let sign: Double = twice > 0 ? -1 : 1

        var moved = 0
        var out: [CGPoint] = []
        out.reserveCapacity(n)
        for i in 0..<n {
            let a = pts[(i + n - 1) % n], b = pts[(i + 1) % n], p = pts[i]
            let tx = b.0 - a.0, ty = b.1 - a.1
            let len = (tx * tx + ty * ty).squareRoot()
            guard len > 0.001 else { out.append(hold.outline[i]); continue }
            let nx = sign * ty / len, ny = -sign * tx / len
            // Walk out until the colour stops, in from wherever it starts.
            var edge: Int?
            var inside = routeish(Int((p.0).rounded()), Int((p.1).rounded()))
            for t in 1...reach {
                let q = (p.0 + nx * Double(t), p.1 + ny * Double(t))
                let here = routeish(Int(q.0.rounded()), Int(q.1.rounded()))
                if inside, !here { edge = t - 1; break }
                inside = here
            }
            if edge == nil {
                inside = routeish(Int((p.0).rounded()), Int((p.1).rounded()))
                if !inside {
                    for t in 1...reach {
                        let q = (p.0 - nx * Double(t), p.1 - ny * Double(t))
                        if routeish(Int(q.0.rounded()), Int(q.1.rounded())) { edge = -t; break }
                    }
                }
            }
            guard let d = edge else { out.append(hold.outline[i]); continue }
            moved += d == 0 ? 0 : 1
            let q = (p.0 + nx * Double(d), p.1 + ny * Double(d))
            out.append(CGPoint(x: Double(box.minX) + q.0 / Double(bmp.width) * Double(box.width),
                               y: Double(box.minY) + q.1 / Double(bmp.height) * Double(box.height)))
        }
        // If almost nothing moved there was no edge to find and the scan's
        // outline stands as it is.
        guard moved > n / 5 else { return nil }
        return out
    }

    private static func sharpOutline(of hold: Hold, in image: CGImage, color: Lab,
                                     rivals: [Lab], wall: [Lab] = [], tolerance: Double,
                                     close: Int = sharpClose) -> [CGPoint]? {
        let imageWidth = Double(image.width), imageHeight = Double(image.height)
        // A margin round the hold, so the hold's edge is never the crop's.
        let pad = max(hold.rect.width, hold.rect.height) * 0.5
        let box = CGRect(x: hold.rect.minX - pad, y: hold.rect.minY - pad,
                         width: hold.rect.width + pad * 2, height: hold.rect.height + pad * 2)
            .intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        guard box.width > 0, box.height > 0 else { return nil }
        let crop = CGRect(x: (Double(box.minX) * imageWidth).rounded(.down),
                          y: (Double(box.minY) * imageHeight).rounded(.down),
                          width: max(4, (Double(box.width) * imageWidth).rounded()),
                          height: max(4, (Double(box.height) * imageHeight).rounded()))
        guard let cut = image.cropping(to: crop) else { return nil }
        let want = min(outlineCrop, Int(Double(box.width) * Double(workingWidth * outlineDetail)))
        guard want > 16, let bmp = Bitmap(cut, targetWidth: want), bmp.width > 8, bmp.height > 8
        else { return nil }

        // The hold, and the chalk on it.
        //
        // Chalk is the colour of the wall and of nothing else on the route, so
        // read by colour alone a chalked hold comes back with a bite out of
        // its edge where the hands have been. It is still the hold. A pale
        // pixel that is not nearer some other route's colour joins, and the
        // size checks below are what stop a hold flooding out into a white
        // panel on the strength of it.
        let coloured = colouredRivals(rivals, wall: wall)
        let blocking = blockers(of: color, among: rivals)
        var mask = [Bool](repeating: false, count: bmp.width * bmp.height)
        var chalk = [Bool](repeating: false, count: bmp.width * bmp.height)
        var anyChalk = false
        for i in mask.indices {
            let lab = bmp.lab(at: i)
            if onTheRoute(lab, colour: color, rivals: blocking, coloured: coloured,
                          tolerance: tolerance, withChalk: false) {
                mask[i] = true
            } else if isChalk(lab), onTheRoute(lab, colour: color, rivals: blocking,
                                               coloured: coloured, tolerance: tolerance) {
                chalk[i] = true
                anyChalk = true
            }
        }
        // Highlights split a hold in two. A gloss streak across a pink
        // sloper is nearer the wall's white than the route's pink, so the
        // colour comes back as two crescents either side of it, and the
        // trace took whichever one the middle landed in. Closing the mask,
        // a dilation and then an erosion, bridges a gap narrower than the
        // streak and leaves everything else where it was.
        mask = closed(mask, width: bmp.width, height: bmp.height, by: close)

        // The blob under the hold's own middle, or the nearest one to it.
        let cx = Int((Double(bmp.width) * Double(hold.rect.midX - box.minX) / Double(box.width)).rounded())
        let cy = Int((Double(bmp.height) * Double(hold.rect.midY - box.minY) / Double(box.height)).rounded())
        let reach = max(2, bmp.width / 8)
        var seed: Int?
        var best = Int.max
        for y in max(0, cy - reach)...min(bmp.height - 1, cy + reach) {
            for x in max(0, cx - reach)...min(bmp.width - 1, cx + reach) where mask[y * bmp.width + x] {
                let d = (x - cx) * (x - cx) + (y - cy) * (y - cy)
                if d < best { best = d; seed = y * bmp.width + x }
            }
        }
        guard let start = seed else { return nil }

        var component = Component()
        component.keepsPixels = true
        var stack = [start]
        mask[start] = false
        while let i = stack.popLast() {
            let x = i % bmp.width, y = i / bmp.width
            component.add(x, y, index: i)
            for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] {
                guard nx >= 0, ny >= 0, nx < bmp.width, ny < bmp.height else { continue }
                let j = ny * bmp.width + nx
                if mask[j] { mask[j] = false; stack.append(j) }
            }
        }

        // It has to be the hold it was asked about. Two sides to that, and
        // they are judged on two different shapes. Whether the trace ran
        // away is about the hold's own colour, before the chalk is put
        // back, because chalk is allowed to reach past the scan's box.
        // Whether it came back with too little is about the whole hold,
        // chalk and all, because that is what the scan measured. Judging
        // both on one shape failed holds either way round. Half again is
        // the edge moving by a pixel at this scale; past that the trace has
        // run into the hold's shadow or stopped at a chalk line. Four times
        // rather than two and a half on the way up, for the same reason the
        // box may now grow further: where the scan split one hold between
        // two near palette colours it hands over half a hold, so the whole
        // of it is twice what was asked for and not a runaway.
        func onTheWall(_ count: Int) -> Double {
            Double(count) / Double(bmp.width * bmp.height) * Double(box.width) * Double(box.height)
        }
        guard onTheWall(component.count) < hold.area * 4.0 else { return nil }
        // And it has to be the same size on the wall. The scan's box is what
        // knows which pixels are the route; this only knows where an edge is,
        // and on a wall with the circuit drawn round the holds in paint it
        // traced the ring rather than the hold inside it.
        let grew = outlineGrowth
        guard Double(component.boxWidth) / Double(bmp.width) * Double(box.width)
                <= Double(hold.rect.width) * grew,
              Double(component.boxHeight) / Double(bmp.height) * Double(box.height)
                <= Double(hold.rect.height) * grew
        else { return nil }

        // Now the chalk on it, patch by whole patch. Chalk is part of the
        // hold it sits on, however deep into it the hands have run, so a
        // patch that touches the hold joins all of it rather than a rim of
        // it. The lit panel a hold happens to stand on is also pale and
        // also touches, and the tell between them is size: a patch larger
        // than the hold itself is not chalk on a hold. Without that line
        // the trace walks out across the panel; with the line drawn by
        // distance instead, a well used jug loses its whole chalked top.
        if anyChalk {
            var inHold = [Bool](repeating: false, count: bmp.width * bmp.height)
            for p in component.pixels { inHold[Int(p)] = true }
            let holdSize = component.count
            for first in 0..<(bmp.width * bmp.height) where chalk[first] {
                var patch: [Int] = [], stack = [first], touches = false
                chalk[first] = false
                while let i = stack.popLast() {
                    patch.append(i)
                    let x = i % bmp.width, y = i / bmp.width
                    for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] {
                        guard nx >= 0, ny >= 0, nx < bmp.width, ny < bmp.height else { continue }
                        let j = ny * bmp.width + nx
                        if inHold[j] { touches = true }
                        if chalk[j] { chalk[j] = false; stack.append(j) }
                    }
                }
                // And sitting on the hold rather than beside it. Chalk runs
                // off a hold onto the panel under it, and a patch whose
                // weight falls outside the hold's own box is that trail.
                var sx = 0, sy = 0
                for i in patch { sx += i % bmp.width; sy += i / bmp.width }
                let mx = sx / patch.count, my = sy / patch.count
                guard touches, patch.count <= holdSize,
                      mx >= component.minX, mx <= component.maxX,
                      my >= component.minY, my <= component.maxY else { continue }
                for i in patch { component.add(i % bmp.width, i / bmp.width, index: i) }
            }
        }

        guard onTheWall(component.count) > hold.area * 0.5 else { return nil }

        fillingBays(into: &component, width: bmp.width, height: bmp.height, by: bayMouth)
        component.fillHoles(width: bmp.width)
        let traced = component.outline(width: bmp.width, height: bmp.height)
        guard traced.count >= 8 else { return nil }
        return traced.map {
            CGPoint(x: Double(box.minX) + $0.x * Double(box.width),
                    y: Double(box.minY) + $0.y * Double(box.height))
        }
    }

    /// Outlines for a route whose holds were saved as boxes, traced back out
    /// of its photograph so an old scan draws the same tight line as a new
    /// one. A hold whose trace wanders off its own box keeps an empty
    /// outline and goes on drawing a box: a wrong outline is worse than none.
    static func retrace(holds: [CGRect], in image: CGImage, color: Lab) -> [[CGPoint]] {
        // The wall's own colours, so the retrace below knows what is not
        // the route. Read once for the whole route.
        let wall = Bitmap(image, targetWidth: workingWidth).map { groundColors(in: $0) } ?? []
        return holds.map { box in
            guard let found = hold(in: image, at: CGPoint(x: box.midX, y: box.midY), route: color),
                  found.outline.count >= 3,
                  found.rect.intersection(box).width * found.rect.intersection(box).height
                    >= 0.5 * box.width * box.height,
                  found.rect.width * found.rect.height <= 2.5 * box.width * box.height
            else { return [] }
            return sharpened([found], in: image, color: color, against: wall).first?.outline ?? found.outline
        }
    }

    static func hold(in image: CGImage, at point: CGPoint,
                     tolerance: Double = 34, route: Lab? = nil) -> Hold? {
        guard let bmp = Bitmap(image, targetWidth: workingWidth) else { return nil }
        let x = min(max(Int((Double(bmp.width) * point.x).rounded()), 0), bmp.width - 1)
        let y = min(max(Int((Double(bmp.height) * point.y).rounded()), 0), bmp.height - 1)

        if let route, let found = routeHold(in: bmp, near: (x, y), route: route) { return found }

        let target = bmp.averageLab(around: (x, y), radius: 2)
        var mask = [Bool](repeating: false, count: bmp.width * bmp.height)
        for i in 0..<(bmp.width * bmp.height) {
            mask[i] = bmp.lab(at: i).distance(to: target) < tolerance
        }

        let start = y * bmp.width + x
        guard mask[start] else { return nil }

        var comp = Component()
        comp.keepsPixels = true
        var stack = [start]
        mask[start] = false
        while let i = stack.popLast() {
            let px = i % bmp.width, py = i / bmp.width
            comp.add(px, py, index: i)
            if px > 0, mask[i - 1] { mask[i - 1] = false; stack.append(i - 1) }
            if px < bmp.width - 1, mask[i + 1] { mask[i + 1] = false; stack.append(i + 1) }
            if py > 0, mask[i - bmp.width] { mask[i - bmp.width] = false; stack.append(i - bmp.width) }
            if py < bmp.height - 1, mask[i + bmp.width] {
                mask[i + bmp.width] = false; stack.append(i + bmp.width)
            }
        }

        let total = Double(bmp.width * bmp.height)
        guard comp.count >= 6, Double(comp.count) / total <= maxAreaFraction else { return nil }

        let w = Double(comp.maxX - comp.minX + 1)
        let h = Double(comp.maxY - comp.minY + 1)
        return Hold(rect: CGRect(x: Double(comp.minX) / Double(bmp.width),
                                 y: Double(comp.minY) / Double(bmp.height),
                                 width: w / Double(bmp.width),
                                 height: h / Double(bmp.height)),
                    area: Double(comp.count) / total,
                    outline: comp.outline(width: bmp.width, height: bmp.height))
    }

    /// The hold of the route's colour nearest a tap, traced the way the
    /// scan traces holds: the route's pixels, then the chalk on them.
    private static func routeHold(in bmp: Bitmap, near p: (Int, Int), route: Lab) -> Hold? {
        let w = bmp.width, h = bmp.height
        let wall = groundColors(in: bmp)
        func isRoute(_ i: Int) -> Bool {
            let lab = bmp.lab(at: i)
            return !isGround(lab, wall) && lab.shadeDistance(to: route) < 30
        }
        // The nearest route pixel within reach of the finger.
        let reach = Int(Double(w) * tapSnap)
        var best: Int?, bestD = Int.max
        for dy in -reach...reach { for dx in -reach...reach {
            let x = p.0 + dx, y = p.1 + dy
            guard x >= 0, y >= 0, x < w, y < h, dx * dx + dy * dy < bestD else { continue }
            if isRoute(y * w + x) { best = y * w + x; bestD = dx * dx + dy * dy }
        } }
        guard let start = best else { return nil }

        var mask = [Bool](repeating: false, count: w * h)
        for i in 0..<(w * h) { mask[i] = isRoute(i) }
        var comp = Component()
        comp.keepsPixels = true
        var stack = [start]
        mask[start] = false
        while let i = stack.popLast() {
            let px = i % w, py = i / w
            comp.add(px, py, index: i)
            if px > 0, mask[i - 1] { mask[i - 1] = false; stack.append(i - 1) }
            if px < w - 1, mask[i + 1] { mask[i + 1] = false; stack.append(i + 1) }
            if py > 0, mask[i - w] { mask[i - w] = false; stack.append(i - w) }
            if py < h - 1, mask[i + w] { mask[i + w] = false; stack.append(i + w) }
        }
        let total = Double(w * h)
        guard comp.count >= 6, Double(comp.count) / total <= maxAreaFraction else { return nil }

        // Its chalk, and for a black route its gloss.
        let dark = route.l < darkHold
        var chalk = [Bool](repeating: false, count: w * h)
        for i in 0..<(w * h) where !isRoute(i) {
            let lab = bmp.lab(at: i)
            if dark {
                let chroma = (lab.a * lab.a + lab.b * lab.b).squareRoot()
                chalk[i] = chroma < paleChroma && lab.l > route.l + shadeLift && !isGround(lab, wall)
            } else {
                chalk[i] = isChalk(lab)
            }
        }
        adoptChalk(into: &comp, chalk: &chalk, width: w, height: h)
        guard Double(comp.count) / total <= maxAreaFraction * 2 else { return nil }

        let bw = Double(comp.maxX - comp.minX + 1), bh = Double(comp.maxY - comp.minY + 1)
        return Hold(rect: CGRect(x: Double(comp.minX) / Double(w), y: Double(comp.minY) / Double(h),
                                 width: bw / Double(w), height: bh / Double(h)),
                    area: Double(comp.count) / total,
                    outline: comp.outline(width: w, height: h))
    }

    /// The outline of a mask, holes and all filled, normalised to it.
    static func outline(of mask: [Bool], width: Int, height: Int, points: Int = 40, blur: Int = 6) -> [CGPoint] {
        var c = Component()
        c.keepsPixels = true
        for i in mask.indices where mask[i] { c.add(i % width, i / width, index: i) }
        guard c.count > 0 else { return [] }
        c.fillHoles(width: width)
        return c.outline(width: width, height: height, points: points, blur: blur)
    }

    // MARK: Connected components

    private struct Component {
        var minX = Int.max, minY = Int.max, maxX = Int.min, maxY = Int.min
        var count = 0
        /// Every pixel, kept only when an outline or a neighbourhood is wanted.
        var pixels: [Int32] = []
        var keepsPixels = false
        mutating func add(_ x: Int, _ y: Int, index: Int) {
            minX = min(minX, x); maxX = max(maxX, x)
            minY = min(minY, y); maxY = max(maxY, y)
            count += 1
            if keepsPixels { pixels.append(Int32(index)) }
        }

        var boxWidth: Int { maxX - minX + 1 }
        var boxHeight: Int { maxY - minY + 1 }

        /// The blob as a small mask of its own box, with a one pixel margin.
        func local(width: Int) -> (mask: [Bool], w: Int, h: Int) {
            let w = boxWidth + 2, h = boxHeight + 2
            var m = [Bool](repeating: false, count: w * h)
            for p in pixels {
                let x = Int(p) % width - minX + 1, y = Int(p) / width - minY + 1
                m[y * w + x] = true
            }
            return (m, w, h)
        }

        /// The pixels this blob encloses but does not hold, added to it.
        ///
        /// A gloss streak across a hold is nearer the wall's white than the
        /// route's colour, so the hold comes back with a bite out of its
        /// middle. Closing the mask seals the mouth of that bite but leaves
        /// the hole, and the boundary trace walks in through the seam and
        /// round the hole, so the screen drew a second loop inside the hold
        /// where a hand tracing has one. Anything the blob surrounds is the
        /// hold: a hold is a solid thing, and the wall is not seen through it.
        mutating func fillHoles(width: Int) {
            guard keepsPixels, count > 0 else { return }
            var (m, w, h) = local(width: width)
            // The outside, reached from the margin that `local` leaves.
            var outside = [Bool](repeating: false, count: w * h)
            var stack = [0]
            outside[0] = true
            while let i = stack.popLast() {
                let x = i % w, y = i / w
                for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] {
                    guard nx >= 0, ny >= 0, nx < w, ny < h else { continue }
                    let j = ny * w + nx
                    if !m[j], !outside[j] { outside[j] = true; stack.append(j) }
                }
            }
            for y in 0..<h {
                for x in 0..<w where !m[y * w + x] && !outside[y * w + x] {
                    m[y * w + x] = true
                    add(x + minX - 1, y + minY - 1, index: (y + minY - 1) * width + x + minX - 1)
                }
            }
        }

        /// How many pixels the traced boundary ran, set by `boundary`.
        var perimeterCache = 0

        /// How many times the blob can be eroded by a pixel before nothing
        /// is left: its largest inscribed half-width. A pen stroke round a
        /// hold is a closed loop, and judged by area over perimeter a
        /// loop looks as thick as a snake, because the trace runs round
        /// its outside only. Eroded, a stroke is gone in two; a hold is
        /// not.
        func depth(width: Int) -> Int {
            var (m, w, h) = local(width: width)
            var steps = 0
            while m.contains(true) {
                var next = m
                for y in 0..<h { for x in 0..<w where m[y * w + x] {
                    let i = y * w + x
                    if x == 0 || y == 0 || x == w - 1 || y == h - 1
                        || !m[i - 1] || !m[i + 1] || !m[i - w] || !m[i + w] { next[i] = false }
                } }
                m = next
                steps += 1
                if steps > 64 { break }
            }
            return steps
        }

        /// How thick the blob is, in pixels: twice its area over its
        /// perimeter, which for a ribbon is the ribbon's width. A shadow
        /// line down an arete is a pixel or two; a snake of a hold is many.
        mutating func thickness(width: Int) -> Double {
            if perimeterCache == 0 { _ = boundary(width: width) }
            return perimeterCache > 0 ? 2 * Double(count) / Double(perimeterCache) : 0
        }

        /// The boundary, traced round the blob, as points in the bitmap.
        ///
        /// Square tracing on the blob's own mask: walk the edge keeping the
        /// blob on the right, which follows a U into its bend where a hull
        /// bridges it. Thinned to a few dozen points for drawing.
        mutating func boundary(width: Int) -> [(Int, Int)] {
            let out = fullBoundary(width: width)
            let step = max(1, out.count / 48)
            var thinned: [(Int, Int)] = []
            for (i, p) in out.enumerated() where i % step == 0 { thinned.append(p) }
            return thinned
        }

        /// The boundary with the pixel staircase averaged out: each point is
        /// the mean of a window of its neighbours round the loop. Still
        /// thinned to a few dozen points, which the drawing then runs a
        /// curve through.
        mutating func smoothBoundary(width: Int, points: Int = 40, blur: Int = 6) -> [(Double, Double)] {
            let trace = fullBoundary(width: width)
            guard trace.count >= 3 else { return trace.map { (Double($0.0), Double($0.1)) } }
            let n = trace.count
            let half = max(1, min(blur, n / 12))
            var smooth: [(Double, Double)] = []
            smooth.reserveCapacity(n)
            for i in 0..<n {
                var sx = 0.0, sy = 0.0
                for k in -half...half {
                    let p = trace[((i + k) % n + n) % n]
                    sx += Double(p.0); sy += Double(p.1)
                }
                let c = Double(2 * half + 1)
                smooth.append((sx / c, sy / c))
            }
            let step = max(1, n / points)
            var thinned: [(Double, Double)] = []
            for (i, p) in smooth.enumerated() where i % step == 0 { thinned.append(p) }
            return thinned
        }

        /// The whole traced loop in bitmap coordinates, unthinned.
        private mutating func fullBoundary(width: Int) -> [(Int, Int)] {
            let (m, w, _) = local(width: width)
            func on(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < w && y * w + x < m.count && m[y * w + x] }
            guard let startIndex = m.firstIndex(of: true) else { return [] }
            let sx = startIndex % w, sy = startIndex / w
            let dirs = [(-1, 0), (-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1)]
            var out: [(Int, Int)] = [(sx, sy)]
            var cx = sx, cy = sy
            var back = 0
            let limit = 4 * (w + m.count / w) + 8
            repeat {
                var found = false
                for k in 0..<8 {
                    let d = (back + k) % 8
                    let nx = cx + dirs[d].0, ny = cy + dirs[d].1
                    if on(nx, ny) {
                        cx = nx; cy = ny
                        back = (d + 5) % 8
                        out.append((cx, cy))
                        found = true
                        break
                    }
                }
                if !found { break }
            } while !(cx == sx && cy == sy) && out.count < limit
            if out.count > 1, out.last! == (sx, sy) { out.removeLast() }

            // Walk out along a one-pixel neck and the only way back is over
            // the same pixels, so they appear in the loop twice. Smoothed,
            // that doubled run becomes a line crossing itself: a bow tie
            // drawn over the hold. The necks come from chalk, which is the
            // colour of the wall, so a chalked hold is read as crescents
            // barely joined.
            //
            // Keeping the first visit to each pixel collapses the spur and
            // leaves every other boundary alone, because a walk round a
            // blob with no neck visits each of its pixels once.
            var seen = Set<Int>()
            var once: [(Int, Int)] = []
            once.reserveCapacity(out.count)
            for p in out where seen.insert(p.1 * w + p.0).inserted { once.append(p) }
            out = once

            perimeterCache = out.count
            return out.map { ($0.0 + minX - 1, $0.1 + minY - 1) }
        }

        /// The outline, normalised to the bitmap.
        mutating func outline(width: Int, height: Int, points: Int = 40, blur: Int = 6) -> [CGPoint] {
            smoothBoundary(width: width, points: points, blur: blur).map {
                CGPoint(x: ($0.0 + 0.5) / Double(width), y: ($0.1 + 0.5) / Double(height))
            }
        }

        /// The share of the blob's own box that is background enclosed by
        /// the blob: a hole. A ring of glare round a panel has one; a snake
        /// of a hold has bays that open to the outside, and none. Found by
        /// flooding the background in from the box's margin and seeing what
        /// background is left.
        func holeShare(width: Int, isWall: (Int) -> Bool) -> Double {
            let (m, w, h) = local(width: width)
            var seen = [Bool](repeating: false, count: w * h)
            var stack: [Int] = []
            for x in 0..<w { stack.append(x); stack.append((h - 1) * w + x) }
            for y in 0..<h { stack.append(y * w); stack.append(y * w + w - 1) }
            while let i = stack.popLast() {
                guard i >= 0, i < w * h, !seen[i], !m[i] else { continue }
                seen[i] = true
                let x = i % w, y = i / w
                if x > 0 { stack.append(i - 1) }
                if x < w - 1 { stack.append(i + 1) }
                if y > 0 { stack.append(i - w) }
                if y < h - 1 { stack.append(i + w) }
            }
            // Only wall counts as hole. Chalk inside a black hold is not
            // wall, whether or not any route claimed it.
            var holes = 0
            for i in 0..<(w * h) where !m[i] && !seen[i] {
                let x = i % w - 1 + minX, y = i / w - 1 + minY
                guard x >= 0, y >= 0, x < width else { continue }
                if isWall(y * width + x) { holes += 1 }
            }
            return Double(holes) / Double(max(count, 1))
        }

        /// How much of its own convex hull the blob fills. A lump fills
        /// nearly all of it; a ring of glare round a panel, a shadow along two
        /// sides of a volume, fills a fraction and used to be drawn as a large
        /// empty polygon.
        mutating func hullFill(width: Int) -> Double {
            let hull = RouteScanner.hull(boundary(width: width))
            guard hull.count >= 3 else { return 1 }
            var a = 0.0
            for i in hull.indices {
                let p = hull[i], q = hull[(i + 1) % hull.count]
                a += Double(p.0 * q.1 - q.0 * p.1)
            }
            let area = abs(a) / 2
            return area < 1 ? 1 : min(1, Double(count) / area)
        }
    }

    /// Convex hull by monotone chain. Integer points, so there is no rounding
    /// to argue with; counter-clockwise in image coordinates.
    static func hull(_ input: [(Int, Int)]) -> [(Int, Int)] {
        struct P: Hashable { let x: Int; let y: Int }
        var seen = Set<P>()
        for q in input { seen.insert(P(x: q.0, y: q.1)) }
        var pts: [(Int, Int)] = seen.map { ($0.x, $0.y) }
        pts.sort { a, b in a.0 != b.0 ? a.0 < b.0 : a.1 < b.1 }
        guard pts.count >= 3 else { return pts }
        func cross(_ o: (Int, Int), _ a: (Int, Int), _ b: (Int, Int)) -> Int {
            (a.0 - o.0) * (b.1 - o.1) - (a.1 - o.1) * (b.0 - o.0)
        }
        var lower: [(Int, Int)] = []
        for p in pts {
            while lower.count >= 2, cross(lower[lower.count - 2], lower[lower.count - 1], p) <= 0 { lower.removeLast() }
            lower.append(p)
        }
        var upper: [(Int, Int)] = []
        for p in pts.reversed() {
            while upper.count >= 2, cross(upper[upper.count - 2], upper[upper.count - 1], p) <= 0 { upper.removeLast() }
            upper.append(p)
        }
        return Array(lower.dropLast()) + Array(upper.dropLast())
    }

    /// Flood fill with an explicit stack. Recursion would blow the stack on a
    /// large blob, and a wall photo has plenty of those.
    private static func components(mask: inout [Bool], width: Int, height: Int,
                                   minPixels: Int, maxPixels: Int,
                                   outlines: Bool = false) -> [Component] {
        var out: [Component] = []
        var stack: [Int] = []

        for start in 0..<(width * height) where mask[start] {
            var comp = Component()
            comp.keepsPixels = outlines
            stack.removeAll(keepingCapacity: true)
            stack.append(start)
            mask[start] = false

            while let i = stack.popLast() {
                let x = i % width, y = i / width
                comp.add(x, y, index: i)
                if x > 0, mask[i - 1] { mask[i - 1] = false; stack.append(i - 1) }
                if x < width - 1, mask[i + 1] { mask[i + 1] = false; stack.append(i + 1) }
                if y > 0, mask[i - width] { mask[i - width] = false; stack.append(i - width) }
                if y < height - 1, mask[i + width] { mask[i + width] = false; stack.append(i + width) }
            }

            if comp.count >= minPixels && comp.count <= maxPixels { out.append(comp) }
        }
        return out
    }

    // MARK: Route tag

    // A trailing \b cannot follow an optional + or -, because those are not word
    // characters and so there is no boundary after them. The regex would quietly
    // drop the modifier and read 7a+ as 7a. A negative lookahead is what is wanted.
    private static let tail = "(?![A-Za-z0-9])"
    private static let gradePatterns = [
        "\\bV(?:B|[0-9]{1,2})[+-]?" + tail,          // Hueco, the bouldering default
        "\\b5\\.[0-9]{1,2}[a-dA-D]?[+-]?" + tail,    // Yosemite
        "\\b[4-9][abcABC]\\+?" + tail                // French and Font
    ]

    /// Reads the plastic tag beside a route. By far the cheapest way to know a
    /// grade: the gym already wrote it down.
    static func readGrades(in image: CGImage) async -> [String] {
        await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                let strings = (request.results as? [VNRecognizedTextObservation] ?? [])
                    .compactMap { $0.topCandidates(1).first?.string }
                continuation.resume(returning: grades(in: strings))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            let handler = VNImageRequestHandler(cgImage: image, orientation: .up)
            do { try handler.perform([request]) }
            catch { continuation.resume(returning: []) }
        }
    }

    /// A start or finish sticker, and where it is.
    struct Tag: Equatable {
        enum Kind { case start, finish }
        let kind: Kind

        /// What a sticker's writing says it marks, or nil for writing that
        /// marks nothing.
        ///
        /// A grade sticker is a start: gyms put the V-number on the start
        /// hold, with or without the word, and both hands start on the
        /// hold under it. The grade is read as a V followed by a digit or
        /// a B, with a space allowed, since the reader sometimes puts one
        /// in.
        static func kind(of raw: String) -> Kind? {
            let text = raw.lowercased()
            if text.contains("start") { return .start }
            // "Top" as a word of its own: the sixth wall's gym sign has it
            // inside a name, and read as a finish it put the finish on a
            // sign.
            if text.contains("finish") || text.range(of: #"(^|[^a-z])top([^a-z]|$)"#, options: .regularExpression) != nil { return .finish }
            if text.range(of: #"(^|[^a-z])v ?([0-9]|b)"#, options: .regularExpression) != nil { return .start }
            return nil
        }
        /// Normalised, origin top left.
        let point: CGPoint
    }

    /// Everything written on the wall, read off the photograph: the start
    /// and finish stickers with their kind, and where every piece of writing
    /// is, so no sticker is taken for a hold. Empty where nothing can be read.
    /// How wide a piece of the photograph is handed to the text reader.
    ///
    /// A gym sticker is a few dozen pixels of writing in a photograph two
    /// thousand pixels tall, and the text reader given the whole picture finds
    /// none of it: on the six wall fixtures it returned two words in total,
    /// and on the fourth wall, which carries three Finish stickers, four
    /// Starts and four grades, it returned nothing at all. Given the same
    /// picture in pieces about this wide it reads them. Nothing was wrong with
    /// the reader; it was being asked to find small writing in a large frame.
    static let readingTile = 400.0

    /// Each piece is handed over at twice its size, which is the difference
    /// between finding Start and finding Start, V3 and V4.
    static let readingZoom = 2.0

    /// A ceiling on the work, so a very large photograph cannot turn into
    /// hundreds of passes. Forty pieces is about a second and a half.
    static let readingTiles = 40

    /// Read the gym's own writing: start and finish stickers, and grades.
    ///
    /// Returns the tags it could make sense of, and the box of every piece of
    /// writing it saw, which is what `withoutStickers` uses to drop a sticker
    /// that would otherwise be scanned as a hold.
    static func readTags(in image: CGImage) async -> (tags: [Tag], text: [CGRect]) {
        let W = Double(image.width), H = Double(image.height)
        var cols = max(1, Int((W / readingTile).rounded()))
        var rows = max(1, Int((H / readingTile).rounded()))
        while cols * rows > readingTiles, cols > 1 || rows > 1 {
            if cols >= rows { cols -= 1 } else { rows -= 1 }
        }
        let tw = W / Double(cols), th = H / Double(rows)

        var seen: [(text: String, box: CGRect)] = []
        for c in 0..<cols {
            for r in 0..<rows {
                // A quarter of a tile of overlap on each side, so a word lying
                // on a seam is whole inside one of the pieces that share it.
                let rect = CGRect(x: max(0, Double(c) * tw - tw / 4),
                                  y: max(0, Double(r) * th - th / 4),
                                  width: min(W, tw * 1.5), height: min(H, th * 1.5))
                    .intersection(CGRect(x: 0, y: 0, width: W, height: H))
                guard !rect.isEmpty, let piece = image.cropping(to: rect) else { continue }
                for found in readPiece(zoomed(piece) ?? piece) {
                    // Vision measures from the bottom of the piece it was
                    // given. Everything downstream measures from the top of
                    // the whole photograph.
                    let b = found.box
                    let box = CGRect(x: (b.minX * rect.width + rect.minX) / W,
                                     y: ((1 - b.maxY) * rect.height + rect.minY) / H,
                                     width: b.width * rect.width / W,
                                     height: b.height * rect.height / H)
                    // The overlap means the same writing is read twice, and
                    // the two reads need not agree: one tile said "finish"
                    // and its neighbour "finisn". Matching on the words would
                    // keep both, so they are matched on the ground they cover.
                    //
                    // Where two reads cover the same ground, the one that says
                    // something Trace understands wins, because a tag that is
                    // read as a tag is worth more than whichever was seen
                    // first, and a misread is exactly what this is resolving.
                    if let i = seen.firstIndex(where: { overlapping($0.box, box) }) {
                        if Tag.kind(of: seen[i].text) == nil, Tag.kind(of: found.text) != nil {
                            seen[i] = (found.text, box)
                        }
                        continue
                    }
                    seen.append((found.text, box))
                }
            }
        }

        var tags: [Tag] = []
        for s in seen where Tag.kind(of: s.text) != nil {
            tags.append(Tag(kind: Tag.kind(of: s.text)!,
                            point: CGPoint(x: s.box.midX, y: s.box.midY)))
        }
        return (tags, seen.map(\.box))
    }

    /// Whether two boxes cover enough of the same ground to be one piece of
    /// writing read twice. Measured against the smaller of the two, because a
    /// tile that caught only half a word reports a box half the size.
    private static func overlapping(_ a: CGRect, _ b: CGRect) -> Bool {
        let o = a.intersection(b)
        guard !o.isNull, !o.isEmpty else { return false }
        let area = o.width * o.height
        return area >= 0.5 * min(a.width * a.height, b.width * b.height)
    }

    /// One piece, read. The text comes back lowercased, with Vision's own
    /// bottom-left box, because the caller is what knows where the piece was.
    private static func readPiece(_ piece: CGImage) -> [(text: String, box: CGRect)] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        do { try VNImageRequestHandler(cgImage: piece, orientation: .up).perform([request]) }
        catch { return [] }
        return (request.results ?? []).compactMap { o in
            guard let t = o.topCandidates(1).first?.string.lowercased() else { return nil }
            return (t, o.boundingBox)
        }
    }

    private static func zoomed(_ piece: CGImage) -> CGImage? {
        let w = Int(Double(piece.width) * readingZoom), h = Int(Double(piece.height) * readingZoom)
        guard w > 0, h > 0,
              let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                                bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        c.interpolationQuality = .high
        c.draw(piece, in: CGRect(x: 0, y: 0, width: w, height: h))
        return c.makeImage()
    }

    static func grades(in strings: [String]) -> [String] {
        var found: [String] = []
        for s in strings {
            for pattern in gradePatterns {
                guard let re = try? NSRegularExpression(pattern: pattern) else { continue }
                let ns = s as NSString
                for m in re.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
                    let g = ns.substring(with: m.range).uppercased()
                    if !found.contains(g) { found.append(g) }
                }
            }
        }
        return found
    }
}

// MARK: - Pixels

/// A downscaled RGBA copy of an image, with color conversion cached in Lab.
struct Bitmap {
    let width: Int
    let height: Int
    private let pixels: [UInt8]
    private let labs: [Lab]
    /// Pixels that are not the wall and not a route: the people standing
    /// in the shot. No colour is read from them.
    var excluded: [Bool]? = nil

    /// Whether a pixel is one nothing should be read from.
    func isExcluded(_ index: Int) -> Bool {
        guard let excluded, index < excluded.count else { return false }
        return excluded[index]
    }

    init?(_ image: CGImage, targetWidth: Int) {
        let scale = min(1.0, Double(targetWidth) / Double(image.width))
        let w = max(1, Int(Double(image.width) * scale))
        let h = max(1, Int(Double(image.height) * scale))

        var buffer = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &buffer, width: w, height: h,
                                  bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

        width = w; height = h; pixels = buffer
        var converted = [Lab](repeating: Lab(l: 0, a: 0, b: 0), count: w * h)
        for i in 0..<(w * h) {
            converted[i] = Lab(r: buffer[i * 4], g: buffer[i * 4 + 1], b: buffer[i * 4 + 2])
        }
        labs = converted
    }

    func lab(at index: Int) -> Lab { labs[index] }

    func rgb(at index: Int) -> (UInt8, UInt8, UInt8) {
        let i = index * 4
        guard i + 2 < pixels.count else { return (136, 136, 136) }
        return (pixels[i], pixels[i + 1], pixels[i + 2])
    }

    func averageLab(around p: (Int, Int), radius: Int) -> Lab {
        var l = 0.0, a = 0.0, b = 0.0, n = 0.0
        for y in (p.1 - radius)...(p.1 + radius) {
            for x in (p.0 - radius)...(p.0 + radius) {
                guard x >= 0, y >= 0, x < width, y < height else { continue }
                let c = labs[y * width + x]
                l += c.l; a += c.a; b += c.b; n += 1
            }
        }
        guard n > 0 else { return Lab(l: 0, a: 0, b: 0) }
        return Lab(l: l / n, a: a / n, b: b / n)
    }

    func hex(at p: (Int, Int)) -> String {
        let i = (p.1 * width + p.0) * 4
        guard i + 2 < pixels.count else { return "#888888" }
        return String(format: "#%02X%02X%02X", pixels[i], pixels[i + 1], pixels[i + 2])
    }
}

/// CIE L*a*b*. Color distance in RGB does not match what the eye sees, and a
/// route is picked out by eye, so the comparison happens here instead.
struct Lab {
    var l: Double, a: Double, b: Double

    init(l: Double, a: Double, b: Double) { self.l = l; self.a = a; self.b = b }

    init(hexString: String) {
        let cleaned = hexString.hasPrefix("#") ? String(hexString.dropFirst()) : hexString
        let v = UInt32(cleaned, radix: 16) ?? 0x888888
        self.init(r: UInt8((v >> 16) & 0xFF), g: UInt8((v >> 8) & 0xFF), b: UInt8(v & 0xFF))
    }

    init(r: UInt8, g: UInt8, b bb: UInt8) {
        func linear(_ c: UInt8) -> Double {
            let v = Double(c) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        let rl = linear(r), gl = linear(g), bl = linear(bb)

        // sRGB to XYZ, D65.
        let x = (rl * 0.4124 + gl * 0.3576 + bl * 0.1805) / 0.95047
        let y = (rl * 0.2126 + gl * 0.7152 + bl * 0.0722)
        let z = (rl * 0.0193 + gl * 0.1192 + bl * 0.9505) / 1.08883

        func f(_ t: Double) -> Double {
            t > 0.008856 ? pow(t, 1.0 / 3) : (7.787 * t) + 16.0 / 116
        }
        let fx = f(x), fy = f(y), fz = f(z)
        l = 116 * fy - 16
        a = 500 * (fx - fy)
        self.b = 200 * (fy - fz)
    }

    /// CIE76. Good enough to separate gym hold colors, and fast.
    /// Distance with lightness counted at less than half weight.
    ///
    /// A hold is one colour lit from one side: its shaded face is the same
    /// plastic, darker. In plain Lab distance the dark side of a blue hold is
    /// nearer to a grey shadow than to the lit side of the same hold, so it was
    /// handed to the shadow and the hold came back as half a box. Down-weighting
    /// L is what says "same colour, less light".
    func shadeDistance(to other: Lab) -> Double {
        let dl = (l - other.l) * 0.4, da = a - other.a, db = b - other.b
        return (dl * dl + da * da + db * db).squareRoot()
    }

    /// Distance for deciding whether a pixel is this hold, where only the
    /// dark side is forgiven.
    ///
    /// Shadow darkens plastic and never brightens it, so a pixel darker than
    /// the colour may be the hold's own shaded face and its lightness counts
    /// for less. A pixel lighter than the colour is something else in front
    /// of the hold, and counts in full. Forgiving both sides alike was tried:
    /// it traced the ring on a wall with the circuit painted round the holds,
    /// because paint is the route's colour laid on brighter than the plastic,
    /// and the trace ran out of the hold and into the ring.
    func shadowDistance(to other: Lab) -> Double {
        let weight = l < other.l ? 0.4 : 1.0
        let dl = (l - other.l) * weight, da = a - other.a, db = b - other.b
        return (dl * dl + da * da + db * db).squareRoot()
    }

    func distance(to other: Lab) -> Double {
        let dl = l - other.l, da = a - other.a, db = b - other.b
        return (dl * dl + da * da + db * db).squareRoot()
    }
}
