# Privacy and security

## Principles

* The daily verse, collection, favourites and settings live **on the device**. A guest never sends
  anything anywhere.
* Signing in is optional and only needed for friends and cross-device sync.
* Sharing your daily verse with friends is **off by default**, and the **server** enforces it.
* No ads, no analytics SDKs, no third-party trackers, no tracking across apps (no ATT prompt needed).

## What is stored where

| Data | Where | When |
|---|---|---|
| Daily assignments (verse ID, reveal, day, time zone, reveal time), favourites, random seed | Device (App Group file) | Always |
| Settings | Device (App Group UserDefaults) | Always |
| Auth session (access + refresh token) | Device Keychain, this device only | Signed in |
| Display name, friend code, privacy choices, seed | Supabase `profiles` | Signed in |
| Daily assignments and favourites (verse IDs only, not text) | Supabase `user_days`, `favorites` | Signed in |
| Friendships, requests, blocks, reactions, invites (token **hash** only) | Supabase | Signed in |
| Reports (reason, optional note up to 500 characters, reported name) | Supabase `reports` | When someone reports |

**Not collected:** email (Sign in with Apple's email is not requested), contacts, location,
photos, device identifiers, advertising ID. The contact picker is the system one: iOS hands over
only the one contact the person taps, Bodh puts their number into a Messages draft that the person
sends themselves, and nothing from Contacts is stored or uploaded. No Contacts permission is asked.

## Server security model (Supabase)

* **Row Level Security is on and forced on every table, with no policies** for `anon` or
  `authenticated`, and all table privileges are revoked. The REST API therefore cannot read or write
  any table directly.
* All access goes through `SECURITY DEFINER` functions with an empty `search_path`. Each one gets
  the caller from `auth.uid()` and checks friendship, blocks and privacy itself. Helper functions
  (`_befriend`, `_rate`, …) are not executable by clients, and new functions are not executable by
  default (`alter default privileges`).
* **Privacy enforced server-side:** `friend_feed` only returns a friend's verse ID and reveal if
  that friend has "Share my daily verse" on *and* has already revealed it; "revealed today" only if
  they allow activity.
* **Rate limits** (per user): friend requests 20/hour, invites created 20/day, invite accepts
  20/hour, reports 10/day, reactions 120/hour, favourites 300/hour, day records 200/hour. A wrong
  friend code is a normal return value, not an error, so failed guesses are counted (an error would
  roll back the counter).
* **Friend codes** are `BODH-` plus 6 characters from a 32-letter alphabet (about 1 billion
  combinations), generated with `gen_random_bytes`. A missing code, a person who turned off requests,
  and a block all return the same answer, so codes can't be probed.
* **Invite links** carry a 144-bit random token; only its SHA-256 is stored. Single use, 7-day
  expiry, cannot be used on yourself or across a block.
* **Assignments are immutable** on the server: re-recording a day only fills in the first reveal
  time.
* **Account deletion** (`delete_my_account`, Settings → Delete account) deletes the auth user, which
  cascades to the profile, days, favourites, friendships, requests, blocks, reactions and invites.
  Reports made about the person keep only the name and reason, with links cleared.
* **Keep-alive** calls `keepalive()`, the only function `anon` may run. It returns the number of
  verses and nothing else.

## Keys and secrets

* The app contains only the Supabase **anon** key, which is designed to be public. It goes in
  `Config/Secrets.xcconfig` (git-ignored).
* The **service-role key must never be put in the app**, in this repository, or in GitHub Actions.
  Nothing in this project needs it.
* Error messages from the server are shown only if they come from Bodh's own functions (prefix
  `bodh:`); any other database error becomes a generic message, so internals don't leak.

## Moderation

Users can block (removes the friendship, requests and reactions both ways) and report (spam,
harassment, impersonation, inappropriate name, other). Display names are limited to 40 characters.
There is no free-text chat; reactions are a fixed set of five emoji enforced by the database.
**Someone must review the `reports` table regularly** (Supabase dashboard → Table editor), and act
by deleting abusive accounts; there is no admin screen in the app. App Store Review Guideline 1.2
expects a way to report and block (done) and timely action on reports (a process you need).

## App Privacy label (App Store Connect) — suggested answers

* Data linked to the user: **User ID** (account), **Other user content** (display name, reactions),
  **Product interaction** is *not* collected (no analytics).
* Purpose: App functionality only. Not used for tracking.
* A guest collects nothing.

Verify these answers against the final build before submitting.

## Privacy policy

A privacy policy URL is required by the App Store. The text above is a basis for it; publish it
on the same site as the invite page (for example `https://<your host>/privacy`).
