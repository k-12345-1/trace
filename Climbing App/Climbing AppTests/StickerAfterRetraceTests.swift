import Testing
import Foundation
import UIKit
import CoreGraphics
@testable import ClimbingApp

private final class RetraceToken {}

/// The start and finish badges moved after a scan had already drawn them.
///
/// `RouteScanner.sharpened` keeps a hold's id and replaces its rect with the
/// box around the retraced outline, and that box comes out smaller than the
/// hold, because the retrace follows the lit face and loses the shaded rim.
/// The scan screen matched stickers against whatever rects it had, so the
/// moment the retrace landed the chosen route's holds were measured against
/// the sticker one way while every other route on the wall was still measured
/// the other. `CoverageEngine.holdIndex` only awards a tag to the nearest
/// hold, and compares that against the nearest hold on any other route, so a
/// route whose boxes had just shrunk could lose its own start.
///
/// The fix is in ScanScreen, which now matches on scan boxes on both sides.
/// This suite is what says the shrinking is real and that it was enough to
/// change the answer, so neither half of that reasoning can rot quietly.
@Suite("Stickers survive the retrace")
struct StickerAfterRetraceTests {
    private func wall(_ name: String) throws -> CGImage {
        let url = try #require(Bundle(for: RetraceToken.self).url(forResource: name, withExtension: "jpg"))
        return try #require(UIImage(data: Data(contentsOf: url))?.cgImage)
    }

    /// Retracing shrinks the boxes rather than leaving them alone, which is
    /// the premise of the whole problem. If a later outline change makes the
    /// retrace grow holds instead, this is the test that notices.
    @Test("The retrace makes a hold's box smaller")
    func retraceShrinksBoxes() throws {
        let image = try wall("wall4")
        let found = RouteScanner.palette(in: image)
        let swatch = try #require(found.max { $0.holds.count < $1.holds.count })
        let rivals = found.map { $0.lab }
        let crisp = RouteScanner.sharpened(swatch.holds, in: image,
                                           color: swatch.lab, against: rivals)

        var smaller = 0, bigger = 0
        for (rough, sharp) in zip(swatch.holds, crisp) {
            let before = rough.rect.width * rough.rect.height
            let after = sharp.rect.width * sharp.rect.height
            if after < before * 0.98 { smaller += 1 }
            if after > before * 1.02 { bigger += 1 }
        }
        #expect(smaller > bigger,
                "the retrace was supposed to tighten boxes: \(smaller) shrank, \(bigger) grew")
    }

    /// And that the shrinking does not, today, reach the stickers.
    ///
    /// This is the half of the reasoning that did NOT hold up. Matching the
    /// same tags against the two generations of boxes gives the same answer
    /// on every route of this wall, so the shrinking measured above is not
    /// enough to move a start. ScanScreen pins the generation anyway, because
    /// a comparison whose two sides come from different passes is incoherent
    /// whether or not it is currently changing the result, and because which
    /// generation is in `holds` depends on whether an async retrace has
    /// landed yet.
    ///
    /// If this ever fails, the pinning has started earning its keep and the
    /// reported symptom has a mechanism: say so rather than relaxing it.
    @Test("Retraced boxes still find the same starts, so the pinning is insurance")
    func theAnswerDoesNotDependOnTheGeneration() async throws {
        let image = try wall("wall4")
        let (tags, _) = await RouteScanner.readTags(in: image)
        try #require(tags.contains { $0.kind == .start }, "no start stickers to test with")

        let found = RouteScanner.palette(in: image)
        let rivals = found.map { $0.lab }

        for swatch in found where swatch.holds.count >= 3 {
            let others = found.filter { $0.id != swatch.id }.flatMap { $0.holds.map(\.rect) }
            let crisp = RouteScanner.sharpened(swatch.holds, in: image,
                                               color: swatch.lab, against: rivals)
            let roughStarts = CoverageEngine.startHolds(
                holds: swatch.holds.map(\.rect), tags: tags, others: others)
            let sharpStarts = CoverageEngine.startHolds(
                holds: crisp.map(\.rect), tags: tags, others: others)
            #expect(roughStarts == sharpStarts,
                    "a route's start moved with the box generation: \(roughStarts) then \(sharpStarts)")
        }
    }
}
