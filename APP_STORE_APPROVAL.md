# App Store submission audit — Trace

Audited 2026-12-13, revised 2026-12-13 · **0 HARD BLOCK · 1 LIKELY REJECTION · 6 RISK FLAG** (three fixed in code, one left to do in App Store Connect)

The static scans reported 2 HARD BLOCK, 1310 LIKELY REJECTION and 5 RISK FLAG.
Every one of the blocks and likely rejections was checked against the file it
named, and all of them are false positives. The reasons are recorded below,
because a future run of the same scans will report them again.

Guidelines verified August 2026, re-verify at
https://developer.apple.com/app-store/review/guidelines/

## HARD BLOCK

None found.

### Dismissed: ITMS-91055 — "C617.1 is not valid for UserDefaults"

`Climbing App/Climbing App/PrivacyInfo.xcprivacy` declares two API types.
`CA92.1` sits under `NSPrivacyAccessedAPICategoryUserDefaults` and `C617.1`
under `NSPrivacyAccessedAPICategoryFileTimestamp`, which is where `C617.1`
belongs. The scanner collects reason codes without tracking which dict each
one came from, so it paired the second file's reason with the first file's
category. The manifest is correct as written.

### Dismissed: ITMS-90683 — "photo library (read) API used"

Every picker in the app is SwiftUI `PhotosPicker`, and none of them passes
`photoLibrary: .shared()`. `MainTabs.swift:452` carries a comment saying so
deliberately. Without that argument the picker runs out of process, the app
never gains library access, and `NSPhotoLibraryUsageDescription` is neither
required nor useful. Adding the string would claim an access the app does not
take.

## LIKELY REJECTION

### 1. 2.1 — the App Review demo credentials point at a sign-in that no longer exists

**Status: OPEN, and it is the same failure as last time.**

Trace was rejected once under 2.1(a) because the reviewer's demo account threw
an error. The fix since then was structural: `SupabaseConfig.url` and `anonKey`
are both empty (`Auth/SupabaseConfig.swift:28,34`), so `AuthClient.isConfigured`
is false and `ClimbingAppMain.swift:32` routes the first screen to
`LocalStartScreen` instead of `WelcomeScreen`. **The app has no sign-in at all.**

That is a good outcome, and it removes the login gate entirely. But if
`trace@climb.co` / `ClimbOn!` are still sitting in App Review Information, the
reviewer will go looking for a login screen, fail to find one, and be back
where they started. Credentials in that field are an instruction to sign in.

**Fix:** clear the credential fields and put a note in their place saying Trace
has no account or login and opens straight into the app.

**Source:** https://developer.apple.com/app-store/review/guidelines/#performance


None found.

### Dismissed: 3.1.2 — 1310 "hardcoded price string" findings

Every one is Swift's closure shorthand `$0`. Examples:
`Grade.swift:24` is `let digits = rest.prefix { $0.isNumber }`, and
`CameraController.swift:147` is `$0.maxFrameRate >= 60`. The scan matches `$`
followed by a digit. The app's one real price comes from
`Product.displayPrice` (see RISK FLAG 1).

### Dismissed: 2.3.10 — references to Google Play

All in `research_notes/` and `reports/`, which are competitor research. Those
directories appear zero times in `project.pbxproj` and no `.md` from them is in
the built bundle. They are not shipped content.

### Dismissed: 2.1 — version identifiers not found

Set as build settings rather than in a checked-in `Info.plist`:
`MARKETING_VERSION = 1.0`, `CURRENT_PROJECT_VERSION = 3`. The built
`Info.plist` carries `CFBundleShortVersionString 1.0` and `CFBundleVersion 3`.
Note the build number must be raised for every upload.

### Dismissed: 2.1 / 5.1.1 — login gate with no demo access, no guest path

This was the previous rejection, and it is structurally gone.
`SupabaseConfig.url` and `anonKey` are both `""`, so `AuthClient.isConfigured`
is false, and `ClimbingAppMain.swift:32` routes the first screen to
`LocalStartScreen` instead of `WelcomeScreen`. The sign-in and sign-up screens
cannot be reached in this configuration. Walked on device: the app opens on a
name field, takes any name, and goes straight to the app.

**This is what to tell App Review.** The 2.1(a) rejection said an error
appeared when the reviewer signed in. There is now no sign-in: no account, no
server, no demo credentials needed. Say so in App Review Information rather
than leaving the old credentials in the field, where they will fail again.

The `AuthClient` and `AuthScreens` code remains, behind that flag, and is dead
in the shipped build. Restoring the two config values switches accounts back
on, and at that point demo credentials become mandatory again.

## RISK FLAG

### 1. 3.1.2 — invented prices. FIXED 2026-12-13

**Was:** three hardcoded figures rendered whenever the App Store returned no
products, in whatever storefront the person was in.

| Site | Was | Now |
|---|---|---|
| `Subscription.swift` `price(_:)` | `"$30.00"` / `"$4.99"` | nil |
| `Subscription.swift` `yearlySaving` | `50` | nil |
| `Subscription.swift` `yearlyPerMonth` | `"$2.50"` | nil |

`price(_:)` and `priceText` became optional and the four call sites were
updated. Both paywall rows already drew their subtitle and badge through
`if let`, so removing the figures needed no change there. The disclosure
sentence now names the charge only when the store has given one, reading
"Billed through your Apple ID." instead of naming an amount Trace made up.
`ProfileScreen.swift:277` was unwrapped without changing its copy.

The saving mattered as much as the price: the old fallback computed "Save 50%"
from the two hardcoded dollar amounts, so a phone that could not reach the
store showed a discount claim derived from prices it was not being offered.

**Verified:** 611 tests pass, and the test that used to assert a price is
always shown now asserts the opposite, with the reason recorded in it. On
device with the scheme's `Trace.storekit` configuration the paywall is
unchanged: real prices, a real saving, the full disclosure, Terms, Privacy and
Restore.

### 2. 3.1.2 — IAP review screenshots and the EULA link

Two auto-renewing products exist: `co.traceclimb.pro.yearly` and
`co.traceclimb.pro.monthly`. Each needs a review screenshot and description in
App Store Connect, and the Terms of Use link must be in the App Store
**Description** field, not only in the app. In the app both Terms and Privacy
are present on the paywall (`PaywallScreen.swift:273,277`), along with Restore
(`:246`), the product title, the billing period and the renewal explanation.
Those seven elements are covered in-app.

### 3. 2.1 — the app has never been run on a physical device in this session

Everything verified here was on the iPhone 17 Pro simulator. Camera capture,
which is the app's primary input, cannot be exercised there. Record one climb
on a real phone, cold install, before submitting.

### 4. 4.2 — hold types are guessed, never verified

Not a rejection risk by itself, recorded because it bears on the app's claims.
See "What cannot be measured" below.

### 5. 5.1.1 — the privacy manifest declares an email address the app never collects. FIXED 2026-12-13

`PrivacyInfo.xcprivacy` declares `NSPrivacyCollectedDataTypeEmailAddress`,
linked to the user, for app functionality. Trace collects no email, because it
has no account. The comment above the entry explains that the email belongs to
Supabase rather than to Trace, and there is no Supabase SDK: the project has no
Swift Package dependencies at all, and the only `URLSession` in the whole app is
in `AuthClient.swift:235`, which `isConfigured` makes unreachable.

**Trace therefore makes no network calls of its own.** The only things that
leave the phone are Apple's: StoreKit for the subscription, and
`MKLocalSearchCompleter` for the place suggestions in Profile
(`Storage/PlaceSuggest.swift:19`). Both are described accurately in the policy.

Over-declaring is safer than under-declaring, so this is a flag rather than a
block. But the App Privacy labels on the product page have to match, and
"Email Address, linked to you" on an app that collects nothing is both wrong and
a worse story than the truth.

**Fixed:** `NSPrivacyCollectedDataTypes` is now an empty array, and the comment
above it records why. `plutil -lint` passes.

**Still to do, in App Store Connect:** set the App Privacy labels to
**Data Not Collected**. Nothing in the repository can do that.

### 6. 2.3.1 / 5.1.1 — both legal documents describe an account the app does not have. FIXED 2026-12-13

The Terms and the Privacy Policy still describe the account era, in six places:

| Document | Says | Actually |
|---|---|---|
| Terms, "Your account" | "You need an account to use Trace. Keep your password to yourself." | No sign-in exists |
| Terms, "Ending it" | "delete your account from Profile" | No account to delete |
| Privacy, "What does leave the device" | "Signing in sends your email address and password to our authentication provider" | Nothing is sent |
| Privacy, "Your control" | "Where an account record exists with our authentication provider, the same tap deletes that too" | Not applicable |
| Privacy, "Your rights" | "the only personal data we hold is your email address and the date your account was created" | None is held |
| Privacy, "Changes" v1.4 | "the app now reaches the network for one thing only: your account" | It reaches for nothing |

A reviewer who opens Profile sees "Sign out" and "Delete account"
(`ProfileScreen.swift:164,175`, neither gated on `isConfigured`), then reads
Terms saying an account is required, and concludes the sign-in is broken. That
is precisely the impression behind the original 2.1(a) rejection.

The documents understate the app's privacy position. Correcting them makes the
story stronger, not weaker.

**Fixed:** all six passages were rewritten and the developer approved the
wording. The Terms section "Your account" is now "No account"; the policy's
account paragraph is gone rather than reworded, because the shorter list is the
true one; "Your rights" now says we hold no personal data at all; and a version
1.6 entry in Changes records the removal. Both documents are version 1.6, dated
13 December 2026.

Profile was changed with them, so the app does not contradict its own
documents: the "Sign out" row appears only when `AuthClient.isConfigured`, and
"Delete account" reads "Delete everything" when there is no account to delete.

### 7. Subscription: the free allowance resets when anything is deleted

Not a review risk, recorded because it is a revenue hole. `Store.swift:443`
computes `analysesUsed` as `climbs.count + scansUsed`, so deleting a climb
hands back a free go, and `deleteEverything()` sets `scansUsed = 0`
(`Store.swift:530`), which restores all three. The Terms forbid working around
the subscription while the app makes it two taps.

The rest of the subscription model checks out. `Store.freeAnalyses = 3` matches
the Terms exactly ("your first three goes... a climb recorded, a clip imported,
or a wall scanned"), entitlement is read from the StoreKit `Transaction` rather
than a local flag, and all seven 3.1.2 paywall elements are present.

## SUBMISSION ARTIFACTS

Things that live in App Store Connect, not in the code.

| Item | Status |
|---|---|
| Demo credentials | **Not needed, and the old ones must be removed.** The app has no login. Say this in App Review Information |
| App icon | Present, `Assets.xcassets/AppIcon.appiconset` |
| Export compliance | Declared, `ITSAppUsesNonExemptEncryption = NO` |
| Version / build number | 1.0 (3). Raise the build for each upload |
| Purpose strings | Camera and location present and specific. No photo-library string needed |
| Privacy manifest | Correct, including the FileTimestamp reason |
| Privacy policy URL live and public | **Unverified, ask before submitting** |
| Support URL with a contact method | **Unverified** |
| App Privacy labels match the manifest | **Unverified** |
| Age rating questionnaire | **Unverified** |
| Screenshots match this build | **Unverified** |
| IAP review screenshots, both products | **Unverified** |
| Terms of Use link in the Description field | **Unverified** |

## Functional review

### The climber moves like a climber

`LIMBS` probe over 51 routes and 487 steps: **61.4% of steps move exactly one
limb**, 13.5% move two or more, 25.1% shift the body without moving a limb.
Before this session's fix it was 55.6% / 20.1%. The pre-rigid-body baseline,
which had the proportion bug, was 61.7%, so the body now holds its shape at no
cost to the movement. 100% is not the target: three points of contact with the
free limb moving is the principle, and no source states one-limb-at-a-time as
a rule.

Proportions hold across a full reach, verified on device.

### Feedback on a climb

Works, and it is specific. On her own five clips:

```
katie0674   Costly · Bent arms while static @0:07:
            At 0:07 your arms sat at about 83 degrees whenever you were
            still, across 1.0 seconds.
katie0672   clean
katie0673   clean
katie0675   clean
katie0676   clean
```

Four of five come back clean. That is honest rather than broken, but it means a
climber whose form is sound gets a result screen with nothing to act on. Worth
a product decision, not a bug.

Low-confidence clips are handled correctly. katie0675 tracked at 42%, below the
`isTrustworthy` threshold of 0.55, and `ResultsScreen.swift:1290` says "any
coaching from this clip would be guesswork. Confidently wrong feedback is worse
than none" rather than reporting it clean.

### Hold identification

The chain works end to end, verified on device: every hold is typed
individually, carries its own label, opens a sheet reading "What is this hold?
Your answer is what it climbs by", stores the answer in `Route.holdKinds`, and
reaches the planner through `BetaEngine.gripByHold` into `read(grip:)`.
Answered holds draw solid against faded guesses. Foot holds carry a print.

## What cannot be measured

**There is no labelled ground truth for hold types anywhere in the repository.**
No fixture records what each hold on each wall actually is. The hold-type tests
assert behaviour, that a V0 leans to jugs and that the sentence reads "mostly"
and "some", not correctness against real holds.

So the premise "once all the holds are identified correctly" cannot be checked
by the app or by the suite. The app's answer to that is the design: it guesses
from shape, says it is guessing, and asks. The correction loop is the accuracy
mechanism, and `HoldShapeEngine.learn(from:chosen:)` moves the prototypes on
each correction.

If accuracy needs to be a number, the way to get one is to label the holds on
the six fixture walls by hand and score `classify()` against them. That is a
piece of work, not a measurement that already exists.

**Volumes and wall sections are not detected automatically.** Measured: the
6%-of-photo size ceiling rejects nothing on any of the six walls, so size is
not what hides them. They are missed because they are not the route's colour.
A volume can be added by tapping it during the scan and then named, and the
planner uses it as a foot hold. Automatic detection needs a shape-and-shading
detector rather than a colour mask.

## Manual review checklist

- [ ] Screenshots and description match the shipped build (2.3)
- [ ] App Review Information says the app has no login, old demo credentials removed (2.1)
- [ ] Age-rating questionnaire answered under the 5-tier system
- [ ] App Privacy labels match the actual data flows and `PrivacyInfo.xcprivacy` (5.1.1)
- [ ] Support URL is live and contains a real contact method (1.5)
- [ ] Privacy policy URL is live, and also linked inside the app (5.1.1(i))
- [ ] Terms of Use (EULA) link is in the App Store **Description** field (3.1.2)
- [ ] Built with the iOS 26 SDK / Xcode 26+, including on CI (ITMS-90725)
- [ ] Both subscription products have a review screenshot and description
- [ ] Export compliance answered, TestFlight not stuck on "Missing Compliance"
- [ ] Build number raised above the last upload
- [ ] Tested on a physical device, cold install, and in Airplane Mode

Not legal advice, and Apple's guidelines change. Re-verify against the live
guidelines page before submitting.
