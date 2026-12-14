# App Store submission audit — Trace

Audited 13 December 2026 · 1 HARD BLOCK · 1 LIKELY REJECTION · 3 RISK FLAG

**Status, same day.** Demo credentials, the published policy, the contact
address and the listing checks below are all done. Both IAP review screenshots
are confirmed attached (yearly 6816662103, monthly 6816662909, both Ready for
Review).

**The demo account was the blocker, and it is fixed.** `demo@trace.co` was
refused by `uksqwnfmqytwftpttbdk` with `invalid_credentials`: the first
rejection reproduced exactly, the reviewer signs in and gets an error. The
account did not exist on the project the app ships against. It has been
created there and signs in, confirmed, on the first try.

Two further things were verified on that project rather than assumed, because
the review notes depend on both:

- **Sign-up returns a session immediately** (`mailer_autoconfirm` is on), so
  the note telling the reviewer they go straight into the app after
  "Create account" is true. This matters because that is the route the notes
  give for finding the in-app purchases.
- **Account deletion really deletes.** `delete_current_user` was called with a
  throwaway account's own token and returned 204, after which that account
  could no longer sign in. Guideline 5.1.1(v) is satisfied in fact, not just
  by the button being present.

What is left is the Supabase plan decision, now mitigated rather than fixed:
the keep-awake workflow pings the project every second day and was run on
demand to prove it works, but a free project still pauses if that schedule ever
stops.

Guidelines checked against Apple's 16 October 2026 update. Re-verify at
https://developer.apple.com/app-store/review/guidelines/

Every finding below was confirmed by reading the file it names. The automated
scanners were run first and produced 24 findings, all but two of which were
false positives; what they got wrong is listed at the bottom, because a
scanner that cries wolf is worth knowing about before the next run.

## HARD BLOCK

### 1. 2.1 — the backend pauses itself, which is what caused the first rejection

**Evidence:** `Climbing App/Climbing App/Auth/SupabaseConfig.swift:34`, project
`uksqwnfmqytwftpttbdk`

**Why:** This is the original rejection, not a new finding. The reviewer signed
in, the Supabase project was paused, and the app showed an error. The project
is a free-tier one, and free projects pause themselves after about a week
without traffic. It was resumed by hand today, which fixes it for today.

App Review does not always test on the day of submission. If the build sits in
the queue over a weekend, or the reviewer comes back to it after a first pass,
the project will have paused itself again and the app will fail in exactly the
way it failed the first time. Nothing in the code can prevent this.

**Fix:** Upgrade the project to a paid plan so it never pauses. That is the
whole fix, and it is the single highest-value thing on this list: every other
item is a document or a flag, and this one is why the app was rejected.

## LIKELY REJECTION

### 2. 1.5 — the contact address needs mail routing switched on

**Evidence:** `Climbing App/Climbing App/Views/LegalScreen.swift`, "Your
rights"; `dig +short MX traceclimbing.com` returns nothing

**Why:** The policy tells people to write in to see, correct or delete their
data. If that address bounces, the policy names a channel that does not exist.

The address was privacy@traceclimb.co, which was unfixable: that domain has no
nameservers, so it is not registered, and no DNS record could have been added
to it. It is now privacy@traceclimbing.com, a domain that is registered, serves
the live policy, and is already on Cloudflare nameservers.

**Fix, and it is not code:** Cloudflare dashboard for traceclimbing.com, Email
-> Email Routing, enable, add `privacy@` forwarding to an inbox you read.
Cloudflare writes the MX records. Confirm with `dig +short MX traceclimbing.com`.

## RISK FLAG

### 3. 5.1.1 — a mandatory account, with a defence ready

Trace requires registration before anything works. The guideline bars that only
where an account is not needed, and Trace's is: a subscription is bought against
an Apple ID, and `Subscription.buyer` exists precisely because two people
signing into one phone must not inherit each other's Pro. Tying entitlement to
an account is an account-based feature, and apps pass review on exactly this
basis every day.

It is a flag rather than a rejection, but have the one-line answer ready in the
review notes: the account is what a purchase belongs to.

`SubmissionTests.swift` previously asserted the opposite, because it was written
when Trace had no backend and the account was optional. That assertion has been
failing since the backend returned, and has been replaced by one that checks
what now has to hold.

### 4. 2.1 — App Review's demo credentials must be the current ones

The sign-in shortcut in `AuthScreens.swift:414` is `#if DEBUG`, so it does not
ship: a reviewer signs in over the network like anybody else. That makes the
credentials in App Store Connect load-bearing. They must be
demo@trace.co / ClimbOn!, which is a real confirmed Supabase account carrying
Pro through `Subscription.comped`. If the listing still carries the older
trace@climb.co, the reviewer cannot get in.

### 5. 3.1.2 — subscription disclosure is in the app, but the Description field is not code

The paywall itself is compliant: prices come from StoreKit
(`Subscription.swift:284` uses `displayPrice`), and Terms, Privacy and Restore
are all present. What cannot be checked from here is the App Store listing,
where the Terms of Use (EULA) link must appear in the Description field, and
every subscription product needs its own review screenshot.

## Verified sound

- **5.1.1(v) account deletion** is present and in-app, through a
  security-definer `delete_current_user()` RPC, so no service-role key ships.
- **Privacy manifest** declares tracking false, email as the one collected type,
  and two required-reason APIs with valid codes.
- **Export compliance** is declared; the app icon set is present.
- **Versions** are build settings: MARKETING_VERSION 1.0, CURRENT_PROJECT_VERSION 3.
  The build number must increase on every upload.
- **No hidden features (2.5.19):** the only shortcut is DEBUG-gated, and the
  comped-account list is documented and visible to review.

## What the scanners got wrong

Worth recording, because these will reappear on the next run:

- **ITMS-91055, "C617.1 not valid for UserDefaults"** — false. C617.1 is
  attached to `NSPrivacyAccessedAPICategoryFileTimestamp`, where it is valid.
  UserDefaults correctly uses CA92.1. The scanner read a reason code out of the
  neighbouring dict.
- **ITMS-90683, photo library usage string** — false. `ScanScreen` uses
  SwiftUI's `PhotosPicker`, which runs out of process; Apple does not require
  `NSPhotoLibraryUsageDescription` for it.
- **Nine "hardcoded price string" hits** — false. The regex matches `$` followed
  by a digit, which in Swift is closure shorthand. Every hit was `$0` or `$1`,
  most of them in `BetaClustering.swift`.
- **Eleven "reference to another marketplace"** — false. All in
  `research_notes/` and `reports/`, which are not in the target.
- **Nine "placeholder content shipped in binary"** — false. All in
  `Climbing AppTests/`, which does not ship.
- **Missing CFBundleShortVersionString / CFBundleVersion** — false. Set as build
  settings rather than in Info.plist.

## Manual checklist

- [x] **Cloudflare Email Routing for privacy@traceclimbing.com.** Done. A
      destination address was added and verified, a rule forwards `privacy@` to
      it, and the three MX records plus the DKIM and SPF TXT records are in the
      zone. `dig +short MX traceclimbing.com` returns route1/2/3.mx.cloudflare.net.
      Confirmed at the mail layer rather than the dashboard, which still showed
      "Syncing" after the records went in: an SMTP RCPT TO for
      privacy@traceclimbing.com answers 250 Ok, while an unknown address at the
      same domain answers 550, so the rule is live and the catch-all is not
      swallowing everything. Worth sending one real message to it yourself.
- [ ] **Supabase pausing.** The upgrade was declined, so the free plan's idle
      pause is held off by .github/workflows/keep-supabase-awake.yml, which
      pings the project every second day. Note that GitHub disables scheduled
      workflows in a repository with no activity for 60 days, so if the repo
      goes quiet for two months the guard stops and the pause risk returns.
- [x] Demo account in App Store Connect: Sign-in required was switched OFF and
      the stored credentials were the dead trace@climb.co. Now on, with
      demo@trace.co, and the notes rewritten: they previously told the reviewer
      no demo account was supplied and to sign up instead, which is the same
      paused backend by another route. Still worth testing cold yourself.
- [x] Privacy policy URL live, and matching the app. It was not: the published
      page was version 1.5 and printed a personal Gmail address twice.
- [x] Support URL live (traceclimb.vercel.app, HTTP 200)
- [x] Terms of Use (EULA) link in the App Store Description field, with the
      Privacy Policy beside it. Both URLs return 200.
- [ ] Review screenshot for every subscription product (assets exist in
      ~/Desktop/trace-app-review; confirm both are attached in App Store Connect)
- [ ] App Privacy labels declare email, matching PrivacyInfo.xcprivacy
- [ ] Age rating questionnaire answered under the five-tier system
- [ ] Screenshots match the shipped build
- [ ] Build number incremented from the last upload
- [ ] Tested on a physical device, cold install, and in Airplane Mode

Not legal advice, and Apple's guidelines change.
