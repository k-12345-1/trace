# Climbr - Bouldering Progress (Athanor Studio, iOS ID 6803155208)

*All data verified 2026-10-12 via the iTunes Lookup/Search API, the live apps.apple.com listing HTML, the developer's own site, and the app's own App Store screenshot images (downloaded and inspected at 900px). Anything I could not verify is listed under Gaps.*

## Identity: App Store ID, developer, launch date, version and update history

### Takeaway
Confirmed and unambiguous: **ID 6803155208, "Climbr - Bouldering Progress", developer "Athanor Studio" (artist ID 1759394561), bundle `com.athanor-studio.climb`, released 2026-09-08, currently at version 2.77 (pushed 2026-10-12)**. This is a different app, different developer, different bundle id, and a different feature set from "Climbr: Bouldering Form Scan" (ID 6789621414, Ugur Kuten, bundle `com.crux.climbingapp`).

### Cited Findings
- Track ID 6803155208; trackName "Climbr - Bouldering Progress"; artistName "Athanor Studio"; artistId 1759394561; bundleId `com.athanor-studio.climb`; releaseDate `2026-09-08T07:00:00Z`; version `2.77`; currentVersionReleaseDate `2026-10-12T15:04:51Z`; price Free; primaryGenre Sports; contentRating 4+; fileSize 112,134,144 bytes (112.1 MB); minimumOsVersion 18.0; languages EN + FR — [iTunes Lookup API](https://itunes.apple.com/lookup?id=6803155208&country=us)
- Listing URL: https://apps.apple.com/us/app/climbr-bouldering-progress/id6803155208 ; developer page https://apps.apple.com/us/developer/athanor-studio/id1759394561 ; seller URL https://athanor-studio.io/climbr/ — [iTunes Lookup API](https://itunes.apple.com/lookup?id=6803155208&country=us)
- App Store page states "Seller: Athanor Studio", "Copyright © 2026 Athanor Studio", "In-App Purchases: Yes" — [apps.apple.com listing](https://apps.apple.com/us/app/climbr-bouldering-progress/id6803155208)
- **The collision app is distinct**: ID 6789621414, "Climbr: Bouldering Form Scan", developer Ugur Kuten, bundle `com.crux.climbingapp`, released 2026-08-16, version 1.2.1 (2026-10-06), 5.0★ from **1** rating in US. Its own copy: "Climbr helps you improve faster with AI-powered technique analysis, route scanning, and progress tracking... Record your climb using your phone and receive an instant technique score based on your movement, balance, footwork, arm usage, and flow. Replay every attempt with a pose overlay... Scan routes: Not sure how a problem goes? Take a photo of the wall, choose the hold color, and Climbr detects the route, traces the sequence from s[tart]..." — [iTunes Lookup API](https://itunes.apple.com/lookup?id=6789621414&country=us)
- **Full version history, verbatim release notes** (from the live listing's Version History shelf). 20 shipped versions in 34 days:
  - 2.77 — 2026-10-12 — "- Bug fixes and improvements"
  - 2.76 — ~2026-10-08 ("4d ago") — "- Leaderboard improvements"
  - 2.74 — ~2026-10-07 ("5d ago") — "Bug fixes and improvements."
  - 2.73 — Oct 4 — "- bug fixes"
  - 2.72 — Oct 3 — "- Added boulder styles - New chart to spot your strengths and weaknesses"
  - 2.71 — Oct 1 — "- bug fix & improvements"
  - 2.70 — Sep 30 — "- Smoother performance - **Improved scanning** - Improved statistics charts"
  - 2.69 — Sep 29 — "Improvements and bug fixes"
  - 2.68 — Sep 26 — "- **scan improvement** - bug fixes"
  - 2.67 — Sep 25 — "bug fixes"
  - 2.66 — Sep 24 — "- Share your sessions and boulders on social media - Redesigned boulder details page - Bug fixes and improvements"
  - 2.65 — Sep 23 — "- **Improved scanning** - Improved profile - UX improvements"
  - 2.64 — Sep 22 — "- Profile: improvements and new stats - **New: Climbr Pro**"
  - 2.63 — Sep 19 — "- fix bug and technical improvements"
  - 2.62 — Sep 18 — "- **Improved scanning** - Support for number-based grading (Block'Out, etc.) - UX improvements"
  - 2.61 — Sep 17 — "• Per-gym leaderboard • Profile improvements • UX improvements"
  - 2.6 — Sep 14 — "• Leaderboard added • Interface improvements"
  - 2.3 — Sep 12 — "- amélioration du scan - amélioration de la UI" (French, untranslated)
  - 2.0 — Sep 8 — (no notes; launch build)
  — [apps.apple.com listing, Version History](https://apps.apple.com/us/app/climbr-bouldering-progress/id6803155208)
- Android counterpart exists: package `com.athanorstudio.climb` on Google Play, "Climbr" by Athanor Studio, **100+ downloads**, "Updated on Oct 7, 2026", in-app purchases, content rating Everyone, no star rating displayed yet — [Google Play](https://play.google.com/store/apps/details?id=com.athanorstudio.climb&hl=en_US)

### Inferences
- Launching at version "2.0" rather than 1.0, and the French-only release notes on 2.3, suggest a French-first soft launch with a pre-App-Store build history; the app was almost certainly developed and tested in France before the 2026-09-08 public release.
- "Scanning" appears in 4 of the 20 release notes (2.3, 2.62, 2.65, 2.68, 2.70). It is the feature they keep re-touching, which is consistent with hold detection being the hard, not-yet-settled part of the product.
- Climbr Pro did not exist at launch; it was introduced on Sep 22 in v2.64, i.e. **two weeks after launch** — the app shipped free first and monetised after.

### Gaps
- No TestFlight/beta history, no changelog beyond what Apple's Version History shelf renders.

## What the route scan actually does

### Takeaway
The user photographs the **whole wall**, taps **one hold** (the first/start hold of their route), and the app segments and outlines the rest of the route's holds automatically — detection appears to key on hold colour. The photo is uploaded to **Athanor's own backend (Google Cloud / Firebase)** for detection; it is **not on-device**. Post-scan editing by the user is not described anywhere in the marketing copy, and the app describes no manual correction step.

### Cited Findings
- **US App Store description, verbatim**:
  > "Climbr is the fastest way to log your boulders in the gym.
  > Photograph your boulder, tap the first hold, log every attempt: your progress, gym by gym, at a glance.
  >
  > SCAN YOUR BOULDER FROM A PHOTO
  > • Photograph your boulder, tap the first hold of your route: Climbr outlines
  > the boulder on the real photo of the wall.
  >
  > YOUR BOULDERING LOG AT A GLANCE
  > • On every attempt, tap the hold you fell on.
  > • In progress, sent, flashed: your logbook sorted by circuit colour
  > • A progress disc on each boulder, telling you where you stand
  >
  > FIND THE GYMS AROUND YOU
  > • The gyms around you on the map
  >
  > TRACK YOUR PROGRESS
  > • Your training volume
  > • Your level gym by gym, colour by colour
  > • Your sessions, your flashes, the hardest colour you've sent
  >
  > MEASURE UP
  > • The monthly leaderboard: attempts, tops, flashes
  >
  > CLIMBR PRO
  > Climbr Pro unlocks unlimited scans, your progression, stats by grade, consistency, personal bests. Yearly plan with a 3-day free trial, or monthly."
  — [iTunes Lookup API](https://itunes.apple.com/lookup?id=6803155208&country=us)
- **French App Store description, verbatim** (shorter; no "progress disc", no "gyms map" bullet, leaderboard framed differently):
  > "Climbr est la façon la plus rapide de tracker tes blocs en salle.
  > Prends ton bloc en photo, touche la première prise, note chaque essai et suis ta progression en un clin d'œil.
  >
  > SCANNE TON BLOC AVEC UNE PHOTO
  > • Prends ton bloc en photo, touche la première prise de ta voie : Climbr détoure le bloc sur la vraie photo du mur.
  >
  > TON SUIVI DE BLOC EN UN CLIN D'ŒIL
  > • À chaque essai, touche la prise où tu es tombé.
  >
  > SUIS TA PROGRESSION
  > • Ton volume d'entraînement
  > • Ton niveau salle par salle, cotation par cotation
  >
  > CLASSEMENT
  > • Suis ta position par rapport aux autres grimpeurs de ta salle
  >
  > CLIMBR PRO
  > Climbr Pro débloque le scan sans limite, ta progression, tes stats par niveau, ta régularité, tes records. Abonnement annuel avec 3 jours d'essai gratuit, ou mensuel."
  — [iTunes Lookup API (fr)](https://itunes.apple.com/lookup?id=6803155208&country=fr)
- **Developer site tagline, verbatim (French)**: "Ton carnet de bloc pour progresser" and "Scanne ton bloc, note tes essais et suis ta progression. Une photo du mur, une prise de ta voie, et Climbr la détoure." — [athanor-studio.io/climbr](https://athanor-studio.io/climbr/)
- The site describes a 7-step flow: scan the wall → select a hold from your route → log each attempt hold-by-hold → organise routes by session → find nearby gyms → compare with other climbers at your gym → analyse progression metrics — [athanor-studio.io/climbr](https://athanor-studio.io/climbr/)
- **Scan camera UI**: in-camera instruction reads **"Frame the whole wall"** — the user is told to capture the entire wall, not just their problem. Camera screen shows a gym selector pill at top ("Bouldering Project · New York"), a flash toggle, a photo-library thumbnail (so an existing photo can be used, not only a live capture), and a shutter button. — App Store screenshot 2 of 7, `02-scan.png` ([image](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/08/c5/3e/08c53e22-0d9d-5203-bfdf-7041348b8625/02-scan.png/900x0w.jpg))
- **Processing location, verbatim from the privacy policy**: "When you scan a wall, the photo is sent to our backend (Google Cloud / Firebase) to detect the holds." And: "For the scan itself, it is processed in memory and not stored; we keep only technical logs (timing, number of holds)." Photos are retained only if the boulder is shared; otherwise discarded after processing. Policy last updated **September 30, 2026**. — [athanor-studio.io/privacy.html](https://athanor-studio.io/privacy.html)
- App Store privacy label lists "User Content: Photos or Videos" under **Data Linked to You**, used for App Functionality — consistent with wall photos being uploaded and tied to an account. — [apps.apple.com listing, App Privacy](https://apps.apple.com/us/app/climbr-bouldering-progress/id6803155208)

### Inferences
- "Tap the first hold → Climbr outlines the boulder" plus the logbook being "sorted by circuit colour" and the screenshots showing every detected hold sharing one colour strongly implies **colour-based segmentation seeded by the tapped hold**: the tap tells the model which colour circuit you mean, and detection finds the rest of that colour on the wall. No source states the algorithm, so treat this as inference, not fact.
- No editing/correction UI is mentioned in any copy or shown in any screenshot (no "add hold", "remove hold", "adjust" affordance visible on the detail screen). Either editing does not exist, or it is hidden behind the "..." overflow menu on the boulder detail page. Not verifiable without installing the app.
- The scan is server-side and gated by a scan quota ("unlimited scans" is the headline Pro unlock), which implies a real per-scan inference cost — consistent with a hosted vision model rather than Apple Vision on-device.
- The policy names Google Cloud / Firebase as the backend but no model vendor, so whether they run their own segmentation model or call a third-party vision API is unknown.

### Gaps
- **Which model / vendor does the detection** — the privacy policy names only Google Cloud / Firebase as infrastructure and does not name an AI subprocessor. Could not verify whether a third-party model (Gemini, OpenAI, Roboflow, a self-trained segmentation net) is involved.
- **How much editing the user does after a scan** — no source states this. Not described in copy, not visible in screenshots.
- **Scan quota on the free tier** — "unlimited scans" is the Pro benefit, so free is limited, but the actual free number is not published anywhere I could find.
- **Failure/retry behaviour** when detection is wrong — undocumented.

## How the scan results actually look in the screenshots

### Takeaway
Results look genuinely clean: holds are rendered as **filled colour overlays with a crisp white outline, traced to the hold's real silhouette** (not boxes, not circles, not numbers), composited onto the original wall photo. Start and top are labelled with black "START" / "TOP" pills. No numbering of the sequence.

### Cited Findings
- **Boulder detail screen** (screenshot 3, `03-fiche.png`, caption "Track your progress"): header "● Red · Bouldering Project · New York". On the real wall photo, roughly 12 red holds are filled solid red and outlined in white, each outline following the hold's actual irregular shape. A black pill labelled **"START"** sits under the lowest hold; a black pill labelled **"TOP"** sits beside the highest. A horizontal white line across the image marks the high point reached, with the region below it tinted (progress visualisation). Below: a row reading "SESSIONS 2 | ATTEMPTS 5 | [green ring] 85%", then "5th attempt · 25 Sep at 18:58 · 85%", and a large orange CTA "+ 6th attempt". — [image](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/c7/02/27/c702276e-3ee2-b277-6cff-cc04f7bbcea9/03-fiche.png/900x0w.jpg)
- **Logbook grid** (screenshot 1, `01-projet.png`, caption "Your bouldering log at a glance"): title "My boulders"; filter chips "All / Bouldering Project · New York / Movement Gowanus · N…"; state chips "In progress / Sent / Flashed"; colour-count chips (yellow 5, red 6, green 5, purple 3, orange 2, black 1, blue 8, pink …). Four photo cards, each a real wall photo with that route's holds highlighted in its circuit colour and white-outlined. Cards labelled "● Green / 30 Aug" with a yellow **69%** ring, "● Pink / 25 Aug" with a green **TOP** ring, "● Blue / 14 Sep" with a green **80%** ring, "● O… / 13 Sep". Floating orange button **"Scan a route"**. Tab bar: Project · Gyms · Leaderboard · Profile. — [image](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/fe/df/f5/fedff548-66a7-7626-2a58-8bf00020a745/01-projet.png/900x0w.jpg)
- Detection quality in the grid thumbnails is noticeably mixed: the Green and Blue cards each show ~10-18 highlighted holds including several very small ones, and the Pink card highlights a large scatter of pink holds spread across the panel — on a busy gym wall these read more like "every hold of this colour on the wall" than "the 8 holds of this one problem". — [image, card 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/fe/df/f5/fedff548-66a7-7626-2a58-8bf00020a745/01-projet.png/900x0w.jpg)
- **Screenshot caption headlines, verbatim, in listing order** (burned into the images):
  1. "Your bouldering log at a glance"
  2. "Scan your boulder from a photo"
  3. "Track your progress"
  4. "Analyse your stats"
  5. "Improve your style and weak spots"
  6. "See how you rank in your gym"
  7. "Find the gyms around you"
  — App Store screenshots 1-7 for [id6803155208](https://apps.apple.com/us/app/climbr-bouldering-progress/id6803155208)
- Internal screenshot filenames leak the screen names: `01-projet`, `02-scan`, `03-fiche`, `07-profil`, `09-styles`, `04-classement`, `05-salles` — French, and numbered up to 09, implying at least two unshipped/unused marketing screens. — [iTunes Lookup API screenshotUrls](https://itunes.apple.com/lookup?id=6803155208&country=us)

### Inferences
- The outlines are polygon/mask segmentations, not bounding boxes — the white strokes follow concave hold edges. That is a meaningfully higher-quality result than a detector that draws rectangles.
- The screenshots are marketing-grade and may be hand-cleaned; the real-world output on a crowded dual-set wall is likely messier than shown. The Pink card hints at the obvious failure mode (two problems of the same colour on one panel merging into one "route").

### Gaps
- No video preview on the listing (`features: []`, no app preview), so I could not see the scan animate or see a failure case.
- No iPad screenshots exist (`ipadScreenshotUrls: []`).

## Everything else the app does

### Takeaway
It is a gym-bouldering logbook plus a gym directory plus a per-gym social leaderboard plus a stats dashboard. **There is no video analysis, no pose/form feedback, no beta videos, no friends/feed/follow graph, and no outdoor crag content.**

### Cited Findings
- **Attempt logging**: "On every attempt, tap the hold you fell on." Each boulder carries sessions count, attempts count and a percentage "progress disc"; states are "In progress / Sent / Flashed". — [iTunes Lookup API](https://itunes.apple.com/lookup?id=6803155208&country=us); screenshots 1 and 3
- **Grades**: colour-circuit-first, not V-scale-first. Routes are identified by circuit colour ("Red", "Pink", "Blue"), stats are "your level gym by gym, colour by colour", and the profile shows "Highest grade ● Blue". v2.62 added "Support for number-based grading (Block'Out, etc.)" — i.e. numeric-circuit French gyms. — [listing description + Version History](https://apps.apple.com/us/app/climbr-bouldering-progress/id6803155208)
- **Profile / stats screen** (screenshot 4, caption "Analyse your stats"): W/M/Y/ALL period toggle; "THIS WEEK vs LAST WEEK" tiles "TOPS 16 ↑6 | FLASHES 4 ↑1 | SESSIONS 3"; "Highest grade ● Blue"; a "TRAINING VOLUME" stacked bar chart by weekday with legend "17 boulders attempted / 16 boulders sent"; "YOUR GYMS" list with per-gym counts (Bouldering Project · New York 24, Movement Gowanus · New York 20); a per-gym bar chart by circuit colour with send ratios (4/4, 2/2, 3/3, 2/2, 1/1, 4/5). — [image](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/da/0a/02/da0a02d1-a95b-a79f-e1be-f37f5688015b/07-profil.png/900x0w.jpg)
- **Styles / weaknesses screen** (screenshot 5, caption "Improve your style and weak spots", added in v2.72 on Oct 3): a 13-segment radial chart centred on "96 boulders" with segments labelled Slab, Dynamic, Coordination, Compression, Power, Mantle, Traverse, Arête, Dihedral, Volumes, Roof, Overhang, Vertical. Below it "YOUR STRENGTHS AND WEAKNESSES" as a ranked bar list with exact values: Vertical 89%, Overhang 88%, Roof 80%, Volumes 75%, Power 75%, Coordination 69%, Compression 69%, Arête 67%, Traverse 67%, Dihedral 62%, Dynamic 57%, Slab 27%, Mantle 25%. Below that a "CONSISTENCY" contribution-graph heatmap. — [image](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/ec/cc/cc/eccccc4f-f9be-3ea9-5297-7c76cf11c441/09-styles.png/900x0w.jpg)
- **Leaderboard** (screenshot 6, caption "See how you rank in your gym"): scoped to one gym, tabs "Boulders / Leaderboard", header "SEPTEMBER · 26 CLIMBERS", toggle "Tops / Flashes", a row of circuit-colour filter chips, then a ranked list (1 Tyler 21, 2 Ryan 19, 3 Max 18, 4 Olivia 16, 5 Priya 16, 6 Maya 16, 7 Noah 13, 8 Marcus) with each climber's per-colour breakdown as coloured dot counts. Floating orange "Scan here" button. Leaderboard shipped v2.6 (Sep 14), per-gym scoping v2.61 (Sep 17). — [image](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/15/cf/9e/15cf9e17-6563-3bc7-c785-94cdf95ed752/04-classement.png/900x0w.jpg)
- **Gym directory/map** (screenshot 7, caption "Find the gyms around you"): a map (attributed "© OpenStreetMap" in the tile credit, though the privacy policy names Apple Maps on iPhone) with branded gym pins — The Gravity Vault Hoboken, Brooklyn Boulders Queensbridge, VITAL Climbing Gym, MetroRock Brooklyn, Bouldering Project — "Search here" button, a "Search for a gym" field, and an "AROUND YOU" distance-sorted list: Everyday Athlete · New York 818 yd, Movement Gowanus · New York 1 mi, Bouldering Project · New York 1 mi, The Cliffs at DUMBO · Brooklyn 1 mi, VITAL Climbing Gym · New York 1.8 mi. Gyms carry real logos. — [image](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/7d/f8/94/7df8943d-50f8-1f92-510e-35cadc8b0cfc/05-salles.png/900x0w.jpg)
- **Sharing**: v2.67 (Sep 25) added "Share your sessions and boulders on social media"; the boulder detail screen has a share icon. — [Version History](https://apps.apple.com/us/app/climbr-bouldering-progress/id6803155208)
- **Tab bar is four tabs**: Project(s) · Gyms · Leaderboard · Profile. — screenshots 1, 4, 6, 7
- **No video analysis of any kind** appears in the description, the release notes, the screenshots, or the developer site. (This is the main functional difference from the name-collision app, whose entire pitch is pose-overlay technique scoring.) — [listing](https://apps.apple.com/us/app/climbr-bouldering-progress/id6803155208); [athanor-studio.io/climbr](https://athanor-studio.io/climbr/)

### Inferences
- The gym database is seeded with real branded US and French gyms, which means they have built or licensed a gym directory rather than relying on user-entered gym names. The leaderboard being per-gym and monthly only works if gyms are canonical entities.
- The "styles" taxonomy (13 angles/movement types) must be user-tagged or inferred per boulder; nothing suggests it comes from the scan. The feature shipped Oct 3, 25 days after launch, so it is new and probably thin.
- The social layer is deliberately shallow: a monthly ranked list, no follows, no comments, no feed. Low moderation surface, low build cost.

### Gaps
- How gyms get into the directory (self-serve submission? scraped? manual?) — unknown.
- Whether "styles" are tagged by the user, by the AI, or by the gym — unknown.
- Whether sends are verified in any way for the leaderboard (self-reported is the obvious assumption but unconfirmed).

## Pricing

### Takeaway
Free to download; **Climbr Pro is $3.99/month or $24.99/year with a 3-day free trial on the yearly plan**. The free tier is limited by a scan quota and withholds the analytics screens. There is no credit purchase, no lifetime tier, no consumable IAP.

### Cited Findings
- In-App Purchases listed on the US App Store page, verbatim: **"Climbr Pro Monthly — $3.99"** and **"Climbr Pro Yearly — $24.99"**. Only these two. — [apps.apple.com listing, In-App Purchases](https://apps.apple.com/us/app/climbr-bouldering-progress/id6803155208)
- Pro benefits, verbatim: "Climbr Pro unlocks unlimited scans, your progression, stats by grade, consistency, personal bests. Yearly plan with a 3-day free trial, or monthly." — [iTunes Lookup API](https://itunes.apple.com/lookup?id=6803155208&country=us)
- App itself is free (`formattedPrice: "Free"`, `price: 0.0`); free in all storefronts checked (US, GB, DE, CA, "Gratuit"/"Gratis" in FR/DE). — [iTunes Lookup API](https://itunes.apple.com/lookup?id=6803155208&country=us)
- Pro was introduced in v2.64 on Sep 22, 2026 ("- Profile: improvements and new stats - New: Climbr Pro"), two weeks after the Sep 8 launch. — [Version History](https://apps.apple.com/us/app/climbr-bouldering-progress/id6803155208)
- App Store privacy label declares **"Data Used to Track You: Purchases, Identifiers, Usage Data"** and ad/marketing use of usage + advertising data — the app runs paid-acquisition tracking. — [apps.apple.com listing, App Privacy](https://apps.apple.com/us/app/climbr-bouldering-progress/id6803155208)

### Inferences
- $24.99/yr against $3.99/mo is a 48% annual discount — a hard push toward the yearly plan, and the 3-day trial exists only on yearly, which is a standard trial-to-annual funnel.
- Free users get scanning (capped) but not the stats dashboard, styles chart, consistency heatmap or PBs. The paywall sits on *analysis*, not on *logging*.

### Gaps
- The exact free scan allowance is not published.
- Non-US price points not checked beyond confirming the app itself is free.

## Ratings and reviews by storefront

### Takeaway
Almost no public review footprint. **France is the only storefront with any ratings at all: 5.0★ from 9 ratings. US, UK, Germany and Canada each show 0 ratings and 0 reviews.** The customer-reviews RSS feed returns zero written review entries for France, so I could find **no quotable written review text anywhere** — and I will not invent one.

### Cited Findings
- FR storefront: title localised to **"Climbr - Progression Escalade"**, averageUserRating **5**, userRatingCount **9**, price "Gratuit" — [iTunes Lookup API (fr)](https://itunes.apple.com/lookup?id=6803155208&country=fr)
- US storefront: averageUserRating 0, userRatingCount 0, userRatingCountForCurrentVersion 0 — [iTunes Lookup API (us)](https://itunes.apple.com/lookup?id=6803155208&country=us)
- GB, DE, CA storefronts: all 0 ratings, 0 count (app is listed and free in all of them) — iTunes Lookup API for country codes gb/de/ca
- The France customer-reviews RSS feed (`https://itunes.apple.com/fr/rss/customerreviews/id=6803155208/sortBy=mostRecent/json`) returns **0 review entries** — the 9 FR ratings are star-only, with no written text published. — [Apple customer reviews RSS](https://itunes.apple.com/fr/rss/customerreviews/id=6803155208/sortBy=mostRecent/json)
- Google Play: **100+ downloads**, no aggregate star rating displayed. — [Google Play](https://play.google.com/store/apps/details?id=com.athanorstudio.climb&hl=en_US)
- The developer's own site claims "Climbr — 5.0★" — which matches the 9-rating French figure, not a global one. — [athanor-studio.io](https://athanor-studio.io/)

### Inferences
- 9 ratings and 100+ Android installs five weeks post-launch means this app has essentially **no install base yet**. Its 5.0★ is statistically meaningless.
- Combined with the privacy label declaring tracking for advertising and the use of Tenjin→Meta attribution, they look like they are just starting paid acquisition rather than riding organic growth.

### Gaps
- No written user reviews exist to quote, in any storefront. This is a hard gap, not a search failure — the RSS feed is empty.
- Could not check every storefront; checked US, FR, GB, DE, CA.

## What is Athanor Studio

### Takeaway
A small independent app studio **based in Paris, France, founded 2024**, that builds and publishes its own consumer apps. Three apps on the App Store. No named founders, no press, essentially no public footprint beyond its own website and the app listings.

### Cited Findings
- Verbatim from its own privacy policy: **"Athanor Studio is an independent app studio based in Paris, France."** Contact: `contact@athanor-studio.io`. Policy last updated September 30, 2026. — [athanor-studio.io/privacy.html](https://athanor-studio.io/privacy.html)
- Site self-description, verbatim: "We build and scale apps. Athanor Studio turns ideas into apps, handling everything from product vision and development to user acquisition and long-term scaling." Founded **2024**; named after the alchemist's furnace. — [athanor-studio.io](https://athanor-studio.io/)
- **Full App Store catalogue — three apps, all under artistId 1759394561**:
  - 6575388387 — "Healthy Guru: Calorie & Macro" — Health & Fitness — released 2024-10-02
  - 6760978629 — "Clash List" — Games — released 2026-04-27
  - 6803155208 — "Climbr - Bouldering Progress" — Sports — released 2026-09-08
  — [iTunes Lookup API, developer id 1759394561](https://itunes.apple.com/lookup?id=1759394561&entity=software&limit=50&country=us)
- Their own site claims Healthy Guru has "150k+ installs and 4.6★". — [athanor-studio.io](https://athanor-studio.io/)
- Healthy Guru uses the same architectural pattern as Climbr's scan: "Meal photos you take in the app are sent to our backend to be analysed and turned into nutrition data" — a server-side photo-to-structured-data pipeline. — [athanor-studio.io/privacy.html](https://athanor-studio.io/privacy.html)
- Climbr's third-party stack, from the privacy policy: Google Cloud / Firebase (backend, crash reporting, app integrity), **Mixpanel** (product analytics), **Tenjin** (attribution, which forwards data to Meta/Facebook/Instagram), Apple Maps on iPhone / Google Maps on Android. — [athanor-studio.io/privacy.html](https://athanor-studio.io/privacy.html)
- Climbr contact and socials listed on the product page: `climbr@athanor-studio.io`, Instagram and TikTok both **@climbr.application**. — [athanor-studio.io/climbr](https://athanor-studio.io/climbr/)

### Inferences
- Climbr is a studio product built on a pattern they already proved with Healthy Guru (photo in → server-side model → structured data → freemium analytics paywall). That makes the scan feature a repeat of an in-house capability rather than a one-off experiment, and it suggests they will iterate on detection quality rather than abandon it.
- A Paris studio explains the French-first launch, the circuit-colour-centric grading model (standard in French gyms) and the Block'Out numeric-grade support added in v2.62.

### Gaps
- **No named founders or team members** found anywhere.
- **No press, Product Hunt launch, Reddit thread, or forum discussion found.** Targeted searches for the studio and the app returned only the studio's own site, the store listings, and unrelated same-named apps. If any Reddit/r/bouldering discussion exists, it did not surface.
- Instagram/TikTok accounts are claimed by the developer's site but I did not verify they exist or measure their following.
- Legal entity name, registration and company size — not published.

## Other currently listed iOS apps with names close to "Climb(r) - Bouldering Progress"

### Takeaway
Nine live App Store apps contain "Climbr"/"Climber"-adjacent names; two of them are directly confusable with the target. Listing them with ID and developer makes the target unambiguous.

### Cited Findings
Results from the iTunes Search API, `term=climbr` and `term=bouldering progress`, entity=software, US storefront, retrieved 2026-10-12 — [iTunes Search API](https://itunes.apple.com/search?term=climbr&entity=software&limit=50&country=us):

| App name | Developer | Track ID | Released | Current ver / date |
|---|---|---|---|---|
| **Climbr - Bouldering Progress** ← **TARGET** | **Athanor Studio** | **6803155208** | 2026-09-08 | 2.77 / 2026-10-12 |
| Climbr: Bouldering Form Scan ← the collision | Ugur Kuten | 6789621414 | 2026-08-16 | 1.2.1 / 2026-10-06 |
| Climbr - Climbing Log | Mitaanshu Agarwal | 6772633377 | 2026-06-06 | 1.0 / 2026-06-06 |
| Climbr for World Climbing | Blaz Solar | 1600249798 | 2023-06-11 | 3.10.2 / 2026-07-07 |
| climbr: Screen Time Blocker (unrelated category) | Jacob Simangunsong | 6792069014 | 2026-07-20 | 1.1 / 2026-08-10 |
| GoClimbr Climbing & Bouldering | Stefano Barbato | 6754591014 | 2025-11-22 | 1.5.5 / 2026-09-03 |
| CLMBR (connected rowing/climbing hardware, unrelated) | CLMBR | 1528650643 | 2021-05-13 | 2.2.21 / 2026-03-18 |
| BetterClimber | Claudiu Cheles | 6758965407 | 2026-03-03 | 1.5.0 / 2026-08-19 |
| Rockademy - Bouldering Climbing | 杭州柒遐科技有限责任公司 | 6740552981 | 2025-01-30 | 2.0.0 / 2025-12-16 |

Also near in positioning though not in name (same search, "bouldering progress"): Boulder Log: Climb Tracker (6773972549, Maxwell William Lemasters), Gecko: Bouldering Tracker (6781747758, Noam Miller), Talus: Bouldering Log (6779186802, Erin Nodland), Ascendit Bouldering (6754680018, Vincent Duong), Climbah: Bouldering & Climb AI (6755648466, Prabhkirat Singh), CragMate: Climbing Logbook (6759402724, Alexander Batalov), Climbest – Bouldering Workouts (6741854953, Filipp Bazun), OnSet Climbing (6781158858, ONSET OPERATIONS LLC), BoulderBuilder (6805159301, Keyan Azbijari), Boulder Tracker: Sendy (6738629933, Jennifer Kersh) — [iTunes Search API](https://itunes.apple.com/search?term=bouldering%20progress&entity=software&limit=50&country=us)

Apple's own "You Might Also Like" shelf on the target's listing names: A BLOC, Bloc Session, Climb World, Climbory: Climbing Log, Gastón, Hiivance, Sprai: Spraywall Climbing, Vertika, onecrag — [apps.apple.com listing](https://apps.apple.com/us/app/climbr-bouldering-progress/id6803155208)

### Inferences
- The only genuine ambiguity is with 6789621414. They are cleanly separable on every axis: developer (Athanor Studio vs Ugur Kuten), bundle (`com.athanor-studio.climb` vs `com.crux.climbingapp`), launch (Sep 8 vs Aug 16), and product (logbook + colour-circuit scan + leaderboard, no video, vs pose-overlay technique scoring with scanning as a secondary feature).
- The bouldering-logbook category is crowded and churning: at least ten of the apps above launched in 2026 alone.

### Gaps
- Searches were US-storefront only and limited to 50 results per term; a non-US-only or differently-named competitor could be missed.
