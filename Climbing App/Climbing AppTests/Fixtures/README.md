# What is in here, and which of it can be checked by eye

Written after a day spent auditing the feedback against footage, during which
several hours went into trying to render frames for a fixture whose video is
not here. It is not, and nothing in the names says so.

## The tracked climbs

Pose data, as `PoseTracker.track` produces it: every frame of the clip, which
on these is about sixty a second. Four of them were re-tracked on 2026-10-23
because the versions in the repo had been cut to roughly ten frames a second,
six times sparser than the app, which was hiding four detectors that counted
frames where they meant to measure time.

| fixture | frames | seconds | footage for it | climber |
|---|---|---|---|---|
| `climb0514.json` | 1558 | 26.0 | `~/Downloads/IMG_0514.mov` | not the one in the katie clips |
| `katie0672.json` | 790 | 13.2 | `~/Downloads/IMG_0672.mov` | |
| `katie0673.json` | 1266 | 21.1 | `~/Downloads/IMG_0673.mov` | |
| `katie0674.json` | 937 | 15.6 | `~/Downloads/IMG_0674.mov` | |
| `katie0675.json` | 172 | 17.1 | `~/Downloads/IMG_0675.mov` | |
| `realclimb.json` | 1718 | 28.6 | **none, see below** | |

The videos are not in the repo because they are a hundred megabytes each. The
paths above are where they were on the machine this was written on, which is
the only record of the pairing that exists.

`katie0675` tracks at 0.42 confidence and is below `isTrustworthy`. It
re-tracks at the same, so it is genuinely unusable rather than badly stored.
It is kept because a clip the app declines to grade is worth having.

## realclimb has no footage

`realclimb.json` is 1,718 frames over 28.6 seconds. There is no video of that
length anywhere on the machine, and it was looked for by duration.

`climber.mp4`, which sits in this directory and is the only video here, is
**not** it: 181 frames over 3.0 seconds at 296x640. `AVAssetImageGenerator`
refuses to open it at all and `AVAssetReader` runs out after three seconds. It
exists for `PoseTrackingTests` and `CameraMotionTests`, which need a short real
video and do not care what is in it.

So no finding on `realclimb` can be checked against what the climber actually
did. That matters, because realclimb currently drives several readings that
nothing else in the set produces: a four second lock-off, 24 percent of travel
in round trips, and the longest held elbow-out at 0.57 seconds against a bar of
one. All three are unverified and will stay that way unless the original turns
up.

If you have it, adding it is worth more than adding a new clip.

## The figure on the wall was rendered and looked at

`BetaFigure` is what the app draws over a scanned route, and it was changed on
2026-10-23 to a flat silhouette with no skeleton over it. Rendered through
SwiftUI's `ImageRenderer` against gymwall and looked at: a navy body, the
accent on the contacts, a dashed ring where a foot smears, and the size the
wall asks for. The geometry itself is held by ScanInvariantTests, which
already requires hands and feet to be on their holds.

One thing to know if you render it again. The first attempt called
`BetaEngine.read(line:shape:)` without `wallHeight`, which the app always
passes, and the span came from the hold gaps alone: the figure was drawn half
the height of the wall and its hands looked to be nowhere near the holds. That
was the harness, not the app. `spanOverWall` exists precisely to stop it and
only applies when the wall has been read.

## The component ceilings are reachable

Each part of the cost is divided by a ceiling, the reading at which that
measure is as bad as it gets. A ceiling nothing ever approaches is a component
that can never carry its weight. Checked across the six clips, as the highest
cost each component reached:

| component | ceiling | worst seen | as a cost |
|---|---|---|---|
| Bent arms | 95 degrees | 84 degrees | 1.00 |
| Round trips | 35% of travel | 24% | 0.68 |
| Between moves | 45% of travel | 21% | 0.48 |
| Hanging about | 50% of the climb | 11% | 0.23 |
| Re-lifting | 60% re-climbed | 12% | 0.20 |

Nothing is stranded. Two reach or approach their ceiling and the rest are low
because these climbers do not do much of those things, which is a fact about
the clips and not about the constants. Another check that found nothing, kept
so it is not run again.

## What footage is for

Every threshold in the analysis should carry the measurement that justifies it,
and every detector that stays silent should carry the measurement that explains
its silence. Those measurements come from here. The audit harness that produced
them renders annotated frames from the videos at the paths above, so a claim
about a climb can be looked at rather than believed.

## What has been checked against the footage

Every finding the app produces on a clip whose video exists has been pulled
out and looked at. This is the record, as of 2026-10-23. If a finding changes
its window or its wording, it drops off this list until somebody looks again:
several entries here moved during the day as detectors were corrected, and one
of them was wrong at its new window.

| clip | finding | at | checked |
|---|---|---|---|
| climb0514 | Stepping too high | 6.99s | right foot lands at hip height, knee high: a high step |
| climb0514 | Catching outside the deadpoint | 17.66s | centre of mass rising through both catches, so "early" |
| katie0673 | Holding a lock-off | 2.11s | hands on the same pink hold, left arm bent, 1.55 to 4.00s |
| katie0674 | Bent arms while static | 3.31s | arms at about 84 degrees while still |
| katie0676 | Imprecise feet | 12.70s | eleven repositionings pulled and judged, ten plainly real |

Also checked, as readings rather than findings:

| clip | reading | checked |
|---|---|---|
| katie0676 | round trip, 12% of travel | stands up at 4.81s, back in the same crouch at 5.91s |
| katie0674 | still from 6.0 to 6.9s | motionless across three frames; now measurable at full rate |
| climb0514 | the round trip it does *not* report | real excursion at 17.6 to 21.3s, 0.46 against a bar of 0.50 |
| climb0514, katie0676 | steps to new holds | each one a foot moving between two settled placements |
| climb0514, katie0674 | hips outside the feet, worst moment | real wide stances, one foot far out on a hold and the hips well to the other side; the reading is not inflated |

The hips reading is on the second list and not the first because the finding
built on it, "weight hanging off your arms", uses the average over rest frames
and fires only on `realclimb`. Four of the six clips have no qualifying rest
frames at all and read 0.00, so the finding has nowhere to fire on them. What
was checked is the measurement underneath it, at the moment it is largest on
a clip that can be looked at.

Nothing on `realclimb` is on either list, and nothing can be, because its video
does not exist. It produces a four second lock-off, 24 percent of travel in
round trips, a costly high step, weight hanging off the arms, and the longest
held elbow-out in the set.

What can still be asked is whether the data under each of those is sound at the
moment it points at, because a reading taken where the tracker was struggling
is suspect whatever it says. Over each window: how many frames tracked, how
many had both arms or both legs, and how many limb segments came out longer
than that limb gets anywhere in the clip.

| reading | window | tracked | both arms | both legs | limbs too long |
|---|---|---|---|---|---|
| lock-off | 10.9-14.3s | 204/204 | 204/204 | 176/204 | 0 of 816 |
| elbow-out, 0.57s | 12.3-12.9s | 35/35 | 35/35 | 31/35 | 0 of 140 |
| bent arms | 20.4-21.6s | 72/72 | 34/72 | 72/72 | 0 of 248 |
| weight on arms | 8.0-9.2s | 72/72 | 56/72 | 61/72 | 15 of 257 |
| high step | 7.0-8.9s | 114/114 | 101/114 | 57/114 | 46 of 431 |

So they are not all equal by that measure. The lock-off and the elbow-out sit
on clean data: every frame tracked, both arms present throughout, no segment
longer than that limb ever gets. The high step is the weakest, with both legs
visible in half its frames and a ninth of the arm segments impossible.

### How much that is worth, which is less than it looks

The obvious next step is to gate a finding on the data under its own window:
`isTrustworthy` gates the whole climb and nothing gates the stretch a finding
points at. That was measured before building it, over every finding on every
clip, as the share of a window where all the joints the finding rests on are
present at once:

| clip | finding | window | joints present | checked against footage? |
|---|---|---|---|---|
| katie0676 | Imprecise feet | 89 frames | 98% | yes, correct |
| climb0514 | Catching outside the deadpoint | 73 | 85% | yes, correct |
| katie0674 | Bent arms while static | 72 | 81% | yes, correct |
| realclimb | Holding a lock-off | 240 | 100% | cannot be |
| realclimb | Weight hanging off your arms | 72 | 100% | cannot be |
| realclimb | Stepping too high | 72 | 60% | cannot be |
| realclimb | Bent arms while static | 73 | 48% | cannot be |
| **katie0673** | **Holding a lock-off** | 151 | **27%** | **yes, correct** |
| **climb0514** | **Stepping too high** | 72 | **26%** | **yes, correct** |

The two lowest are both findings that were pulled out of the clip and are
right. So joint coverage over a window does not predict whether a finding is
correct, and a gate on it would have suppressed two true findings while
leaving every realclimb reading in place. It was not built.

The reason is that a detector uses whatever joints it has, frame by frame,
and does not need all of them at once. Requiring both hips, both knees and
both ankles together asks for more than a step detector ever asks for.

That also qualifies the table above: by limb lengths realclimb's high step is
its weakest reading, and by joint coverage it is better than a verified-correct
finding on another clip. Neither measure is verification, and neither is a
good enough proxy to act on.
