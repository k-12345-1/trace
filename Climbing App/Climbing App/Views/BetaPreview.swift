import SwiftUI
import UIKit
import SceneKit
import simd

/// Original, procedural anatomy-inspired model. A photo supplies projected
/// contacts only; the third coordinate is illustrative, not measured depth.
struct BetaPreview: View {
    let sequence: BetaEngine.Sequence
    let line: LineEngine.Line
    let colorHex: String
    @State private var progress = 0.0
    @State private var playing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Beta preview")
            if let pose = sequence.pose(at: progress),
               let plan = sequence.plan, sequence.stances.count == plan.states.count {
                BetaFigureScene(pose: pose, span: sequence.span, shape: sequence.shape,
                                holds: line.holds, color: UIColor(Color(hexString: colorHex)))
                    .frame(height: 310)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .accessibilityLabel("Illustrative climber on the scanned route. Drag to orbit.")
                HStack {
                    Button { playing.toggle() } label: {
                        Image(systemName: playing ? "pause.fill" : "play.fill")
                            .frame(width: 32, height: 32)
                    }
                    .accessibilityLabel(playing ? "Pause beta" : "Play beta")
                    Slider(value: $progress, in: 0...1, onEditingChanged: { if $0 { playing = false } })
                        .accessibilityLabel("Beta progress")
                    Button {
                        playing = false
                        let steps = Double(max(1, sequence.stances.count - 1))
                        progress = min(1, (floor(progress * steps + 0.000001) + 1) / steps)
                    } label: { Image(systemName: "forward.end.fill").frame(width: 32, height: 32) }
                    .accessibilityLabel("Next stance")
                }
                let i = min(plan.steps.count, Int((progress * Double(plan.steps.count)).rounded(.up)))
                let instructions = BetaEngine.describe(plan, line: line)
                if instructions.indices.contains(i) {
                    Text(instructions[i]).font(Theme.body(14))
                }
                if !plan.reachedFinish {
                    Text("Partial beta — no verified path to the finish was found.")
                        .font(Theme.ui(13, .semibold)).foregroundStyle(Theme.ink)
                }
                Text(MovementAdvice.feetFirst).font(Theme.body(13)).foregroundStyle(Theme.ink2)
                Text("Illustrated estimate from a single photo. Grip depth, wall angle and loading are not measured. Confirm the sequence on the wall.")
                    .font(Theme.ui(12)).foregroundStyle(Theme.ink3)
            } else {
                Text("No consistent contact sequence found. Check the holds and start/finish markers.")
                    .font(Theme.body(14)).foregroundStyle(Theme.ink2)
            }
        }
        .task(id: playing) {
            guard playing else { return }
            if progress >= 1 { progress = 0 }
            let duration = max(3.0, Double(sequence.stances.count - 1) * 1.6)
            while playing && progress < 1 && !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 50_000_000) } catch { return }
                if Task.isCancelled { return }
                guard playing else { return }
                progress = min(1, progress + 0.05 / duration)
            }
            if !Task.isCancelled { playing = false }
        }
        .padding(18).card()
    }
}

private struct BetaFigureScene: UIViewRepresentable {
    let pose: BetaEngine.Pose
    let span: Double
    let shape: BetaEngine.Shape
    let holds: [CGRect]
    let color: UIColor

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = SCNScene()
        view.backgroundColor = UIColor(white: 0.91, alpha: 1)
        view.autoenablesDefaultLighting = true
        view.allowsCameraControl = true
        view.antialiasingMode = .multisampling4X
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.usesOrthographicProjection = true
        camera.camera?.orthographicScale = 1.05
        camera.position = SCNVector3(0, 0, 2)
        view.scene?.rootNode.addChildNode(camera)
        view.pointOfView = camera
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        guard let root = view.scene?.rootNode else { return }
        root.childNode(withName: "trace-beta", recursively: false)?.removeFromParentNode()
        let world = SCNNode()
        world.name = "trace-beta"
        root.addChildNode(world)

        let bounds = holds.reduce(CGRect.null) { $0.union($1) }
        let center = bounds.isNull ? CGPoint(x: 0.5, y: 0.5) : CGPoint(x: bounds.midX, y: bounds.midY)
        let scale = 0.75 / max(0.3, Double(max(bounds.width, bounds.height)))
        let s = Float(span * scale)
        func point(_ p: CGPoint, _ depth: Float) -> SIMD3<Float> {
            SIMD3(Float((p.x - center.x) * scale), Float((center.y - p.y) * scale), depth * s)
        }
        let ink = UIColor(red: 0.15, green: 0.19, blue: 0.19, alpha: 1)
        let shirt = UIColor(red: 0.24, green: 0.37, blue: 0.40, alpha: 1)
        let trousers = UIColor(red: 0.34, green: 0.35, blue: 0.31, alpha: 1)
        let skin = UIColor(red: 0.78, green: 0.64, blue: 0.52, alpha: 1)
        func material(_ geometry: SCNGeometry, _ color: UIColor) {
            let m = SCNMaterial()
            m.diffuse.contents = color
            m.lightingModel = .lambert
            geometry.materials = [m]
        }
        func ellipsoid(_ p: SIMD3<Float>, _ x: Float, _ y: Float, _ z: Float, _ c: UIColor) {
            let g = SCNSphere(radius: 1)
            g.segmentCount = 20
            material(g, c)
            let n = SCNNode(geometry: g)
            n.simdPosition = p
            n.simdScale = SIMD3(x, y, z)
            world.addChildNode(n)
        }
        func limb(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ r0: Float, _ r1: Float, _ c: UIColor) {
            let delta = b - a
            let length = simd_length(delta)
            guard length > 0.00001 else { return }
            let g = SCNCone(topRadius: CGFloat(r1), bottomRadius: CGFloat(r0), height: CGFloat(length))
            g.radialSegmentCount = 18
            material(g, c)
            let n = SCNNode(geometry: g)
            n.simdPosition = (a + b) / 2
            n.simdOrientation = simd_quatf(from: SIMD3(0, 1, 0), to: simd_normalize(delta))
            world.addChildNode(n)
            ellipsoid(a, r0, r0, r0, c)
            ellipsoid(b, r1, r1, r1, c)
        }
        // The scanned holds are approximate 3D markers, not reconstructed geometry.
        let wall = SCNPlane(width: 1.25, height: 1.25)
        material(wall, UIColor(white: 0.83, alpha: 1))
        let plane = SCNNode(geometry: wall)
        plane.position.z = -0.008
        world.addChildNode(plane)
        for h in holds {
            let p = point(CGPoint(x: h.midX, y: h.midY), 0)
            ellipsoid(p, max(0.006, Float(h.width * scale / 2)),
                      max(0.006, Float(h.height * scale / 2)), 0.018 * s, color)
        }
        let ls = point(pose.leftShoulder, 0.12), rs = point(pose.rightShoulder, 0.12)
        let lh = point(pose.leftHip, 0.17), rh = point(pose.rightHip, 0.17)
        let shoulders = (ls + rs) / 2, pelvis = (lh + rh) / 2
        // Tapered torso and pelvis, short sleeves, elbows and lower legs.
        limb(shoulders, pelvis, s * 0.104, s * 0.072, shirt)
        limb(lh, rh, s * 0.055, s * 0.055, trousers)
        let head = point(pose.head, 0.12)
        limb(shoulders, head, s * 0.034, s * 0.031, skin)
        ellipsoid(head, s * 0.058, s * 0.074, s * 0.055, skin)
        ellipsoid(head + SIMD3(0, s * 0.028, s * 0.018), s * 0.060, s * 0.052, s * 0.055, ink)
        for (shoulder, elbow, hand) in [(ls, pose.leftElbow, pose.leftHand), (rs, pose.rightElbow, pose.rightHand)] {
            let e = point(elbow, 0.075), h = point(hand, 0.035)
            let sleeve = shoulder + (e - shoulder) * 0.32
            limb(shoulder, sleeve, s * 0.045, s * 0.036, shirt)
            limb(sleeve, e, s * 0.029, s * 0.022, skin)
            limb(e, h, s * 0.023, s * 0.015, skin)
            ellipsoid(h, s * 0.028, s * 0.034, s * 0.018, skin)
        }
        for (hip, knee, foot, planted) in [(lh, pose.leftKnee, pose.leftFoot, pose.leftFootOnHold),
                                           (rh, pose.rightKnee, pose.rightFoot, pose.rightFootOnHold)] {
            let k = point(knee, 0.14), f = point(foot, planted ? 0.035 : 0.08)
            limb(hip, k, s * 0.054, s * 0.034, trousers)
            limb(k, f, s * 0.035, s * 0.020, trousers)
            ellipsoid(f, s * 0.041, s * 0.021, s * 0.040, ink)
        }
    }
}
