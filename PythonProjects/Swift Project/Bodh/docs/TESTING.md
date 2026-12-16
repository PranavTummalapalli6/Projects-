# Testing

## Results (12 December 2026, Intel Mac, Xcode 26.6, iOS 26.5 simulator, iPhone 17)

| Suite | Command | Result |
|---|---|---|
| BodhKit engine and dataset | `cd Packages/BodhKit && swift test` | **17 passed** |
| App unit tests | `xcodebuild test … -only-testing:BodhTests` | **12 passed** |
| UI tests (in-memory backend) | `xcodebuild test … -only-testing:BodhUITests` | **3 passed** |
| Database scenarios | `supabase/tests/run_local.sh` | **all passed** |

## What each suite covers

**BodhKit (`Packages/BodhKit/Tests`)**
* Dataset: loads, every record production-approved, complete citations, short text is verbatim
  inside the full passage, no duplicates, length limits, both scriptures present.
* Assignment: stable hash is identical across processes; same day → same verse and reveal on every
  call; different people → different verses and reveals on the same day; no verse repeats until
  the pool is exhausted; all 24 reveals used once per bag of 24 and never twice in a row; changing the
  scripture preference doesn't reroll today; DST and time-zone changes; history kept when the dataset
  changes; projected future days equal what the app later assigns; reveal and favourites persist;
  merge with server data.

**App unit tests (`BodhTests`)**
* Reveal state machine: fires exactly once, progress never decreases, letting go past 60%
  completes, letting go early doesn't, reset for replay.
* All 24 reveals registered with distinct names, prompts and valid emblem symbols.
* **All 24 reveal artworks render** at 0%, 50% and 100%, none blank, and each visibly changes by
  50% (`RevealArtRenderTests`; set `BODH_RENDER_DIR` to save the frames as PNGs).
* Notifications: reminder-only is one repeating, spoiler-free request at the chosen time;
  show-the-quote stays under iOS's 64-request limit, has unique IDs, and carries exactly the verse the
  app will assign that day.
* Social: feed JSON decoding (including an unknown future reveal), server error mapping (internal
  errors don't leak), Sign in with Apple nonce hashing.

**UI tests (`BodhUITests`, launched with `-UITestMode -ResetState`)**
* Onboarding as guest → reveal with the accessible **Reveal wisdom** button → verse and citation
  shown → save to favourites.
* The revealed verse is identical after the app is terminated and relaunched, and isn't offered for
  reveal again.
* Friends: sign in to the in-memory backend, a friend who shares shows the reveal emblem and a
  friend who doesn't share shows none; watch the friend's reveal and close it.

**Database (`supabase/tests/scenarios.sql`)** on Postgres 17 with stand-ins for Supabase's
`auth` schema: anon can't call user functions or read tables; signed-in users can't read or write
tables or call helpers directly; request by code (case-insensitive) and accept; sharing off → verse
hidden, unrevealed day hidden; sharing on → verse and reveal visible; a recorded day can't be
rewritten; reactions (and the emoji allow-list); non-friends can't react, see or report; invites are
single-use, can't be self-accepted, and only a 32-byte hash is stored; blocking removes the
friendship and hides your code; the friend-request rate limit counts failed guesses; seed is set
once; sync returns days and favourites; account deletion cascades and anonymises reports.

## Checked by hand on the simulator

Onboarding (3 screens), today's reveal with the real press-and-hold gesture (Blooming Lotus),
revealed card, persistence across relaunch, Friends feed with emblem and reactions, Collection.

## Not yet tested (needs a device, a configured backend, or a person)

* Sign in with Apple against a real Supabase project (needs the setup in MANUAL_SETUP.md).
* The REST client against real Supabase (the SQL is tested; the HTTP layer is tested only for
  decoding and error mapping).
* Delivered notifications at the chosen time, and across a real time-zone change.
* Widgets on a Home Screen and Lock Screen (they compile and share the tested ledger code but
  have not been placed on a device).
* Haptics (the simulator has none), tilt reveals with a real accelerometer, sound.
* Universal Links (needs the hosted domain), contact picker and Messages composer (Messages
  composer is unavailable on the simulator).
* VoiceOver, Dynamic Type at the largest sizes, and Reduce Motion end to end — designed for and
  partly covered by the accessible-button UI test, but not audited.
* Each of the 24 gestures by hand (only Blooming Lotus was tried by hand; all 24 are render-tested).

## Running

```sh
export DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer   # this Mac only
xcodebuild test -project Bodh.xcodeproj -scheme Bodh \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO
```
