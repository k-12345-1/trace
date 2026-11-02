# What to film next, and what each clip would settle

Written 2026-10-23, after auditing every piece of feedback Trace gives against
the footage behind it, and rewritten the same day once the audit had changed
several of the answers. Nine detectors or sentences turned out to be measuring
or saying the wrong thing and are fixed.

What is left is not work anybody can do at a desk. It is three questions that
need a climb containing the thing being asked about, and one that needs a
spread of them. Tracking a new clip is one command, and the audit harness
renders annotated frames from it so any claim can be looked at instead of
believed.

## 1. The climb that `realclimb.json` came from

**Worth more than any new clip.** It is not on this machine, and that is now
settled rather than assumed, by three routes:

- Every video file on the machine, 260 of them, by duration. Nothing between
  28 and 29 seconds except two screen recordings.
- A fixture can be a track of part of a longer clip, so duration alone would
  not settle it. No climbing video here is long enough to contain 28.6
  seconds; the longest is IMG_0514 at 25.96.
- A fixture can also be the same video tracked differently, which neither of
  those would show. Camera distance survives a re-track, and realclimb's
  median torso is 0.0929 of the frame against 0.0826 for climb0514 and 0.0398
  to 0.0733 for the katie clips. Its centre of mass path sits 1.67 to 3.70
  torsos from every other clip's.

It was filmed on a different occasion from much closer. `WHOIS=1 ./judge`
reproduces all of that, so nobody needs to search again.

It is the only fixture producing a four second lock-off, 24 percent of travel
in round trips, weight hanging off the arms, and the longest held elbow-out in
the set. None of it can be checked.

What that does and does not mean was then measured, because it matters for how
urgent this is. Every measurement that set or defended a constant was re-run
with realclimb left out, and nothing moves: the travel bar still decides
nothing, the two excursions kept at the round trip bar are the two that were
filmed, the worst elbow-out per clip is unchanged, the counted foot moves are
unchanged, and beforeThrow still hides nothing. Every constant rests on clips
that can be watched.

So its unverifiability limits what the test suite can prove rather than what a
climber is told. That makes this worth doing and not urgent. If the original
is on a phone, a backup or an old export, it would let five readings be
checked that currently cannot be.

## 2. A climb with a chicken wing somebody *sits* in

An elbow pushed out and **held** there for about a second while the hand stays
on its hold.

This is now one question rather than three. The geometry is verified: the most
elbow-out moment on each clip runs 0.51 to 0.66 torsos off the line from
shoulder to hand, every clip clears the 0.35 bar comfortably, and the two
largest were filmed and are plainly chicken wings. The measurement reads what
it claims to read.

What is unverified is `flareHeld`, the one second. These climbers pass through
the position and never sit in it, so the longest real instance in viewable
footage is 0.20 seconds. One clip of somebody hanging in a chicken wing
settles whether a second is the right bar.

## 3. Three or four climbs with obvious resets

Somebody who commits to a move, does not get it, and comes back to where they
started.

**This section said something different and wrong until today.** It said the
bar sat at half a torso and that climb0514's excursion at 0.46 was therefore
missed. The bar is 0.45 and that excursion is reported.

Where it stands now: the bar is the only one of the two round trip bars doing
any work, which was checked by walking all forty-two spans the search finds
across the six clips, none of which is rejected by the travel bar alone. Above
the bar are two excursions, both filmed and both real. Below it is an empty
gap down to 0.37 and then a cluster, three of which were filmed and are a
weight shift, a body swing during a real move, and plain upward progress.

That is a decent position for five climbs to support. More resets would make
it a strong one, and they are the easiest thing on this list to film.

## 4. A dozen climbs, easy to desperate, graded by whoever watched them

**The grading matters more than the filming, and this ask grew today.**

The five readable clips produce costs of 0.024, 0.079, 0.235, 0.276 and 0.319
on a scale running to 1, with realclimb at 0.494. Nothing has produced a cost
above 0.5, so the worst two bands have never been given to a real climb.

The cut points between the bands are inherited numbers that no footage has
tested. They decide every label on this footage: the finding cap never
overrides them. They are, however, robust at the scale anyone would argue
about, which was measured rather than assumed. Moving every cut together, no
label changes until the shift exceeds about 0.02, and even at 0.06 only two of
six move.

That is the cut points. Underneath them sit five component weights, which had
never been examined at all and which set the cost before any cut is applied.
They turn out to matter more.

The ends of the scale survive them: katie0673 and katie0672 are the two
cleanest climbs under every weighting tried, in that order, and realclimb is
the worst under all but one. The middle does not. katie0676, climb0514 and
katie0674 sit within 0.08 of each other and adjacent pairs swap under single
weight changes, and climb0514 and katie0674 straddle the 0.30 cut, so whether
those two read efficient or mixed depends on the weights.

The weights also decide the sentence on the card. "Most of it was X" picks the
largest contribution, which is cost times weight. On katie0672 between moves
and hanging about both read a cost of 0.20, equally bad by their own measures,
and the card names between moves purely because its weight is 0.18 against
0.12. Five of seven weightings would name hanging about instead.

Equalising them was considered and rejected. It gives the same ranking, which
is a point in the current weights' favour, but it changes realclimb from
inefficient to mixed, so it is not a free change; and the present weights at
least encode a view that round trips cost more than pausing, which equal
weights discard. Without graded climbs there is no basis to prefer either.

How much this reaches a climber was then measured, and it is half of them.
Under those same weightings climb0514, katie0672 and katie0673 keep their
grade every time; katie0676 moves between efficient and very efficient,
realclimb between inefficient and mixed, and katie0674 spans three bands,
efficient to inefficient.

The reason generalises and should shape what gets filmed. katie0674's cost is
almost entirely one component at its ceiling, and a climb whose cost sits in
one measure is maximally sensitive to that measure's weight. So the climbers
most likely to be told something unstable are the ones with a single obvious
fault.

One thing bounds how urgent this is. The efficiency grade is only displayed:
every use of it outside the engine is in the badge, and what a climber is told
to *do* comes from the findings, which have been checked against the footage.
FocusEngine picks from the findings, the drills hang off the finding kind, and
the strengths come from the metrics. So the weights and cut points decide a
summary word and the dots beside it, not which fault is named, which moment to
watch, or which drill to practise.

So what would close it: a dozen climbs across a range, graded by whoever
watched them. Somebody flailing at their limit, somebody cruising a warm-up,
and the ordinary ones between. **Include climbs with one obvious fault**, not
only mixed ones, because those are the sensitive case. It does not need to be
one climber. That set settles the weights and the cut points together, and
the weights are the half that also changes what sentence a climber reads.

## 5. Nothing. This was an ask and it should not have been

This section asked for a photograph of each route, on the grounds that two of
katie0676's foot repositionings could not be told apart from steps because the
holds under her shoes could not be individuated.

The clip already contains that photograph. Crop the same patch of wall at a
moment when the climber is somewhere else on it and the holds are plainly
visible, because she is not standing on them. Both labels resolved in minutes:

- At 8.66s her right foot is on blank wall between holds at 8.20 and on the
  grey hold beside her left foot by 8.66. She smeared, then corrected onto the
  hold, which is what "repositioned a foot after placing it" means.
- At 12.40s her left foot shifts along one small grey hold without leaving it.

So there is no fifth thing to film. The method is `HOLDVIEW=clip:anchor:times`
in the audit harness, and it should be the first thing tried whenever a
question is about holds rather than about bodies.

A dedicated route photograph would still be more convenient, since it would
show the whole wall unoccluded at once. It is not needed, and asking for it
here was me not noticing that the footage already answers the question.

## 6. One climb filmed twice, portrait and landscape (added 2026-10-28)

**The cheapest thing on this list and the one that settles the most.** The
same climb, same angle, same distance, filmed once with the phone upright and
once on its side. Two takes of a warm-up would do; it does not need to be the
same ascent.

Joint coordinates are normalised to the frame, x as a share of the width and y
as a share of the height, and every angle Trace reports is taken on those two
numbers with nothing scaling one against the other. On a frame that is not
square they are different units. Measured on katie0674: the bent-arms finding
says 83 degrees where the frames measure 114, with the tracked joints drawn on
them.

Simulating the other orientation says the coaching changes: katie0674's costly
bent-arms finding becomes no finding at all, and climb0514 gains a hip finding
that does not exist in its real reading. That is a calculation, not a
measurement. Two real takes of one climb turn it into a measurement, and they
also give the corrected geometry something to be checked against: both takes
should produce the same angles once x and y are in one unit, and they
currently will not.

Film it before changing any code. It is the control the fix needs.

## 7. A rest taken off the feet (added 2026-10-28)

A rest where the climber hangs from their arms with their weight *outside*
their feet, rather than standing over them.

"Weight hanging off your arms" reads the centre of mass against the base of
support during a rest, and it has never fired on a readable clip. Every rest
in the set is taken over the feet, which is the correct answer each time and
therefore no test of the cue. A climber shaking out on a steep wall with their
hips off to one side, held for a second or more, is what it needs.

This pairs with the chicken wing in section 2: both want somebody resting in a
position rather than passing through one, and one session on something
overhanging would plausibly produce both.

## What is not on this list

**The arm that is not detected.** Also not waiting on footage. When one arm
is unreadable `holdingElbow` returns the other, and nothing downstream knows,
so a climber hanging straight-armed from an untracked arm is reported as
whatever the folded arm is doing. katie0673 at 2.86 to 3.66s is that case and
is already on disk and already filmed: her left arm is straight on the pink
hold at 158 to 167 degrees in the picture while Trace reads the right at 52
to 81. The counterexample exists; what is missing is the fix.

**Grip.** It is not waiting on footage, and the reason has now been checked by
eye rather than argued from confidence numbers.

Counting the frames where every joint that separates one grip from another is
confident enough to call it: 45 percent on katie0673, 29 on climb0514, then 5,
3 and 4 on the rest. Those numbers were re-measured after four fixtures were
re-tracked at full rate and are unchanged.

Then the pictures themselves were cut out, a box about one torso across around
each wrist, at eleven moments. In every crop where the hand is on a hold the
fingers go over the lip and the fingertips and last knuckles sit on the far
side. The thumb over the index finger that defines a full crimp is behind the
hold in all of them. On climb0514 the crops are clear enough to count knuckles
and still do not show the joint the advice turns on. The limit is the hold
being in the way, not the camera and not the detector.

One nuance the looking added: an open hand on a sloper is often legible, so
the footage does carry open against closed even though it does not carry half
crimp against full crimp. Nothing in the app attempts that distinction either.

If Apple's hand pose improves, those percentages are the ones to re-measure
before changing anything.
