# Progress

_Last updated 12 December 2026._

## Done and tested

* Xcode project: app, widget extension, unit and UI test targets, shared `BodhKit` package.
  Builds with no warnings on Xcode 26.6.
* Quote library (13 Dec): 366 verbatim quotes, 140 from K. T. Telang's Gita (1882) and 226 from
  M. N. Dutt's Ramayana (1891–94), each copied and checked by script. See docs/CONTENT_SOURCES.md.
* Per-person daily verse **and** reveal, deterministic, offline, never rerolled, DST and time-zone
  safe.
* 24 interactive reveals, each with Reveal wisdom button, Skip, haptics, optional sound, Reduce
  Motion; all render-tested.
* Today, quote detail (full passage, Sanskrit, context, source), Collection (search, Saved, Gita,
  Ramayana, theme filter), share as image (story or square) or text, Settings.
* Onboarding: welcome → reminder time → guest or Sign in with Apple.
* Local reminders (spoiler-free by default) and widgets (Home Screen small/medium/large, Lock
  Screen inline/circular/rectangular) with a spoiler setting.
* Friends: friend codes, invite links, invite from contacts via Messages, requests, feed with each
  friend's verse **and their reveal's emblem, which you can tap to watch their reveal**, emoji
  reactions, remove, block, report, privacy settings (verse sharing off by default), account
  deletion.
* Supabase schema with RLS, RPCs, rate limits; tested on local Postgres.
* Keep-alive GitHub Action; invite page and Universal Links file.
* App icon in brand colours.

## Done but not yet verified for real

* Sign in with Apple and the Supabase client against a live project (no project exists yet).
* Notifications delivered, widgets on a device, haptics, tilt, Universal Links, Messages composer.

## Release blockers

1. **Content:** 136 more verses to reach 365.
2. **Editorial meanings:** empty for all verses (the app says so honestly).
3. **Human content review** of excerpts and Sanskrit.
4. **Your accounts:** Supabase project, App Store Connect record, privacy policy URL, optional
   invite domain (see MANUAL_SETUP.md).
5. **Device testing** (see TESTING.md, "Not yet tested").

## Known limitations

* Ramayana citations use Dutt's section numbers, not shloka numbers. Gita verse numbers were
  assigned by hand (Telang prints none).
* The reveal artwork is procedural (drawn in code). It's original and distinct per reveal, but
  simpler than commissioned illustration.
* In "show the quote" notification mode, reminders cover 30 days ahead; if the app isn't opened for
  30 days they stop until it is.
* A friend's verse only appears if your installed app knows that verse ID (both on the same
  content version or newer).
* No in-app moderation console; reports are reviewed in the Supabase dashboard.
