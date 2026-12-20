import Testing
import Foundation
import CoreGraphics
import UIKit
@testable import ClimbingApp

private final class IntelligenceToken {}

@Suite("Route intelligence regressions")
struct RouteIntelligenceTests {
    private func fixture(_ name: String, _ ext: String) throws -> URL {
        try #require(Bundle(for: IntelligenceToken.self).url(forResource: name, withExtension: ext))
    }

    @Test func realWallRecoveryPreservesInstancesAndIDs() throws {
        let data = try Data(contentsOf: fixture("gymwall", "jpg"))
        let image = try #require(UIImage(data: data)?.cgImage)
        let coarse = RouteScanner.palette(in: image)
        #expect(!coarse.isEmpty)
        let recovered = RouteScanner.recoveringSmallHolds(coarse, in: image)
        #expect(recovered.count == coarse.count)
        for (before, after) in zip(coarse, recovered) {
            #expect(before.id == after.id)
            #expect(Set(before.holds.map(\.id)).isSubset(of: Set(after.holds.map(\.id))))
            for new in after.holds where !before.holds.contains(where: { $0.id == new.id }) {
                #expect(!coarse.flatMap(\.holds).contains { RouteScanner.sameInstance($0.rect, new.rect) })
                #expect(new.outline.count >= 3)
            }
        }
    }

    @Test func realWallAssessmentsStayAlignedAndRoundTrip() throws {
        let data = try Data(contentsOf: fixture("wall2", "jpg"))
        let image = try #require(UIImage(data: data)?.cgImage)
        let route = try #require(RouteScanner.palette(in: image).first)
        let read = HoldShapeEngine.assess(holds: route.holds.map(\.rect), colour: route.lab,
                                          in: image, prototypes: HoldShapeEngine.defaultPrototypes)
        #expect(read.count == route.holds.count)
        #expect(read.contains { $0 != nil })
        let allFootUsable = read.compactMap { $0 }.allSatisfy { $0.footUsable }
        #expect(allFootUsable)
        let bytes = try JSONEncoder().encode(read)
        #expect(try JSONDecoder().decode([HoldShapeEngine.Assessment?].self, from: bytes) == read)
    }

    @Test func explicitFootChipRemainsAvailableToFeet() throws {
        let holds = [CGRect(x: 0.4, y: 0.7, width: 0.06, height: 0.06),
                     CGRect(x: 0.5, y: 0.6, width: 0.06, height: 0.06),
                     CGRect(x: 0.4, y: 0.5, width: 0.06, height: 0.06),
                     CGRect(x: 0.5, y: 0.4, width: 0.06, height: 0.06)]
        let line = try #require(LineEngine.read(holds: holds, starts: [0], finishes: [3], footOnly: [holds[1]]))
        #expect(line.feet.contains(holds[1]))
        #expect(!line.hands.contains(holds[1]))
        #expect(line.holds.contains(holds[1]))
        #expect(HoldShapeEngine.Assessment(kind: .jugs, uncertain: false).footUsable)
        #expect(HoldShapeEngine.Assessment(kind: .jugs, uncertain: false).handUsable)
    }

    @Test func tinyColoredHoldRecovery() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 840, height: 840), format: format).image { ctx in
            UIColor(white: 0.45, alpha: 1).setFill()
            ctx.cgContext.fill(CGRect(x: 0, y: 0, width: 840, height: 840))
            UIColor.red.setFill()
            for y in [200, 400, 600] {
                ctx.cgContext.fillEllipse(in: CGRect(x: 220, y: y, width: 34, height: 34))
            }
            // Above the unchanged normalized area floor at 840 pixels.
            ctx.cgContext.fillEllipse(in: CGRect(x: 490, y: 450, width: 16, height: 16))
            // A speck deliberately below that floor.
            ctx.cgContext.fillEllipse(in: CGRect(x: 620, y: 450, width: 6, height: 6))
        }
        let cg = try #require(image.cgImage)
        let red = Lab(r: 255, g: 0, b: 0)
        let coarse = RouteScanner.palette(in: cg)
        var seed = try #require(coarse.min { $0.lab.distance(to: red) < $1.lab.distance(to: red) })
        // Simulate a coarse pass that lost the small instance, irrespective
        // of image resampling or antialiasing on this particular simulator.
        seed.holds = seed.holds.filter { $0.rect.midX < 0.5 }
        #expect(seed.holds.count >= 3)
        let recovered = RouteScanner.recoveringSmallHolds([seed], in: cg)
        let route = try #require(recovered.first)
        #expect(route.holds.count >= seed.holds.count + 1)
        #expect(route.holds.contains { abs($0.rect.midX - 498.0 / 840.0) < 0.03 })
        #expect(!route.holds.contains { abs($0.rect.midX - 623.0 / 840.0) < 0.03 })
    }

    @Test func pocketCandidateIsDistinctFromAutomaticCertainty() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 400), format: format).image { ctx in
            UIColor.gray.setFill()
            ctx.cgContext.fill(CGRect(x: 0, y: 0, width: 400, height: 400))
            UIColor.red.setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 100, y: 100, width: 200, height: 200))
            UIColor.black.setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 151, y: 151, width: 98, height: 98))
        }
        let cg = try #require(image.cgImage)
        let types = HoldShapeEngine.assess(holds: [CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)],
                                           colour: Lab(r: 255, g: 0, b: 0), in: cg,
                                           prototypes: HoldShapeEngine.defaultPrototypes)
        let candidate = try #require(types[0])
        #expect(candidate.kind == .pockets)
        #expect(candidate.uncertain)
    }

    @Test func sampledVideoFixtureAndSharedPrinciple() throws {
        let frames = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: fixture("sample0", "json")))
        #expect(frames.count > 400)
        #expect(zip(frames, frames.dropFirst()).allSatisfy { $0.0.time <= $0.1.time })
        let technique = TechniqueEngine.read(frames: frames)
        #expect(technique.steps.count <= frames.count * 2) // at most two feet per frame
        #expect(MovementAdvice.reachPenalty(reach: 0.9, plantedFeet: 0) > MovementAdvice.reachPenalty(reach: 0.9, plantedFeet: 2))
        #expect(MovementAdvice.progress(0) == 0)
        #expect(MovementAdvice.progress(1) == 1)
    }

    @Test func impossibleFinishIsNotInvented() throws {
        let holds = [CGRect(x: 0.40, y: 0.85, width: 0.03, height: 0.03),
                     CGRect(x: 0.49, y: 0.77, width: 0.03, height: 0.03),
                     CGRect(x: 0.42, y: 0.68, width: 0.03, height: 0.03),
                     CGRect(x: 0.90, y: 0.02, width: 0.03, height: 0.03)]
        let line = try #require(LineEngine.read(holds: holds, starts: [0], finishes: [3]))
        let plan = BetaEngine.plan(line: line, span: 0.32, shape: .average)
        #expect(plan?.reachedFinish != true)
        if let plan {
            #expect(plan.states.count == plan.steps.count + 1)
            for (a, b) in zip(plan.states, plan.states.dropFirst()) {
                let before = [a.leftHand, a.rightHand, a.leftFoot, a.rightFoot]
                let after = [b.leftHand, b.rightHand, b.leftFoot, b.rightFoot]
                #expect(zip(before, after).filter { $0.0 != $0.1 }.count == 1)
            }
        }
    }
}

extension RouteIntelligenceTests {
    @Test func twoFinishTagsRequireBothHolds() {
        let match = BetaEngine.Position(leftHand: 4, rightHand: 4, leftFoot: 1, rightFoot: 2)
        let split = BetaEngine.Position(leftHand: 5, rightHand: 4, leftFoot: 1, rightFoot: 2)
        #expect(BetaEngine.finishesMatch(match, targets: [4]))
        #expect(!BetaEngine.finishesMatch(match, targets: [4, 5]))
        #expect(BetaEngine.finishesMatch(split, targets: [4, 5]))
        #expect(!BetaEngine.finishesMatch(split, targets: []))
    }
}
