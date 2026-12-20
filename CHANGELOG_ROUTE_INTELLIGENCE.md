# Trace | Scanner rollback and test correction

December 20, 2026 · Development build · iOS build unverified

## Changes since Trace-Xcode-check.zip

- Restored RouteScanner.swift byte for byte from 828489b14b0fe4751772be10bedaef9f1f4d13f5. This removes the 75% bounding-box rule, restores the previous crop resolution and coordinate mapping, keeps the branch hue and 840-pixel recovery rules, and restores the explanation of same-color ambiguity. Updated ScanScreen to call the original tap API.
- RouteIntelligenceTests now computes a Boolean with an explicit closure before passing it to the Swift Testing macro. The nonempty assessment check and the assertions on every measured hold remain. OutlineTests and all fixtures are unchanged.
- Corrected the training note in HoldShapeEngine. The climber's traced walls are ground truth. Preserve them for evaluation. Keep any new training data separate.
- Retained the foot-chip wording, stable traced hand contacts, two-finish handling and the other development features documented below.

## Evidence and limits

Run `python3 "Climbing App/tools/portable/check.py"` with Linux Swift 6.1.2 and Pillow. An optional argument selects an alternate RouteScanner.swift for comparison. The tool generates a temporary Swift package from scanner, assessment and test source. It omits Vision and unrelated wall filtering, adds Linux geometry conformances, uses Pillow for decoding and antialiased ellipse drawing, and substitutes nearest-neighbor RGBA resizing for Core Graphics. The iOS project does not use this adapter. Source extraction depends on the current file structure.

| Portable Swift Testing check | Previous scanner | Restored scanner |
|---|---|---|
| Chalk area relative to clean hold, minimum 92% | 72.26% fail | 115.15% pass |
| Chalk width relative to clean hold, minimum 92% | 99.95% pass | 104.95% pass |
| wall2 assessment alignment, foot usability and JSON round trip | pass | pass |
| gymwall recovery and ID preservation | pass | pass |

Both runs use the corrected test expression. The old scanner failed one of three tests and the restored scanner passed all three. The chalk check is sensitive to rendering. An exploratory hard-edged ellipse passed with both scanners. The shipped probe uses 4x supersampling on the hold region. An oversized outline can pass this one-sided check. The comparison measures neither traced overlap nor accuracy on unseen photos. The reported branch and previous ZIP overlap scores were not independently rerun. See reports/portable-scanner.txt for the Swift Testing output.

The Swift compiler parsed 182 app and test files. Only the portable subset was type-checked and executed. Fixture checks read six wall images and eight pose sequences and decoded both clips. No training or new external video analysis was performed.

## Before release

1. Run `bash "Climbing App/tools/verify-ios.sh"` on macOS with Xcode, Python 3 and an iOS 18+ simulator runtime. Here the script stopped at missing xcodebuild. The script creates a disposable simulator and runs the shared scheme tests and unsigned Release build. Inspect both logs, the known issue and Tests.xcresult. No native suite, signed archive or device run is established by this ZIP.
2. Rerun the original traced-wall evaluation against 828489b with identical settings. Compare per-wall overlap, median, count at 0.8+, worst edge gap, misses and false positives. Inspect overfill around chalk and neighboring holds. Keep the original annotations and thresholds.
3. Validate manual corrections, persisted scans, grip labels, contact placement, playback, feedback, StoreKit, privacy, accessibility and memory on real iPhones. Review a signed archive before submission.
4. Validate grip and route classification on independently labeled walls. For a learned replacement, train separately, evaluate by gym and chalk level, then benchmark the converted Core ML model on device. No trained replacement is bundled. Evaluate contact sequences against permissioned climbs with coach review before claiming realistic or optimal beta.

## Retained development changes

### 1. Route scan
- `RouteScanner.swift`: retain the existing 420px whole-wall palette, then re-segment its established colors together at up to 840px using the existing wall-color rejection rules and the scaled person exclusion mask. The recall pass preserves the newer snapshot’s standard minimum normalized area, retains original hold IDs, and adds spatially distinct small saturated components only. It intentionally favors avoiding new wall/shadow false positives over recovering every neutral chip.
- Duplicate tap additions can restore dropped holds. Same-color neighbors still need human review.
- `ScanScreen.swift`: run recovery before sticker, split-route and wall-face filtering; display per-hold type suggestions after contour refinement with a question mark, and save suggestions independently from user corrections. Preserve the existing color and hold review interaction.

### 2. Hold classification and uses
- `HoldShapeEngine.swift`: keep the old four-type prototype learning for compatibility; new per-instance assessment uses detail imagery, chalk-tinted color evidence, relative footprint and central darkness compared with the surrounding colored ring. Adds tentative pocket and compact foot-chip candidates. The nearest-prototype margin provides an uncalibrated uncertainty flag. Grade is not used by the new per-instance assessor.
- `ClimbNotes.swift`, `Gym.swift`, `GripEngine.swift`, `GripPlateData.swift`: add foot chips to the manually confirmable hold vocabulary and a distinct shoe-contact instructional diagram. Optional per-hold assessments store separately from confirmed types; older route JSON can decode without the new optional field.
- `GymsScreen.swift`: show automatic guesses as guesses, recompute for older scans and re-plan when type content changes. A confirmed foot chip is excluded from potential hand destinations except tagged starts or finishes. All on-route holds can still be used by feet once not occupied by another limb. Guessed chips are not hard exclusions. A jug, pocket or crimp can be a foot contact.
- Limit: the pocket detector may confuse a dark depression, bolt socket or shadow with a pocket. A single image cannot distinguish wall volume geometry, concealed grip surfaces or exact foothold rules. Not a trained classifier; no rail-specific classifier or pose-dependent grip orientation yet.

### 3. Beta and feedback
- `LineEngine.swift`: optional confirmed foot-only set; existing geometry-based fallback retained for legacy callers.
- `BetaEngine.swift`: match preference incorporates known grip hints rather than width alone; a hand must wait for a foot to leave its target instead of implicitly moving two limbs in one action. Penalizes long unsupported reaches. Removes the synthetic finish appended after failed searches; a plan carries an explicit reached-finish indicator. Rendered hand identity and fixed per-hold outline contacts (centers for untraced holds) are kept consistent rather than swapping hands based on x position or changing a planted contact when the other hand changes.
- Adds a conservative projected-contact check at discrete stances and three interpolation samples between them. Only a contiguous contact-consistent prefix can appear in the route-detail sequence; an incomplete sequence is labeled partial, and insufficient sequences are omitted. This is not collision detection or continuous contact validation. The existing 2D geometry solver and limb-length logic remain the foundation.
- `MovementAdvice`: shared feet-first / weighted reach cue, planner penalty and ease-in/ease-out motion with brief stance pauses. `Climb.swift` uses the same conditional cue for the observed overreaching finding. Existing video findings remain gated by observed tracking; no claim of route-to-video registration, optimal beta comparison or newly detected heel/toe hooks.
- `BetaPreview.swift`: original SceneKit procedural articulated figure, tapered limbs, torso, pelvis, head/hair, shoes, muted clothing, 3D route hold markers, orbit, play/pause, scrub and next stance. The photo-derived positions are projected onto an illustrative planar wall; z placement and hold depth are illustrative. It is not a lifelike rigged anatomical mesh or full biomechanical simulation. This deliberately avoids claiming the figure reproduces a human send from a single photo. The existing route photo, overlays and textual instructions remain.

## Reference notes carried forward from the prior revision
- Browser inspected [Petzl indoor/outdoor climbing tech tips](https://www.petzl.com/us/en/sport/tech-tips/indoor-and-outdoor-climbing) and the [spotting/belaying illustration](https://www.petzl.com/us/en/sport/tech-tips/basic-techniques/spotting-and-belaying-at-the-start-of-the-route/Escalade-parer-en-debut-de-voie_SPO_a77w0000000GnbDAAS.html). Visual takeaways: uncluttered human figure with consistent proportions, distinct clothing, emphasis on limb placement, minimal background. No Petzl assets copied. The separate bouldering guide requires a contact form and was not downloaded.
- External video references identified and description/chapter summaries reviewed (not downloaded or frame-by-frame analyzed): Movement for Climbers, [How to Flag](https://www.youtube.com/watch?v=jLsii8s6acM); Lattice Training, [Climbing Techniques for Effective Footwork](https://www.youtube.com/watch?v=8ZAdKNgdYm8); Lattice Training, [four movement concepts](https://www.latticetraining.com/blog/learn-100-climbing-techniques-with-just-4-movement-concepts). Useful themes: counterbalance by unweighted leg, weight transfer onto the support foot, constrained foot placements, movement variation with hold direction and wall angle. The repo's existing annotated Gresham/REI/Gripped technique references are retained.
- Actual local visual review: sampled one frame per second from the bundled `docs/sample/climb.mp4` (15.67 s; 470 pose frames). In the wide view, the climber starts low with bent legs, progresses through alternating reaching/stepping positions, spends several frames in a similar middle-wall posture around seconds 6–9, and raises body/feet before reaching the upper wall around seconds 11–13. This supports a planted-foot/weight-transfer planning cue, not a claim that each hold contact or technique was measured. Individual fingers and precise shoe contact are too small in that view. The other bundled short clip decoded successfully. No external video model was trained.

