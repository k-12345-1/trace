# What to film next, and what each clip would settle

Written 2026-10-23, after auditing every piece of feedback Trace gives against
the footage behind it. Five detectors turned out to be measuring the wrong
thing and are fixed. What is left is not work anybody can do at a desk: it is
four questions that need a climb containing the thing being asked about.

Tracking a new clip is one command. The audit harness renders annotated frames
from it so any claim can be looked at instead of believed.

## 1. The climb that `realclimb.json` came from

**Worth more than any new clip.** Its video is not in the repo and not on the
machine; it was searched for by duration and nothing of 28.6 seconds exists.
`climber.mp4` is a different three second recording that happens to sit in the
same folder.

`realclimb` is one of six fixtures and the only one producing a four second
lock-off, 24 percent of travel in round trips, weight hanging off the arms,
and the longest held elbow-out in the set at 0.57 seconds. None of it can be
checked, and several tests pin those numbers.

If the original is on a phone, a backup or an old export, it closes more than
anything else on this list.

## 2. A climb with a visible chicken wing

An elbow pushed out and **held** there for about a second while the hand stays
on its hold.

The detector fires end-to-end when the fault is injected into real tracked
data, so it works. What has never happened is a real one. Across the six
clips the elbow gets well past the bar, 0.46 to 0.66 of a torso off the line
from shoulder to hand, but never for longer than 0.20 seconds in footage that
can be looked at. So the threshold on *how far* is exercised and the threshold
on *how long* is not.

One clip of somebody chicken-winging a move settles whether a second is the
right bar.

## 3. A climb with a visible reset or a failed move

Somebody who commits to a move, does not get it, and comes back to where they
started.

Round trips currently reads two clips. The bar for how far the body has to go
before coming back sits at half a torso length, and on climb0514 there is a
real excursion at 0.46 that is therefore not reported: she leaves a position
at 17.6 seconds, drops out and recovers by 21.3, travelling two torso lengths
for nothing. Five excursions near the bar have been labelled by eye and the
two ends are clear while the middle is not, which is not enough to move a line.

Three or four clips with obvious resets in them would be.

## 4. A spread of climbs, easy to desperate

Six clips produce costs of 0.025, 0.091, 0.128, 0.243, 0.344 and 0.500 on a
scale that runs to 1. The grades are in order, and each one has been held up
against its own footage and is not contradicted by it. But nothing has ever
produced a cost above 0.5, so the worst two bands have never been given to a
real climb, and the cut points between them are inherited numbers that no
footage has ever tested.

What would test them: a dozen climbs across a range. Somebody flailing on
something at their limit, somebody cruising a warm-up, and the ordinary ones
in between. It does not need to be one climber.

## What is not on this list

**Grip.** It is not waiting on footage. A grip is told from another grip at the
last knuckle of each finger, and counting the frames where those joints are
confident enough to call one: 45 percent on one clip, 29 on another, and 5, 4
and 3 on the rest. Three percent of a twenty second boulder is one frame. A
hand on a hold has its fingers wrapped over it and behind it, which is the
moment the grip matters and the moment it cannot be seen, and a better model
does not move that. The guidance Trace shows is keyed to the hold types the
climber tagged and says on screen that it is not a reading of their hands.

If Apple's hand pose improves, the numbers above are the ones to re-measure
before changing anything.
