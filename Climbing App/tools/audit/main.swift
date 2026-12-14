import Foundation
import CoreGraphics

@main
struct Judge {
    static func main() async throws {
        if ProcessInfo.processInfo.environment["DOUBLE"] != nil {
            Double_.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if let trip = ProcessInfo.processInfo.environment["TRIPS"] {
            let out = URL(fileURLWithPath: "/private/tmp/claude-501/-Users-katierobinson-Desktop-Lineage-Health/dfec78bb-da0f-4cc1-89f2-ee41b33963c3/scratchpad/judge/shots")
            let n = trip.replacingOccurrences(of: "katie", with: "IMG_")
            try await Trips.run(trip, video: URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/\(n).mov"), out: out)
            return
        }
        if let fs = ProcessInfo.processInfo.environment["FEETSHOT"] {
            try await FeetShot.run(fs, out: URL(fileURLWithPath: "/private/tmp/claude-501/-Users-katierobinson-Desktop-Lineage-Health/dfec78bb-da0f-4cc1-89f2-ee41b33963c3/scratchpad/judge/shots"))
            return
        }
        if ProcessInfo.processInfo.environment["HANDS2"] != nil {
            print("\n── cropped to the wrist and blown up ──")
            for n in CommandLine.arguments.dropFirst() {
                let v = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_"
                            + n.filter { $0.isNumber } + ".mov")
                try await Hands2.run(n, video: v, boxTorsos: 3.0, upscale: 4)
            }
            return
        }
        if ProcessInfo.processInfo.environment["HANDS"] != nil {
            print("\n── can Vision see the fingers on these clips? ──")
            for n in CommandLine.arguments.dropFirst() {
                let v = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/"
                            + n.replacingOccurrences(of: "katie", with: "IMG_") + ".mov")
                try await Hands.run(n, video: v, every: 0.5)
            }
            return
        }
        if let spec = ProcessInfo.processInfo.environment["SHOT"] {
            try await Shot.run(spec, out: URL(fileURLWithPath: "/private/tmp/claude-501/-Users-katierobinson-Desktop-Lineage-Health/dfec78bb-da0f-4cc1-89f2-ee41b33963c3/scratchpad/judge/shots"))
            return
        }
        if let iv = ProcessInfo.processInfo.environment["INGEST"] {
            let name = CommandLine.arguments.dropFirst().first ?? "new"
            try await Ingest.run(URL(fileURLWithPath: iv),
                to: URL(fileURLWithPath: "/private/tmp/claude-501/-Users-katierobinson-Desktop-Lineage-Health/dfec78bb-da0f-4cc1-89f2-ee41b33963c3/scratchpad/judge/\(name).json"))
            return
        }
        if let sn = ProcessInfo.processInfo.environment["STEPSHOT"] {
            try await StepShot.run(sn, out: URL(fileURLWithPath: "/private/tmp/claude-501/-Users-katierobinson-Desktop-Lineage-Health/dfec78bb-da0f-4cc1-89f2-ee41b33963c3/scratchpad/judge/shots"))
            return
        }
        if let pn = ProcessInfo.processInfo.environment["PAIRS"] { Pairs.run(pn); return }
        if ProcessInfo.processInfo.environment["STRIP2"] != nil {
            let out = URL(fileURLWithPath: "/private/tmp/claude-501/-Users-katierobinson-Desktop-Lineage-Health/dfec78bb-da0f-4cc1-89f2-ee41b33963c3/scratchpad/judge/shots")
            for n in CommandLine.arguments.dropFirst() { try await Strip.run(n, out: out) }
            return
        }
        if let rf = ProcessInfo.processInfo.environment["READFRAME"] {
            let parts = rf.split(separator: ":")
            let times = parts[1].split(separator: ",").compactMap { Double($0) }
            try await ReadFrame.run(
                URL(fileURLWithPath: "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/" + String(parts[0])),
                at: times, tag: "rc",
                out: URL(fileURLWithPath: "/private/tmp/claude-501/-Users-katierobinson-Desktop-Lineage-Health/dfec78bb-da0f-4cc1-89f2-ee41b33963c3/scratchpad/judge/shots"))
            return
        }
        if ProcessInfo.processInfo.environment["EVID"] != nil {
            Evid.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["TRIM"] != nil {
            Trim.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["LADDER"] != nil { Ladder.run(); return }
        if ProcessInfo.processInfo.environment["WORST"] != nil { Worst.run(); return }
        if ProcessInfo.processInfo.environment["RCQ"] != nil { RCQ.run(); return }
        if ProcessInfo.processInfo.environment["HIPS"] != nil {
            Hips.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if let dn = ProcessInfo.processInfo.environment["DEAD"] { Dead.run(dn); return }
        if ProcessInfo.processInfo.environment["FLARE2"] != nil {
            Flare2.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["INJECT"] != nil { Inject.run(); return }
        if ProcessInfo.processInfo.environment["SHAPE"] != nil { Shape.run(); return }
        if ProcessInfo.processInfo.environment["CANDS"] != nil {
            Cands.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if let spec = ProcessInfo.processInfo.environment["WINDOWFILM"] {
            let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/shots")
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            do { try await WindowFilm.run(spec, out: out) }
            catch { print("  failed: \(error)") }
            return
        }
        if let wc = ProcessInfo.processInfo.environment["WINCHECK"] {
            let p = wc.split(separator: ":").map(String.init)
            var spans: [(Double, Double)] = []
            var k = 1
            while k + 1 < p.count { spans.append((Double(p[k]) ?? 0, Double(p[k+1]) ?? 0)); k += 2 }
            WinCheck.run(p[0], spans); return
        }
        if let ff = ProcessInfo.processInfo.environment["FOOTFILM"] {
            let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/shots")
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            do { try await FootFilm.run(ff, out: out) } catch { print("  failed: \(error)") }
            return
        }
        if ProcessInfo.processInfo.environment["CLIMBFILM"] != nil {
            let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/shots")
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            do { try await ClimbFilm.run(Array(CommandLine.arguments.dropFirst()), out: out) }
            catch { print("  failed: \(error)") }
            return
        }
        if ProcessInfo.processInfo.environment["MOVEBAR"] != nil {
            MoveBar.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["DENSITY"] != nil {
            Density.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if let pw = ProcessInfo.processInfo.environment["POSEWIN"] {
            PoseWin.run(pw); return
        }
        if ProcessInfo.processInfo.environment["STEPNUM"] != nil {
            StepNum.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["CONF"] != nil {
            Conf.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["PAUSEWIN"] != nil {
            PauseWin.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["SEEN"] != nil {
            Seen.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["WANDER"] != nil {
            Wander.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["MOVES"] != nil {
            Moves.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["MOVEFILM"] != nil {
            let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/shots")
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            do { try await MoveFilm.run(Array(CommandLine.arguments.dropFirst()), out: out) }
            catch { print("  failed: \(error)") }
            return
        }
        if let c = ProcessInfo.processInfo.environment["COMPARE"] {
            let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/shots")
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            do { try await Compare.run(c, out: out) } catch { print("  failed: \(error)") }
            return
        }
        if let bl = ProcessInfo.processInfo.environment["BLUR"] {
            let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/shots")
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            do { try await Blur.run(bl, out: out) } catch { print("  failed: \(error)") }
            return
        }
        if let hl = ProcessInfo.processInfo.environment["HANDLOOK"] {
            let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/shots")
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            let p = hl.split(separator: ":").map(String.init)
            let ts = p[1].split(separator: ",").compactMap { Double($0) }
            do { try await HandLook.run(p[0], times: ts, out: out) }
            catch { print("  failed: \(error)") }
            return
        }
        if let hv = ProcessInfo.processInfo.environment["HOLDVIEW"] {
            let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/shots")
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            do { try await HoldView.run(hv, out: out) } catch { print("  failed: \(error)") }
            return
        }
        if let fh = ProcessInfo.processInfo.environment["FOOTHOLDS"] {
            let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/shots")
            do { try await FootHolds.run(fh, out: out) } catch { print("  failed: \(error)") }
            return
        }
        if ProcessInfo.processInfo.environment["READOUTS"] != nil {
            Readouts.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["SHARED"] != nil {
            Shared.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["OVERLAP"] != nil {
            Overlap.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["BARS"] != nil {
            Bars.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["LANDED"] != nil {
            Landed.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if let an = ProcessInfo.processInfo.environment["ANCHORED"] {
            Anchored.run(an); return
        }
        if let ws = ProcessInfo.processInfo.environment["WRISTSPEED"] {
            WristSpeed.run(ws); return
        }
        if ProcessInfo.processInfo.environment["DYNO2"] != nil {
            Dyno2.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["DYNO"] != nil {
            Dyno.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["TRIPGRADE"] != nil {
            TripGrade.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if let sb = ProcessInfo.processInfo.environment["STILLBUG"] {
            StillBug.run(sb); return
        }
        if ProcessInfo.processInfo.environment["REACHCOUNT"] != nil {
            ReachCount.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if let ar = ProcessInfo.processInfo.environment["ARRIVE"] {
            Arrive.run(ar); return
        }
        if ProcessInfo.processInfo.environment["TOPS"] != nil {
            Tops.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if let tl = ProcessInfo.processInfo.environment["TAIL"] {
            Tail.run(tl); return
        }
        if let ct = ProcessInfo.processInfo.environment["TRAVELS"] {
            Contact.travels(ct); return
        }
        if let cg = ProcessInfo.processInfo.environment["GAPS"] {
            Contact.gaps(cg); return
        }
        if let cr = ProcessInfo.processInfo.environment["RISES"] {
            Contact.rises(cr); return
        }
        if let c = ProcessInfo.processInfo.environment["CONTACT"] {
            Contact.run(c); return
        }
        if ProcessInfo.processInfo.environment["OTHERHAND"] != nil {
            OtherHand.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if let bh = ProcessInfo.processInfo.environment["BOTHHANDS"] {
            BothHands.run(bh); return
        }
        if ProcessInfo.processInfo.environment["LOCKMOVE"] != nil {
            LockMove.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["LOCKWIN"] != nil {
            LockWin.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["FLARESPAN2"] != nil {
            FlareSpan2.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["FLARESPAN"] != nil {
            FlareSpan.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["WEIGHTS"] != nil {
            Weights.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["CEILINGS"] != nil {
            Ceilings.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["RELIFT"] != nil {
            Relift.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["SILENT"] != nil {
            Silent.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["HIPSPEAK"] != nil {
            HipSpeak.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["SNAPSHOT"] != nil {
            Snapshot.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["THROWSUP"] != nil {
            ThrowsUp.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["CUTSHIFT"] != nil {
            CutShift.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["WHOGRADES"] != nil {
            WhoGrades.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["WHICHBAR"] != nil {
            WhichBar.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["FLAREPEAK"] != nil {
            FlarePeak.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["POSTURE"] != nil {
            Posture.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["GAPREST"] != nil {
            GapRest.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["RESID"] != nil {
            Residual.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["BONES"] != nil {
            BoneLength.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["SPANGAP"] != nil {
            SpanGap.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if let fs = ProcessInfo.processInfo.environment["FIGSHOT"] {
            FigureShot.run(fs); return
        }
        if let wo = ProcessInfo.processInfo.environment["WALLOUT"] {
            WallOutline.run(wo); return
        }
        if ProcessInfo.processInfo.environment["LADDER2"] != nil {
            LadderRate.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["ARMFIX"] != nil {
            ArmFix.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["BOTHARMS"] != nil {
            BothArms.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["SQUARED"] != nil {
            Squared.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["ELBOWWIN"] != nil {
            ElbowWin.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["ELBOWN"] != nil {
            ElbowN.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["COMNIL"] != nil {
            ComNil.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["HIPWHY"] != nil {
            HipWhy.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["HIPCHECK"] != nil {
            HipCheck.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["BODYSIZE"] != nil {
            BodySize.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["WING2B"] != nil {
            TwoWing.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["ELBOWSHARE"] != nil {
            ElbowShare.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["WHICHFRAMES"] != nil {
            WhichFrames.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["STILLCMP"] != nil {
            StillCmp.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["WHOIS"] != nil { WhoIs.run(); return }
        if ProcessInfo.processInfo.environment["LAP"] != nil { Lap.run(); return }
        if ProcessInfo.processInfo.environment["FOOTBAR"] != nil {
            FootBar.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["HOPS"] != nil {
            Hops.run(Array(CommandLine.arguments.dropFirst()))
            Hops.counted(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["SCOPE"] != nil {
            Scope.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["STEPFILM"] != nil {
            let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/shots")
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            do { try await StepFilm.run(Array(CommandLine.arguments.dropFirst()), out: out) }
            catch { print("  failed: \(error)") }
            return
        }
        if ProcessInfo.processInfo.environment["TRIPBAR"] != nil {
            TripBar.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["TRIPREPORT"] != nil {
            TripReport.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["TRIPFILM"] != nil {
            let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/shots")
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            do { try await TripFilm.run(Array(CommandLine.arguments.dropFirst()), out: out) }
            catch { print("  failed: \(error)") }
            return
        }
        if ProcessInfo.processInfo.environment["TRIPS2"] != nil {
            Trips2.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["LOCK"] != nil {
            Lock.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["WING"] != nil {
            Wing.run(Array(CommandLine.arguments.dropFirst()), top: 3); return
        }
        if ProcessInfo.processInfo.environment["MERGE"] != nil {
            Merge.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if let sw = ProcessInfo.processInfo.environment["SWEEP"] { Sweep.run(sw); return }
        if ProcessInfo.processInfo.environment["PLANT"] != nil {
            Plant.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["FLARE"] != nil {
            Flare.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["TECH"] != nil {
            Tech.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["LEANSPREAD"] != nil {
            LeanSpread.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["REACH"] != nil {
            Reach.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["LADDERPLAN"] != nil {
            LadderPlan.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["ARMMIN"] != nil {
            ArmMin.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["GRIPPLAN"] != nil {
            GripPlan.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["KINDS"] != nil {
            HoldKinds.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["HOLDSCORE"] != nil {
            HoldScore.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["HOLDSHEET"] != nil {
            HoldSheet.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["SCANSHOT"] != nil {
            ScanShot.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["REFIT"] != nil {
            Refit.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["PINCHSCORE"] != nil {
            PinchScore.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["PINCH"] != nil {
            Pinch.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["STARTFINISH"] != nil {
            StartFinish.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["OUTLINESHOT"] != nil {
            OutlineShot.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["TAPSCAN"] != nil {
            TapScan.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["HOLDSHOT"] != nil {
            HoldLabelShot.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["VOLSCORE"] != nil {
            VolumeScore.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["VOLUMES"] != nil {
            Volumes.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["CHALKON"] != nil {
            ChalkOn.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["LIMBS"] != nil {
            Limbs.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["RATE"] != nil {
            Rate.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["SCALE"] != nil {
            Scale.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if ProcessInfo.processInfo.environment["STILL"] != nil {
            Still.run(Array(CommandLine.arguments.dropFirst())); return
        }
        if let wd = ProcessInfo.processInfo.environment["WORDS"] {
            let p = wd.split(separator: ":")
            try Silhouette.words(wall: String(p[0]), pick: Int(p[1]) ?? 0); return
        }
        if let fig = ProcessInfo.processInfo.environment["FIGURE"] {
            let p = fig.split(separator: ":")
            try Silhouette.run(wall: String(p[0]), pick: Int(p[1]) ?? 0)
            return
        }
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        for name in CommandLine.arguments.dropFirst() {
            let data = try Data(contentsOf: URL(fileURLWithPath: dir + name + ".json"))
            var frames = try JSONDecoder().decode([PoseFrame].self, from: data)
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            let m = MetricsEngine.compute(frames: frames)
            print("\n=== \(name)  frames=\(frames.count)  \(String(format: "%.1f", m.duration))s  trustworthy=\(m.isTrustworthy)")
            print(String(format: "    entropy=%.2f logJerk=%.2f pathRatio=%.2f staticElbow=%.0f pauses=%d/%.1fs footAdj=%d",
                         m.entropy, m.logJerk, m.pathRatio, m.staticElbowAngle, m.pauseCount, m.pauseTotal, m.footAdjustments))
            if ProcessInfo.processInfo.environment["PROBE"] != nil {
                let parts = (ProcessInfo.processInfo.environment["PROBE"] ?? "0-99").split(separator: "-")
                Probe.run(frames, from: Double(parts[0]) ?? 0, to: Double(parts[1]) ?? 99)
            }
            // The same frames compute() uses: the ascent, tracked only.
            let tracked = MetricsEngine.ascent(frames).filter { $0.meanConfidence > 0 && $0.com != nil }
            let adj = MetricsEngine.footAdjustmentTimes(frames: tracked)
            print(String(format: "    ascent %.2f-%.2fs of %.2fs clip, %d of %d frames",
                         tracked.first?.time ?? 0, tracked.last?.time ?? 0,
                         frames.last?.time ?? 0, tracked.count, frames.count))
            print("    foot adjustments at: " + adj.map { String(format: "%.2f", $0) }.joined(separator: ", "))
            for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
                let one = MetricsEngine.footAdjustmentTimes(frames: tracked.map { f in
                    var g = f
                    g.joints = f.joints.filter { $0.key != (ankle == .leftAnkle ? .rightAnkle : .leftAnkle) }
                    return g
                })
                print("      \(ankle): " + one.map { String(format: "%.2f", $0) }.joined(separator: ", "))
            }
            Feet.audit(tracked)
            Rigid.report(name, frames)
            for (g, sh) in [(1.15, 0.45), (1.10, 0.50)] {
                let r = Rigid.staticElbow(frames, grow: g, shrink: sh)
                print(String(format: "   rigid(grow %.2f shrink %.2f): staticElbow %.0f  (kept %d, dropped %d)",
                             g, sh, r.angle, r.kept, r.dropped))
            }
            let shown = FindingEngine.findings(from: m, frames: MetricsEngine.ascent(frames))
            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: name, metrics: m, findings: shown, frames: frames)
            if let eff = EfficiencyEngine.read(climb) {
                print(String(format: "    EFFICIENCY: %@  cost %.3f", eff.grade.label, eff.cost))
                for c in eff.components {
                    print(String(format: "      %-14@ cost %.2f x weight %.2f = %.3f   (%@)",
                                 c.name, c.cost, c.weight, c.contribution, c.detail))
                }
            } else { print("    EFFICIENCY: not read") }
            // The app passes the ascent, not the whole clip. Passing everything
            // here pointed findings at the climber standing on the mat.
            let findings = FindingEngine.findings(from: m, frames: MetricsEngine.ascent(frames))
            if findings.isEmpty { print("    (no findings)") }
            let out = URL(fileURLWithPath: "/private/tmp/claude-501/-Users-katierobinson-Desktop-Lineage-Health/dfec78bb-da0f-4cc1-89f2-ee41b33963c3/scratchpad/judge/shots")
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            var shots: [(Double, String)] = []
            if let strip = ProcessInfo.processInfo.environment["STRIP"] {
                let p = strip.split(separator: "-").compactMap { Double($0) }
                var t = p[0]
                while t <= p[1] { shots.append((t, String(format: "strip%05.2f", t))); t += p.count > 2 ? p[2] : 0.2 }
            } else {
                for (i, f) in findings.enumerated() { shots.append((f.lookAt, "\(i)-\(f.kind.rawValue)")) }
            }
            let video = URL(fileURLWithPath: "/Users/katierobinson/Downloads/IMG_" + name.replacingOccurrences(of: "katie", with: "") + ".mov")
            if FileManager.default.fileExists(atPath: video.path), !shots.isEmpty {
                try await Frames.draw(video: video, frames: frames, at: shots, to: out, tag: name)
            }
            for f in findings {
                print(String(format: "  [%@] %@  @%@–%.1fs  look %.2fs",
                             "\(f.severity)".uppercased(), f.kind.title, f.timecode, f.end, f.lookAt))
                print("      \(f.message)")
            }
        }
    }
}
