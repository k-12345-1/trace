import Foundation
import CoreGraphics

/// Whether each thing the scan calls a hold is one, and what it walked past.
///
/// The scan reads colours, so a patch of wall that matched a cream route was
/// a cream hold, and a hold in a colour with too few others to make a route
/// was nothing. Both questions have the same answer: is there an object
/// bolted there. `HoldEdgeEngine` can say, so the outlines that look like the
/// wall round them are put to it, and so is everything that does not look
/// like the wall and has no outline.
///
/// If it cannot vouch for anything at all it is not running, as in the
/// simulator, and the scan is handed back as it came.
enum HoldFinder {
    /// The width it is all read at.
    static let width = 750
    /// How far a hold's colour stands off what is round it, in Lab's colour
    /// plane, before it needs no vouching for. On the four traced walls the
    /// patches of wall came out at 5 and under and the holds at 11 and over.
    static let standsOff = 8.0
    /// How far with nothing to vouch for it at all. The mural on the fourth
    /// wall stands off by 13.
    static let speaksForItself = 16.0
    /// How different from the wall a cell has to be to be looked at.
    static let differs = 11.0
    /// The smallest and largest thing to look at, against the width.
    static let smallest = 0.011, largest = 0.3
    /// How much wall to leave round a find. Three tries, not the five a route's
    /// own hold gets: there are a hundred of these to a wall.
    static let margins = [0.6, 1.5, 3]
    /// A grey thing wider than this is a volume, not a hold, unless it is
    /// darker than any wall's grey, which is black plastic.
    static let volume = 0.075, black = 32.0
    /// Two holds nearer in colour than this are one route's.
    static let sameRoute = 16.0

    /// - Parameter size: the picture's size the wall's lines were read at.
    static func settled(_ swatches: [RouteScanner.Swatch], text: [CGRect], reading: FaceEngine.Reading,
                        size: (width: Int, height: Int), in image: CGImage) -> [RouteScanner.Swatch] {
        guard let bmp = Bitmap(image, targetWidth: width) else { return swatches }
        let w = bmp.width, h = bmp.height
        var out = swatches, vouched = 0
        // Whose each cell is: nought for nobody's, else a place in `labs`.
        var taken = [Int](repeating: 0, count: w * h), labs: [Lab] = []
        let all = swatches.flatMap(\.holds)

        for i in out.indices {
            out[i].holds = swatches[i].holds.filter { hold in
                guard let look = Look(hold, in: bmp) else { return true }
                if look.isSticker { return false }
                labs.append(look.lab)
                // Something that size is looked at whatever its colour: it
                // is a panel in other light until it is seen to be a hold.
                if look.step >= standsOff, max(hold.rect.width, hold.rect.height * Double(h) / Double(w)) < largest {
                    look.fill(&taken, labs.count); return true
                }
                guard HoldEdgeEngine.lift(hold, color: look.lab, near: all.filter { $0.id != hold.id },
                                          text: text, in: image) != nil else { return false }
                vouched += 1
                look.fill(&taken, labs.count)
                return true
            }
        }

        // The stickers, so that a hold with one stuck beside it is not the
        // hold and the sticker together.
        var off = taken.map { $0 > 0 }, stuck = [Int](repeating: 0, count: w * h), painted = stuck
        for t in text {
            let box = CGRect(x: t.minX * Double(w), y: t.minY * Double(h), width: t.width * Double(w), height: t.height * Double(h))
            // Lettering that wide is painted on the wall, and there may be
            // holds bolted over it.
            if t.width > 0.06 {
                for y in max(0, Int(box.minY) - 6)..<min(h, Int(box.maxY) + 7) {
                    // A letter more at each end, as the first is often missed.
                    for x in max(0, Int(box.minX - box.height))..<min(w, Int(box.maxX + box.height) + 1) { painted[y * w + x] = 1 }
                }
                continue
            }
            let r = (HoldEdgeEngine.sticker(round: box, in: bmp) ?? max(box.width, box.height) * 0.6) * 1.15
            for y in max(0, Int(box.midY - r))..<max(0, min(h, Int(box.midY + r) + 1)) {
                for x in max(0, Int(box.midX - r))..<max(0, min(w, Int(box.midX + r) + 1))
                where hypot(Double(x) - box.midX, Double(y) - box.midY) <= r + 1 { off[y * w + x] = true; stuck[y * w + x] = 1 }
            }
        }
        if let people = PeopleEngine.mask(in: image, width: w, height: h) {
            for i in off.indices where people[i] { off[i] = true }
        }

        let kept = out.flatMap(\.holds)
        let look = blobs(in: bmp, off: off).filter { blob in
            guard reading.onTheWall(CGPoint(x: blob.rect.midX, y: blob.rect.midY), width: size.width, height: size.height),
                  blob.area > 0.15 * blob.rect.width * blob.rect.height, let rough = Look(blob, in: bmp),
                  rough.step >= standsOff || abs(rough.lightness) >= 12 else { return false }
            // Along the edge of a hold and its colour: the rest of that hold.
            return !rough.beside(taken).contains { labs[$0 - 1].shadeDistance(to: rough.lab) < 22 }
        }
        let colours = look.map { Look($0, in: bmp)?.lab ?? Lab(l: 0, a: 0, b: 0) }
        var lifts = [RouteScanner.Hold?](repeating: nil, count: look.count)
        lifts.withUnsafeMutableBufferPointer { slots in
            nonisolated(unsafe) let slots = slots
            DispatchQueue.concurrentPerform(iterations: look.count) { i in
                guard let rough = Look(look[i], in: bmp) else { return }
                // A sticker nobody could read is still another thing of
                // another colour, and the two part where they touch.
                let others = zip(look, colours).filter { $0.0.id != look[i].id && $0.1.distance(to: rough.lab) > 25 }.map(\.0)
                slots[i] = HoldEdgeEngine.lift(look[i], color: rough.lab, near: kept + others, text: text, margins: margins, in: image)
            }
        }

        var extra: [(hold: RouteScanner.Hold, lab: Lab, hex: String)] = []
        for (blob, lifted) in zip(look, lifts) {
            guard let rough = Look(blob, in: bmp) else { continue }
            if lifted != nil { vouched += 1 }
            let solid = blob.area > 0.55 * blob.rect.width * blob.rect.height
            let alone = solid && (rough.step > speaksForItself || rough.lab.l < black) && rough.beside(taken).isEmpty
            guard let hold = lifted ?? (alone ? blob : nil),
                  let look = Look(hold, in: bmp) else { continue }
            let side = max(hold.rect.width, hold.rect.height * Double(h) / Double(w))
            // It was big enough to look at, and its true edge may be inside
            // what was looked at.
            guard side >= 0.7 * smallest, !look.isSticker, look.share(of: taken) < 0.3 else { continue }
            // Stickers go on volumes, so grey with one on it is a volume too.
            if look.step < standsOff, look.lab.l > black, side > volume || look.share(of: stuck) > 0.1 { continue }
            if look.step < standsOff, look.share(of: painted) > 0.5 { continue }
            labs.append(look.lab)
            look.fill(&taken, labs.count)
            extra.append((hold, look.lab, look.hex))
        }
        guard vouched > 0 else { return swatches }

        // Each to the route of its colour, or to one of its own.
        for (hold, lab, hex) in extra {
            let near = out.indices.min { out[$0].lab.shadeDistance(to: lab) < out[$1].lab.shadeDistance(to: lab) }
            if let near, out[near].lab.shadeDistance(to: lab) < sameRoute { out[near].holds.append(hold) }
            else { out.append(RouteScanner.Swatch(hex: hex, lab: lab, holds: [hold], score: 0)) }
        }
        return out.filter { !$0.holds.isEmpty }
    }

    /// What a hold looks like against what is round it.
    struct Look {
        let lab: Lab, hex: String
        /// How far its colour, and its lightness, stand off the surround's.
        let step: Double, lightness: Double
        /// A round, evenly coloured face with writing on it.
        let isSticker: Bool
        private let cells: [Int], edge: [Int]

        init?(_ hold: RouteScanner.Hold, in bmp: Bitmap) {
            let w = bmp.width, h = bmp.height, pad = 8
            let x0 = max(0, Int(hold.rect.minX * Double(w)) - pad), x1 = min(w, Int(hold.rect.maxX * Double(w)) + pad + 1)
            let y0 = max(0, Int(hold.rect.minY * Double(h)) - pad), y1 = min(h, Int(hold.rect.maxY * Double(h)) + pad + 1)
            guard hold.outline.count >= 3, x1 > x0, y1 > y0 else { return nil }
            let m = HoldEdgeEngine.drawn(hold.outline.map {
                CGPoint(x: $0.x * Double(w) - Double(x0), y: $0.y * Double(h) - Double(y0))
            }, width: x1 - x0, height: y1 - y0)
            let depth = HoldEdgeEngine.depths(m)
            let away = HoldEdgeEngine.depths(HoldEdgeEngine.Mask(on: m.on.map { !$0 }, width: m.width, height: m.height), edge: false)
            func at(_ i: Int) -> Int { (y0 + i / m.width) * w + x0 + i % m.width }
            let inside = m.on.indices.filter { m.on[$0] }, ring = m.on.indices.filter { away[$0] > 2 && away[$0] <= 8 }
            guard !inside.isEmpty, !ring.isEmpty else { return nil }
            cells = inside.map(at)
            edge = m.on.indices.filter { away[$0] > 0 && away[$0] <= 4 }.map(at)
            let own = HoldFinder.middle(cells.map(bmp.lab(at:)))
            lab = own
            let typical = cells.min { bmp.lab(at: $0).distance(to: own) < bmp.lab(at: $1).distance(to: own) }!
            hex = bmp.hex(at: (typical % w, typical / w))
            let wall = HoldFinder.middle(ring.map { bmp.lab(at: at($0)) })
            step = hypot(lab.a - wall.a, lab.b - wall.b)
            lightness = lab.l - wall.l

            let across = hold.rect.width * Double(w), down = hold.rect.height * Double(h)
            // Writing in fewer cells than that is a bolt.
            let round = min(across, down) > max(12, 0.88 * max(across, down)) && Double(inside.count) > 0.9 * .pi / 4 * across * down
            let lip = 1 + 0.12 * Double(inside.count).squareRoot()
            let rim = inside.filter { depth[$0] > 1 && depth[$0] <= lip }.map { bmp.lab(at: at($0)) }
            let face = inside.filter { depth[$0] > lip }.map { bmp.lab(at: at($0)) }
            guard round, !rim.isEmpty, !face.isEmpty else { isSticker = false; return }
            let paint = HoldFinder.middle(rim)
            let even = Double(rim.filter { $0.distance(to: paint) < 14 }.count) / Double(rim.count)
            let ink = Double(face.filter { $0.distance(to: paint) > 30 }.count) / Double(face.count)
            // On the traced walls writing is 17 to 40 parts in a hundred of a
            // sticker's face, and a bolt no more than 11 of a hold's.
            isSticker = even > 0.5 && ink > 0.14 && ink < 0.45
        }

        func fill(_ taken: inout [Int], _ name: Int) { for i in cells { taken[i] = name } }
        func share(of taken: [Int]) -> Double { Double(cells.filter { taken[$0] > 0 }.count) / Double(cells.count) }
        /// The holds along a good part of its edge.
        func beside(_ taken: [Int]) -> [Int] {
            var along: [Int: Int] = [:]
            for i in edge where taken[i] > 0 { along[taken[i], default: 0] += 1 }
            return along.filter { Double($0.value) > 0.12 * Double(edge.count) }.map(\.key)
        }
    }

    static func middle(_ v: [Lab]) -> Lab {
        // Four hundred of them say what the middle is as well as all of them.
        let few = stride(from: 0, to: v.count, by: max(1, v.count / 400)).map { v[$0] }
        func mid(_ k: KeyPath<Lab, Double>) -> Double { few.map { $0[keyPath: k] }.sorted()[few.count / 2] }
        return Lab(l: mid(\.l), a: mid(\.a), b: mid(\.b))
    }

    /// Everything that does not look like the wall round it, as rough holds.
    static func blobs(in bmp: Bitmap, off: [Bool]) -> [RouteScanner.Hold] {
        let w = bmp.width, h = bmp.height, cell = 8, reach = 13
        // The wall round each place: the middle colour of a neighbourhood
        // wide enough that no hold fills it. Between two big ones there may be
        // more hold than wall, and then the ones already known are left out.
        let gw = (w + cell - 1) / cell, gh = (h + cell - 1) / cell
        let spots = (0..<gw * gh).map { min(h - 1, $0 / gw * cell + cell / 2) * w + min(w - 1, $0 % gw * cell + cell / 2) }
        let coarse = spots.map(bmp.lab(at:))
        let wall = (0..<gw * gh).map { i -> Lab in
            var near: [Lab] = [], known: [Lab] = []
            for dy in stride(from: -reach, through: reach, by: 3) { for dx in stride(from: -reach, through: reach, by: 3) {
                let x = i % gw + dx, y = i / gw + dy
                guard x >= 0, y >= 0, x < gw, y < gh else { continue }
                let j = y * gw + x
                if off[spots[j]] { known.append(coarse[j]) } else { near.append(coarse[j]) }
            } }
            return middle(near.count >= 10 && known.count > near.count ? near : near + known)
        }
        var on = [Bool](repeating: false, count: w * h), tint = [Double](repeating: 0, count: w * h)
        for i in on.indices where !off[i] {
            let c = bmp.lab(at: i), g = wall[i / w / cell * gw + i % w / cell]
            on[i] = hypot(hypot(c.a - g.a, c.b - g.b), 0.6 * (c.l - g.l)) > differs
            tint[i] = on[i] ? hypot(c.a - g.a, c.b - g.b) : 0
        }
        // A volume in its own shade takes in the holds bolted to it, so a
        // thing mostly grey is gone over again for the colours on it.
        let things = pieces(of: on, w, h)
        var out = things.compactMap { rough($0, w, h) }
        // Twice, as warm light on the volume is a little colour of its own.
        for much in [speaksForItself, standsOff] {
            var coloured = [Bool](repeating: false, count: w * h)
            for thing in things {
                let those = thing.filter { tint[$0] > much }
                if 2 * those.count < thing.count { for i in those { coloured[i] = true } }
            }
            out += pieces(of: coloured, w, h).compactMap { rough($0, w, h) }
        }
        return out
    }

    /// The cells of each thing in a mask, without what is thinner than a hold.
    private static func pieces(of mask: [Bool], _ w: Int, _ h: Int) -> [[Int]] {
        var on = mask
        // Bolt holes and scratches are thinner than any hold.
        let deep = HoldEdgeEngine.depths(HoldEdgeEngine.Mask(on: on, width: w, height: h))
        let grown = HoldEdgeEngine.depths(HoldEdgeEngine.Mask(on: deep.map { $0 <= 2 }, width: w, height: h), edge: false)
        for i in on.indices { on[i] = on[i] && grown[i] <= 2 }
        var out: [[Int]] = []
        for s in on.indices where on[s] {
            var all = [s], next = 0
            on[s] = false
            while next < all.count {
                for j in HoldEdgeEngine.around(all[next], w, h) where on[j] { on[j] = false; all.append(j) }
                next += 1
            }
            out.append(all)
        }
        return out
    }

    private static func rough(_ all: [Int], _ w: Int, _ h: Int) -> RouteScanner.Hold? {
        let xs = all.map { $0 % w }, ys = all.map { $0 / w }
        let x0 = xs.min()!, y0 = ys.min()!, bw = xs.max()! - x0 + 1, bh = ys.max()! - y0 + 1
        guard Double(max(bw, bh)) >= smallest * Double(w), Double(max(bw, bh)) <= largest * Double(w) else { return nil }
        // A cell of margin, so the outline closes round it.
        let mw = bw + 2, mh = bh + 2
        var mask = [Bool](repeating: false, count: mw * mh)
        for i in all { mask[(i / w - y0 + 1) * mw + i % w - x0 + 1] = true }
        let line = RouteScanner.outline(of: mask, width: mw, height: mh)
        guard line.count >= 3 else { return nil }
        return RouteScanner.Hold(
            rect: CGRect(x: Double(x0) / Double(w), y: Double(y0) / Double(h), width: Double(bw) / Double(w), height: Double(bh) / Double(h)),
            area: Double(all.count) / Double(w * h),
            outline: line.map { CGPoint(x: ($0.x * Double(mw) + Double(x0 - 1)) / Double(w), y: ($0.y * Double(mh) + Double(y0 - 1)) / Double(h)) })
    }
}
