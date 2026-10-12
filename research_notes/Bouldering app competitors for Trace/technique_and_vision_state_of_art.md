# Automated climbing technique analysis and climbing coaching content: state of the art

Scope note on epistemics: findings below are tagged **[measured]** when they come from a peer-reviewed or formally published study with reported numbers, and **[coaching opinion]** when they are a coach's or gym's teaching claim with no measurement behind it. Several of the most-taught technique concepts (straight arms, quiet feet, over-gripping) have, as far as this search found, **no published quantitative validation at all** — that gap is called out explicitly.

---

## Q1. What named technique faults and concepts do climbing coaches actually teach, and what observable video signal indicates each?

### Takeaway
The coaching vocabulary is well-established and fairly consistent across sources (straight arms, hips to wall, flagging, back-step/drop knee, quiet feet, direction of pull), but almost all of it is transmitted as **[coaching opinion]** rather than measured result. The single most useful bridge to a pose-estimation app is Beltrán et al. (Sensors 2023), which is the only source found that converts six named coaching faults into explicit joint-geometry thresholds and then measures detection precision/recall.

### Cited Findings — the operationalised faults (the one measured source)

Beltrán et al., "Climbing Technique Evaluation by Means of Skeleton Video Stream Analysis", *Sensors* 23(19):8216, 2023 — iPad Pro 4th gen, **Apple Vision 2D skeleton at 60 FPS** plus **LiDAR depth** fused into the 2D joints via kd-tree averaging. Six errors, each defined geometrically, each with measured precision/recall at an optimal IoU operating point **[measured]**:

| Named coaching fault | Phase | Geometric definition from joints | IoU | Precision | Recall |
|---|---|---|---|---|---|
| **Decoupling** (arm should be straight before moving) | preparation | flagged when elbow angle AND shoulder angle are both < 150° | 0.80 | 0.80 | 0.75 |
| **Reaching hand supports** (don't dwell in the reach) | reaching | flagged when the reach takes longer than 1 second | 0.45 | 0.70 | 0.75 |
| **Weight shift** (get hips over the supporting foot) | reaching | flagged when the knee fails to move vertically in front of the supporting foot — knee-to-ankle distance < 20 cm in the central reaching frames | 0.40 | 0.73 | 0.75 |
| **Both feet set** (both feet in contact during stand-up) | reaching | flagged when either foot moves or loses wall contact (z-position > 0) | 0.85 | 0.84 | 0.85 |
| **Hip close to wall** | reaching | hip-to-wall distance compared against a reference climber, aligned by **Dynamic Time Warping**; flagged when the difference exceeds 5 cm | 0.90 | 0.75 | 0.85 |
| **Shoulder relaxing** (extend onto the new hold, don't stay locked off) | stabilisation | flagged when elbow/shoulder angles remain below 150° | 0.75 | 0.70 | 0.85 |

— [Sensors 23(19):8216](https://www.mdpi.com/1424-8220/23/19/8216) / [PMC10574944](https://pmc.ncbi.nlm.nih.gov/articles/PMC10574944/)

Authors' own summary of overall quality: optimal points for precision and recall above **0.7 and 0.75** respectively, and "while the number of false positives is still in an acceptable range, the number of detected errors is sufficient to provide climbing novices with adequate suggestions for improvement" — [Sensors 23(19):8216](https://pubmed.ncbi.nlm.nih.gov/37837046/)

**The 150° elbow/shoulder threshold is the single most reusable number in this literature** — it is the published operationalisation of "straight arms".

### Cited Findings — the coaching vocabulary (opinion, not measured)

- **Straight arms**: "Straight arms allow your skeleton to take most of the weight, not your muscles"; keeping arms straight when resting or assessing the next move lets bone rather than muscle take the strain, reducing upper-body fatigue **[coaching opinion]** — [Climber.co.uk, Top 10 Technique Tips for Indoor Climbing](https://www.climber.co.uk/indoor/indoor-climbing/top-1-technique-tips-for-indoor-climbing/)
- **Straight arms, Hooper's Beta framing**: "Straight arms are your friend — hanging on your bones instead of constantly pulling with your biceps saves energy"; straight arms also "give you the ability to create proper angles and fluidly move between positions instead of getting bound up" **[coaching opinion]** — [Hooper's Beta](https://www.hoopersbeta.com/library/climbing-technique-off-foot)
- **Over-gripping**: framed as an instinctive response to insecurity — "gripping feels like control... however, your forearms are small muscles that fatigue quickly" **[coaching opinion]** — [Hooper's Beta](https://www.hoopersbeta.com/library/climbing-technique-off-foot). No measured video signal for over-gripping was found in any source (see Gaps).
- **Hips to wall / squared hips as a fault**: "Beginners often keep hips squared to the wall, which pushes your weight away from the wall and stresses your muscles"; one hip pushed to the wall "helps keep your weight over your feet and lets you lean back with straight arms" **[coaching opinion]** — [Climber.co.uk](https://www.climber.co.uk/indoor/indoor-climbing/top-1-technique-tips-for-indoor-climbing/)
- **Flagging**: defined as "counter balancing by using a limb to shift your weight, with the goal to keep from swinging away from the rock"; the named failure mode is sagging away from the wall, which shifts load from legs/core to arms **[coaching opinion]** — [Philadelphia Rock Gym](https://philarockgym.com/climbing-techniques-what-is-flagging/)
- **Drop knee**: "a more extreme back step that works best when you have a foothold near hip level"; like a back step it "gets your hip close to the wall" **[coaching opinion]** — [REI Expert Advice, Rock Climbing Techniques](https://www.rei.com/learn/expert-advice/climbing-techniques.html)
- **Fault taxonomy by level** (community/coach consensus thread): *beginner-to-intermediate* = arms bent and hips parallel on steep walls; *intermediate-to-advanced* = double foot-swaps in order to use the outside edge instead of flagging, and counterbalancing foot not positioned correctly **[coaching opinion]** — [UKClimbing forum, "What is 'good technique' for vertical walls?"](https://www.ukclimbing.com/forums/walls+training/what_is_'good_technique'_for_vertical_walls-512786)
- **Quiet feet** as a cue: "if your foot lands softly and intentionally, you're probably using it well. Feet aren't just there to keep you from falling — they're active tools" **[coaching opinion]** — [Climbing Collective, Beginner Climbing Mistakes](https://climbingcollective.co/blog/beginner-mistakes-we-all-make-in-climbing)
- **Direction of pull** as the organising concept: Lattice Training argues that understanding "direction of pull" makes "laybacking, heel hooking, rock-overs, relaxed arms, and even grip positions... more intuitive", and that understanding four core movement concepts unlocks 100+ named techniques **[coaching opinion]** — [Lattice Training](https://latticetraining.com/blog/learn-100-climbing-techniques-with-just-4-movement-concepts/)
- **Lattice is explicitly against drill-style technique correction**: they hold that "repetitive practice and common technique drills are inefficient for mastering climbing skills" and instead advocate a Constraint-Led Approach embracing movement variability to build adaptability **[coaching opinion]** — [Lattice Training, Constraint-Led Approach](https://latticetraining.com/blog/improve-your-climbing-technique-with-the-constraint-led-approach-cla/). This is a direct strategic warning for a fault-flagging app: a leading coaching body believes prescriptive single-correct-form feedback is the wrong pedagogy for climbing.
- **Foot swaps** named as a specific under-recognised limiter: Dave MacLeod holds that "many climbers are unaware how much their ability to swap feet efficiently holds them back", and that poor technique makes climbers "search for alternatives that make climbs harder" **[coaching opinion]** — [davemacleod.com technique blog](https://www.davemacleod.com/blog/tag/climbing+technique)

### Inferences
- Four coaching concepts map cleanly onto 2D joint geometry with no depth needed: **straight arms** (elbow + shoulder angle vs 150°), **excessive dwell / readjusting** (time-in-reach, >1 s), **both feet set** (foot keypoint motion during a stand-up), and **hip-over-foot weight shift** (knee-ankle horizontal offset). These are the lowest-risk v1 feedback set.
- Two more concepts need depth or a per-climber reference and are therefore the weak link: **hips to wall** required LiDAR depth plus a reference climber and DTW alignment, and the paper itself reports that hip-distance thresholds are inconsistent across climbers of different body proportions.
- **Flagging, drop knee, heel hooks, deadpoints, body tension, over-gripping, climbing with the eyes and rest positions have no published detectors or validated video signals.** They are taught universally and measured nowhere.

### Gaps
- No measured definition or detector exists for over-gripping from video. Grip force is the actual variable and it is invisible to a camera; a proxy (e.g. forearm/hand dwell time, finger keypoints) is unvalidated.
- "Climbing with the eyes" (gaze/route-reading) is only measurable with eye-tracking hardware, not a phone (see Q2, Bielik et al. used Tobii/SMI glasses).
- The four named Lattice movement concepts are delivered in video only; the blog post does not list them in text, so only "direction of pull" could be cited.

---

## Q2. What does the academic literature on climbing biomechanics and automated climbing analysis say?

### Takeaway
Two movement-quality metrics have real quantitative backing: **normalised jerk of the hip** (smoothness) and **geometric entropy of the hip trajectory** (path economy). Both go down with practice and with skill, and both are computable from a single hip-region landmark, which makes them the most defensible phone-video metrics available. Hold-usage and route-grading work is active but fragmented, with accuracies that drop sharply once you demand temporal precision.

### Cited Findings — jerk / smoothness **[measured]**

Seifert, Orth, Davids et al., "Climbing skill and complexity of climbing wall design: assessment of jerk as a novel indicator of performance fluency" — 8 sport-science students, mean age 21.4 ± 2.4 yr, climbing experience 4.1 ± 2.1 yr, ability 6a F-RSD (intermediate); four sessions separated by two rest days; two 10 m top-rope routes both graded 5c, each with 20 hand holds in identical wall positions, differing **only** in hold orientation (horizontal edges only vs. horizontal + vertical edges). Hip IMU; normalised jerk computed for hip trajectory and hip orientation in an Earth/global frame — [Sheffield Hallam repository PDF](http://shura.shu.ac.uk/8793/10/Davids-ClimbingSkillComplexity(AM).pdf)

- **Route complexity raised jerk** ~5×: normalised jerk of hip trajectory 41.08×10⁶ ± 2.18×10⁶ on the double-edge route vs 8.17×10⁶ ± 0.46×10⁶ on the horizontal-edge route (F₁,₇ = 6.14, P = .03, η²p = 0.463). Hip-orientation jerk likewise 7767 ± 434 vs 1555 ± 96 (F₁,₇ = 6.22, P = .028, η²p = 0.442).
- **Practice cut jerk ~17×** across four sessions: session 1 = 68.65×10⁶ ± 3.78×10⁶, session 2 = 21.23×10⁶ ± 1.33×10⁶, session 3 = 4.61×10⁶ ± 0.14×10⁶, session 4 = 4.02×10⁶ ± 0.13×10⁶ (F₁.₀₅,₇.₃₄₈ = 5.18, P = .034, η²p = 0.428). Helmert contrasts: session 1 differs from all others (P = .038), and session 2 from the last two (P = .041). Same pattern for hip-orientation jerk: 13147 ± 575 → 4147 ± 244 → 726 ± 19 → 626 ± 18 (P = .027).
- **Hip-trajectory jerk and hip-orientation jerk are near-redundant**: r = .99, P < .001 — "both measures provide a similar measure of smoothness, the only difference being the scale".
- Theoretical grounding: the jerk coefficient is the third time derivative of position and "a valid indicator of the smoothness of trajectory during multijoint limb motion"; smoothness may be modelled by minimising mean-square jerk, which reduces energy cost. Jerk is minimised when position is a fifth-degree polynomial in time.
- Methodological limit stated in the paper itself: the only height information available was total ascent height, so **jerk could be computed for the whole ascent but not for a local displacement path**.

### Cited Findings — geometric entropy **[measured, via secondary summaries]**

- Geometric entropy is computed from the distance path covered by the hips and the perimeter of the convex hull around that path; lower entropy is associated with lower energy expenditure and greater fluency; higher entropy = more irregular trajectory — [Frontiers in Psychology 9:949](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2018.00949/full)
- Advanced climbers show a more straightforward trajectory and thus lower geometric index of entropy than beginners; highly skilled subgroups showed overall less entropy than average-skilled subgroups, and entropy significantly reduced with practice — [Environmental Design Shapes Perceptual-motor Exploration, Learning, and Transfer in Climbing, PMC4658451](https://pmc.ncbi.nlm.nih.gov/articles/PMC4658451/)
- Entropy decreases as learning progresses, and the **shape of the entropy curve is itself a function of the climber's expertise level** — [Dynamics of Experience in a Learning Protocol: A Case Study in Climbing, PMC7044343](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7044343/)
- Lead vs top-rope is a known confound on entropy — there is a dedicated study on the difference — [Geometric Entropy for Lead vs Top-Rope Rock Climbing](https://pdfs.semanticscholar.org/051e/27b4fa42cebedf0a35993fcc6857ce8e1b7c.pdf)

*Caveat: the specific numeric entropy values and significance levels for these entropy studies were obtained from search-result summaries rather than from the primary PDFs, which were not retrievable. Treat the directions as reliable and the exact magnitudes as unverified.*

### Cited Findings — hold usage detection from pose **[measured]**

Ebner et al. (approx.), "The Way Up: A Dataset for Hold Usage Detection in Sport Climbing", arXiv:2505.12854 — 22 annotated climbing videos, 10 athletes, 2 routes, 1546.52 s total (mean 70.30 s per climb), **940 annotated hold usages**; annotation by an experienced competition-background climbing coach; videos downsampled to 25 FPS and 720×1280 (4K/50 FPS originals also released). A hold counts as used only on intentional contact; incidental brushing excluded. Detection rule: joint-to-hold bounding-box overlap must persist ≥ 0.5 s (12.5 frames) — [arXiv:2505.12854](https://arxiv.org/pdf/2505.12854)

Overall hold-usage accuracy at tIoU > 0.0 (i.e. "did it count the hold at all"):
- **ViTPose L: 86.6% accuracy, 94.6% sensitivity, 91.1% precision** (slowest: 0.25 s/frame, 4.11 FPS)
- **MediaPipe heavy: 83.5% accuracy, 92.6% sensitivity, 89.5% precision** (fastest: 0.12 s/frame, 8.19 FPS)
- **YOLOv8-pose X: 75.3% accuracy, 95.3% sensitivity, 78.2% precision** (0.15 s/frame, 7.06 FPS)

At the stricter **tIoU > 0.5** (i.e. "did it get *when* the hold was used"), accuracy collapses: ViTPose 69.3%, YOLOv8-pose 62.8%. Mean tIoU was 0.70 (ViTPose), 0.71 (MediaPipe), 0.73 (YOLOv8-pose). The authors state plainly that "accurately predicting the exact time intervals of hold usage remains challenging".

Feet are easier than hands: foothold accuracy > 90% for MediaPipe and ViTPose vs handhold accuracy 76.6% (MediaPipe) and 80.1% (ViTPose). Hand occlusion rate was 50% of frames vs 2% for feet.

### Cited Findings — other automated-analysis systems **[measured]**

- **UCSD "Rock Climbing Coach"** (Ekaireb et al.): single-phone-camera bouldering post-climb report; MediaPipe Pose (33 landmarks) + YOLO hold detection + HSV colour-range analysis + wall segmentation via largest-contour convex hull. Hold detection **mAP 96.3%**; route-colour classification **99.3%** accuracy; per-video metric accuracy 70–95% across the 16 test videos; overall report **RMSPE 0.266**. Dataset: 30 videos from Mesa Rim (14 dev / 16 test) + 10 UCSD + 6 YouTube — [UCSD/Kastner lab PDF](https://kastner.ucsd.edu/ryan/wp-content/uploads/sites/5/2022/06/admin/rock-climbing-coach.pdf)
- **Bielik et al., "Towards Automatic Object Detection and Activity Recognition in Indoor Climbing"**: YOLOv5s, two classes (holds, grasps), 320 manually annotated frames, 80/20 split, 285 epochs, best at epoch 88. **mAP@0.5 = 0.8131, mAP@0.5–0.95 = 0.473, precision 0.851, recall 0.721.** Grasping duration correlated with visual attention: total fixation duration r = 0.807, fixation count r = 0.864, fixation rate r = −0.402, saccade rate r = −0.344. Only 4 expert climbers (mean 29.25 yr, 8.37 yr experience), recorded on Tobii Glasses 2 / SMI eye-tracking glasses — [PMC11479384](https://pmc.ncbi.nlm.nih.gov/articles/PMC11479384/)

### Inferences
- Jerk and entropy are the two metrics with a published skill/practice gradient, and both reduce to **one landmark (the hip) tracked over time**. That is the most occlusion-robust signal available from a phone, because the torso is the least self-occluded body region.
- The r = .99 redundancy between trajectory jerk and orientation jerk means an app gains nothing from computing both — pick trajectory jerk, which needs only the hip midpoint.
- The Seifert finding that jerk rises ~5× when only *hold orientation* changes, at identical grade and identical hold positions, means **jerk is not grade-normalisable**. Comparing a climber's jerk across different problems is close to meaningless; comparing attempts on the *same* problem is where the signal lives. This is a hard product constraint.
- Likewise, the ~17× drop across four sessions on the *same* route means jerk measures route familiarity at least as much as it measures technique. An app showing "your smoothness improved" after repeat attempts is partly measuring memorisation.

### Gaps
- No study found that correlates any pose-derived metric against **bouldering grade** achieved (as opposed to route-rated difficulty or self-reported ability). The jerk study's climbers were all ~6a.
- No published work found on detecting deadpoints, body tension, or static-vs-dynamic classification from pose. The Stanford CS231n student project on pose estimation for climbing technique could not be retrieved (PDF exceeded fetch size limit) — [cs231n 2024 paper](https://cs231n.stanford.edu/2024/papers/using-pose-estimation-to-analyze-rock-climbing-technique.pdf). Worth retrieving manually.
- Sample sizes throughout are tiny (n = 4 to n = 10). No metric here has been validated at population scale.

---

## Q3. What are the published limits of monocular 2D pose estimation for this task, and the published workarounds?

### Takeaway
Self-occlusion of the hands behind the torso is the dominant, repeatedly-measured failure mode — hands are occluded in ~50% of frames vs ~2% for feet — and pose models silently *hallucinate* occluded limbs rather than abstaining, which converts into false "hold in use" and therefore false technique feedback. Depth is unrecoverable from a single RGB camera in principle; the only published fix was adding LiDAR.

### Cited Findings **[measured]**

**Occlusion rates and effects**
- Hand occlusion appeared mostly with hands and is negligible for feet: **50% vs 2% overall**, where "occluded" means the extremity on a hold was more than 50% covered by other body parts — [arXiv:2505.12854](https://arxiv.org/pdf/2505.12854)
- "Longer occlusions of the hands behind the climber's upper body frequently lead to detection inaccuracies, whereas brief leg occlusions (e.g. one leg covering the other) appear to have minimal impact" — same source
- **MediaPipe catastrophically fails on a specific, climbing-typical pose**: it lost pose for more than 100 consecutive frames in three videos; in all three the climber was high on the wall and **the head was hidden behind the upper body because they were looking down at their feet**. Those three videos scored 63.3%, 69.8%, 72.3% — same source. This is a direct product risk: looking at your feet is correct climbing technique and it breaks the tracker.
- Route geometry changes occlusion: all three models were more accurate on the green route than the orange, and the hand-hold improvement was much larger than the foot improvement; the authors attribute this to the green route's holds being further apart, forcing dynamic movement and therefore fewer hand-behind-torso occlusions — same source
- Counter-intuitive negative result: the authors hypothesised experienced climbers (straighter arms) would track better than beginners (who pull in close to the wall). **Accuracy did not correlate with experience**; route, camera angle, and wall height mattered more — same source

**Silent hallucination of occluded joints**
- The UCSD system reports that "MediaPipe module we use for pose-estimation sometimes infers the joint position of a climber when their limb is occluded from view. This leads to our method detecting certain holds as in use when the climber is not actually [using them]". Their proposed fix: leverage MediaPipe's own per-landmark occlusion/visibility output to suppress inferred limbs — [UCSD PDF](https://kastner.ucsd.edu/ryan/wp-content/uploads/sites/5/2022/06/admin/rock-climbing-coach.pdf)
- MediaPipe Pose "infer[s] 33 3D landmarks... (visible or occluded) in the image" — i.e. occluded output is by design, not a bug — same source
- UCSD also report landmark faults where "the body of the climber overshadows the limbs", and inconsistency between hand landmarks such that hand coordinates do not fall over a hold — same source

**Foot contact detection**
- Keypoint convention is decisive. YOLOv8-pose's foot accuracy (76.8%) was far worse than MediaPipe's and ViTPose's (both > 90%) specifically because it **relies on ankle keypoints rather than toe keypoints, requiring bigger bounding boxes for foot overlap checks** — [arXiv:2505.12854](https://arxiv.org/pdf/2505.12854)
- Sensitivity exceeds precision for all three models, i.e. they rarely miss a real hold usage but systematically **over-predict usage** — same source
- The authors' stated future direction: "Models with key points at the fingertips can potentially improve our results significantly" — same source
- Visual proximity does not imply contact; the dataset authors had to manually inspect body movement to infer contact onset/release whenever the extremity was occluded at the start or end of a usage — same source

**Depth ambiguity**
- Monocular depth estimation is "severely ill-posed, and slight inaccuracies in the estimation can lead to largely different depth estimates"; 2D skeleton data is "missing visual cues such as shadows, occlusions, lighting and volume" needed for relative joint depth; a single RGB image "excludes the possibility of triangulation" — [The effect of depth data and upper limb impairment on lightweight monocular RGB human pose estimation models, J NeuroEng Rehabil 2025](https://link.springer.com/article/10.1186/s12938-025-01347-y)
- Apple's `VNDetectHumanBodyPose3DRequest` returns a **17-joint 3D skeleton in metres relative to the real-world scene, with origin at a root joint** — i.e. Apple does ship monocular 3D on-device — [Apple WWDC23, "Explore 3D body pose and person segmentation in Vision"](https://developer.apple.com/videos/play/wwdc2023/111241/)
- Published workaround, with cost: Beltrán et al. solved hip-to-wall distance by fusing the **iPad Pro LiDAR depth grid into the Apple Vision 2D skeleton via kd-tree averaging**. Their residual limitation was "incorrect joint localizations caused by the LiDAR sensor range", with an optimal working range of **4–6 metres** — [PMC10574944](https://pmc.ncbi.nlm.nih.gov/articles/PMC10574944/)
- Their hip-to-wall measure also needed a **reference climber plus DTW alignment** rather than an absolute threshold, and they report hip-distance thresholds were inconsistent across climbers of different body proportions — same source

**Hold position unknown / wall segmentation**
- Classic CV for hold detection (Canny edge + OpenCV blob detection) worked only on clean walls with same-size holds; **chalky walls made holds indistinguishable from wall even to a human**, and grayscale conversion throws away the colour that encodes the route — [UCSD PDF](https://kastner.ucsd.edu/ryan/wp-content/uploads/sites/5/2022/06/admin/rock-climbing-coach.pdf)
- Their published workarounds: HSV rather than RGB colour grouping (colours more separable in HSV); wall segmentation by taking the largest contour of an ML mask and fitting a convex hull to it, then masking the background out; and cropping the input image to the hold region before pose estimation, which the arXiv dataset authors also do "to enhance the robustness of the pose estimations" — [UCSD PDF](https://kastner.ucsd.edu/ryan/wp-content/uploads/sites/5/2022/06/admin/rock-climbing-coach.pdf); [arXiv:2505.12854](https://arxiv.org/pdf/2505.12854)
- Bouldering was deliberately chosen over roped climbing in the UCSD work because the short wall keeps the whole route in frame and **there are no ropes obstructing the view of the holds** — [UCSD PDF](https://kastner.ucsd.edu/ryan/wp-content/uploads/sites/5/2022/06/admin/rock-climbing-coach.pdf)
- Bielik et al. add two field-condition failure modes: low image quality from the sensor combined with **gym ceiling illumination** reduced detection accuracy — [PMC11479384](https://pmc.ncbi.nlm.nih.gov/articles/PMC11479384/)

**Model choice, on-device**
- MediaPipe/BlazePose predicts 33 landmarks and ships both 2D image-coordinate landmarks and 3D world landmarks in metres; MoveNet offers 17 keypoints with a Lightning/Thunder speed-accuracy dial — [PoseTracker, Best Pose Estimation Model in 2026](https://www.posetracker.com/news/best-pose-estimation-model-in-2026-the-real-time-mobile-guide)
- BlazePose Full reports 84.1% 2D mAP — same source
- General-benchmark comparisons disagree sharply with the climbing-specific result: one comparative study found **MoveNet most robust overall** (747/1100 images with 75–100% keypoints detected) and **MediaPipe Pose worst** (< 50% of keypoints matching ground truth in 698 images), though on video MediaPipe was only 1.38% behind MoveNet and best in 7 of 14 actions — [Comparative Analysis of Skeleton-Based Human Pose Estimation, Future Internet 14(12):380](https://www.mdpi.com/1999-5903/14/12/380). **This contradicts the climbing-specific finding** where MediaPipe heavy reached 83.5% hold-usage accuracy and was the fastest model; the model sizes used in the climbing work were MediaPipe heavy (29.2 MB), YOLOv8x-pose (132 MB), ViTPose L (1.14 GB) — [arXiv:2505.12854](https://arxiv.org/pdf/2505.12854). Benchmark rank order does not transfer to climbing; test on climbing footage.

### Inferences
- The occlusion asymmetry (hands 50%, feet 2%) inverts the intuitive product priority: **foot-based feedback is the technically reliable kind** — foot placement, both-feet-set, foot movement/readjustment counts, quiet feet — while any hand-based or hold-sequence feedback carries ~20% error at best and worse timing error.
- "Silently hallucinates occluded limbs, and sensitivity > precision" means the default failure mode of a naive pipeline is **confidently telling the climber about a move they didn't make**. Gating on per-landmark visibility/confidence, and abstaining rather than guessing, is the single highest-value engineering decision.
- tIoU > 0.5 accuracy of 62–69% means any feature that needs to know *when* a move happened (deadpoint detection, move timing, pause/rest detection, dwell time) is currently below a credible product threshold, whereas features that only need *whether/how many* are at 83–87%.
- Beltrán et al.'s six faults are achievable on iPhone because Apple ships both the 2D skeleton and (since iOS 17) a monocular 3D 17-joint skeleton — but their "hip close to wall" error was the one that needed LiDAR, and that is also the fault with the worst body-proportion generalisation. Expect hip-to-wall to be the hardest of the six to ship honestly.
- The MediaPipe head-behind-torso failure is a hard argument for Apple Vision or ViTPose-class models over MediaPipe for this specific sport, independent of benchmark scores.

### Gaps
- No published work found on **camera motion / handheld shake** compensation for climbing video specifically. All datasets found used a fixed tripod camera. A phone-in-a-friend's-hand input is unaddressed in the literature.
- No published quantification of how **wall angle** (slab / vertical / overhang / roof) degrades pose accuracy. The arXiv dataset is explicitly limited to "planar sport climbing walls with consistent verticality" and lists varied wall angles as future work — [arXiv:2505.12854](https://arxiv.org/pdf/2505.12854)
- No published numbers on on-device inference cost on iPhone for any of these models; the FPS figures above (4–8 FPS) are desktop/unspecified-hardware figures on 720×1280 input.

---

## Q4. What coaching feedback is genuinely actionable versus generic, and what do coaches say about video review?

### Takeaway
The motor-learning literature is consistent and directly applicable: raw video alone is weaker than video **plus** an attentional cue that tells the learner where to look, cues should be **externally** focused, and letting the learner decide *when* to see the feedback beats a coach (or an app) pushing it. That triplet is a concrete design spec, not a platitude.

### Cited Findings **[measured, from motor-learning literature]**
- Video modelling **with visual and verbal cues** produced less error and more appropriate form across acquisition and retention trial blocks than other groups; verbal information added to visual cues "enhances perceptual representation and retention of modeled activities" — [Mechanisms of attentional cueing during observational learning](https://www.researchgate.net/publication/9006778_Mechanisms_of_attentional_cueing_during_observational_learning_to_facilitate_motor_skill_acquisition)
- There is a documented benefit to instructing learners to focus **externally** when viewing a video model; externally focused training yields better performance, retention, transfer and greater movement automaticity — [NSCA, Coaching Instructions and Cues for Enhancing Sprint Performance](https://www.nsca.com/contentassets/149a04fefb5340d4914290480580b1d6/coaching-instructions-and-cues-for-enhancing-sprint-performance.pdf)
- **Self-controlled video feedback** — the learner chooses when to receive it — increases learning relative to externally controlled conditions where the coach decides. Demonstrated for tennis tactical skills and for the basketball set shot — [Self-Controlled Video Feedback Facilitates the Learning of Tactical Skills in Tennis, PMC11147453](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11147453/); [The Effects of Self-Controlled Video Feedback on the Learning of the Basketball Set Shot, PMC3438820](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC3438820/)
- Video observation's pedagogical value "might be maximized when paired with structured guidance to direct attention to critical performance elements", e.g. checklists that cue learners to key features of the movement — [The effect of video observation on the frequency, type, and accuracy of peer feedback in a long jump learning context, PMC12796952](https://pmc.ncbi.nlm.nih.gov/articles/PMC12796952)
- Cognitive-load caution: self-video modelling combined with self-feedback in youth sport raises design questions about cognitive load and attention — [PMC12979457](https://pmc.ncbi.nlm.nih.gov/articles/PMC12979457)

### Cited Findings — coaches on video review **[coaching opinion]**
- Dave MacLeod: "watching good climbers is time well spent, as good technique is infectious and the more time you see it, the more you learn and use it" — i.e. he frames video as **modelling** (watch better climbers) rather than as fault-finding on your own footage — [davemacleod.com](https://www.davemacleod.com/blog/tag/climbing+technique)
- Lattice's Constraint-Led Approach position is that technique is best changed by manipulating task constraints so the climber self-organises, not by correcting named faults — [Lattice Training](https://latticetraining.com/blog/improve-your-climbing-technique-with-the-constraint-led-approach-cla/)
- Hooper's Beta's actionable-feedback style is a specific, external, single-focus instruction: e.g. "sliding the off foot out and pushing straight into the wall enables an easy rotation — you can twist up instead of muscling it" — [Hooper's Beta](https://www.hoopersbeta.com/library/climbing-technique-off-foot)

### Inferences
- The literature supports a specific feedback shape: **one fault at a time, named in the climber's own vocabulary, anchored to a timestamped frame, phrased as an external cue about the wall or the hold rather than about the body part, and surfaced on request rather than pushed.** A multi-metric score dashboard is the opposite of what the evidence supports.
- "Generic" in this domain means: a numeric score with no frame reference, a metric with no action attached (e.g. "your smoothness was 62"), or a body-internal instruction ("engage your core"). "Actionable" means a frame, a named fault with an agreed coaching name, and an external cue ("push your left hip into the wall before you reach").
- Self-controlled timing plus one-fault-at-a-time also conveniently hides the system's accuracy limits: showing the single highest-confidence detection is both better pedagogy and better engineering than enumerating everything.

### Gaps
- No study found that tests automated/AI technique feedback against human coach feedback in climbing, or in any sport, for learning outcomes. The claim that an app's feedback helps is entirely unvalidated.
- No climbing-specific study on feedback framing was found. The motor-learning results above are from sprinting, tennis, basketball and long jump.

---

## Q5. Published systems for hold detection from photos, route-difficulty estimation from wall images, and automatic beta generation

### Takeaway
Hold detection from photographs is essentially solved for clean gym walls (mAP 81–96% depending on dataset and wall conditions). Automatic grading is not: the best route-centric results sit at ~42–47% exact-grade accuracy and ~84% within ±1 grade, and the high-scoring outliers depend on the standardised MoonBoard grid rather than real gym walls. Automatic beta generation has **no accepted evaluation metric at all**.

### Cited Findings — hold detection **[measured]**
- YOLO + HSV colour analysis + wall segmentation: hold detection **mAP 96.3%**, route-colour classification **99.3%** — [UCSD PDF](https://kastner.ucsd.edu/ryan/wp-content/uploads/sites/5/2022/06/admin/rock-climbing-coach.pdf)
- YOLOv5s on 320 annotated eye-tracker frames, classes {holds, grasps}: **mAP@0.5 = 0.8131**, mAP@0.5–0.95 = 0.473, precision 0.851, recall 0.721 — [PMC11479384](https://pmc.ncbi.nlm.nih.gov/articles/PMC11479384/)
- YOLOv8 for hold detection is the approach in the hold-usage dataset work — [arXiv:2505.12854](https://arxiv.org/pdf/2505.12854)
- Open-source precedents: **NeuralClimb** (CV hold detection + route generation, Canny edge + OpenCV blob detection, discrete colour histogram binning) — [github.com/scsukas8/NeuralClimb](https://github.com/scsukas8/NeuralClimb); **climbingcrux_model** (recognise holds and inter-hold distance from a photo, suggest routes at the user's level) — [github.com/mkurc1/climbingcrux_model](https://github.com/mkurc1/climbingcrux_model); Mask R-CNN fine-tuned for holds and YOLOv9 for holds-and-volumes are both reported in this space — [GitHub/tonylay7 bouldering_route_classification](https://github.com/tonylay7/bouldering_route_classification)

### Cited Findings — route difficulty estimation **[measured]**
From the Frontiers in Sports and Active Living review, "Addressing grading bias in rock climbing: machine and deep learning approaches" — [Frontiers 10.3389/fspor.2024.1512010](https://www.frontiersin.org/journals/sports-and-active-living/articles/10.3389/fspor.2024.1512010/full) / [PMC11881084](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11881084/). It classifies approaches as route-centric, climber-centric, or path-finding/generation:

*Route-centric*
- LSTM RNN (Duh & Chang): **46.7%** across 13 grades; **84.7%** allowing ±1 grade
- 2D CNN (Petashvili & Rodda): **42.0%** across 12 grades; **84.0%** at ±1 grade
- Probabilistic model using energy expenditure and rest quality (Ansel): **91.75%**
- Graph Convolutional Network (Tai et al.): **AUC 0.73**
- Bayesian Network on hold features incl. incut depth: **71.0%** across three difficulty grades
- VOMM classifier (Kempen): **64.38%** binary easy/hard

*Climber-centric*
- HPO multi-layer perceptron on acceleration/rotation data (Ebert): **98.04%** across 3 difficulty ratings
- Bradley-Terry Whole History Rating from ascent outcomes (Scarff): **85%** average
- Random Forest regression (Andric et al.): **9.5%** improvement over baseline for perceived difficulty

*Path finding / generation*
- Beam search (Stapel): **46.5%** classification accuracy
- Least-cost stance graph (Celik): **75%** model fit for difficulty ordering across 5 grades
- A* (Katsura et al.): 8-level hold difficulty stratification, preferred by climbers

Review's own stated limitations: most successful models depend on **MoonBoard data (198 holds on a fixed grid)**, limiting generalisation to real gyms; sequence-based methods need pre-graded route sections and so risk perpetuating existing grading bias; **"there is no standard for evaluating the quality of a generated climbing route"**, forcing reliance on subjective climber surveys; crowd-sourced grade databases carry user grading bias and climbers preferentially log successes over failures; and risk-related features (temperature, humidity, protection) are largely ignored. The review's conclusion is that route-centric NLP-style approaches over hold sequences are currently the best available, with **computer-vision feature extraction as the critical missing input** — same source.

- Independent coverage of the same work frames the general difficulty factors as "rock hold types, the number of rock holds on a route, the distance between the rock holds, and the angle of ascent" — [UNH Today](https://www.unh.edu/unhtoday/2025/01/can-machine-learning-standardize-rock-climbing-route-difficulty); [TechXplore](https://techxplore.com/news/2025-02-standardizing-climbing-route-difficulty-machine.html)
- Graph Neural Networks have been applied specifically to MoonBoard route analysis — cited within [UCSD PDF](https://kastner.ucsd.edu/ryan/wp-content/uploads/sites/5/2022/06/admin/rock-climbing-coach.pdf)

### Cited Findings — automatic beta generation **[measured]**
- The arXiv hold-usage authors attempted next-hold prediction: "we explored predicting a climber's upward reach to potential holds based on current hand positions and pose. While promising, this approach is not yet sufficient for real-world applications" — [arXiv:2505.12854](https://arxiv.org/pdf/2505.12854)
- The UCSD team explicitly scoped **route suggestion out of their project** as too hard, having originally planned it — [UCSD PDF](https://kastner.ucsd.edu/ryan/wp-content/uploads/sites/5/2022/06/admin/rock-climbing-coach.pdf)

### Inferences
- Grading from a wall image is not a shippable feature. The honest ceiling on non-MoonBoard walls is roughly "within one grade, ~84% of the time", and that is from sequence data rather than raw imagery.
- The 98.04% climber-centric result (Ebert, IMU acceleration/rotation) and the 91.75% probabilistic result are outliers on narrow 3-class problems and should not be read as "grading is solved".
- Hold detection at mAP > 0.8 is reliable enough to serve as a **support** for pose-based feedback (which hold did the foot land on, how far off centre) without being exposed as a feature in itself.
- The absence of any evaluation standard for generated beta means automatic beta is a research problem, not a product feature.

### Gaps
- No reported accuracy numbers for the open-source hold-detection repos (NeuralClimb, climbingcrux_model, bouldering_route_classification) — they are code, not papers.
- No published hold detector evaluated on *outdoor* rock. Bielik et al. explicitly note their framework is indoor-only and outdoor transfer requires addressing additional environmental variables — [PMC11479384](https://pmc.ncbi.nlm.nih.gov/articles/PMC11479384/)

---

## Q6. How do adjacent sports apps present AI movement feedback well?

### Takeaway
The dominant pattern in golf, the most mature category, is: pose/silhouette overlay on the user's own video, plus **one plain-English prioritised fix** per swing, plus side-by-side comparison against a model. No peer-reviewed user study comparing these presentation patterns was found — this section is market observation, not measured result.

### Cited Findings **[market observation, vendor/review claims]**
- **DeepSwing** runs a "Live Coach" that shows a pose overlay while you swing and gives feedback between balls consisting of a **swing score plus the single most important fix to focus on**; it auto-detects swings, overlays plane lines, and issues plain-English diagnoses of the form "Your takeaway is too inside. Try feeling like your hands move straight back for the first 18 inches." — [DeepSwing](https://deepswing.io/)
- **V1 Golf** centres on overlay-and-compare: overlay your video on a model swing, frame-by-frame scrub, flip the video for different perspectives — [V1 Golf on Google Play](https://play.google.com/store/apps/details?id=com.v1.v1golf2&hl=en_US)
- **GolfFix** draws a silhouette outline around the body, **scores positions at key points in the swing**, and gives a posture score — [Best AI Golf Swing Analyzer Apps roundup](https://goatcode.ai/best-ai-golf-swing-analyzers-compared.html)
- **XView AI** markets "clear visual feedback with intuitive overlays to help users identify what to fix" — [XView AI on the App Store](https://apps.apple.com/us/app/xview-ai-golf-swing-analysis/id1616121788)
- Category price range in a 2026 hands-on review of 7 AI golf swing apps: free to $110/yr — [Golf Training Daily](https://www.golftrainingdaily.com/blog/ai-golf-swing-analyzer-apps)
- Adjacent measured result worth noting: real-time augmented-reality feedback enhanced motor learning **and motivation** in youth team sports — [PMC12714985](https://pmc.ncbi.nlm.nih.gov/articles/PMC12714985)

### Inferences
- The transferable patterns are: (1) **key-position scoring** rather than continuous scoring — golf apps score discrete swing checkpoints, the climbing analogue is scoring discrete moves rather than the whole ascent, which also sidesteps the jerk-is-not-grade-normalisable problem; (2) **one prioritised fix per attempt**, which matches the attentional-cueing evidence in Q4; (3) **plain-English diagnosis paired with an external cue and a concrete number** ("the first 18 inches"); (4) **overlay on the user's own footage** rather than an abstract skeleton rendering.
- Golf gets a structural advantage climbing does not have: a repeatable movement with a canonical correct form and a fixed camera framing. Climbing has no canonical form per move, which is exactly Lattice's objection in Q1. The honest climbing analogue of "compare to a pro's swing" is **compare to your own previous attempt on the same problem**, which is also where jerk and entropy actually have published validity.

### Gaps
- **No peer-reviewed user study** was found evaluating overlay vs score vs text presentation of AI movement feedback in any consumer sports app. All claims in this section are vendor marketing or review-site summaries. Running-gait and weightlifting-form apps returned no usable comparative sources in this search.
- No published retention or accuracy data for any commercial golf/gait/lifting app's AI diagnoses.
