# App Store checklist

## Blockers (must do before submitting)

- [ ] **Content: 136 more verses** (229 of 365), picked, run through `Scripts/build_quotes.py`.
- [ ] **Editorial meanings** written for every verse, or the "Meaning" section removed.
- [ ] Human review of excerpts (fair to context) and of the Sanskrit.
- [ ] Supabase project set up (MANUAL_SETUP.md §2) **or** ship 1.0 without friends (see below).
- [ ] Privacy policy published and its URL entered in App Store Connect.
- [ ] Support URL (can be the same site).
- [ ] App Privacy questionnaire answered (suggested answers in PRIVACY_AND_SECURITY.md).
- [ ] A process for reviewing reports (Guideline 1.2).
- [ ] Test on a real iPhone: Sign in with Apple, notifications, widgets, haptics, tilt reveals.

## Option: ship 1.0 without friends

If you leave `Config/Secrets.xcconfig` without Supabase values, the Friends tab says friends aren't
set up and no account features appear. This removes the need for moderation and a server at
launch. You'd still want to remove or hide the Friends tab rather than show a "coming" screen —
reviewers can reject visible unfinished features (Guideline 2.1). That's a one-line change in
`RootView.swift`; ask if you want it.

## Metadata

- [x] Name: Bodh: Daily Indian Wisdom (25 characters, limit 30)
- [x] Subtitle: Daily Gita & Ramayana Verses (28 characters, limit 30)
- [ ] Description, keywords, promotional text
- [ ] Category: Books or Lifestyle (Reference is another option)
- [ ] Age rating questionnaire (no objectionable content; user-generated content is limited to
      display names and fixed emoji reactions)
- [ ] Screenshots: 6.9" and 6.5" iPhone (the simulator can produce these)
- [x] App icon 1024×1024, no transparency (`Bodh/Resources/Assets.xcassets/AppIcon.appiconset`)

## Technical

- [x] Builds with Xcode 26 / iOS 26 SDK (App Store requirement), deployment target iOS 17
- [x] No private APIs; no tracking; `ITSAppUsesNonExemptEncryption = false` (only HTTPS)
- [x] Sign in with Apple offered (it is the only sign-in method, so Guideline 4.8 is met)
- [x] Account deletion in the app (Guideline 5.1.1(v)): Settings → Delete account
- [x] Block and report (Guideline 1.2)
- [x] Notifications ask for permission only after the person chooses a time
- [x] No Contacts permission (system picker)
- [ ] Version and build numbers set (currently 1.0 / 1)
- [ ] Archive with a Release build and upload through Xcode Organizer (your action)
- [ ] TestFlight round with a few people before review

## Review notes to include

Explain that the reveal can always be completed with the "Reveal wisdom" button, that the verses
are from public-domain translations (K. T. Telang 1882, M. N. Dutt 1891–94), and, if friends are enabled,
provide a demo account or explain that Sign in with Apple is required.
