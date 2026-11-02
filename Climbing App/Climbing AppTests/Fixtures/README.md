# What is in here, and which of it can be checked by eye

## Where things stand

Written over one day of auditing every piece of feedback Trace gives against
the footage behind it. The sections below are in the order they were written,
which is the order the questions came up. This is the map.

### Every climber-facing claim, and whether it has been watched

| claim | status |
|---|---|
| climb0514 round trips, 16% | filmed, 17.6-21.3s |
| climb0514 stepping too high, 3 of 7 | filmed, all seven foot moves |
| climb0514 deadpoint, 2 of 2 | both contacts filmed |
| katie0673 lock-off, 2.5s | filmed |
| katie0674 bent arms | filmed, and the angle is understated: see the last section |
| katie0676 round trips, 12% | filmed, 4.5-6.1s |
| katie0676 imprecise feet, 3 | all three filmed, two needed a crop to the feet |
| katie0675 declined | the decline is right; why it is declined was diagnosed |
| realclimb, five readings | cannot be watched, and not load-bearing |
| sample0 bent arms, 134 | filmed, 7.0-7.6s, and its video is in the repo |
| sample0 foot adjustment, 1 | filmed, 8.0 against 8.7, and the rejects checked too |
| the five efficiency components | all traced to footage wherever non-zero |
| the eight findings that never fire | silence explained for each |

### A seventh clip, and its video is here (2026-10-26)

`docs/sample/climb.mp4` had been in the repo since October and had never
been tracked. It is now `sample0.json`: 15.6 seconds, 470 frames, tracking
0.88, trustworthy. It matters more than one extra clip, because it is the
only fixture whose video ships with it. realclimb's does not, which is why
its readings cannot be watched, and sample0 tracks in the same band:

      clip        torso  tracking  rigid-kept
      realclimb   0.090   0.97     93 of 274   (34%)
      sample0     0.042   0.88     16 of 35    (46%)

So the detectors now have one watchable clip at roughly realclimb's
quality instead of none. That does not verify realclimb's own five
readings, which still need their video.

Its one finding was watched. At 7.00s and again at 7.47s the climber holds
the same position, both feet on holds, both arms bent overhead; the pose
does not change across the window. The finding says 134 degrees over
7.3-7.6s, which is what the frames show.

Searching for realclimb's video was done properly this time rather than
inferred from the harness's filename convention: every movie on the disk,
plus a duration-bounded search for anything between 27 and 31 seconds
against its 28.6 second span. It is not on this machine.

### The hip cue, and why each clip is silent (2026-10-26, corrected 2026-10-27)

"Weight hanging off your arms" reads the centre of mass against the feet,
and only during a rest. Measured across the set:

      clip        comOffset  fires
      climb0514     0.000     no
      katie0672     0.090     no
      katie0673     0.000     no
      katie0674     0.000     no
      katie0676     0.000     no
      realclimb     0.883     yes
      sample0       0.000     no

**This section said all six zeros were the same thing and one of them is
not.** It said the stillness test finds no rest in any of those climbs. That
is right for five of them and wrong for katie0674, which has a rest. Taken
apart with `HIPWHY=1 ./judge <clips>`, on the frames `compute` actually
measures:

      clip        pauses  pauseSec  longest still run  usable  gate
      climb0514      0      0.00         0.40s           0     no rest, not close
      katie0672      1      0.83         0.82s          51     measured
      katie0673      0      0.00         0.37s           0     no rest, not close
      katie0674      1      1.12         1.10s           3     rest, feet not planted in it
      katie0675      0      0.00         0.32s           0     no rest, not close
      katie0676      0      0.00         0.28s           0     no rest, not close
      realclimb      1      1.20         0.93s          73     measured
      sample0        0      0.00         0.30s           0     no rest, not close

Five clips never come near the 0.8 second bar: their longest unbroken stretch
under the still speed runs 0.28 to 0.40 seconds. Those are climbs with no
rest in them and nothing will change that.

katie0674 is different. It has a 1.12 second rest at 5.90 to 7.02s, and the
reading is zero because only 3 of the 14 tracked frames inside it have an
ankle the plant test will accept, against `minimumStillSamples` of 15. So
the cue is silent there on a sample count, not on a measurement.

**Watched, because a zero reached by accident is worth looking at.** At 5.85,
6.15, 6.40, 6.65, 6.90 and 7.05s in `~/Downloads/IMG_0674.mov` she is holding
one position: right hand on a red hold at chest height, right foot on a hold,
left knee up, hips over that foot and close to the wall. Nothing moves across
the window. Two things follow. The rest is real, and the silence is the right
answer, because her weight is over her foot rather than on her arms. But it
is the right answer for the wrong reason, and on a clip where she had been
hanging off her arms it would have been the wrong answer reached the same
way.

**One thing suspected and refuted.** Only 14 of the 68 frames in that window
survive the `meanConfidence > 0 && com != nil` filter, with a single 0.92
second hole in the middle, so the obvious reading was that `pauses()` had
manufactured a rest out of a stretch nobody looked at. The frames above say
otherwise: she is in the same position either side of the hole and through
it. `GAPREST=1 ./judge <clips>` prints how much of each rest was tracked, and
the other two rests in the set are 100 percent tracked with no hole over 0.02
seconds. The gap is real and it did not cause a false rest here. It would be
worth re-checking on any clip that does produce a surprising rest.

So the count stands at two clips that exercise the cue, not one, and one of
those two is the clip whose video is absent. What it still needs is a climb
where somebody rests with their weight **off** their feet. That is a
different thing to film from the chicken wing, and worth filming in the same
session.

### The strength said torso lengths and meant hip widths (2026-10-27)

Found while taking the zeros apart. `comOffsetFromFeet` divides by
`ReachEngine.squareHipWidth`, so it is in hip widths, and that is what the
finding says ("about a hip width") and what the readout says ("hip widths
resting"). The strength on the same screen said "9% of a torso length to the
side", which is a different quantity and about three times the one being
named. Fixed, and pinned by a test, because the two sentences sit a few
pixels apart and had already drifted once.

`StrengthEngine.offsetCeiling` also carried a comment saying the finding
fires above 0.35. It fires above 0.74. The ceiling of 0.20 is unchanged; the
comment was stale and the gap between the two bars is wider than it read.

### The foot count on sample0, and the log that disagrees with it (2026-10-26)

The one foot adjustment sample0 reports, at 8.60s, was watched: between
8.00s and 8.70s her left foot shuffles on the same hold while the right
stays put, which is what a reposition is.

The rejects were watched too, which is the half that usually is not. The
judge's per-placement log annotates three events on this clip as "COUNTED
as a reposition" while the metric reports one, and on climb0514 it
annotates about twelve against three. At the event the log counts and the
app does not, 1.60s to 1.93s, both feet stay on their holds across the
frames; the quarter torso of movement is jitter plus the body rising.

So the app is right and the log is wrong: that annotation reimplements the
counting rule instead of asking the engine, and over-reports. Anyone
auditing foot cues with it would conclude the app undercounts threefold.
It is a scratch tool, so this is a warning rather than a fix: trust
`footAdjustments` and the "foot adjustments at:" line, not the per-placement
annotation beside them.

### Two readings of stillness, now one (2026-10-26)

`staticElbow` called a frame still by its frame-to-frame speed; everything
else in Trace calls a stretch still by its windowed speed. The efficiency
card printed both a row apart: an angle "while still" over a share of the
climb "not moving", measured two different ways.

Counted frame by frame on the clips, the two tests disagree about a third of
the time, and the frames each admits alone read differently:

      clip        agreed      frame-only    window-only
      katie0673   70 @ 154    27 @ 140      22 @ 145
      katie0674   16 @  74     7 @ 106      27 @ 106
      katie0676   38 @ 146    22 @ 152      33 @ 142
      climb0514  106 @ 143    59 @ 148      82 @ 156
      realclimb   29 @ 116    41 @ 123      61 @ 125

katie0674 is the case that matters: its whole-climb average was being taken
over 16 deeply bent frames and read 84 where the climb reads 94. That clip
is the one where bent arms is the largest part of the grade. `WHICHFRAMES=1
./judge <clip>` reproduces the table.

No clip changes grade. Two findings change severity, katie0674 from dominant
to costly and realclimb from moderate to minor, both because severity keys
off the whole-climb angle and the whole-climb angle is cleaner. The windows
and the sentences are unchanged, so what was filmed stays filmed.

What it exposed: katie0676's resting arms read 144, so the efficiency card
charges a tenth of the bent-arm penalty for arms the findings call fine.
That is `elbowFloor`, not stillness, and it is the graded-climbs gap below.

### The two-arm flare, checked on a clip rather than on spans

The flare merge was unit tested on hand-built spans. Asked of a real clip,
by winging both elbows of katie0673 over one two-and-a-half second stretch,
the unmerged version reports 4.27 seconds: a 71 percent overcount on frames
where the two arms are tracked independently and neither span is tidy.

Worth recording how the test was nearly useless. Injected four seconds in,
both arms register and the overlap is real. Injected two seconds in, where
it was first written, the left arm's geometry leaves the elbow too straight
to clear the bar however hard it is pushed, only one arm flares, and the
test passes whether or not the merge works. It was verified by putting the
bug back and watching it fail, which is the only thing that separates those
two cases.

### Bent arms carries no duration: measured, and the obvious fix rejected

Four of the five efficiency components are shares of the climb. Bent arms is
an angle, so a climber still for one second scores exactly as one still for
ten. On katie0674 that component is 0.180 of a 0.319 cost, the largest part
and the word the card names, and it rests on 0.8 seconds of a 12.2 second
climb.

The obvious repair is to multiply it by the share of the climb spent still,
which is what the other four do. That was built and measured rather than
argued, and it does not work:

      clip        angle  angleCost  still   cost now  as a share  grade
      climb0514    149     0.02      14%     0.259     0.257      Efficient -> Efficient
      katie0672    166     0.00      17%     0.079     0.079      Very eff. -> Very eff.
      katie0673    152     0.00      11%     0.024     0.024      Very eff. -> Very eff.
      katie0674     94     1.00      11%     0.319     0.180      Mixed -> Efficient
      katie0676    144     0.10      12%     0.252     0.239      Efficient -> Efficient
      realclimb    122     0.52      15%     0.486     0.422      Inefficient -> Mixed

The still share runs 11 to 17 percent across every clip. All the variation
in the component comes from the angle and almost none from the duration, so
multiplying does not separate a briefly bent climber from a long bent one:
it divides the whole component by about four and moves two climbers a grade.
That is a change to `elbowWeight` wearing a measurement's clothes, and the
weights are exactly what needs graded climbs. `ELBOWSHARE=1 ./judge`
reproduces the table.

So the component is left alone and the card is made honest instead: the
detail now reads "94 degrees across the 0.8s you were still" rather than
"94 degrees while still", which costs no grade and stops the largest bar on
a climber's card implying a whole climb. The seconds come from the same
stillness test as the angle, so the pair can never drift apart.

What would settle it is a set of climbs where one climber is briefly bent
and another is bent throughout. The six clips do not contain that contrast,
which is why the duration term has nothing to bite on here.

### What is still open, and what each needs

| open | needs |
|---|---|
| realclimb's five readings | its video, which is provably not on this machine |
| `flareHeld`, the one second | a clip of somebody sitting in a chicken wing |
| the hip cue, every clip but two | a climb with a real rest in it, hanging off the arms |
| nothing: the two-arm overlap | closed 2026-10-26, see below |
| the cut points and the five weights | a dozen climbs graded by whoever watched them |

`docs/what-to-film-next.md` says what each of those would settle.

### Where to look for a given question

- **Is a finding right?** "What has been checked against the footage", then
  "Every finding on every clip that has footage has now been filmed".
- **Why does a detector stay silent?** "The eight findings that never speak",
  and for the flare specifically "The flare: the geometry is checked, the hold
  is not" and "How often the elbow goes out".
- **Is a constant justified?** "Which round trip bar actually decides
  anything", "What the round trip bar does to a grade", "What the foot-move
  footage says about footAdjustDistance", "The foot bar, measured again after
  looking at the holds", "Two dormant rules, pinned".
- **Is the grade sound?** "The grades against the climbs", "How exposed the
  grades are to the cut points", "Which grades actually move with the
  weights", "How far the grade instability actually reaches".
- **Was something changed and why?** "The bent-arm sentence named one moment
  and quoted another", "What lowering the foot bar did to the high step
  message", "The card said one thing and drew another".
- **What was tried and did not work?** "RouteScanner does not adjudicate foot
  placements", "The fix for the deadpoint bias, tried and refuted".

### How to reproduce any of it

The audit harness lives outside the repo and is rebuilt from the app's own
Analysis sources. Each section names the mode that produced its numbers:
`TRIPFILM`, `STEPFILM`, `FOOTFILM`, `WINDOWFILM`, `HOLDVIEW`, `FLAREPEAK`,
`FLARESPAN`, `WHICHBAR`, `TRIPGRADE`, `WEIGHTS`, `CUTSHIFT`, `WHOGRADES`,
`SILENT`, `RELIFT`, `CEILINGS`, `READOUTS`, `HANDLOOK`, `WHOIS`, `LANDED`,
`HIPWHY`, `GAPREST`, `COMNIL`.

`HIPWHY` and `GAPREST` take clip names and were added 2026-10-27 to separate
the three reasons the hip cue can read zero; `COMNIL` counts the frames with
no centre of mass, which is what a probe reading raw frames trips over.

---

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
| `katie0675.json` | 1031 | 17.2 | `~/Downloads/IMG_0675.mov` | |
| `realclimb.json` | 1718 | 28.6 | **none, see below** | |

The videos are not in the repo because they are a hundred megabytes each. The
paths above are where they were on the machine this was written on, which is
the only record of the pairing that exists.

`katie0675` is below `isTrustworthy` and the app declines to grade it. It
was still the decimated ten-a-second version until 2026-10-23, the only one
of the five left that way, which is the exact condition that hid three
frame-rate bugs. The full-rate re-track is now installed and the verdict is
the same, so the decline is about the footage and not about the fixture.

## realclimb has no footage, and that is now settled rather than assumed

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

### The search, so nobody repeats it

Several hours went into this once. It has now been done exhaustively and the
answer is no, by three independent routes. Do not spend the hours again.

1. Every video file on the machine, 260 of them, by duration. Nothing between
   28 and 29 seconds except two Arcade screen recordings. The longest climbing
   clip is IMG_0514 at 25.96s, shorter than realclimb's 28.6.

2. A fixture can be a track of part of a longer clip, so duration alone does
   not settle it. None of the climbing videos is long enough to contain 28.6
   seconds at all.

3. A fixture can also be the same video tracked differently, which duration
   would not show. The body's size in the frame would survive that, because it
   is set by how far away the camera was. realclimb's median torso is 0.0929
   of the frame. climb0514 is 0.0826 and the katie clips are 0.0398 to 0.0733,
   so realclimb is between one and a quarter and two and a third times the
   size of anything else here. No re-tracking changes that. Its centre of mass
   path also sits 1.67 to 3.70 torsos away from every other clip's on average.

So realclimb was filmed on a different occasion, from much closer, and the
file is not on this machine. `WHOIS=1 ./judge` in the audit harness reproduces
the comparison.

One thing worth taking from the measurement. Because realclimb's climber fills
more of the frame, the same pixel of tracker jitter is a smaller fraction of a
torso than on any other clip. Everything here is measured in torso lengths, so
its readings being the most extreme in the set is not explained by it being
the noisiest. If anything its data is the cleanest of the seven. That is not
verification and does not make the readings right. It removes one specific way
they could have been wrong.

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

| component | ceiling | worst seen | as a cost | on |
|---|---|---|---|---|
| Bent arms | 95 degrees | 84 degrees | 1.00 | katie0674 |
| Round trips | 35% of travel | 24% | 0.68 | realclimb |
| Between moves | 45% of travel | 20% | 0.45 | katie0676 |
| Hanging about | 50% of the climb | 11% | 0.23 | katie0674 |
| Re-lifting | 60% re-climbed | 12% | 0.20 | katie0676 |

Re-measured on 2026-10-23 after the day's corrections, because a worst-seen
table taken before the measures changed could hide a component that had
become stranded. Only one entry moved: between moves from 0.48 to 0.45, which
is the spurious charge for standing still coming out. `CEILINGS=1 ./judge`
reproduces it.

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
| climb0514 | Round trips, 16% of travel | 17.6-21.3s | watched as eight frames under a held crop: she leaves the high position, drops down and out, hunts with the feet, and comes back with the same hands on the same holds |
| climb0514 | Stepping too high | 6.99s | right foot lands at hip height, knee high: a high step |
| climb0514 | Catching outside the deadpoint | 17.66s | filmed with the centre of mass rate printed per frame: her hand reaches the purple hold at 17.66 with the body still rising at 0.130 a second, and it does not level off until 17.98. The hand arrives about three tenths of a second before the top of the arc |
| katie0673 | Holding a lock-off | 2.11s | filmed: both hands stay on the pink hold while the right elbow sits between 44 and 60 degrees and the feet step up underneath. A bent arm held on its hold, which is what a lock-off is |
| climb0514 | Stepping too high, all 3 | 6.99, 10.38, 15.05s | filmed under a held crop with the hip line and the band drawn: the foot lands 0.41 torsos above the hips, then at hip height twice. The two it calls ordinary land 0.86 and 0.46 below |
| katie0674 | Bent arms while static | 7.51-8.49s | filmed: both arms bent, feet unmoved across the window, holding arm averaging 83 degrees. The window moved here from 2.71-3.90s when the scorer was corrected, and the old one was partly tracker error: forearm segments reading 1.3 torsos, and only 6 of its 72 frames were both still and rigid |
| katie0676 | Imprecise feet | 12.70s | all three counted repositionings filmed. At 12.97 the feet swap left for right on the same grey hold and at 12.40 the left shifts on it; the one at 4.61, 0.66 torsos, moves between two adjacent holds and is ambiguous |

Also checked, as readings rather than findings:

| clip | reading | checked |
|---|---|---|
| katie0676 | round trip, 12% of travel | stands up at 4.81s, back in the same crouch at 5.91s; re-watched as film and it is the same reading |
| katie0674 | still from 6.0 to 6.9s | motionless across three frames; now measurable at full rate |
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

## How a round trip is looked at, which was the thing that was wrong

The band around the round trip bar was labelled once from three frames per
candidate, a start, a peak and an end, and two of five came out "ambiguous".
The instrument was the problem. Each frame was cropped to the climber, so the
one thing the question turns on, a body moving against a wall, was the thing
cropped away.

They are now watched as eight frames with the crop held still across the whole
excursion and the neighbourhood the body has to come back to drawn on every
frame, which makes "did she come back" something to see rather than something
to judge. `TRIPFILM=1 ./judge <clips>` in the audit harness, or
`REPORTED=1 TRIPFILM=1` for the excursions the engine actually reports.

Watched that way:

Those first labels came from an enumeration that used the bar as its own
departure test, which is the same defect the engine had, so the candidate set
moved whenever the bar moved. Re-enumerated with the departure test fixed, the
set is stable and the band reads:

| amplitude | clip | window | what it is | a round trip? |
|---|---|---|---|---|
| 0.68 | katie0676 | 4.5-6.1s | stands up tall, reaches, back down into the same crouch | yes |
| 0.59 | realclimb | 21.8-22.8s | no footage | unknown |
| 0.46 | climb0514 | 17.6-21.3s | leaves a high position, drops and hunts, returns to the same holds | yes |
| | | | *the bar sits here, in an empty gap* | |
| 0.37 | katie0676 | 12.2-14.2s | a weight shift, hand and both feet staying put | no |
| 0.37 | realclimb | 7.8-9.5s | no footage | unknown |
| 0.35 | climb0514 | 5.2-7.2s | the body swinging while she puts a high right foot on | no |
| 0.35 | katie0673 | 4.1-5.7s | continuous progress up and right | no |
| 0.35, 0.34 | katie0674, katie0676 | | the same cluster | unwatched |

Two verified excursions above the bar, nothing at all between 0.37 and 0.46,
and a cluster below it of which the three watched are a weight shift, a body
swing during a real move, and plain upward progress.

One earlier label here was wrong. climb0514 at 6.2-8.3s was called a high
right foot tried and abandoned, and counted as real waste. That window came
from the broken enumeration and stopped before the foot landed. The stable
window is 5.2-7.2s and the foot is placed inside it: it is the high step the
technique finding already reports, not a round trip.

Two things came out of watching them. The bar at 0.50 was missing a verified
real excursion and is now 0.45, which adds that one excursion and changes
nothing else on any of the six clips. And the bar was never only a bar: it was
inside the search, so it decided where excursions ended and therefore where
the next ones began. Raising it from 0.30 to 0.35 on katie0676 took the
reading from three excursions and 28 percent of travel to four and 40 percent.
`RoundTripEdgeTests.raisingTheBarCannotAddAnExcursion` pins that it can only
subtract now.

## The bent-arm sentence named one moment and quoted another

`staticElbow` reports the straighter of the two arms, rigidity-checked,
averaged over the frames where the climber was still. Its own doc comment
says why the mean of both arms is wrong: the readings are bimodal and the
mean "is not a position anybody was in".

`worstStaticElbowWindow` scored the mean of both arms, with no rigidity
filter, against a hardcoded speed instead of `stillSpeed`. So the stretch a
climber was sent to look at was the worst stretch of a different measurement
from the one the sentence quoted, and the sentence quoted the whole-climb
average while naming that stretch. Measured across the six clips, as the
number the sentence would have said against the number in the window it
pointed at:

| clip | said | in the window it pointed at |
|---|---|---|
| climb0514 | 145 | 146 |
| katie0672 | 168 | 156 |
| katie0673 | 150 | **80** |
| katie0674 | 84 | 110 |
| katie0676 | 148 | 154 |
| realclimb | 120 | **73** |

A hundred and fifty degrees is a nearly straight arm. Eighty is a right
angle. Both engines now use one shared `MetricsEngine.holdingElbow`, the
window is scored on the quantity the sentence is about, and the sentence
quotes the window and names it: "At 0:07 your arms sat at about 83 degrees
while you were still, for 1.0 seconds."

`MessageNumbersTests` used to assert the sentence quoted the whole-climb
average, which pinned the defect. It now asserts the sentence quotes the
window it points at.

## Every finding on every clip that has footage has now been filmed

Not sampled: all of them, as of 2026-10-23, each under a crop held still with
the geometry the finding rests on drawn on every frame.

| clip | finding | verdict |
|---|---|---|
| climb0514 | Round trips, 16% | correct |
| climb0514 | Stepping too high, 3 of 5 | correct, all three filmed |
| climb0514 | Catching outside the deadpoint | correct |
| katie0672 | none | nothing to check |
| katie0673 | Holding a lock-off, 2.5s | correct |
| katie0674 | Bent arms while static | correct, after the window was fixed |
| katie0676 | Round trips, 12% | correct |
| katie0676 | Imprecise feet, 3 | two correct, one ambiguous |

The ambiguous one is a foot moving 0.66 torsos between two adjacent holds.
Whether that is repositioning or stepping is a question about the holds, which
the pose data does not contain, and three frames or eight will not settle it.

## What the foot-move footage says about footAdjustDistance

`footAdjustLeast` carried a measurement and `footAdjustDistance` carried none,
so it was measured. All fifty settled-to-settled foot moves across the five
clips, sorted: the twenty-five under the line run 0.21 to 0.79 torsos, the
twenty-five over it start at 0.96, so the line sits in the widest gap in the
contested range.

Filming the two nearest it says it is too high. At 0.79 on katie0676 the right
foot leaves the start hold for a different one; at 0.68 on climb0514 it leaves
the pink hold for the grey one the other foot is on. Both are moves to a new
hold being called repositioning.

Neither reaches a climber. The anchor merge removes both. Of the moves
actually counted across the five clips the largest is 0.66, so nothing in this
footage comes within a quarter of a torso of the line and lowering it to 0.7
would change no reading on any clip. It stays, and the note on it now says it
is not the constant doing the work.

## The rating itself, not just the findings

Every finding had been filmed; the efficiency components had not. "Between
moves" is the one that appears on all five clips, and it had never been looked
at. Filmed with the path the centre of mass actually took drawn in red and the
straight line it is charged against drawn in blue.

It found one defect. The charge is the travel beyond the straight line between
two consecutive positions, and the guard against meaningless cases asked only
that the path was long enough. Its comment says a move that went nowhere is a
climber shifting their weight and its directness is a ratio of two noise
floors, which is a statement about the displacement, and the displacement was
not what was checked.

On katie0674 that let 1.6 seconds in which her centre travels half a torso and
ends five hundredths of one from where it began be called a move that was 89
percent detour. Filmed, she is standing on the wall shifting her weight. It
carried 39 percent of that clip's whole between-moves charge, the second
largest part of her cost. On climb0514 a move that went 0.15 torsos carried 16
percent.

Requiring the same bar of the displacement as of the travel, which is the same
constant rather than a new one:

| clip | was | now |
|---|---|---|
| climb0514 | 20% | 17% |
| katie0672 | 11% | 9% |
| katie0673 | 5% | 4% |
| katie0674 | 14% | 9% |
| katie0676 | 21% | 20% |
| realclimb | 19% | 18% |

No grade changes. It also stops a genuine out-and-back being charged here as
well as by WasteEngine, since an excursion that returns has no next position
to have been direct about.

The worst remaining move on each clip was filmed and is a real path excess:
on climb0514 her centre travels 1.71 torsos to cover 0.88 on a dynamic move to
the purple hold. Whether that was avoidable is not claimed, and the caveat on
the screen says so.

## The foot bar, measured again after looking at the holds

The note added earlier said footAdjustDistance decided no case in this
footage and could stay at 0.9. That was wrong, and wrong for the usual
reason: it rested on films cropped to the whole climber, in which a foothold
is a few pixels.

Cropped to the feet (`ZOOM=1 FOOTFILM=clip:time`), two counted repositionings
are plainly moves between two different holds. On katie0676 at 4.61s, 0.66
torsos, her right foot leaves a pink hold and lands on the blue start hold.
On katie0673 at 6.01s, 0.57 torsos, her left foot leaves one hold for the
cream one above it. Both were being reported to a climber as repositioning.

The largest verified reposition is the 0.50 on katie0676 at 12.97s, where her
feet swap left for right on one grey hold. So the line is now 0.55, between
them. climb0514 goes from four counted to three, katie0673 from two to one,
katie0676 stays at three because dropping the 4.61 frees the anchor and a
0.35 move at 8.66 takes its place. That one is her right foot coming across
to match her left on the same hold, which is a move of a kind, and it is the
softest of the three.

## The grades against the climbs

The cuts are inherited numbers and the comment on them says they cannot be
placed without a spread of climbs graded by somebody who watched them. What
can be checked with five clips is whether the order the engine puts them in
is the order the footage suggests. Each was filmed end to end under one crop.

| clip | cost | grade | what the film shows |
|---|---|---|---|
| katie0673 | 0.024 | Very efficient | steady progress up and right, arms extended, no reversal |
| katie0672 | 0.079 | Very efficient | clean, straight arms, no reversal |
| katie0676 | 0.235 | Efficient | works at it, stands up and drops back |
| climb0514 | 0.276 | Efficient | a long route climbed on straight arms with one failed attempt and recovery |
| katie0674 | 0.319 | Mixed | pulled in on bent arms for most of it |

The order agrees, and the one cut that decides a case here, 0.30 between
climb0514 and katie0674, separates a climb done on straight arms from one
done on bent ones, which is the visible difference between them and the
dominant component in both readings.

This is one person watching, and not a climber. It checks the order, not the
values.

And it checks less of the order than it looked like. The five component
weights are inherited numbers that had never been examined, and they set the
cost before any cut point is applied. Re-ranking the clips with them replaced:

| weighting | ranking, best first |
|---|---|
| as they are | 0673 0672 0676 0514 0674 realclimb |
| all five equal | 0673 0672 0676 0514 0674 realclimb |
| round trips heavy | 0673 0672 0676 **0674 0514** realclimb |
| between moves heavy | 0673 0672 **0514 0676** 0674 realclimb |
| bent arms heavy | 0673 0672 0676 0514 **realclimb 0674** |
| re-lifting heavy | 0673 0672 **0514 0676** 0674 realclimb |
| hanging about heavy | 0673 0672 0676 0514 0674 realclimb |

The ends hold. katie0673 and katie0672 are the two cleanest under every
weighting, in that order, and realclimb is worst under all but one. The
weights also do no ordering work that equal weights would not do, since the
neutral ranking is identical to the current one.

The middle does not hold. katie0676, climb0514 and katie0674 sit within 0.08
of each other and adjacent pairs swap under single weight changes. climb0514
and katie0674 straddle the 0.30 cut, so whether those two read efficient or
mixed depends on weights nobody has justified.

So the ordering check against footage supports the ends of the scale and not
the middle, and the open question is larger than the cut points alone: it is
also what order the climbs arrive in before any line is applied. A spread of
graded climbs is still the only thing that closes it.

## How much a round trip is actually charged

The note on `Excursion.travel` said the trim understates a trip slightly.
Measured on a body that does nothing but go out and come back, charged
against everything it travelled: four laps of one and a half torsos come out
at 53 percent, three laps of one torso at 44, four laps of differing sizes at
35. Not slight, and not a property of one synthetic, since laps of differing
sizes cannot share a phase.

Three things take the rest, and all three are deliberate on their own: the
trim drops the travel inside the return radius at each end; the walk consumes
each span it finds, so the next search begins where the last came back rather
than where the next departure begins, which clips the front off the lap after
it; and a lap whose trimmed travel lands under `minimumTravel` is dropped
whole. A climber who went out and back all day would be told about half their
travel was round trips.

It understates and never overstates, which is the right way round for a cost.
The size of it is now written down and pinned.

## realclimb as a test anchor

Its five readings cannot be checked and will not be. What was worth doing is
making sure an unverifiable clip cannot quietly act as evidence.

`RoundTripEdgeTests` asserted that katie0676 and realclimb both still report
round trips, in one test, as though the two claims were the same kind. They
are not: katie0676's excursion was watched and realclimb's cannot be. The two
are now separate, the verified one covers climb0514 and katie0676, and the
realclimb test says in its name and its comment that it pins today's reading
rather than the truth of it, so a future correction that changes it is read as
something to look at rather than a regression to undo.

Everywhere else realclimb appears it is one clip in a sweep over all of them,
checking an invariant rather than a value: that no clip reports an impossible
limb, that raising a bar cannot add an excursion, that nobody holds an elbow
out. Those do not depend on knowing what the climber did.

## Why katie0675 is declined, which was being guessed at

The results screen tells a climber it could not see them and offers reasons.
Until now those reasons were guesses, and on the one clip in the set that is
actually declined, none of them was true.

katie0675 tracks 44 percent of its frames. It was filmed in the same gym, at
the same distance, with the same clutter in shot, as katie0676, which tracks
at 94. The climber faces the wall in the frames that track as well as in the
ones that do not. Nobody else is in shot. So "the phone was too far away",
"you were facing into the wall" and "another climber crossed the frame" all
fail to explain it.

Motion blur was the obvious next candidate and it is measurable, so it was
measured rather than assumed: mean neighbouring-pixel difference over the
climber, second by second. It is flat across the clip, 77 to 95, and if
anything runs the wrong way. The sharpest second, 4.0s, has 52 of 60 frames
with no body; 6.0s is blurrier and has none. Refuted.

What does separate them is how tucked up she is. Taking the bounding box of
the joints in torso lengths, the frames beside a tracking gap are less spread
than the frames well clear of one on every clip that has gaps: 3.21 against
3.95 on katie0673, 3.46 against 3.66 on katie0674, 3.80 against 4.09 on
katie0676, 3.58 against 3.79 on realclimb. And katie0675 is the most
compressed climb in the set in both columns, 3.14 and 3.18, against 3.66 to
4.09 everywhere else. A body pose model has far more upright open people in
it than balled-up ones.

A fourth reason was briefly added to that screen and has been put back. The
measurement stands and is recorded beside the copy, but it is a sentence a
climber reads, it rests on one clip, and the words are not mine to change
underneath whoever owns them. The wording that was tried is written down at
the copy, so taking it is one edit.

What is now known either way is that the three reasons on that screen are
incomplete: none of them explains the only clip in these fixtures that the
screen actually appears for.

`BLUR=katie0675 ./judge` and `POSTURE=1 ./judge <clips>` reproduce both.

## The flare: the geometry is checked, the hold is not

The flared-elbow finding never fires on this footage, and that was recorded as
one unverified thing. It is two, and they are now separated.

The geometry asks for the elbow to sit at least 0.35 torsos off the line from
shoulder to hand with the arm bent. The most elbow-out moment on each clip, by
that geometry: climb0514 0.66 at 17.53s, realclimb 0.56, katie0673 0.55,
katie0676 0.54, katie0672 0.52, katie0674 0.51. Every clip clears the bar
comfortably, so it is not a threshold nothing reaches.

The two largest were filmed. On katie0676 at 10.25s her left elbow is plainly
displaced out from the line between her shoulder and her hand while that hand
is on a hold. On climb0514 at 17.53s both elbows are winged out in the moment
before she pulls through to the purple hold. The measurement reads what it
says it reads.

So the silence comes from `flareHeld`, the one second the position has to be
held for, doing exactly what it is there for: these climbers pass through a
chicken wing and never sit in one. What remains unverified is that one second,
because no clip here contains a held one to set it against. One number, not
three.

`FLAREPEAK=1 ./judge <clips>` reproduces the table.

## Grip: the reason for not measuring it, checked by eye

`GripEngine` says Trace does not read fingers because a hand on a hold has
them wrapped over it and behind it. That was argued from hand-pose confidence
numbers and never checked against a picture, which is the same gap the flare
had.

So the pictures were cut out: a box about one torso across around each wrist,
which on these clips is a hand and the hold it is on, at eleven moments across
katie0673 and climb0514.

It holds. In every crop where the hand is on a hold, the fingers go over the
lip and the fingertips and last knuckles are on the far side. The thumb over
the index finger that defines a full crimp is behind the hold in all of them.
On climb0514 the crops are clear enough to count knuckles and still do not
show the joint the advice turns on. The limit is the hold being in the way,
not the camera and not the detector.

One thing the looking adds. An open hand is often legible: on a sloper with
the palm laid flat nothing is hidden and it reads as an open hand at a glance.
So the footage does carry open against closed some of the time, even though it
does not carry half crimp against full crimp. The caveat on screen says Trace
cannot tell one grip from another, which is slightly broader than the pictures
support. Nothing in the app attempts open against closed either, so narrowing
that sentence would be proposing a feature rather than fixing an error, and it
is left alone.

`HANDLOOK=clip:t1,t2 ./judge` renders the crops.

## Which round trip bar actually decides anything

Two bars stand between a departure-and-return and being reported: how far it
got from the point it comes back to, and how far it travelled. Only the first
had been measured.

Walking every span the search finds across the six clips, forty-two of them:

| | |
|---|---|
| kept | 5 |
| thrown out by both bars | 28 |
| thrown out by the amplitude bar alone | 9 |
| thrown out by the travel bar alone | **0** |

So `minimumTravel` has never decided anything here. The nine it would have
caught had already travelled 0.8 to 1.3 torsos and were thrown out for not
having gone anywhere. Every call on this footage is made by
`minimumAmplitude`, which is where the watching has been spent, so that was
the right place to spend it.

This is arithmetic over every span rather than a sample, so unlike the foot
bar it is not a conclusion that a closer look could overturn. What a closer
look could change is whether the kept ones are right, and those are the five
that have been filmed.

`minimumTravel` is not redundant in principle: the trim leaves travel at
least twice the amplitude less the return radius, which is 0.55 at the
current bar, so there is room between there and 0.8 for it to bite. It is
simply dormant, and `RoundTripEdgeTests.theTravelBarDecidesNothing` pins the
dormancy so that the day it wakes up is a day somebody hears about.

`WHICHBAR=1 ./judge <clips>` reproduces the table.

## How exposed the grades are to the cut points

The grade a climber sees is the cost put through the cut points and then
capped by the findings. The cut point values are the one part that cannot be
placed without a spread of graded climbs, so the hope was that the cap carries
most of the weight and the values decide less than they look like they do.

They decide more. Measured on all six clips, the grade shown is the grade the
cut points give, every time. The cap never lowers one. The only clip where it
binds at all is katie0674, where it says mixed and the cut points had already
said mixed.

And the costs sit close to the lines:

| clip | cost | grade | distance to the nearest cut |
|---|---|---|---|
| katie0673 | 0.024 | Very efficient | 0.126 |
| katie0672 | 0.079 | Very efficient | 0.071 |
| katie0676 | 0.235 | Efficient | 0.065 |
| climb0514 | 0.276 | Efficient | **0.024** |
| katie0674 | 0.319 | Mixed | **0.019** |
| realclimb | 0.494 | Inefficient | **0.014** |

That was first written up as the cut points deciding labels by a hair. That
overstated it, so the fragility was measured rather than described. Moving
every cut together:

| shift | labels that change |
|---|---|
| -0.06 | 1 of 6 (climb0514 to Mixed) |
| -0.04 | 1 of 6 (climb0514 to Mixed) |
| -0.02 to +0.01 | none |
| +0.02 | 2 of 6 (katie0674 to Efficient, realclimb to Mixed) |
| +0.06 | the same 2 of 6 |

The labels are not balanced on a knife edge. The cuts would have to be wrong
by more than about 0.02 before any climber saw a different word, and by 0.06
only two of six move.

Nor is the clustering near boundaries a symptom. The bands are 0.15 wide, so
a cost falling anywhere in one lands within 0.025 of a cut about a third of
the time by arithmetic alone. Three of six is a half, which with six clips is
what chance looks like. It is what banding does.

So the honest size of this: the cut points decide every label here, the cap
never overrides them, and they are inherited and unjustified, but they are
robust to the scale of error anyone would plausibly argue about. It is still
the largest open thing in the grading and only graded climbs close it. It is
not an emergency, and saying it was one was wrong.

`WHOGRADES=1 ./judge <clips>` reproduces the table, and
`GradeAgreesTests.theCapIsNotCurrentlyDeciding` pins the first half.

## What lowering the foot bar did to the high step message

Not noticed when it was made, and found by re-running the step films
afterwards. `TechniqueEngine.steps` and `MetricsEngine.footAdjustmentTimes`
share `footAdjustDistance`: below it a foot move is repositioning, above it is
a step. So moving it from 0.9 to 0.55 did not only remove two false
repositionings, it added those same moves to the step count.

On climb0514 the message went from "3 of 5 foot moves landed near hip height"
to "3 of 7", and the severity from costly to minor, because the share fell
from 60 percent to 43.

That is the right direction. The numerator is unchanged and all three high
steps are filmed. The two moves added to the denominator are real steps: the
one at 17.78s was cropped to the feet and is her right foot leaving the pink
hold for the grey one, and both land well clear of the band, 0.96 and 1.23
torsos below her hips. The old denominator was missing two real steps and the
share was correspondingly inflated.

The two the detector calls ordinary were filmed as negative controls, which
had not been done: at 12.31s her foot lands 0.86 torsos below the hips, plainly
under the band on the picture. A detector that called everything high would
have looked the same as this one until that was checked.

## Two dormant rules, pinned

`minimumTravel` on round trips and `beforeThrow` on high steps are both
constants with no footage behind them that currently decide nothing.

- Of the forty-two round trip spans across the six clips, none is rejected by
  the travel bar alone.
- Of the steps across the six clips, none near hip height is hidden by
  `beforeThrow`. Five are called high and none was suppressed.

`beforeThrow` is the more easily missed of the two, because it can only ever
hide a finding and never produce one, so nothing fails if it is wrong.
`RoundTripEdgeTests.theTravelBarDecidesNothing` and
`StepTests.theThrowRuleHidesNothing` pin both, so the day either starts
deciding is a day somebody hears about rather than a climber quietly being
told something different.

## The one finding that fires on no footage, and the bug under it

Four of the five findings fire on a clip whose video exists as well as on
realclimb: stepping too high on climb0514, bent arms on katie0674, the
lock-off on katie0673. "Weight hanging off your arms" fires only on realclimb,
so it is the single detector with no verified instance anywhere. Worth saying
precisely, because "realclimb's readings are unverified" is vaguer than the
truth.

Its measurement does exist on footage, below the bar, so it was chased. It
only measures while the climber is actually resting, and four of the six clips
have no qualifying rest at all. Two do:

| clip | rest | offset | resting frames measurable |
|---|---|---|---|
| katie0672 | 3.73-4.57s | 0.09 | 51 of 51 |
| katie0674 | 5.90-7.02s | **0.00** | **3 of 14**, needs 15 |
| realclimb | 20.41-21.61s | 0.88 | 73 of 73 |

katie0674's zero is not her hips being over her feet. `meanLateralOffset`
returns 0 when fewer than fifteen resting frames have both hips and both feet,
and only three of hers do.

That matters because zero then means two different things, and the results
screen reported both as "no rests". On katie0674 that line sits directly under
"Stops 1" on the same page. She rested for 1.1 seconds and the app said she
did not.

`StrengthEngine` already guards against it, excluding zero rather than calling
it excellent hips, and the deadpoint readout two lines below has always
distinguished nothing-measured from a zero. This line now does too: "Stops"
decides the wording, the offset only decides the number.

## The eight findings that never speak

Six of the fourteen findings fire somewhere in this set. The other eight never
do on any clip, and only one of them, the flared elbow, had ever had its
silence examined. A detector that cannot fire looks exactly like one that
correctly never does, so the remaining seven were measured.

| finding | needs | what the clips read |
|---|---|---|
| Hesitation | 35% of the climb still, 2+ stops | the most is 10% on a single stop |
| Wandering | > 0.28 of travel off-line | 0.04 to 0.20, katie0676 closest |
| Over-reaching | > 0.50 of reaches | 2/7, 0/3, 2/6, 1/2, 1/4 |
| Square hips | > 0.40 of reaches | 1/8, 0/3, 1/6, 0/2, 0/5 |
| Hips behind | > 0.50 of reaches | 0/7, 0/2, 0/5, 0/3, and 1/5 on realclimb |
| Flared elbow | 1.5s held | 0.00 everywhere; geometry verified separately |
| Lurchy | jerk against this climber's history | needs a history the fixtures do not have |
| Unopposed | swing total > 1.0 | bracketed and compression both live |

None is broken. Every share-based one produces real non-zero counts somewhere,
so the arithmetic runs; these climbers simply do not do those things often
enough. The zeros under Hips behind are genuine zeros out of seven, two, five
and three judged reaches, not missing data, and realclimb finds one in five, so
the detector can count.

Two things worth knowing that fell out of it.

The share bars run on very small denominators. climb0514 has seven judged
reaches, so over-reaching at 2/7 is 0.29 and two more reaches would carry it
past 0.50. These findings turn on one or two moves, which is not wrong but is
coarser than a share suggests.

katie0674 yields 0/0 on all three. It has no judged reaches at all, so those
findings cannot speak on it whatever she did. It is also the clip with 23
percent of frames carrying no body.

### A mistake made inside this audit

The first version of the hesitation row divided stops by moves, which is a
different detector's arithmetic, and made katie0672 read 0.37 against a bar of
0.33: a detector apparently above its threshold and refusing to fire. The real
condition is a third of the climb spent still across two stops or more, and
katie0672 is at 10 percent on one stop. The app was right and the instrument
was wrong, which is the fourth time that has happened today and the reason
every number here is printed with the quantity it came from.

`SILENT=1 ./judge <clips>` reproduces the table.

## Re-lifting, the last climber-facing number on footage that was unchecked

"12 percent of your height was gained twice" appears on katie0676 and had
never been traced. It comes from exactly one descent: 0.36 torsos given back
from 4.82s, regained by 6.08s.

That is the same physical event as its round trip at 4.47-6.06s, which was
filmed and confirmed: she stands up tall, reaches, and comes back down into
the same crouch. So the re-lifting number is verified by the same footage. The
engine already knows they are one movement, charges only the worse of the two,
and the caveat on the card says so.

The five zeros are real zeros, not silent ones. The largest drop in height
anywhere on each clip:

| clip | largest drop | reported |
|---|---|---|
| katie0672 | 0.07 | 0% |
| katie0673 | 0.11 | 0% |
| climb0514 | 0.22 | 0% |
| katie0674 | 0.28 | 0% |
| realclimb | 0.29 | 0% |
| katie0676 | **0.46** | 12% |

The band is 0.35, so one descent in six clips clears it. That is exactly what
the note on `reversalDeadband` says it is for: the ordinary dip of a rock-over
is not re-climbing.

One thing worth knowing about climb0514. Its round trip at 17.6-21.3s looks
like a big drop on film, and the re-lifting reading is zero. Both are right:
the excursion reaches 0.46 torsos from the point it returns to, but only 0.22
of that is height. She goes out as much as she goes down.

## Hanging about, which completes the five components

The last efficiency component never traced. It is non-zero on two clips and
both are now looked at.

katie0672 reports 10 percent of the climb not moving, from one rest at
3.73-4.57s. Filmed: her feet stay on the same two holds, her left arm stays
extended on the green hold, and her centre of mass reads between -0.010 and
+0.009 a second through the window. She is parked for eight tenths of a second
and then reaches. Correct.

katie0674 reports 11 percent from a rest at 5.90-7.02s. That span was already
filmed while chasing the between-moves defect, where it is the 1.6 seconds of
her standing on the wall shifting her weight. Correct, and it is the same span
whose hips reading turned out to be unmeasurable.

So all five components have been traced to footage on every clip where they
are non-zero:

| component | where it is non-zero | checked |
|---|---|---|
| Round trips | climb0514, katie0676, realclimb | the two with footage, filmed |
| Between moves | all six | worst move on each filmed; a defect found and fixed |
| Bent arms | katie0674, realclimb, and small elsewhere | katie0674 filmed |
| Re-lifting | katie0676 | traced to one descent, same event as its round trip |
| Hanging about | katie0672, katie0674, realclimb | the two with footage, filmed |

## The one label that looking harder does not settle

katie0676's three counted repositionings: 12.97s is her feet swapping left for
right on one grey hold and is plain. The other two, 8.66s at 0.35 torsos and
12.40s at 0.28, were re-filmed cropped to the ankles alone, which is the move
that resolved the 0.66 and 0.57 cases earlier.

It does not resolve these. Both are small adjustments inside one cluster of
adjacent footholds, and at that zoom the holds are small and partly under her
shoes. Whether each foot shuffled on one hold or stepped between two touching
ones cannot be read off the picture at any magnification.

That was then written up as a limit of a different kind: the pose data
carrying no hold positions, the holds too occluded to individuate, more pixels
not helping. That was wrong, and wrong in the usual way.

The holds are occluded because her foot is on them. Crop the same patch of
wall at a moment when she is somewhere else on the climb and they are plainly
visible. The clip is its own photograph of the route.

Both labels then resolve. At 8.20s her right foot is on blank wall between
holds; by 8.66s it is on the grey hold beside her left foot. She smeared and
then corrected onto the hold, which is exactly what "repositioned a foot after
placing it" means. At 12.40s her left foot shifts along one small grey hold
without leaving it. Both are real repositionings, so all three on katie0676
are verified.

`HOLDVIEW=clip:anchor:times` renders it. It should be the first thing tried
whenever a question is about holds rather than about bodies, and the ask for
route photographs that was briefly added to what-to-film-next has been taken
out again: the footage already answers it.

## "Most of it was X" moves with the weights on two clips

The efficiency card names the largest part of the cost. That is by
contribution, which is cost times weight, so the weights decide it. Which
component gets named, under seven weightings:

| clip | names | stable? |
|---|---|---|
| katie0673 | Between moves | every weighting |
| katie0674 | Bent arms | every weighting |
| climb0514 | Round trips | six of seven |
| realclimb | Round trips | five of seven |
| katie0672 | **Between moves** | only two of seven; five say Hanging about |
| katie0676 | **Round trips** | only two of seven; four say Between moves |

katie0672 is the clean case. Between moves and hanging about both read a cost
of 0.20: equally bad by their own measures. The sentence names between moves
purely because its weight is 0.18 against 0.12. Under equal weights, and under
four of the five single-weight variations, the climber would be told hanging
about instead.

Nothing here is false. It is the largest part of the cost by the definition of
cost the page is explaining, and the caveat under it says the grade is a
weighted summary rather than a measurement. But on a near tie the sentence a
climber reads is decided by a number nobody has justified, and that is now
recorded where the sentence is produced rather than left to be discovered.

## RouteScanner does not adjudicate foot placements, which was worth finding out

The clean-wall view settles whether a foot moved between holds by eye.
`RouteScanner` finds holds already, so the obvious next step was to do it
mechanically: pull a frame with the climber elsewhere, scan it, and ask which
detected hold each foot was on at each end of a move.

It does not work, for a reason that is about the tool's shape rather than its
quality. `detectHolds` takes one colour sample and returns the blobs close to
it, because what it is for is a climber tapping a hold to pick out a route of
one colour. Feeding it a point derived from pose gives it the wrong colour:
the ankle joint sits above the shoe, the shoe is what touches the hold, and
sampling at the ankle lands on leg or wall. Offsetting a third of a torso down
toward the shoe does not fix it either; both attempts sampled wall, #B5CACB
and #AEC2C3, and returned holds one and a half to three and a half torsos
away from the foot.

To do this properly the scanner would need a contact point rather than a
joint, and pose does not provide one. So the clean-wall view stays the method,
and it is a looking method rather than a measuring one.

Recorded because it is the kind of idea that looks obviously right and costs
an hour to find out otherwise.

## How often the elbow goes out, as opposed to how long it stays

"No held instance in any viewable clip" says the flare bar is not met. It says
nothing about how often the position happens, which is a different question
and one the footage can answer.

Every continuous stretch meeting the geometry, without the hand-stillness the
finding also requires:

| clip | stretches | share of the climb | longest |
|---|---|---|---|
| climb0514 | 3 | 0.5% | 0.08s |
| katie0672 | 3 | 1.6% | 0.07s |
| katie0673 | 5 | 2.7% | 0.15s |
| katie0674 | 7 | 2.6% | 0.08s |
| katie0676 | 13 | 6.6% | 0.38s |
| realclimb | 10 | 5.9% | 0.60s |

The finding wants one stretch of 1.0s and 1.5s in total.

Two things. Nothing comes within forty percent of the second, and that is
stronger than the 0.20s figure recorded elsewhere, because 0.20 is the
geometry together with the hand being still and this is the geometry alone.
So the bar is not nearly met rather than narrowly missed.

And there is real signal the finding passes over. katie0676 and realclimb
spend five to seven percent of their climbs with an elbow out, in a dozen
short bursts each, against half a percent on climb0514. Trace says the same
nothing to all of them. That is the design working as intended, since a
chicken wing is a thing you sit in rather than pass through, but the size of
what is being passed over is worth knowing before anybody decides the second
is the right bar.

`FLARESPAN=1 ./judge <clips>` reproduces it.

## Which grades actually move with the weights

The ranking moving matters to a climber only if the word on their screen moves
with it. It does, for half the set.

| clip | grade | under other weightings |
|---|---|---|
| climb0514 | Efficient | the same under every one |
| katie0672 | Very efficient | the same under every one |
| katie0673 | Very efficient | the same under every one |
| katie0676 | Efficient | or Very efficient |
| realclimb | Inefficient | or Mixed |
| katie0674 | Mixed | **or Efficient, or Inefficient** |

katie0674 spans three bands. The reason generalises and is the most useful
thing here: her cost is almost entirely one component, bent arms, sitting at
its ceiling of 1.00. A climb whose cost is concentrated in one measure is
maximally sensitive to that measure's weight; a climb with its cost spread
across several is not.

So the climbers most likely to be told something unstable are the ones with a
single dominant fault, which is also the group whose coaching is otherwise the
most clear-cut. That is worth knowing when the graded climbs arrive: they
should include climbs with one obvious fault and not only mixed ones.

## What the round trip bar does to a grade

The bar has been judged against the excursions it keeps and drops. What it
does to the word on a climber's screen had not been asked.

| bar | climb0514 | katie0676 | the other four |
|---|---|---|---|
| 0.35 | Efficient | **Mixed** | unchanged |
| 0.40 | Efficient | Efficient | unchanged |
| 0.45 | Efficient | Efficient | unchanged |
| 0.50 | **Very efficient** | Efficient | unchanged |
| 0.55 | **Very efficient** | Efficient | unchanged |

So the bar can sit anywhere from 0.40 to just under 0.50 without changing any
climber's grade, and 0.45 is in the middle of that window. That is a better
reason for the number than the event labelling was, and it is the kind of
reason that survives somebody disagreeing about an individual excursion.

It also says what setting it too high costs. At 0.50, climb0514 is told very
efficient, and climb0514 contains the drop-and-recover at 17.6-21.3s that was
filmed and is plainly a failed attempt and a recovery. Telling that climber
their climbing was very efficient is the concrete harm the bar exists to
avoid, and it is one notch away.

`TRIPGRADE=1 ./judge <clips>` reproduces it.

## Is realclimb load-bearing? No

Its five readings cannot be checked and will not be. The question that
actually matters is narrower than that and had not been asked: does any
constant that reaches a climber depend on it?

Re-running every measurement that set or justified a constant today, over the
five clips whose footage exists and with realclimb left out:

| measurement | with realclimb | without it |
|---|---|---|
| round trip spans rejected by the travel bar alone | 0 of 42 | 0 of 30 |
| excursions kept at the bar | 3 | 2, and both are the filmed ones |
| the band below the bar | tops out at 0.37 | tops out at 0.35 |
| worst elbow-out per clip | 0.51 to 0.66 torsos | 0.51 to 0.66, same five |
| counted foot repositionings | 0.21 to 0.66 | 0.21 to 0.50 |
| steps hidden by beforeThrow | 0 | 0 |

Nothing moves. Every constant set or defended today rests on clips that can be
watched: the round trip bar on climb0514 and katie0676, the foot bar on
katie0676 and katie0673, the flare geometry on katie0676 and climb0514.

The cuts and the weights are the one place realclimb is one voice of six, and
the conclusions there survive dropping it too: labels are still stable to
plus or minus 0.01, and katie0674 and katie0676 still move under reweighting
without it.

So realclimb's unverifiability is a limit on what the test suite can prove,
not on what a climber is told. It remains worth having, because it exercises
several detectors harder than anything else here, and
`realclimbStillReadsTheSameAlthoughNobodyCanCheckIt` already says its pin is
about today's reading rather than the truth of it.

## How far the grade instability actually reaches

The weights move the grade on three of six clips. An unstable number that
drives advice is a different thing from an unstable number that is only
displayed, and that had not been traced.

It is only displayed. Every use of the efficiency grade outside
`EfficiencyEngine` is in `EfficiencyBadge`: the word, the tint, the five dots
and the accessibility label. Nothing else reads it.

What a climber is told to do comes from somewhere else entirely:

| what they see | where it comes from |
|---|---|
| which fault is named | `FindingEngine`, from the metrics |
| the moment to watch | the finding's own window |
| the drill | `finding.kind.drill` |
| the focus across climbs | `FocusEngine`, from `climb.findings.first` |
| strengths | `StrengthEngine`, from the metrics |

All of those rest on findings and measurements checked against the footage.

So the weights and cut points decide a summary word and the dots beside it.
They do not decide which fault a climber is shown, which moment they are sent
to watch, or which drill they are given. That does not make an unstable word
harmless, because they read it, but it bounds what is at risk.

## "3 of 7" filmed in full, numerator and denominator

When lowering the foot bar took climb0514's high step message from "3 of 5"
to "3 of 7", the three high steps had been filmed and the two new members of
the denominator had not. A denominator nobody has looked at is half an
unchecked claim: the share, and therefore the severity, depends on it.

All seven are now filmed, with the hip line and the band drawn on every frame:

| at | below hips | called | what the film shows |
|---|---|---|---|
| 6.99s | **0.41 above** | high | foot leaves a low hold and lands above her hips |
| 10.38s | 0.13 | high | lands at hip height on the start hold |
| 15.05s | 0.15 | high | lands at just below hip height on the purple hold |
| 12.31s | 0.86 | ordinary | lands plainly under the band |
| 16.58s | 0.46 | ordinary | outside the band on the geometry alone; the throw flag is redundant here |
| 17.78s | 0.96 | ordinary | right foot to a new hold, well under the band |
| 21.20s | 1.23 | ordinary | left foot to a new hold near the top, far under the band |

So the message is checked end to end: three steps land at or above hip height
and four land clearly below, which is what "3 of 7 foot moves landed near hip
height" says.

## Both dynamic moves, not one

"On 2 of 2 dynamic moves your hand arrived early" names a count, and only one
of the two had been filmed. Filming the other, and then the first properly,
separated them.

The second, at 8.74s, is textbook. Her right wrist decelerates from 4.85
torsos a second to 0.60 and settles, and the film shows her coil and the arm
extend from 61 to 179 degrees straight into the purple hold with the centre of
mass still rising. Its 167ms offset means what it says.

The first, at 18.08s, is not. Her left wrist reads slow at 17.83, moves at up
to 2.87 torsos a second from 17.91 to 18.07, then settles. The film has that
arm already extended on the hold at 17.75, dipping to 152 degrees at 17.98 and
back to 176 at 18.10. So the measured contact is a hand re-settling on a hold
it had already reached, not an arrival, and its 417ms is part timing error and
part settle. Whether she adjusted on the hold or the tracker wandered cannot be
told at this size.

The finding is still right: both catches happen while the body is rising, so
"2 of 2" holds, and the earlier film of the first move confirmed the rise. But
the millisecond figure a climber sees, the mean of 417 and 167, is likelier to
be high than low, and that was not knowable from the move that had been
watched.

The point generalises past this finding: filming one member of a count checks
the finding fires, and filming all of them checks the number.

## The fix for the deadpoint bias, tried and refuted

A hand thrown to a hold crosses a distance; a hand re-settling where it
already is does not. So a floor on how far the hand came should separate the
clean catch at 8.74s from the suspect one at 18.08s.

It does not. Every hand settle on climb0514, by how far the hand came:

| at | came | peak speed | counted as dynamic |
|---|---|---|---|
| L 18.08s | **1.52 torsos** | 10.0/s | yes, the suspect one |
| R 8.74s | **1.54 torsos** | 10.7/s | yes, the clean one |
| L 3.84s | 2.27 | 12.4/s | no |
| L 11.48s | 2.49 | 15.7/s | no |
| R 14.23s | 0.35 | 13.5/s | no |
| R 20.50s | 0.27 | 2.8/s | no |

1.52 against 1.54. They are the same event by both measures, and no floor
separates them. The existing floor of 0.25 is nowhere near either.

So the likelier explanation is the one the footage suggested: the left wrist's
tracked position wanders between 17.9 and 18.07 while the arm is visibly
extended on the hold, and the settle is detected late because of it. That is
tracking quality rather than a classification error, and no threshold in the
analysis fixes it.

One figure worth keeping for when realclimb's footage turns up: its second
dynamic move came 0.31 torsos, just over the floor, against 0.95 for its first
and 1.5 for both of climb0514's. That is the contact to watch first.

## How precise the deadpoint millisecond figure is, which is not very

Speed is not the only way to ask when a hand landed, and it has two opposite
faults: late when the tracked point jitters, early when the hand decelerates
into the hold. Two alternatives were measured against it. One asks when the
wrist stops spreading about its own short-window median, which a jittering but
stationary point passes and a travelling one does not. The other takes where
the wrist comes to rest and walks back to the first frame within a tenth of a
torso of it.

| contact | apex | by speed | by spread | by resting place |
|---|---|---|---|---|
| climb0514 L, the suspect one | 17.66 | **+417ms** | **+50ms** | **+317ms** |
| climb0514 R, the clean one | 8.58 | +167ms | +83ms | +50ms |
| realclimb L | 16.44 | +200ms | | +117ms |
| realclimb R | 16.44 | +33ms | | **-83ms** |

So the honest statement is not that the figure is biased high. It is that the
landing time of a hand is not determinable from this data to better than about
a hundred milliseconds, and on a noisy contact not to better than its own
size. One of realclimb's even crosses zero.

Nothing was changed. Swapping one defensible definition for another would move
every number without making any of them more true, and the resting-place
version flips that sign.

What it bears on: the results screen showed this to the nearest millisecond,
which asserted three digits of a number good to about one. That is corrected.
It now reads in tenths of a second, 0.3 s off rather than 292 ms off.

That was first set aside as a product decision, which was wrong. Choosing
whether to show a number at all is a product decision; showing one to more
digits than it has is overclaiming accuracy, and this is an audit of whether
the feedback is accurate. The figure and the detector are both unchanged, and
only the number of digits claimed is.

## The card said one thing and drew another

The efficiency card names the largest part of the cost in a sentence and
draws a bar for each part. The sentence used the contribution, cost times
weight. The bars used the cost alone. On two clips they disagreed, visibly.

| clip | sentence names | its bar | longest bar |
|---|---|---|---|
| climb0514 | Round trips | 0.454 | Round trips 0.454 |
| katie0674 | Bent arms | 1.000 | Bent arms 1.000 |
| realclimb | Round trips | 0.684 | Round trips 0.684 |
| katie0672 | Between moves | 0.198 | **Hanging about 0.203** |
| katie0676 | Round trips | 0.332 | **Between moves 0.447** |

katie0676 is the plain case: "Most of it was round trips" sitting above a
chart whose longest bar belongs to between moves, by a third again. A climber
reading that page sees a claim contradicted by the picture under it. The
sentence is true of the cost; it is not true of what was drawn.

The bars were changed to draw the contribution. Then the card was rendered,
and the change turned out to trade one oddity for another.

With contribution bars, round trips has the longest bar on katie0676 and its
own label reads "12% of your travel ended where it began" while the bar below
it reads "20% of your travel was not toward the next hold". Same units,
directly comparable, and the smaller number has the longer bar. The sentence
and the chart now agree and the chart and its own labels do not.

One of the three always disagrees, because each row shows two quantities and
the bar can only be one of them. The change was reverted: the card is back to
cost bars, which is the state the screen was designed in, and both options are
written down beside the code.

Then a third look found the fact both earlier passes had missed. The rows are
already ordered by contribution: `EfficiencyEngine.read` ends with
`parts.sorted { $0.contribution > $1.contribution }`. So the list is ranked by
one quantity and drawn by another, and on katie0676 the first row's bar is
visibly shorter than the second's.

That tilts it. A bar chart contradicting its own sort order is a plainer fault
than two rows that happen to share units showing a smaller percentage with a
longer bar. With contribution bars the order, the bars and the sentence would
all agree, and the labels would stay what they are: facts in mixed units,
degrees and percentages of different things, rather than a ranked series.

So the bars now draw the contribution, and the card was rendered again to
check: the bars descend in step with the rows, and the sentence names the row
with the longest bar.

This moved twice before settling, which is worth being straight about. The
first change was made without rendering and introduced the units oddity. The
revert was right at the time, because the oddity was real and unseen. The sort
order is the fact that settles it, and neither earlier pass had it: a ranked
list whose bars contradict the ranking is a plainer fault than two rows that
happen to share units. Deferring to avoid looking indecisive would have left
the plainer fault in place.

What remains, and is now the only inconsistency on the card: where two rows
share units the smaller number can carry the longer bar, as 12% does over 20%
on katie0676. The labels are facts in mixed units rather than a series, so
this bites only when two happen to match.

## A sweep of the results page for things that disagree with each other

Both of today's outright falsehoods were on the page rather than in the
measurements: "Stops 1" above "no rests", and "most of it was round trips"
above a chart whose longest bar was something else. Neither needed footage.
So every number the page puts on one screen was laid out side by side and
read for pairs that contradict.

`READOUTS=1 ./judge <clips>` prints it. The two known ones are fixed and the
sweep finds no third falsehood. It does find two places where the page shows
two scopes of one thing without saying so, which are judgement calls rather
than errors:

**katie0673** reads "Static elbow 150 degrees" beside "You held a bent arm
still on its hold for 2.5 seconds". Both are right: the readout is the
straighter of the two arms averaged over still frames, which is the arm
holding her up, and the lock-off is about the other one. Nothing on the page
says which arm either number is about.

**realclimb** reads "Static elbow 120 degrees" beside "At 0:12 your arms sat
at about 46 degrees". Also both right: one is the average over every still
frame of the climb, the other is the worst stretch. Nothing says so, and the
two look like they disagree.

Neither is false, so neither was treated as a correction. But `Readout`'s
`hint` is documented as "a note on how to read the number. Not a judgment",
which is exactly this, and a note saying what the number already is adds no
claim about the climber. So the static elbow row now carries one: "the
straighter arm, averaged while still".

That settles both at once. On katie0673 it says why 150 sits beside a bent
arm, because they are different arms. On realclimb it says why 120 sits
beside 46, because one is an average and the other a moment.

## Round trips and between moves share travel, which nothing said

The card shows "12% of your travel ended where it began" and "20% of your
travel was not toward the next hold" on adjacent rows. Whether those two
numbers can be compared had never been asked.

They cannot. Weighting each counted move's detour by how much of it falls
inside a reported excursion:

| clip | round trips | between moves | of the between-moves detour, inside an excursion |
|---|---|---|---|
| climb0514 | 16% | 17% | **35%** |
| realclimb | 24% | 18% | 21%, 1%, 1% across its three |
| katie0676 | 12% | 20% | 7% |

So the two percentages are not disjoint shares of travel. They count some of
the same movement, cannot be added, and are not a ranked series. That is a
time overlap weighted by detour rather than proof that the same inches are
charged twice, so it is a signal and not a settled figure.

Two things follow.

It defuses the bar oddity on katie0676. The bars need not follow those two
labels, because the labels were never comparable; the bars follow the
contribution, which is what the rows are ordered by and what the sentence
names.

It looked like a gap in the family mechanism, and measuring the travel
instead of the time showed it is not.

"35 percent of the between-moves detour" is a percentage of the small number.
The travel itself, taking the steps that lie inside an excursion and also
carry part of a move's detour:

| clip | round trips charge | between moves | both |
|---|---|---|---|
| climb0514 | 2.15 torsos | 0.12 | **0.04** |
| realclimb | 5.41 | 0.25 | 0.06 |
| katie0676 | 1.29 | 0.06 | 0.00 |

Four hundredths of a torso on climb0514: 30 percent of the small number and 2
percent of the large one. Quoting the first was the misleading way to say it,
and that is corrected.

So the families stay separate. Merging them would discard a mostly
independent measure to avoid a two percent overlap, and on katie0676 the
overlap is nothing at all. The question is closed rather than left open.

## Could the weights come from the energy measurement? No

Trace measures work against gravity, gross and net, and the difference is
work that raised nobody. If the five components could be expressed in joules,
the weights would follow from physics rather than from taste, and the biggest
open item would close without any graded climbs.

They cannot. That difference is gravitational and vertical, so it is exactly
the re-lifting component and nothing else.

climb0514 shows the limit in one line. It has a verified round trip at
17.6-21.3s, 2.15 torsos travelled for nothing, filmed and confirmed. Its
re-lifting reads **zero**, because the excursion is mostly sideways: she goes
out as much as she goes down. The energy measure sees none of it. Between
moves, bent arms and hanging about are not gravitational work at all.

So the one objective quantity available speaks to one of the five weights and
is silent on the other four. That is the same reason the caveat on the card
says the grade is not a measurement of energy. There is no shortcut hiding in
the physics, and the weights still need a dozen graded climbs.

## A held chicken-wing does exist in the set, and the stillness test under it counts frames

Two claims from earlier in this file were wrong, and the second is a defect
that is still open.

The first claim was that no clip in the set contains a held chicken-wing, so
the flare detector's hold requirement had nothing to fire on. That was read
off a sweep that required *continuous* frames above the geometry threshold.
The detector does not require that: `spans(in:minimum:holds:)` tolerates gaps
up to `TechniqueEngine.tolerance`, which is 0.30s. Re-running the sweep
through the detector's own `spans` on the geometry alone, with `FLARESPAN2`:

    katie0676   5 spans, longest 1.25s at 10.20s   (needs 1.0s)

katie0676 holds a chicken wing for 1.25 seconds at 10.20s, which is the same
moment that was filmed and confirmed by eye earlier. So the geometry is there
and the hold requirement is satisfied; whatever stops the finding, it is not
the absence of the position in the footage.

What stops it is the stillness test. `TechniqueEngine.stillHand` measures
wrist speed **frame to frame** and compares it against
`ReachEngine.settleSpeed`. ReachEngine explicitly refuses to do that, and
says why in its own comment: at 60fps a genuinely still hand reads over a
torso per second of frame-to-frame noise, nearly three times that bar. So the
threshold is being applied to a quantity it was not calibrated for, and the
test almost never passes. Measured over katie0676 10.20-11.45s, 75 frames
(`STILLBUG`):

    still frame to frame     1 frame   (1%)
    still over a window     13 frames  (17%)

That is the fifth instance in this file of counting frames where time was
meant.

**The one-line fix is wrong and was reverted.** Swapping `stillHand` to
`ReachEngine.windowedJointSpeeds` fails ten test cases, because `stillHand`
is shared with the **lock-off** detector:

  - `HeldPositionTests.nobodyHoldsALockOff` finds held lock-offs of 1.38s,
    3.17s and 1.00s on clips that had none.
  - `InjectedFaultTests.aRealLockOffIsFoundOnTheClipAsRecorded` loses its
    lock-off entirely: `lockOffs: []`, `longestLockOff` nil.
  - `WhatAClimberSeesTests.nothingAClimberReadsHasChanged` changes
    climber-facing output on three fixtures.

The third of those is the signal that matters. A windowed speed is the more
honest measurement *and* it makes a verified-real lock-off disappear, which
means the lock-off detector is tuned around the broken stillness test rather
than independently of it. Changing the shared helper moves two detectors at
once and cannot be judged from one of them.

So the defect is real, the fix is not one line, and the working tree was left
clean at the measurement rather than at a guess. What it needs: separate the
stillness question for the two callers, or recalibrate `settleSpeed` against
windowed speed and re-derive the lock-off thresholds with it, and in either
case film the three new lock-off windows and the lost injected one before
accepting any of them. Do not update the snapshot without watching the
windows it names.

## The lock-off finding said the climber was still, and both times she was moving

`LOCKMOVE` runs the shipped detector and then measures what the climber's
centre of mass did during each span it reported. Both of the two lock-off
findings in the whole fixture set:

    katie0673   1.51s for 2.50s   com 1.45 torsos net, 1.79 along its path, +0.50 of height
    realclimb  10.30s for 3.98s   com 1.44 torsos net, 4.49 along its path, +0.22 of height

The sentence was "You held a bent arm still on its hold for 2.5 seconds."
She travelled a torso and a half and gained half a torso of height while it
said she held still. On realclimb the centre of mass covers four and a half
torsos of path inside a window called still.

**The first conclusion drawn from that was wrong and is worth keeping.** It
looked like a detection bug, so the lock-off predicate was given a
body-stillness requirement on top of the hand-stillness one, using the same
`MetricsEngine.windowedSpeed` against `stillSpeed(torso:)` that `pauses`
uses. Both findings vanished, which looked like a fix, and
`InjectedFaultTests.aRealLockOffIsFoundOnTheClipAsRecorded` failed, which was
the correction: that test's comment records somebody watching this exact
window and writing down what they saw, *"her hands stay on the same pink hold
with the left arm bent while she walks her feet up underneath"*. Filming
katie0673 1.4-4.0s with `WINDOWFILM` shows the same thing, and the com is
rising in seven tiles of ten.

A lock-off does not mean the climber is static. Locking off is what you do
*in order to* move: you hold the arm bent and position while the other hand
reaches or the feet walk up. Requiring a still body does not make the finding
more accurate, it deletes the position the finding is named after. The
detector was right and the body-stillness change was reverted.

What is wrong is the sentence. The detector measures the hand, not the
climber: `stillHand` on the wrist, the elbow bent, and the other hand moving
or the other arm hanging. None of that is a claim about the body, and the
copy made one. It now reads:

    Your arm stayed bent with the hand still on its hold for 2.5 seconds.

which is the three things actually measured and no fourth thing. The cost
being named, an arm bent for two and a half seconds, is true whether or not
the feet were moving, so nothing about the advice changes.

Two harness modes came out of this and are worth keeping:

  - `LOCKWIN=1 ./judge <clips>` lists every bent-and-still run past half a
    second under frame-to-frame stillness and under windowed stillness, so
    the two readings can be compared window by window.
  - `LOCKMOVE=1 ./judge <clips>` runs the shipped detector and prints what
    the centre of mass did during each span it reported.

`LOCKWIN` also makes the earlier stillness defect concrete: under
frame-to-frame stillness not one run on any clip reaches 0.6 seconds, yet the
app reports a 2.5s and a 4.0s lock-off, because `spans` merges across 0.30s
gaps. The reported spans are built out of sub-half-second fragments of a
stillness test that is being read at the wrong timescale. That is still open,
and it is still not a one-line fix, for the reasons in the section above.

## The stillness defect, closed: an untracked hand was the missing piece

The section above left the frame-to-frame stillness bug open because the
one-line fix failed ten cases and could not be judged from one detector. It
is closed now, and the reason the one-line fix failed is itself the second
half of the defect.

Swapping `stillHand` to a windowed reading made katie0673's lock-off vanish
rather than lengthen, which made no sense until the predicate was read
properly. A lock-off is only a lock-off if the other hand is doing
something, and the detector tests that with the same stillness series. So
the noise was working in both directions at once: it suppressed the hand
that had to be still, and it manufactured movement in the hand that had to
be moving.

`BOTHHANDS=clip:start:end ./judge` prints both wrists over a window under
both readings. Over katie0673 1.5-4.0s, the window the app called a 2.5
second lock-off:

    left wrist missing 95/150 frames, right missing 4/150
    windowed:         left still 17/150, right still 82/150, both still 14/150
    frame to frame:   left still  4/150, right still 59/150

The left wrist is not tracked in 63 percent of the frames. The predicate fell
straight through from "not still" to "moving", so an untracked hand was the
entire evidence that she was locking off rather than resting. The code
already names this exact distinction one line further down, for the other
arm's angle: *unknown rather than bent*. The same was not done for the hand.

So two changes, and both were needed to make either safe:

  - `stillHand` measures over a window, which is what `ReachEngine.settleSpeed`
    was set for, with a presence check because `windowedJointSpeeds` returns
    zero for a joint it never saw and zero reads as perfectly still.
  - the lock-off predicate returns false where the other wrist is untracked,
    because an unknown is not a finding.

**What changed for a climber.** Exactly two things, across the whole fixture
set: both lock-off findings are gone, the two whose windows `LOCKMOVE` showed
the climber travelling through. Every efficiency cost is unchanged to three
decimals on all six clips, and every other finding is unchanged. katie0673
now shows nothing at all, which agrees with its own efficiency reading of
very efficient at 0.024.

**The finding is silent, not dead.** `InjectedFaultTests` injects one again.
It cannot be injected into katie0673, because no window there has a wrist
both tracked and moving for the 2.5 seconds required, so it goes into
climb0514 from 13.9s, inside the stretch where its right hand really is
moving from 13.70 to 16.98s: the left hand is frozen on its hold and that
elbow bent to 70 degrees, and nothing else is touched. The detector finds it.

That test had previously been changed to run on katie0673 as recorded, on
the strength of somebody watching 1.55-4.00s and writing *her hands stay on
the same pink hold with the left arm bent while she walks her feet up
underneath*. That description is accurate and it describes a rest: hands,
plural, on one hold. `WINDOWFILM=katie0673:1.4:4.0:10` shows it.

**The chicken wing still does not fire, and that is now the right answer.**
katie0676 holds the geometry for 1.25s from 10.20s, past the 1.0s bar, but
over those 75 frames the hand is still in 13 of them. It is an elbow that
goes out while the hand is moving, which is not the held position the finding
names. The finding is waiting on footage of somebody holding one, which is
in `docs/what-to-film-next.md`.

`HeldPositionTests.nobodyHoldsALockOff` is now
`whatKeepsTheLockOffQuietIsTheOtherHand`, because its old claim was an
artefact of the same bug: bent-and-still runs do occur once stillness is read
properly, and three go past a second. What keeps the finding quiet is the
other hand being still as well, or not tracked at all. It asserts both halves,
so a change that makes this fire has to be a change to one of them.

## The deadpoint finding was reading a landing half a second after it happened

climb0514 was being told "On 2 of 2 dynamic moves your hand arrived early,
still driving upward into the hold." Filmed, that is wrong, and the reason is
the same shape as the stillness bug: a frame-to-frame reading compared
against a bar set for a windowed one.

`WINDOWFILM=climb0514:17.45:17.95:10` shows her left hand reaching the purple
finish hold between 17.61s and 17.66s, and the apex is at 17.66s. She timed
that deadpoint almost exactly. The app put the landing at 18.08s and called
it 417ms off.

`ReachEngine.settles` reports a landing where a *windowed* speed first goes
quiet, which is late by about the window, and then tries to recover the real
moment by walking back through frames whose *frame-to-frame* speed is under
`settleSpeed`. The comment there predicts the failure, in its own words: on a
noisy clip "nothing is below the line to walk back through and it stays where
the window put it." Nobody measured it. `CONTACT=clip ./judge` does:

    the walk-back moved 0 of 11 contacts on climb0514
    every contact reported late, by 100ms to 433ms

It works on synthetic frames, which have no noise, and never on real ones.

**Two questions had been sharing one index.** Whether the hand stopped is
confirmed by the window staying quiet for `settleSeconds`. When it stopped is
a different question. The walk-back moved both at once, so fixing the
timestamp by moving the index also moved the start of the confirmation and
quietly relaxed the gate: done that way, katie0674 went from 0 reaches to 5
and katie0676 from 3 to 8. So the two are now separate. The gate is read from
where the window went quiet, exactly as before, and the landing is reported
as the first frame the hand got within a hand's width of where it came to
rest, scanned forward from the launch. Position has no noise floor to clear.
Reach counts are unchanged or up by one; landings move earlier by 100 to
433ms.

climb0514's two throws now read 17ms and 50ms from the apex instead of 417ms
and 167ms, and the finding goes silent, which is the right answer for a
climber who caught both at the top of the arc.

**A guard that was wrong, and what replaced it.** The landing fix also
promoted a third span on climb0514 to a dynamic move: the left hand at 8.61s.
The first attempt at excluding it asked that a dynamic move gain height. That
is the wrong question, and the suite said so: `throwWithCatch` moves its hand
horizontally, and a sideways dyno is still a dyno. The right question is
whether the throw was watched at all. `GAPS=clip ./judge`:

    left  17.30 -> 17.65   tracked  22/22 (100%)   longest gap 0
    right  8.34 ->  8.63   tracked  18/18 (100%)   longest gap 0
    left   8.28 ->  8.61   tracked  15/21  (71%)   longest gap 6 frames
    left   9.66 -> 11.33   tracked 40/101  (40%)   longest gap 57 frames

The two throws the finding rests on are tracked in every frame. The one that
appeared is missing six in a row across the middle, so its travel is inferred
over the gap rather than measured, and the wrist is 1.10 torsos from its
resting place at 8.49s and 0.087 at 8.61s. A finding that tells a climber
their hand was a tenth of a second early needs the hand to have been visible,
in full, so that is what it now asks.

**A fixture that could not contain its own event.**
`DeadpointDirectionTests.throwClip` ran 70 frames and had the late case land
at frame 55. Confirming a landing takes `settleSeconds`, which is 0.20, or 12
frames at sixty a second, and 55 plus the window plus twelve is past the end.
It used to pass only because the walk-back moved the count earlier, which it
manages on noiseless synthetic frames and never on real ones. The clip grew
to 96 frames rather than the gate shrinking. Its three assertions are
unchanged.

## The move count the foot finding divides by is about a third of the moves

Counted by eye off `WINDOWFILM=katie0676:3.1:9.9:10`, she makes about six
hand moves in those 6.8 seconds, roughly one every 1.1 seconds, working up
the blue volume. `REACHCOUNT` finds four reaches in the whole 13.4 second
ascent, and `FindingEngine.secondsPerMove` assumes one move every three
seconds. The detector and the constant undercount together, which is what the
comment beside them means by saying the two rates are the same rate.

This reaches the climber twice. The severity is a rate per move, and the
sentence used to print the count: "You repositioned a foot after placing it 3
times across 3 moves", on a climb with about eleven.

Only the sentence is changed, and deliberately only the sentence. The bars
for the rate were set against the same undercounted move, so correcting the
denominator without them would not make the finding more accurate, it would
silence it. The number that is read by a person is now the one that is
measured: the duration. The rate and its bars are left as an empirical pair
and written down here as such.

That is an open item, and the clean fix is to the reach detector rather than
to either number. katie0674 is the sharpest form of it: zero reaches on a
thirteen second climb, so its foot rate falls back to the clock entirely.

**What changed for a climber, across all six clips.** climb0514 loses the
deadpoint finding, katie0676 loses the imprecise-feet finding, and every
efficiency cost is unchanged to three decimals: 0.276, 0.079, 0.024, 0.319,
0.235, 0.494. katie0676's foot finding went quiet because the landing fix
found it a fourth reach and the rate fell just under its bar, which is the
right direction for a climb whose true rate is nearer three in eleven, but it
is a threshold crossing rather than a measurement, and it is recorded that
way rather than claimed as a verification.

## The cues on the clips that have footage, checked one at a time

The efficiency ratings and the remaining findings had never been looked at,
only confirmed to be unchanged by other work. Everything on a clip whose
video is in the repo has now been filmed. Nothing below changed any code.

**katie0674, bent arms while static, DOMINANT.** "At 0:07 your arms sat at
about 83 degrees while you were still, for 1.0 seconds."
`WINDOWFILM=katie0674:7.4:8.8:10` shows both arms folded through the whole
strip, hands at shoulder height, elbows out. The per-tile angles run 51-62 on
the left and 77-85 on the right, and `holdingElbow` reports the straighter
arm, which is where 83 comes from. Her body barely moves: the centre of mass
runs between -0.016 and +0.006 torsos a second across ten tiles, and her
position on the wall is almost identical in the first tile and the last.
Accurate, including the word still, which is the word the lock-off finding
got wrong.

That also verifies the efficiency component behind it, bent arms at 1.00,
which is 0.180 of katie0674's 0.319 and the reason the climb reads Mixed.

**climb0514, stepping too high, 3 of 6.** `STEPFILM` writes a strip per step.
All three flagged steps are real: at 6.99s her right foot comes off low and
lands with the knee tucked and the foot level with or above the hip line
(reported 0.41 torsos above the hips); at 10.38s and 15.05s a foot comes from
low to a hold just under hip height (0.13 and 0.15 below, against a bar of
0.35). The four not flagged sit at 0.46, 0.86, 0.96 and 1.23, nowhere near
the line.

The denominator was spot-checked rather than established: over
`climb0514:11.8:17.8` the engine reports four steps and about four is what
can be counted by eye, so there is no sign here of the kind of undercount
the reach detector has. That is one six-second window, not the whole clip.

**katie0676, round trips, 12 percent of travel.** The single excursion is
4.49-6.03s, 1.23 torsos, and it is 0.096 of her 0.238, the largest part of
her rating. `WINDOWFILM=katie0676:4.3:6.3:10` shows her reach up the blue
volume with her left hand while the centre of mass rises through three tiles,
then come back down through five, ending at about the height she left, then
go again. Travel that ended where it began, which is what the component says.

## The round trip on climb0514 is real, and the ascent must keep it

This one was nearly deleted, and the test that stopped it was doing its job.

`ascentTop` decides where the climb is cut, and everything downstream can
only charge for what is inside that cut. It stood at a tenth of a torso below
the peak height. Widening it to a fifth looked well founded: the comment on
`reattemptDepth` records that across these six clips the deepest the body
dips between its first and last moment near the peak is a fifth of a torso,
so a tenth is narrower than the settling band and finds whichever moment of
the settling is highest rather than the first arrival. On climb0514 it moved
the cut from 22.73s to 18.32s, and `TOPS` shows that is the only clip it
moves by more than 0.7 seconds.

It also took climb0514's round trip with it: 16 percent of her travel and 46
percent of her whole efficiency cost, and the rating went from Efficient at
0.276 to Very efficient at 0.118. The story fitted. She catches the hold
tagged Finish at 17.65s, and from 18.3s she is hanging off it with her feet
cut loose, swinging inside a band a fifth of a torso wide for four seconds,
with her highest instant at 23.28s in the middle of the swing. Being charged
for swinging on a finished route is exactly the kind of thing this file is
for.

`RoundTripEdgeTests.theVerifiedExcursionIsReported` failed, and its comment
said somebody had already watched that window and called it real. So it was
filmed to the end of the clip rather than argued about, which needed the
harness run with the cut disabled because the filmstrip trims to the ascent
too.

She had not finished. `WINDOWFILM=climb0514:21.3:25.9:10` shows her still
hanging off the purple hold with one hand at 21.3s, bringing her right hand
up over the next second and a half, matching the hold at about 22.8s, then
downclimbing and dropping to the mat at 25.4s. A crop of her hands at 19.5s
and 21.0s shows the right hand on a pink hold, not on the finish. The four
seconds the widened cut would have thrown away are the hardest part of the
climb, and the swinging in them is the most wasted travel in it.

So the tolerance is back at a tenth and the reasoning is written beside it.
The settling-band argument is sound and does not apply to a climber who is
still working, and nothing in the geometry told the two apart: only watching
the rest of the clip did.

Two things worth keeping from it. `TOPS=1 ./judge <clips>` prints where each
ascent is cut against the first arrival at the top at several tolerances, and
`TAIL=clip:from:to` prints height above the lowest point, which is how the
four-second plateau was found. And the rule the near miss suggests: when a
change deletes a finding that a comment says somebody watched, watch it again
before believing the change.

## The foot finding was asking the wrong engine how many moves there were

katie0674 reports zero reaches on a thirteen second climb, which was listed
here as an open oddity. It is not an oddity, it is two questions sharing an
answer.

`ReachEngine.read` answers: which hand moves are big enough to attribute a
body-versus-arm share to. It keeps only those past `comparableTravel`, which
is 0.7 torsos, and then returns `nil` entirely if fewer than
`minimumReaches`, which is 3, survive. katie0674 has four hand landings, and
they travel 0.67, 3.21, 0.91 and 0.47 torsos. Two clear the bar, three are
required, so the whole reading is nothing, and the imprecise-feet finding
silently fell back to counting against the clock.

The feet question is different: a foot placement serves a hand move whatever
its size. So the denominator is now hand landings. `MOVES=1 ./judge <clips>`
prints both:

    climb0514  21.8s   landings 10 (2.2s each)   attributable  8
    katie0672   8.2s   landings  4 (2.0s each)   attributable  4
    katie0673  15.8s   landings  6 (2.6s each)   attributable  6
    katie0674  12.2s   landings  4 (3.0s each)   attributable  nil
    katie0676  13.4s   landings  4 (3.4s each)   attributable  4
    realclimb  23.4s   landings  7 (3.3s each)   attributable  6

Nothing a climber sees changes on these six clips and every efficiency cost
is identical. That is the point: the number was the wrong kind of number, and
saying so costs nothing here and stops katie0674 being read as a climb with
no hand moves in it.

## How far the landing count is from the moves made, and why

Still open, now measured twice and with a mechanism.

Counted by eye on `WINDOWFILM=katie0676:5.0:9.0:12`, twelve tiles about a
third of a second apart, she makes four or five hand moves in those four
seconds: right hand up at about 5.4-5.7, left hand up at about 6.5, right
hand again at about 7.2, both settling on the top of the volume by 7.9. The
detector reports two landings in that window. An earlier count over
`katie0676:3.1:9.9` gave about six moves in 6.8 seconds. So landings
undercount moves by something like two to three times, and the table above
showing one landing every 2.0 to 3.4 seconds is not a measurement of how
often she moves a hand.

The mechanism is visible in the spans. On katie0676 the left hand "launches"
at 3.74s and "lands" at 7.78s, and the right at 3.39s and 7.89s. A hand is
not in the air for four and a half seconds. `settles` sets `launch` when the
hand first exceeds `throwSpeed` and never resets it, so when the quiet run
that would close a span is broken, every move until the next confirmed quiet
collapses into one span from the first launch.

What breaks the quiet run, in that window, is partly the tracker rather than
the logic. `ARRIVE=katie0676:l:5.6:7.9` shows the left wrist parked around
1.4 torsos from its eventual place from 6.44 to 6.81, which is a landing,
while the windowed speed reads 0.35, 0.28, 0.53, 1.19, 1.31, 0.91, 0.38,
0.25 and never holds under the bar for the 0.20s required. The same stretch
has the wrist missing across several short gaps.

**Not fixed here, deliberately.** The repair is to let the quiet run tolerate
a brief spike, the way `spans` already tolerates a gap, and to reset `launch`
on a re-throw. That moves every number downstream of a hand landing at once,
and this file now contains one case of a confident change that deleted a real
finding and was caught only by filming the rest of the clip. The bars this
would move against, `comparableTravel`, `secondsPerMove` and the foot rate's
own thresholds, were all set against the current count, so the change is a
recalibration rather than a one-line fix and wants its own pass with every
clip filmed after it.

Until then the foot rate's severity is an empirical pairing of a rate and a
bar that were tuned together, which is written down rather than implied, and
the sentence a climber reads gives the duration, which is measured, instead
of the move count, which is not.

## The rest of the efficiency components, filmed

Every component carrying material weight on a clip whose video is in the
repo has now been watched. `WANDER=1 ./judge <clips>` prints the
between-moves figures per move, and `RELIFT` the height given back.

**Re-lifting, katie0676, 12 percent, 0.050 of her 0.238.** The largest drop
is 0.46 torsos from 4.82s to 6.08s, giving back 0.36 and climbing it again.
That is the same window as her round trip, already filmed: she reaches up the
blue volume, comes back down to about where she left, and goes again. Height
gained twice, which is what it says.

**Between moves, katie0676, 20 percent, 0.079.** The worst move is
9.16-10.35s, 1.53 torsos travelled to cover 0.87 directly, a detour of 0.66.
`WINDOWFILM=katie0676:9.1:10.4:10` shows her working up and across the blue
volume on a curve rather than a line, with the centre of mass dipping at
9.68s in the middle of an otherwise rising move. The measurement is of that
curve and that dip, not of tremor. Whether a curve over a volume was
avoidable is a coaching judgement and `MoveEngine`'s own comment already says
the route can force the shape; what is verified here is that the number
describes something that happened.

On climb0514 the worst move is 17.11-18.41s with a detour of 0.83, which is
the finish throw and the swing after it, already filmed.

**Hanging about, katie0674, 11 percent, 0.027.** One pause of 1.1 seconds in
12.2, at 5.87-6.94s. (An earlier draft of this section said it was the same
stretch as the bent-arms finding. It is not: that finding is at 7.87-8.87s.
Both are real and they are different moments, and the pause was filmed on its
own rather than inherited from the other strip.)

Two numbers whose units are worth stating, because they cost a wrong reading
here first: `MoveEngine.pathLength` and `Move.direct` are in image units, not
torsos, so a move reading 0.06 is about one and a half torsos on these clips.
Divided out they are ordinary climbing distances. The share the climber is
shown is a ratio and is unaffected either way.

**Also confirmed still in place**, both from earlier work and neither
disturbed since: the deadpoint readout is `%.1f` seconds with the unit "s
off", rather than the millisecond figure that read as more precise than the
measurement; and the efficiency bars are drawn from each part's contribution
against the largest contribution, which is the order the rows are sorted in.

What is left is what cannot be filmed from this repo: grip, which is not
measured and says so on the screen; the chicken wing, which needs footage of
somebody holding one; realclimb's three findings, whose video is not here;
and the landing undercount above, which is measured, mechanised and left for
a pass of its own.

## The landing undercount is mostly the tracker, not the settle logic

The section above left this measured and deferred, with a proposed repair:
let the quiet run tolerate a brief spike the way `spans` tolerates a gap, and
reset `launch` on a re-throw. The repair was tried in the harness before
being believed, and it is not sufficient.

Sweeping the tolerance, landings per clip:

    tolerance   climb0514  katie0674  katie0676  realclimb
    as shipped     10          4          4          7
    one frame      11          6          4          7
    0.05s          11          7          4          7
    0.10s          12          7          6          7
    0.20s          10          7          7          8

It helps, and it does not reach the moves made: counted by eye katie0676
makes four or five hand moves in the four seconds from 5.0s and about six in
the 6.8 from 3.1s, which is nearer eleven across her ascent than seven. And
climb0514 goes 11, 12, then back to 10 as the tolerance widens, which is not
how a parameter behaves when it is isolating the thing it is aimed at: a
longer tolerance also lets one span swallow the next landing. No value in
that table is justified by evidence, and picking one would be tuning without
a target.

The reason is upstream. `SEEN=1 ./judge <clips>` counts how often each wrist
is tracked at all across the ascent:

    climb0514   left 94%  right 90%   longest blind 0.95s / 0.43s
    katie0672   left 95%  right 39%   longest blind 0.20s / 1.10s
    katie0673   left 73%  right 92%   longest blind 1.58s / 0.20s
    katie0674   left 61%  right 81%   longest blind 1.08s / 0.90s
    katie0676   left 66%  right 47%   longest blind 1.35s / 1.54s
    realclimb   left 89%  right 91%   longest blind 0.35s / 0.37s

A hand move that happens inside a one and a half second blind stretch cannot
be found by any settle rule, however it is tuned. katie0676, the clip the eye
counts were done on, has the worst tracking in the set: its right wrist is
absent in more than half the ascent. That is where its missing landings are,
and no amount of work in `ReachEngine` recovers them.

So the undercount is a pose-tracking problem wearing a reach-detector
costume, and the honest place for it is upstream of all of this. Two things
follow for what a climber is shown.

First, the existing correction in `FindingEngine` is doing real work and
should stay: it scales the move count up when the wrists are seen less often
than the ankles, which is exactly the failure above, and it only ever lowers
a rate. `FootRateTests` pins that direction.

Second, the foot rate's severity is bounded by how well a particular clip
tracks, and that ranges from 39 to 95 percent across six clips. The sentence
a climber reads no longer quotes the move count for this reason, and the
severity remains an empirical pairing of a rate and a bar tuned together.
Neither is a number to quote at a climber as a count of their moves.

## The last components, and the two clips rated Very efficient

katie0672 and katie0673 are both rated Very efficient, and on katie0672 the
two components filmed here are almost the whole of the rating: hanging about
and between moves make 0.066 of its 0.079. `PAUSEWIN=1 ./judge <clips>`
prints where a climber was judged not to be moving.

**katie0672, hanging about, 10 percent.** One pause, 3.73-4.57s.
`WINDOWFILM=katie0672:3.6:4.7:10` shows her holding one position through
eight of ten tiles: left arm out to the green hold, right hand on its hold,
both feet on the blue volume, the body barely shifting. A real stop of about
four fifths of a second in an eight second climb.

**katie0672, between moves, 9 percent.** The worst move is the first,
0.00-2.58s, 3.12 torsos travelled to cover 2.78, a detour of 0.34.
`WINDOWFILM=katie0672:0.0:2.6:10` shows her moving up and rightwards along
the blue volumes on a line that is nearly straight and bends a little as she
reaches and steps. A small detour on a direct move, which is what nine
percent should look like.

**katie0673, between moves, 4 percent.** Its worst move is 13.75-15.83s, 2.31
torsos to cover 2.21, a detour of 0.10. The film is a clean diagonal up the
pink volume. Four percent, and it looks like four percent.

**katie0674, hanging about, filmed on its own.** 5.87-6.94s. The strip shows
her in the same position across all ten tiles, both hands on holds near her
chest and both feet planted. The skeleton is mostly undrawn there, which is
the tracking the section above measures, but the position is visibly
constant.

That is every efficiency component carrying weight on every clip whose video
is in this repo, watched rather than inferred. What is not covered is stated
where it arises: grip, which is not measured; the chicken wing, which needs
footage of a held one; realclimb, whose video is not here; and the landing
count, which is bounded by the tracker rather than by any rule in this
codebase.

## The bar choice, checked against the clips rather than by rendering

The efficiency bars are drawn from each part's contribution, cost times
weight, against the largest contribution, and the rows are sorted the same
way. The choice had been argued and rendered and never checked against the
footage, which is possible now that every contribution behind it has been
watched. The bar's claim is "this is what drove your score", so the test is
whether the longest bar names the thing the clip shows.

    climb0514  Round trips 0.127 of 0.276 (46%)   the swing on the finish hold,
                                                  2.15 torsos over 3.7s, filmed
    katie0674  Bent arms   0.180 of 0.319 (56%)   hanging motionless on arms
                                                  folded to 83 degrees, filmed
    katie0676  Round trips 0.093 of 0.235 (40%)   up the blue volume and back
                                                  down, 1.23 torsos, filmed
               Between     0.080 of 0.235 (34%)   the curve and dip at 9.16s,
                                                  detour 0.66 torsos, filmed

On the two clips with a substantial rating and footage, climb0514 and
katie0674, the longest bar names exactly what a person watching would say the
climb's problem was. On katie0676 the top two are both filmed and both real.

The two clips rated Very efficient are a weaker test and say so: katie0673's
whole cost is 0.024 and katie0672's 0.079, so their ordering is between
near-zero things. katie0672 puts between moves at 0.036 above hanging about
at 0.024, while by eye the 0.83 second pause is the more noticeable of the
two and the detour on her first move is subtle. That is the weights talking,
wander at 0.18 against pauses at 0.12, which is a judgement about what costs
a climber more rather than a reading of the clip, and it is not something
footage can settle.

The known wart stays and is now understood rather than suspected: on
katie0676 "12% of your travel" sits above "20% of your travel", because the
two rows quote percentages of different things and contribution ranks them by
neither. Drawing the bars from cost instead would put between moves at 0.45
above round trips at 0.33 and so contradict the row order, which is sorted by
contribution. A ranked list whose bars disagree with its ranking is worse
than two rows whose units differ, so the choice stands.

## katie0675, the seventh clip, and what "tracking" means on the screen

There are seven fixtures, not six, and katie0675 is the one every list in
this file leaves out.

It is not, as first written here, outside every sweep in the suite: both
`WhatAClimberSeesTests` and `GradeAgreesTests` already ran all seven, and the
snapshot of what a climber reads has pinned `katie0675 | declined` the whole
time. What it sat outside was the six-clip engine sweeps, the ones in
`HeldPositionTests`, `FlaredElbowTests`, `RoundTripEdgeTests`,
`AscentScopeTests`, `PlacementTests`, `StepTests` and `MessageNumbersTests`,
where the six names were typed out by hand each time. So its climber-facing
output was pinned and its engines were never swept. Its video is in Downloads
like the others, so the clip itself could be checked, and it had not been.

The app declines to rate it. `CONF=1 ./judge <clips>` prints the figure the
decline sentence quotes:

    climb0514 100%   katie0672 100%   katie0673 100%   katie0674  76%
    katie0675  42% declined          katie0676  94%   realclimb  97%

At 42 percent the climber is shown "I could not see that one clearly", with
"Only 42 percent of frames had a usable skeleton, so any coaching from this
clip would be guesswork. Confidently wrong feedback is worse than none." The
number is right and the decision is right.

The sentence then offers three reasons: the phone too far away, facing into
the wall, or another climber crossing the frame.
`WINDOWFILM=katie0675:1.5:16.4:12` settles which. She is small in the frame
through the whole clip, perhaps a fifth of its height, where on katie0676 the
climber fills it. No one else crosses the frame in any tile. The first reason
is the true one here, and the list is offered as "usually one of these"
rather than as a reading, which is the honest form for a clip the app has
just said it could not see.

**And one thing worth knowing about that number.** `trackingConfidence` is
the share of frames with any usable skeleton, which is not the same question
as whether the joint a finding rests on was visible. On katie0676 the chip
says Tracking 94 percent while its right wrist is present in 47 percent of
the ascent and its left in 66, with blind stretches over a second and a
half. Both numbers are honest about what they measure and a climber reading
94 percent would not guess the second one.

Nothing is changed for it here. It is recorded because it is the same fact
as the landing undercount seen from the climber's side: the confidence shown
is about finding a person, and several findings depend on finding a
particular hand.

The copying is fixed rather than noted. `Fixtures` in `KatieClimbsTests`
names the clips once: `all` is the seven, `rated` is the six the app will
give a reading for, and `declined` is katie0675, which tracks at 42 percent.
A sweep that asserts something about a reading now says so by using `rated`
rather than by leaving a name out of a hand-typed list, and
`everyFixtureIsInAList` reads the fixtures out of the bundle and fails if any
of them is missing from `all`. Adding a clip and forgetting to list it is now
a failing test rather than something nobody notices.

## "While you were still, for 1.1 seconds" was not a stretch of stillness

realclimb's three findings cannot be watched, so they were checked as far as
the data allows: by comparing the quantities behind them against the same
quantities on clips that were filmed. Two transfer. The third does not, and
the defect it exposes is on every clip in the set.

**Stepping too high transfers.** `STEPNUM=1 ./judge <clips>` prints every
step and how far below the hips it landed. realclimb's two flagged steps are
at -0.34 and -0.04 torsos, meaning the foot came up to or above the hips, and
its one ordinary step is at +0.99. climb0514's three flagged steps, which
were filmed and confirmed, are -0.41, +0.13 and +0.15, and its ordinary ones
are +0.46 and above. realclimb's numbers sit inside the verified band on both
sides of the bar. That is not the same as watching it, and it does not touch
whether its pose data is right or whether three steps in 23 seconds is all
the steps she took, but the cue is reading the quantity it claims to read.

**Weight hanging off your arms transfers.** Over 8.0-9.3s the hips sit 2.2 to
2.4 torsos to one side of the feet, steadily, with no sign of the figure
being a transient.

**Bent arms while static does not, and the reason is general.**
`DENSITY=1 ./judge <clips>` measures how still the climber actually was
inside each bent-arms window:

    climb0514  window 0.98s   still 38% of it   longest unbroken run 0.20s
    katie0672  window 1.19s   still 35%                              0.35s
    katie0673  window 0.70s   still 47%                              0.33s
    katie0674  window 0.98s   still 23%                              0.22s
    katie0676  window 0.18s   still 92%                              0.18s
    realclimb  window 1.15s   still 10%                              0.05s

The sentence said "while you were still, for 1.1 seconds". The longest
unbroken stretch of stillness inside any of these windows is 0.35 seconds,
and on realclimb it is 0.05 in a window of 1.15 while her hips swing two and
a half torsos across, which `POSEWIN=realclimb:12.2:13.5` shows directly:
the windowed body speed runs up to ten times the stillness bar through the
middle of it.

`bestWindow` builds its window out of the frames that scored, and a frame
only scores if it passed the stillness test, so the window runs from the
first such frame to the last and says nothing about the frames between. The
code comment above it said "the longest stretch and its length", which is
what somebody intended and not what it does.

The sentence now says what the window is: "your arms sat at about 46 degrees
whenever you were still, across 1.1 seconds". Stillness is a condition on the
measurement, which is true, rather than a stretch of time, which was not.
Nothing else changes: the angle, the window and the severity are the same
numbers, and the three climbs that report this finding still report it.

**katie0674 is why this needed the windowed measure to settle.** Its window
is still in only 23 percent of frames, which reads like the same fault as
realclimb's 10 percent, and the film says she is motionless. Her body speed
hovers either side of the bar, drifting across it, while realclimb's is an
order of magnitude over it. A percentage alone could not tell those apart,
and the clip that was filmed is what kept the fix to the sentence rather than
to the detector.


## The angle a climber is told is not the angle in the picture (2026-10-28)

Joint coordinates are Vision's, normalised to the frame: x is a share of the
width, y a share of the height. `MetricsEngine.angle(at:from:to:)` takes the
angle on those two numbers directly, and nothing anywhere scales one against
the other. On a frame that is not square those are different units, so the
answer is not the angle in the picture.

Every clip in this set is affected, and all of them the same way. They are
3840x2160 in the file with a 90 degree rotation on the track, so they display
2160 wide by 3840 tall, which means x is compressed against y by a factor of
0.5625. Confirmed by loading each track's `preferredTransform` rather than by
assuming, and the pose data is in the rotated frame: drawn on the rotated
picture the skeleton sits on her body, and on the unrotated one it lies
across an empty wall.

**Watched, on katie0674.** The frames behind its bent-arms finding, with the
tracked joints drawn on them, against the two ways of measuring the same
three points:

      time    arm      Trace says   the picture   elbow/wrist confidence
      7.56s   right        85           114            0.65 / 0.36
      7.56s   left         34            53            0.73 / 0.40
      7.96s   right        81           109            0.82 / 0.38
      7.96s   left         54            82            0.80 / 0.51
      8.36s   right        58            81            0.77 / 0.41
      8.36s   left         51            70            0.53 / 0.24

The finding reads "your arms sat at about 83 degrees". In the frames it
points at, the arm it is measuring is at about 114.

**A straight arm is not affected, which is why this never showed up.** On
katie0673 at 2.1 to 3.0s she has one arm straight to a hold and the other
folded across her chest. The straight one reads 159 against 158, 169 against
166, 158 against 167. Collinear points stay collinear under a scaling of one
axis, so the error is zero at 180 degrees and largest in the middle of the
range. It cannot have been absorbed by tuning the thresholds, because it is
a warp of the scale rather than an offset on it.

**What it changes.** `SQUARED=1 ./judge <clips>` runs each clip as shipped
and again with x put in the same unit as y:

      clip        as shipped                        x and y in one unit
      katie0674   costly, "about 83 degrees"        moderate, "about 105 degrees"
      katie0673   no bent-arms finding              minor, "about 71 degrees"
      climb0514   "3 of 7 foot moves"               "3 of 10 foot moves"
      katie0672   over the feet, 9% of a hip width  1% of a hip width
      katie0676   one strength                      three strengths

It is not only angles. Any length that mixes the two axes is stretched the
same way, which is why the move count and the centre-of-mass offset move too.

**Not fixed here, and why.** The correction is one multiply at ingest, in
`PoseTracker` where `Joint(x:y:)` is built, and every reading downstream
would then be in one unit. But `bentArmsBelow`, the severity bands at 90,
105 and 120, `straightArmsFloor` and the step and landing bars were all
tuned by eye against the distorted readings, on these clips, and the table
above shows the readings move by 10 to 30 degrees in the middle of the
range. Correcting the geometry under thresholds calibrated to the old
geometry would change which climbers are told what, in both directions, with
nothing yet establishing that the new answers are better ones. Re-baselining
those bars needs the same thing the grade cut points need: climbs graded by
somebody who watched them. That is the blocked item this now joins.

So the geometry is wrong, it is measured, and the fix is a one-line change
waiting on the calibration rather than on more code.

**Two probes left behind.** `ELBOWN=1 ./judge <clips>` prints what each
clip's static elbow is actually built from, which is a separate thing worth
knowing: katie0674's is 52 samples with a standard deviation of 42 degrees
and a spread from 36 to 178, so its mean describes no moment of the climb,
and sample0's is 9 samples scattered across 14 seconds. There is no floor
under that number, unlike the hip cue beside it, which wants fifteen.

`ELBOWWIN=1 ./judge <clips>` compares the stillness test behind the
bent-arms sentence with the one behind the number it sits next to.
`MetricsEngine.staticElbow` was moved to a windowed speed because a body
mid-move dips under a frame-to-frame bar whenever the series flattens; the
comment there records that it read arms as ten degrees more bent than they
were on katie0674. `FindingEngine.worstStaticElbowWindow` and
`FindingEngine.staticElbowAngle(in:)`, which choose the stretch the climber
is sent to watch and the angle the sentence quotes, were left on the
frame-to-frame test. On most clips the two agree within a few degrees. On
realclimb they pick different stretches and disagree by 61: 12.24-13.39s at
46 degrees against 10.04-10.89s at 108. realclimb is the clip whose video is
not on this machine, so which of those is right cannot be watched.


## Which way the phone was held changes the coaching (2026-10-28)

The section above left one thing unsettled: whether the thresholds, tuned by
eye against the distorted readings, had absorbed the distortion. They cannot
have, and the reason is not subtle. `K=0.3164 SQUARED=1 ./judge <clips>`
renders each clip as the same climbing filmed sideways, which is the same
warp landing the other way:

      katie0674   as shipped      costly, "your arms sat at about 83 degrees"
                  filmed sideways no bent-arms finding at all, 140 degrees

      climb0514   as shipped      minor, "3 of 7 foot moves landed near hip height"
                  filmed sideways moderate, "4 of 8 foot moves", plus a moderate
                                  hip finding that does not exist in the real
                                  reading, plus a foot-reposition finding

Identical climbing. The climber is told their arms were badly bent, or told
nothing, according to how they held the phone. climb0514 gains a sentence
about where her hips hung that is an artifact of the frame shape. There is no
set of thresholds that is right for both, so the calibration question is not
"which bars suit the old readings" but "the bars mean nothing until the
geometry is fixed".

## Why the geometry fix is not landed yet, which is not the reason given above

Correcting x and y into one unit is right and is confirmed on the clip that
was filmed: katie0674's static elbow goes from 94 to 113, against 114
measured off the frames. But applied on its own it creates a false finding,
and that was checked rather than assumed.

Under the correction katie0673 reads 134.9 degrees, a tenth under the 135
bar, and fires "At 0:02 your arms sat at about 71 degrees". `SQ=1
ELBOWN=all ./judge katie0673` shows what feeds it: from 2.86s to 3.66s the
left arm is unreadable in every frame and the number is the folded right arm
at 52 to 81 degrees. The frames show her hanging with that left arm straight
to the pink hold, 158 to 167 in the picture. At 3.67s the left arm is
detected again and the reading jumps to 164.

So there is a second defect underneath. `MetricsEngine.holdingElbow` returns
the straighter of whichever arms are readable, and when one is missing it
returns the other with nothing downstream knowing. A single visible bent arm
is a lower bound on how straight the climber was, not a measurement of it,
and averaging lower bounds as though they were values biases every reading
toward bent. `BOTHARMS=1 ./judge <clips>` counts it: 82 of 94 samples on
katie0672 are one-armed, 79 of 100 on katie0676, 37 of 52 on katie0674.

The obvious remedy was tried and the footage refuses it. Counting only
two-armed samples gives katie0674 138 degrees, where the frames at its own
window show the straighter arm at 114 and the other at 53, both bent. The
restriction does not clean the samples, it selects different moments, and
max-of-two is biased upward against one-of-one by construction. It would
also silence sample0's bent-arms finding, which was filmed and is correct.

Both defects are real, they are measured, and the second one has to be
answered before the first can land, because landing the first alone ships a
sentence this audit has already watched being wrong.


## The one-arm defect, answered (2026-10-28)

Requiring both arms was refused twice: of the climb-wide mean it gives
katie0674 138 degrees against a filmed 114, and of the window it starves the
search, handing katie0674 a 0.05 second window from four frames and losing
sample0's filmed and correct finding entirely. Window coverage is not the
discriminator either. Both katie0673's window and katie0674's have both arms
readable in zero percent of their frames, and one reading is right while the
other is wrong.

What separates them is which arm the gate threw away. `holdingElbow` returns
the straighter of the arms that pass `armIsRigid` and `plausibleElbow`, and
when the gate rejects an arm the remaining one is returned as though it were
the straightest available. Measuring the discarded arm anyway, over each
finding's own window, with x and y in one unit:

      clip        reported   discarded arm   fires   footage says
      climb0514     113          65  (-48)   no
      katie0672     143         151   (+8)   no
      katie0673      73          87  (+15)   yes     wrong, she is straight-armed
      katie0674     112          55  (-57)   yes     right, 114 / 109 / 81 filmed
      katie0676     156         100  (-56)   no
      sample0       152          44 (-109)   no
      realclimb      72         108  (+36)   yes     cannot be watched

The sign separates the two cases footage settles, by 72 degrees. When the
discarded arm is more bent than the kept one, the kept one really is the
straighter arm and the sentence is right: katie0674. When the discarded arm
is straighter, the climber may be hanging off the arm Trace could not see and
the sentence is about the wrong arm: katie0673, where she is on the pink hold
at 158 to 167 in the picture while Trace reports 73.

So the rule is not "require both arms". It is: a frame must not contribute a
bent reading when the arm the gate discarded, whose joints are present, reads
materially straighter than the one it kept. That is not a measurement of the
discarded arm, which is why it was discarded. It is a refusal to claim
bentness the data contradicts. Anything between about 0 and 15 degrees
separates the verified cases; 10 sits in the middle of a 72 degree gap.

Checked against the clips that stay silent: climb0514, katie0676 and sample0
are all strongly negative and untouched, and katie0672 at +8 sits under a ten
degree bar, so none of them changes.

**Two caveats, both real.** The bar is calibrated on exactly two cases where
footage settles the answer. And the rule would suppress realclimb's bent-arms
finding, at +36, which cannot be watched because its video is not on this
machine, so that suppression is consistent with the rule and unverified
against footage.

Not implemented. Katie asked for the measurement without the code change
while 1.0 is in App Store review.
