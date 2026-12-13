# App Store submission audit — Trace

Audited 2026-12-12 · **2 HARD BLOCK** · 1 LIKELY REJECTION · 3 RISK FLAG

> **Resolved 2026-12-12 (same day).** Every code-fixable blocker is cleared:
> - **1, 3, 5 (auth / forced login / demo account):** `SupabaseConfig` emptied,
>   so the app ships in local-only mode and `LocalStartScreen` is the front door.
>   No server to reach, no account forced, no demo credentials needed. Reversible.
> - **2 (ITMS-91053):** `FileTimestamp` / `C617.1` already in `PrivacyInfo.xcprivacy`.
> - **4 (export compliance):** `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO`
>   added to both app build configs.
>
> Verified: "Supabase configuration" + "Ready to submit" suites green (12 tests).
> What is left is portal-only and cannot be done from code — see the manual
> checklist at the bottom.

Audited against `main`. Guidelines in this skill were verified August 2026, so
re-check anything dated at
<https://developer.apple.com/app-store/review/guidelines/>.

---

## HARD BLOCK

### 1. The authentication backend no longer exists — Guideline 2.1(a)

**Evidence:** `Climbing App/Climbing App/Auth/SupabaseConfig.swift:23` points at
a Supabase host that does not resolve:

```
host uksqwnfmqytwftpttbdk.supabase.co  ->  NXDOMAIN
curl /auth/v1/health                   ->  HTTP 000 (DNS failure)
```

Listing the Supabase account confirms it: the only project on it is
`odtcgmcsqnkoqykjamfe`, which belongs to a different product. Trace's project is
gone, not paused. A paused project still resolves and answers; this one does not
exist.

**Why Apple rejects it:** this *is* the rejection already received. The reviewer
reported an error when signing in with `trace@climb.co / ClimbOn!` and when
signing up with an Apple address. Both calls go to a host that cannot be
reached, so no account can be created or used, by a reviewer or by anyone else.
Resubmitting against this configuration is rejected again, with certainty.

**Fix:** one of two, and the choice is a product decision, not a technical one.

- **Stand the backend back up.** Create a Supabase project, apply the schema,
  recreate the demo account, and update `SupabaseConfig`. A free project pauses
  again after about a week of inactivity, and a paused project during review is
  the same rejection, so this path needs a paid plan or something that keeps it
  warm.
- **Ship without a server.** The code already contains the way:
  `Views/AuthScreens.swift:624`, "Starting without an account", written for
  exactly this situation and documented there as the honest answer when nothing
  issues accounts. It asks for a name, stores no credentials, and produces the
  same `Account.local` the rest of the app expects. Trace keeps every
  measurement on the device regardless, so this costs the climber nothing today.
  It also removes the demo-credential requirement below, because there is
  nothing to sign in to.

The second is far the shorter path to an approved build, and it is reversible.

**Source:** <https://developer.apple.com/app-store/review/guidelines/#performance>

### 2. ITMS-91053 — file timestamp API with no privacy manifest entry

**Evidence:** `Climbing App/Climbing App/Storage/GymPicture.swift:28` calls
`attributesOfItem(atPath:)[.modificationDate]`.
`Climbing App/Climbing App/PrivacyInfo.xcprivacy` declares only
`NSPrivacyAccessedAPICategoryUserDefaults`.

**Why Apple rejects it:** a required-reason API used without a declared reason
fails the upload at App Store Connect. The build never reaches a human.

**Fix:** add to `PrivacyInfo.xcprivacy`. The file read is the app's own picture
in its own container, which is reason `C617.1`:

```xml
<dict>
  <key>NSPrivacyAccessedAPIType</key>
  <string>NSPrivacyAccessedAPICategoryFileTimestamp</string>
  <key>NSPrivacyAccessedAPITypeReasons</key>
  <array><string>C617.1</string></array>
</dict>
```

**Source:** <https://developer.apple.com/documentation/bundleresources/privacy_manifest_files/describing_use_of_required_reason_api>

---

## LIKELY REJECTION

### 3. Login required before anything, with no account-free path offered — Guideline 5.1.1

**Evidence:** `Climbing App/Climbing App/Views/AuthScreens.swift:12` states it
plainly: "There is no way past this screen without an account."

**Why Apple rejects it:** 5.1.1(v) says an app may not require an account for
features that do not depend on one. Trace scans a wall photo and measures a
climb entirely on the device, by its own account in that same comment, so a
reviewer can reasonably ask why those need registration.

**Fix:** the account-free path at `AuthScreens.swift:624` already exists.
Offering it on the first screen answers this and finding 1 together.

**Source:** <https://developer.apple.com/app-store/review/guidelines/#legal>

---

## RISK FLAG

### 4. Export compliance is not declared

`ITSAppUsesNonExemptEncryption` appears nowhere in the project. Every upload
will ask the encryption questionnaire, and TestFlight builds sit at "Missing
Compliance" until it is answered, so testers cannot be invited. If the app only
uses HTTPS and the OS, set it to `false` in the target's Info settings.

### 5. Demo credentials — Guideline 2.1

Only applies if finding 1 is resolved by standing the server back up. App Review
Information → Sign-in required must then carry a permanent, non-rate-limited
account that reaches every gated feature, the paid tier included. If the
account-free path is shipped instead, this requirement disappears.

### 6. Trial and subscription screens need a human eye — Guideline 3.1.2

StoreKit is present. The static scan's 3.1.2 findings here were **all false
positives** (it matched Swift's `$0` closure shorthand as a price string) and
are not reproduced. What still needs checking by hand is the paywall's seven
required elements, listed in the checklist below.

---

## SUBMISSION ARTIFACTS

| Item | Status |
|---|---|
| Auth backend reachable | Resolved — ships local-only, no server required |
| Privacy manifest complete | Resolved — FileTimestamp (C617.1) declared |
| Terms of Use reachable in-app | Present: `ProfileScreen.swift:334`, `PaywallScreen.swift:46`, and the sign-in screen |
| Privacy policy linked in-app | Present on the sign-in screen |
| Account deletion in-app | Present: `ProfileScreen.swift:175` → `Store.deleteAccount()` |
| Version identifiers | Present: marketing 1.0, build 3 |
| Export compliance | Resolved — ITSAppUsesNonExemptEncryption = NO |
| Demo credentials | Not needed — nothing to sign in to in local-only mode |
| Support URL live | Unverified |
| App Privacy labels | Unverified |
| Age rating questionnaire | Unverified |

### Scanner findings deliberately not reported

Two scans misfired, and acting on either would waste a day:

- **`NSPhotoLibraryUsageDescription` missing (claimed HARD BLOCK).** The app
  uses SwiftUI `PhotosPicker`, which runs out of process and requires no photo
  library purpose string. Not a finding.
- **~80 "hardcoded price string" 3.1.2 findings.** The pattern matched Swift's
  `$0` closure shorthand across the analysis engines. None concern prices.
- **Version keys "not found".** They are set in the build settings as
  `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`; the scan looked only for a
  literal `Info.plist`.
- **"Placeholder content" in test files.** `katie@example.com` and similar
  appear in `Climbing AppTests/`, which is not in the shipped binary.

---

## Manual review checklist

- [ ] Screenshots and description match the shipped build (2.3)
- [ ] Working demo account in App Review notes, tested on a cold install (2.1)
- [ ] Age-rating questionnaire answered under the 5-tier system
- [ ] App Privacy labels match the real data flows and `PrivacyInfo.xcprivacy` (5.1.1)
- [ ] Support URL is live and has a real contact method (1.5)
- [ ] Privacy policy URL is live as well as linked in-app (5.1.1(i))
- [ ] Terms of Use link is in the App Store **Description** field (3.1.2)
- [ ] Built with the iOS 26 SDK / Xcode 26+, on CI too (ITMS-90725)
- [ ] Purpose strings name the feature, the benefit and the data type (5.1.1)
- [ ] The paywall shows title, duration, full renewal price as the most
      prominent price, what is provided, Terms, Privacy and Restore (3.1.2)
- [ ] Icon and app name use no other developer's brand (4.1(c))
- [ ] Export compliance answered
- [ ] Every IAP has a review screenshot and description
- [ ] Tested on a physical device, cold install, and in Airplane Mode

---

Not legal advice, and Apple's guidelines change. Re-verify anything dated.
