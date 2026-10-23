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

## What footage is for

Every threshold in the analysis should carry the measurement that justifies it,
and every detector that stays silent should carry the measurement that explains
its silence. Those measurements come from here. The audit harness that produced
them renders annotated frames from the videos at the paths above, so a claim
about a climb can be looked at rather than believed.
