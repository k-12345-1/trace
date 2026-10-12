# Climbr: Bouldering Form Scan (iOS)

All facts gathered 2026-10-12. The app exists and is live: **"Climbr: Bouldering Form Scan"**, App Store ID **6789621414**, bundle id `com.crux.climbingapp`, developer **Ugur Kuten** (copyright line renders as "© Ugur Küten"). Note it is easily confused with at least four unrelated "Climbr" apps (Climbr for World Climbing, Climbr - Bouldering Progress by Athanor Studio, Climbr - Climbing Log, climbr: Screen Time Blocker) — several web searches returned those instead.

Primary sources used: the Apple App Store listing (fetched via the iTunes lookup/search API and the rendered store page HTML), the Apple customer-review RSS feeds, and the app's own site climbrapp.me including its privacy policy.

## Who makes it, launch date, version, update cadence

### Takeaway
A solo indie developer (Ugur Kuten) shipped it 2026-08-16; it is on v1.2.1 as of 2026-10-06, roughly two months old with a handful of releases and essentially no public footprint beyond the App Store listing and a one-page marketing site.

### Cited Findings
- Developer / seller: **Ugur Kuten**; artist ID 1894576307; copyright "© Ugur Küten" — [App Store listing](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)
- Original release date **2026-08-16**; current version **1.2.1**, released **2026-10-06** — [iTunes lookup API, id 6789621414](https://itunes.apple.com/lookup?id=6789621414&country=us)
- Release notes for 1.2.1 in full: "Improvements under the hood and bug fixes. Have fun at the crag and on the wall!" — [iTunes lookup API](https://itunes.apple.com/lookup?id=6789621414&country=us)
- The only other app by this developer is **"TripBuddy: AI Trip Planner Itinerary Maker & City Guide"** (released 2026-03-27, 4.5 stars from 2 ratings) — [iTunes lookup, artist 1894576307](https://itunes.apple.com/lookup?id=1894576307&entity=software&country=us)
- Category Sports (secondary Health & Fitness); 67.3 MB; English only; requires iOS 16.4+, macOS 13.3+ on Apple Silicon, or visionOS 1.0+; age rating 13+ with "Infrequent/Mild Medical Treatment Information" and "Contains Health or Wellness Topics" — [App Store listing](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)
- Marketing site is **climbrapp.me**; it lists iOS only, no Android/Google Play link — [climbrapp.me](https://climbrapp.me/)

### Inferences
- Update cadence: at least one release between 2026-08-16 (v1.0) and 2026-10-06 (v1.2.1), so roughly monthly point releases. Exact intermediate version dates are not exposed by the API.
- The developer profile (one AI travel-planner app plus one AI climbing app, both solo, both within six months) reads as a generalist indie AI-wrapper shop rather than a climbing-domain company. This is inference from the app portfolio, not a statement by the developer.

### Gaps
- No developer interview, Reddit/Product Hunt/Indie Hackers post, Instagram/TikTok/YouTube account, or technical writeup could be found. Searches for "climbrapp.me", "Ugur Kuten" + Climbr, and r/bouldering discussion of the app returned nothing about this app. Its public footprint appears to be the App Store listing and climbrapp.me only.
- No Google Play listing exists for this app.

## Exact user flow, video handling, processing location and latency

### Takeaway
Two separate flows: (1) a **form scan**, where you record a climb with the phone and get a technique score plus a pose overlay replay, processed **entirely on-device**; and (2) a **route scan**, where you photograph a wall and pick a hold color, which is uploaded to the developer's server and forwarded to **OpenAI** for beta generation. The privacy policy is explicit about this split.

### Cited Findings
- Form analysis flow, App Store copy verbatim: "Record your climb using your phone and receive an instant technique score based on your movement, balance, footwork, arm usage, and flow. Replay every attempt with a pose overlay to see exactly where your technique breaks down and discover what to improve next." — [App Store description](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)
- Route scan flow, verbatim: "Take a photo of the wall, choose the hold color, and Climbr detects the route, traces the sequence from start to finish, and suggests an efficient path before you leave the ground." — [App Store description](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)
- Privacy policy, on video: "When you record a climbing attempt to analyse your technique, the video is processed entirely on your device." — [climbrapp.me/privacy](https://climbrapp.me/privacy/)
- Privacy policy, on route photos: "the photo you take of the wall — together with the holds you marked, the route colour and the grade — is transmitted to our analysis server and forwarded from there to OpenAI"; "the photo itself stays on your device afterwards; only the resulting analysis text is saved." — [climbrapp.me/privacy](https://climbrapp.me/privacy/)
- Feature bullet in the listing: "• On-device processing for maximum privacy" — [App Store description](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)
- Apple privacy nutrition label: **Data Linked to You** — Identifiers (User ID), used for App Functionality. **Data Not Linked to You** — Location (Precise Location) and User Content (Photos or Videos), used for App Functionality. No tracking category declared — [App Store listing privacy section](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)
- Site claims no account needed: "Your logbook lives entirely on your device and in your personal iCloud. climbr requires no account creation, collects no analytics, and does no cross-app tracking." — [climbrapp.me](https://climbrapp.me/)
- Subscriptions are handled by **RevenueCat**, which receives "a random, pseudonymous identifier" plus purchase receipts and subscription status, no names or emails — [climbrapp.me/privacy](https://climbrapp.me/privacy/)

### Inferences
- The "on-device processing" marketing bullet is accurate only for the video/form half of the product; the route-scan half is a cloud round trip to OpenAI. The App Store description does not disclose the OpenAI dependency; only the privacy policy does. This gap between store copy and privacy policy is worth flagging in any competitive comparison.
- Because the form analysis is on-device on an iOS 16.4+ baseline, the pose pipeline is almost certainly Apple's Vision framework body-pose detection (see technology section) and should complete in seconds, but no latency figure is published.

### Gaps
- **Video length limit is not stated anywhere** I could find — not in the store description, not on climbrapp.me, not in the privacy policy. Unverified.
- **Processing time / latency for either flow is not published.** Unverified.
- Whether you can import an existing video from the Photos library (vs. only recording in-app) is not stated. The copy says "Record your climb using your phone," which does not settle it.
- Whether multiple climbers in frame, camera angle requirements, or minimum framing guidance exist is not documented publicly.

## What the output looks like: feedback vocabulary, scores, overlays

### Takeaway
The output is a **0–100 numeric "Score"** plus a set of per-dimension bar meters (Balance, Arms, Legs are visible in screenshots), a blue-skeleton **pose overlay** replayed over the attempt video, and for route scans a traced line with "move-by-move beta tips" and a called crux. There is no evidence of named technique faults from a taxonomy, drill prescriptions, or long-form text coaching.

### Cited Findings
- Screenshot 1 shows the analysis screen: a circular badge reading **"78 / Score"** and horizontal bar meters labelled **"Balance"**, **"Arms"**, **"Legs"** over a frame with a blue stick-figure skeleton (joints as dots, limbs as lines) drawn on the climber. Headline text: "climb smarter" — [App Store screenshot 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/0b/fb/5f/0bfb5f07-0564-1933-fc59-5b5df1d15916/iphone_65_1242x2688_scan.png/900x0w.jpg)
- Screenshot 3 ("Progress" screen) shows the stat vocabulary: **"Session score" 78 ↗ 16**, **"Hardest grade" V5**, **"Average score" 71**, **"Best score" 80**, plus charts titled **"Score trend"** (y-axis 40–100) and **"Grade progression"** (y-axis V0–V10). Headline: "Track your progress and improve / See your scores, grade progression and performance trends over time. Climb stronger with every session." — [App Store screenshot 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/6b/7c/96/6b7c9659-507c-8ef3-cf2b-3f7eee9ace3c/iphone_65_1242x2688.png/900x0w.jpg)
- Screenshot 2 (route scan) shows a white traced line connecting hold-to-hold nodes on a wall photo. In-app copy: **"Scan. Find your line. Send it."** and "Scan any wall, draw your line and climb." — [App Store screenshot 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/f8/55/ff/f855ffc1-a280-fab5-5ec9-c6dadcc163a1/iphone_65_1242x2688_scanroutes.png/900x0w.jpg)
- Website describes the analysed dimensions as: "record your attempts and let climbr inspect your **center of gravity**, **grip efficiency**, and **foot placement precision**"; elsewhere "body balance, grip efficiency, center of gravity, and footwork precision" — [climbrapp.me](https://climbrapp.me/)
- Website on route output: the app will "map every hold. climbr **reads the line, calls the crux**, and hands you the **beta move by move**"; it also "calculates wall overhang angles" and provides "**move-by-move beta tips**" — [climbrapp.me](https://climbrapp.me/)
- App Store copy's score dimensions: "based on your **movement, balance, footwork, arm usage, and flow**" — [App Store description](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)
- Gamification vocabulary: "Every climb earns XP and moves you closer to the next rank. Progress through **eight unique levels, from Chalkling to Apex**" (App Store); the website names the tiers differently: "unlock new rank tiers... from **Bronze to Diamond** and the ultimate **Apex Climber** rank" — [App Store description](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414); [climbrapp.me](https://climbrapp.me/)
- Positioning line, verbatim: "**Stop wondering why you fell.** See what changed. Learn what to improve. Climb better every session." Site tagline: "**Scan route. Rate form. Track progress.**" and "A private workspace for your climbing progress... with zero social media distraction." — [App Store description](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414); [climbrapp.me](https://climbrapp.me/)

### Inferences
- The feedback vocabulary is **dimensional, not diagnostic**: it tells you Balance is 6/10, not "you are over-gripping on the left crimp at 0:04." Nothing in the listing, site, or screenshots shows a named fault taxonomy (no "barn door", "chicken wing", "straight-arm", "hip rotation" callouts), no timestamped fault markers, no drill library, and no freeze-frame annotation beyond the continuous skeleton overlay. This is an inference from absence of evidence across all available surfaces, not a confirmed product limitation.
- The Chalkling→Apex (eight levels) vs. Bronze→Diamond→Apex Climber discrepancy between store and site suggests the rank system was renamed and one surface is stale. Which is current is unverified.

### Gaps
- The exact number and names of all per-dimension sub-scores is not fully enumerable. "Balance / Arms / Legs" are visible in one screenshot; the description names five inputs (movement, balance, footwork, arm usage, flow); the website names four (center of gravity, grip efficiency, foot placement precision, body balance). These three lists do not reconcile and no source enumerates the real UI set.
- Whether any text coaching accompanies the numeric scores (a sentence per dimension, say) is not shown in any screenshot. Unverified.
- The scoring scale's meaning (what 78 represents, whether it is grade-normalised) is not documented.

## Underlying technology

### Takeaway
The route-scan half is confirmed to run on **OpenAI** via the developer's own relay server. The form-scan half is confirmed on-device, and the visible skeleton overlay is consistent with Apple Vision body-pose estimation, but the developer has made no public statement identifying the model or method.

### Cited Findings
- Confirmed: route photos are "forwarded from there to **OpenAI**"; the policy adds that "data submitted through the API is not used to train their models" and that "OpenAI retains API inputs for up to 30 days" — [climbrapp.me/privacy](https://climbrapp.me/privacy/)
- Confirmed: video technique analysis is "processed entirely on your device" — [climbrapp.me/privacy](https://climbrapp.me/privacy/)
- The screenshot overlay is a 2D joint-and-limb skeleton (shoulders, elbows, wrists, hips, knees, ankles) drawn on the climber — [App Store screenshot 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/0b/fb/5f/0bfb5f07-0564-1933-fc59-5b5df1d15916/iphone_65_1242x2688_scan.png/900x0w.jpg)
- App Store feature bullet: "• AI-powered climbing technique analysis" and "• Pose overlay with movement replay" — [App Store description](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)
- Minimum OS is iOS 16.4; app bundle is 67.3 MB — [iTunes lookup API](https://itunes.apple.com/lookup?id=6789621414&country=us)

### Inferences
- **Inference, not sourced:** the form score is most likely hand-written heuristics computed over a per-frame 2D pose track (joint angles, center-of-mass path, limb extension, movement smoothness) rather than a learned model. Supporting reasoning: a 67 MB bundle leaves little room for a large on-device vision model; the stated dimensions (balance, arm usage, flow, center of gravity) are exactly the quantities you can derive arithmetically from a pose skeleton; and the on-device constraint rules out a large multimodal model. The developer has published nothing confirming this.
- **Inference:** the pose estimator is most plausibly Apple's Vision `VNDetectHumanBodyPoseRequest` (free, on-device, iOS 14+), which would explain both the iOS-only distribution and the small bundle. Unconfirmed.
- The architecture therefore is split: a cheap deterministic on-device pipeline for scores, and a paid LLM call for beta text. That means route-scan quality is bounded by whatever OpenAI model is behind the relay, and the per-scan marginal cost is why scanning is likely the gated feature.

### Gaps
- No statement anywhere identifying the pose framework, the specific OpenAI model, or whether any ML model beyond pose detection runs on-device.
- No technical writeup, blog post, or interview exists for this app.

## Pricing and what is gated

### Takeaway
Free to download with a **"Climbr Pro"** subscription. Four price points are registered: **$39.99 yearly, $29.99 (unlabelled, likely a second yearly or lifetime tier), $7.99 weekly, and $5.99 (unlabelled, likely monthly)**. What specifically sits behind the paywall is not documented publicly.

### Cited Findings
- App itself is **Free** (price 0.00) — [iTunes lookup API](https://itunes.apple.com/lookup?id=6789621414&country=us)
- In-App Purchases, exactly as listed on the store page: **"Climbr Pro Yearly — $39.99"**, **"Climbr Pro Weekly — $7.99"**, **"Climbr Pro — $5.99"**, **"Climbr Pro — $29.99"** — [App Store listing, Information section](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)
- Subscriptions are processed through RevenueCat — [climbrapp.me/privacy](https://climbrapp.me/privacy/)

### Inferences
- The weekly price ($7.99/wk ≈ $415/yr) against a $39.99 annual is the standard aggressive indie-subscription ladder designed to make the annual look cheap; the $7.99 weekly is almost certainly the default-selected paywall option. Inference from the price structure.
- The two bare "Climbr Pro" SKUs at $5.99 and $29.99 are most likely monthly and a legacy/alternate annual or lifetime tier. Apple's listing does not label them, so this is inference.
- Given the OpenAI marginal cost on route scans, route scanning is the most likely hard-gated or credit-limited feature. Unverified.

### Gaps
- **No free-trial length, scan-credit allowance, or feature gating table could be found.** The App Store description never mentions Pro, and climbrapp.me shows no pricing page. Whether there is a free trial, how many free scans you get, and whether form analysis is free while route scan is paid are all unverified.
- Google Play pricing: not applicable, no Android version.

## Ratings and review content

### Takeaway
The rating base is effectively nonexistent: **1 US rating (5 stars) and 5 German ratings (5 stars)**; every other storefront checked has zero. Exactly **one written review** exists worldwide that I could retrieve, and it is one sentence about the route-scan feature, not about feedback quality. There is no usable evidence either way on whether climbers find the feedback accurate or generic.

### Cited Findings
- US: average rating **5.0** from **1 rating**; same for current version — [iTunes lookup API, country=us](https://itunes.apple.com/lookup?id=6789621414&country=us)
- Germany: average rating **5.0** from **5 ratings**; no written reviews in the DE review feed — [iTunes lookup API, country=de](https://itunes.apple.com/lookup?id=6789621414&country=de)
- GB, FR, CA, AU, NL, JP storefronts: app is available but has **0 ratings** in each — iTunes lookup API per country
- The only written review found, in full. User "Josh.ft3", 5 stars, version 1.0, dated 2026-08-17, titled **"Cool climbing app"**: "**The scan feature is really cool to use**" — [Apple customer review RSS, id 6789621414](https://itunes.apple.com/us/rss/customerreviews/id=6789621414/sortBy=mostRecent/json)

### Inferences
- Six total ratings across all storefronts two months post-launch indicates negligible adoption. The 5.0 average carries no signal.
- The single review praises the route **scan**, not the form analysis, which is the only (very weak) directional datapoint on which half of the product lands with users.

### Gaps
- **There is no review evidence on feedback accuracy, actionability, or genericness.** Any claim in either direction would be fabrication.
- No Reddit (r/bouldering, r/climbharder), forum, YouTube, or blog discussion of this specific app was found. It does not appear in the one 2026 roundup of AI bouldering apps I located ([titans-grip.com](https://www.titans-grip.com/blog/best-bouldering-app-2026/) confirms no mention of Climbr by Ugur Kuten).

## Route photos, hold detection, gym directory, session logging

### Takeaway
Not video-only. It ships all four: photo-based hold detection and route tracing, an interactive map of nearby gyms and outdoor boulders, an automatic logbook, and an XP/rank progression layer.

### Cited Findings
- Feature list verbatim from the store: "• AI-powered climbing technique analysis / • Pose overlay with movement replay / • **Route scanning and hold detection** / • **Personal climbing logbook** / • Grade and performance tracking / • **XP progression and ranking system** / • On-device processing for maximum privacy" — [App Store description](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)
- Logging is automatic: "Every climb is saved automatically, giving you a complete climbing history in one place. Follow your grades, technique scores, and improvement over time" — [App Store description](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)
- Gym/crag map, screenshot 4: a map UI with a "Nearby 60" counter, filter chips **All / Gyms / Boulders**, a "Search this area" button, search and bookmark controls, and result cards showing distance and address (e.g. "1.4 km — Benchmark, 1414 Van Ness Ave, San Francisco, CA 94…", "Mission Cliffs 2.2 km"). Headline: "Find boulders and gyms nearby / Explore climbing spots around you, save your favorites and never miss your next session." — [App Store screenshot 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/c5/16/c6/c516c689-e63f-d96e-af63-baadf9ec4f78/iphone_65_1242x2688_map.png/900x0w.jpg)
- The website calls this the "Gym Tracker": "Save local gyms on an interactive map. Log active routes, keep tabs on wall resets, and manage your current climbing projects." — [climbrapp.me](https://climbrapp.me/)
- Precise Location is declared in the privacy label (not linked to identity, for App Functionality) — [App Store listing](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)

### Inferences
- The map's generic SF results and "Search this area" affordance suggest the gym directory is backed by a general POI search (Apple Maps / MapKit local search for climbing venues) rather than a curated climbing database. Inference from the screenshot, not sourced.
- Hold detection runs server-side through OpenAI (per the privacy policy) rather than as a local CV hold-segmentation model, which is unusual: most hold-detection implementations use local color segmentation.

### Gaps
- Whether "Log active routes, keep tabs on wall resets" is a real implemented feature or aspirational site copy is unverified; nothing in the App Store description mentions reset tracking.
- No source on the size or provenance of the gym/boulder dataset.

## Competitors doing AI climbing form analysis

### Takeaway
This is a crowded and very new niche. The closest direct competitors are **Bouldering AI: Coach**, **Climbah**, **ClimbTrace**, **Belay AI**, **Climbalyzer**, **ClimbAI** and **visionclimb**; Apple's own "You Might Also Like" shelf for Climbr names three of them. Climbah is the only one with a meaningful rating base. Lattice and Climbro are adjacent but are **not** form-analysis products.

### Cited Findings
- Apple's "You Might Also Like" shelf on the Climbr page lists: **Climbr - Bouldering Progress** ("Scan your boulder from a photo"), **visionclimb** ("AI Bouldering & Beta Advice"), and **ClimbAI: AI Climbing Coach** — [App Store listing](https://apps.apple.com/us/app/climbr-bouldering-form-scan/id6789621414)
- **Bouldering AI: Coach** (David Pavlovschii, id 6760506150), released 2026-04-02, v2.3.3 as of 2026-08-10, **0 ratings**. Its AI persona is named "Coach Seb." Store copy: "Film your attempts and get AI feedback on **body positioning, foot placement, hip angle, and movement efficiency**. Coach Seb breaks down what went wrong on a crux and what adjustments will get you through it." Also ships an AI chat coach, goal tracking, nutrition/macro targets, a training log and a technique library — [iTunes lookup, id 6760506150](https://itunes.apple.com/lookup?id=6760506150&country=us)
- A third-party roundup says Bouldering AI scores six areas — "**footwork, body positioning, body tension, grip technique, dynamic movement, and weight transfer and flow**" — names faults with timestamps ("It reads your foot placements, your hip position, and the move where you come off") and "builds your next drill around it." The same roundup states none of KAYA, Crimpd, Lattice, MoonBoard or Stōkt offer video review of user attempts — [titans-grip.com, Best Bouldering App 2026](https://www.titans-grip.com/blog/best-bouldering-app-2026/)
- The same roundup's search snippet gives Bouldering AI a "0–100 score on efficiency, finger tension, and beta reading" at "$19.99/month or $179.99/year" — this pricing appeared only in a search-result summary and I could **not** confirm it against the App Store listing, so treat it as unverified.
- **Climbah: Bouldering & Climb AI** (Prabhkirat Singh, id 6755648466), released 2025-12-05, v1.4.1 as of 2026-04-27, **4.875 stars from 32 ratings** — the largest rating base among the AI-coach cohort. Copy: "Upload videos of your climbing sessions and let our AI analyze your technique, body positioning, and movement efficiency... track your progress over time with intelligent video breakdowns." Also offers personalized training plans, equipment-specific workouts (hangboard, campus board, system board, kettlebell, grip trainers, rice bucket) and voice coaching — [iTunes lookup, id 6755648466](https://itunes.apple.com/lookup?id=6755648466&country=us)
- **Climbr - Bouldering Progress** (Athanor Studio, id 6803155208), released 2026-09-08, **0 ratings**, is a near-identical name and a partially overlapping product: "Photograph your boulder, tap the first hold of your route: Climbr outlines the boulder on the real photo of the wall," plus gym map, logbook, monthly leaderboard. Its paid tier: "Climbr Pro unlocks **unlimited scans**, your progression, stats by grade, consistency, personal bests. **Yearly plan with a 3-day free trial**, or monthly." Notably it has **no** video/form analysis — [iTunes lookup, id 6803155208](https://itunes.apple.com/lookup?id=6803155208&country=us)
- **ClimbTrace** positions itself as "First On-Device AI Climbing Analysis Tool" — [climbtrace.com](https://www.climbtrace.com/)
- **Belay AI** describes "real-time feedback on climbing techniques" using computer vision, with both live analytics and pre-recorded video analysis — [belay.ai](https://belay.ai/)
- Other named entrants: **Climbalyzer** ([climbalyzer.com](https://climbalyzer.com/)), **Cima** ([getcima.app](https://getcima.app/)), **ClimbAI** ([climbai.app](https://climbai.app/))
- **Climbro** is explicitly not a form-analysis product: it is a hardware/testing product — "a set of tests that evaluates your finger strength, endurance and physical condition, and identifies your strengths, weaknesses" — [climbro.com](https://climbro.com/)

### Inferences
- Climbr's differentiators versus the cohort are (a) genuinely on-device video processing with a no-account, no-analytics privacy stance, and (b) the gym/boulder map. Its weaknesses are the thin feedback vocabulary (dimension bars vs. Bouldering AI's timestamped faults plus prescribed drills) and the absence of any chat coach or training plan.
- "Climbr: Bouldering Form Scan" vs. "Climbr - Bouldering Progress" is a direct name collision between two apps launched three weeks apart, both doing photo route-scanning with a gym map and a "Climbr Pro" tier. Expect discovery confusion; a search for either returns the other.
- The entire AI-climbing-coach category appears to have formed in late 2025 / 2026, is dominated by solo-indie releases, and essentially none of them have enough ratings to signal real product quality. Climbah (32 ratings) is the only one above noise.

### Gaps
- Pricing for Bouldering AI, Climbah, ClimbTrace, Belay AI, Climbalyzer and ClimbAI was not individually verified against their store listings; only the search-summary figure for Bouldering AI surfaced, unconfirmed.
- Lattice was not researched directly here. The one roundup consulted asserts Lattice does not do video form review, but that is a single secondary source.
- No head-to-head comparison or independent test of feedback accuracy across these apps exists that I could find.
