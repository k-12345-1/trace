import Testing
import Foundation
import UIKit
import CoreGraphics
@testable import ClimbingApp

private final class TagToken {}

/// One reading of each wall, shared by the tests that want it.
private actor Readings {
    static let shared = Readings()
    private var kept: [String: (tags: [RouteScanner.Tag], text: [CGRect])] = [:]
    func get(_ k: String) -> (tags: [RouteScanner.Tag], text: [CGRect])? { kept[k] }
    func put(_ k: String, _ v: (tags: [RouteScanner.Tag], text: [CGRect])) { kept[k] = v }
}

/// Reading the gym's own writing off a wall.
///
/// Trace drops a sticker that would otherwise be scanned as a hold, splits two
/// problems that share a colour, and finds the start and the finish, all from
/// the writing in the photograph. All three rest on the text reader, and all
/// three were dead: handed a whole wall photograph it returned two words
/// across six fixtures and nothing at all on the fourth wall, which carries
/// three Finish stickers, four Starts and four grades.
///
/// It failed silently, because a wall with no writing and a reader that reads
/// none look exactly alike from the outside. These tests are what tells them
/// apart.
@Suite("Reading the gym's writing")
struct TagReadingTests {
    private func wall(_ name: String) throws -> CGImage {
        let url = try #require(Bundle(for: TagToken.self).url(forResource: name, withExtension: "jpg"))
        return try #require(UIImage(data: Data(contentsOf: url))?.cgImage)
    }

    /// Reading a wall takes a couple of seconds, and four of these tests want
    /// the same answer for the same wall, so it is read once and kept.
    private func reading(_ name: String) async throws -> (tags: [RouteScanner.Tag], text: [CGRect]) {
        if let had = await Readings.shared.get(name) { return had }
        let out = await RouteScanner.readTags(in: try wall(name))
        await Readings.shared.put(name, out)
        return out
    }

    /// The wall that returned nothing.
    @Test func theFourthWallsStickersAreRead() async throws {
        let (tags, text) = try await reading("wall4")
        #expect(!text.isEmpty, "no writing found on a wall covered in it")
        #expect(tags.contains { $0.kind == .start }, "no start sticker, and there are four")
        #expect(tags.contains { $0.kind == .finish }, "no finish sticker, and there are three")
    }

    /// And it is not one lucky photograph.
    @Test func theOtherWallsAreReadToo() async throws {
        var withWriting = 0
        for name in ["wall2", "wall3", "wall4", "wall5", "wall6"] {
            let (_, text) = try await reading(name)
            if !text.isEmpty { withWriting += 1 }
        }
        #expect(withWriting >= 4, "only \(withWriting) of five walls gave up any writing")
    }

    /// Every box is inside the picture, and measured from its top left.
    ///
    /// The reader works on pieces of the photograph and measures from the
    /// bottom of the piece it was given; everything downstream measures from
    /// the top of the whole picture. Get that conversion wrong and the boxes
    /// land somewhere plausible but wrong, which drops the wrong holds.
    @Test func theBoxesAreInTheWholePicture() async throws {
        let (_, text) = try await reading("wall4")
        for b in text {
            #expect(b.minX >= -0.001 && b.maxX <= 1.001, "box off the side: \(b)")
            #expect(b.minY >= -0.001 && b.maxY <= 1.001, "box off the top or bottom: \(b)")
            #expect(b.width > 0 && b.height > 0)
        }
    }

    /// A word read twice, because the pieces overlap, is reported once.
    @Test func theOverlapDoesNotDoubleCount() async throws {
        let (_, text) = try await reading("wall4")
        var overlapping = 0
        for (i, a) in text.enumerated() {
            for b in text[(i + 1)...] where a.intersection(b).width * a.intersection(b).height
                > min(a.width * a.height, b.width * b.height) * 0.8 { overlapping += 1 }
        }
        #expect(overlapping == 0, "\(overlapping) boxes are near-duplicates of another")
    }

    /// A sticker that is read is a sticker that can be dropped, which is the
    /// whole point of reading it: the gym colours its tags to match the route,
    /// so colour alone can never tell a Finish sticker from a hold.
    @Test func aReadStickerIsNotScannedAsAHold() async throws {
        let image = try wall("wall4")
        let (_, text) = try await reading("wall4")
        let before = RouteScanner.palette(in: image)
        let after = RouteScanner.withoutStickers(before, text: text)
        let lost = before.reduce(0) { $0 + $1.holds.count } - after.reduce(0) { $0 + $1.holds.count }
        #expect(lost > 0, "the writing was found and not one sticker was dropped")
    }
}
