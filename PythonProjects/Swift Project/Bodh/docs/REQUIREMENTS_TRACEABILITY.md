# Requirements traceability

Status: ✅ done and tested · 🟡 done, not verified on a device or live backend · ⛔ not done

| # | Requirement | Where | Verified by | Status |
|---|---|---|---|---|
| 1 | Native Swift/SwiftUI, iOS 17+ | `Bodh.xcodeproj` (deployment 17.0) | Build | ✅ |
| 2 | One verse per local day, deterministic, never rerolls | `AssignmentEngine`, `LedgerStore` | `testSameDayReturnsSameAssignmentEveryTime`, `testRevealedQuoteSurvivesRelaunch` | ✅ |
| 3 | **Different people get different verses and reveals on the same day** | per-user seed in `Ledger`, `AssignmentEngine` | `testDifferentPeopleGetDifferentQuotesAndRevealsOnTheSameDay` | ✅ |
| 4 | Works offline | Bundled `quotes.json`, local ledger | Guest UI tests run with no backend | ✅ |
| 5 | DST and time-zone safe | `LocalDay` | `testLocalDayAcrossDSTAndTimeZones` | ✅ |
| 6 | No repeats until pool used; variety between scriptures | `chooseQuote` | `testNoRepeatUntilPoolExhausted…` | ✅ |
| 7 | 24 distinct interactive reveals | `RevealKind`, `RevealExperiences/` | `testTwentyFourDistinctReveals`, `RevealArtRenderTests` | ✅ |
| 8 | Skip and accessible "Reveal wisdom" | `RevealStage` | `testOnboardingThenRevealWithAccessibleButton` | ✅ |
| 9 | Reduce Motion, haptics, optional sound | `RevealStage`, `HapticService`, `AudioService` | Code review; haptics need a device | 🟡 |
| 10 | Reveal saved exactly once, even if app closes mid-animation | `RevealStateMachine` | `testFiresExactlyOnce` | ✅ |
| 11 | Tabs: Today, Friends, Collection, Settings | `RootView` | UI tests, manual | ✅ |
| 12 | Short onboarding: welcome, reminder, guest/Apple | `OnboardingView` | UI tests, manual | ✅ |
| 13 | Widgets incl. Lock Screen, spoiler option | `BodhWidgets/` | Builds; not placed on a device | 🟡 |
| 14 | Local notifications, spoiler-free default | `NotificationService` | `NotificationRequestTests`; delivery needs a device | 🟡 |
| 15 | Collection, favourites, filters | `CollectionView` | UI test (favourite), manual | ✅ |
| 16 | Share cards | `ShareOptionsView` | Manual build check | 🟡 |
| 17 | Friend codes, invite links, contacts invites | `FriendsView`, `ContactInvite.swift`, SQL | SQL scenarios; contacts/Messages need a device | 🟡 |
| 18 | **Friend's verse with emblem of their reveal, tap to watch it** | `FriendRow`, `RevealStage(.friend)` | `testFriendReveal` | ✅ |
| 19 | Emoji reactions | `set_reaction`, `FriendRow` | SQL scenarios | ✅ |
| 20 | Block, report | `block_user`, `report_user`, `ReportSheet` | SQL scenarios | ✅ |
| 21 | Account deletion | `delete_my_account`, Settings | SQL scenarios | ✅ |
| 22 | Privacy enforced on the server, verse sharing off by default | `friend_feed`, `profiles.share_daily_verse default false` | SQL scenarios | ✅ |
| 23 | Supabase with RLS | `supabase/migrations/` | SQL scenarios (tables closed) | ✅ |
| 24 | **Supabase free plan + keep-alive** | `.github/workflows/supabase-keepalive.yml` | Not run (needs your secrets) | 🟡 |
| 25 | Sign in with Apple | `SocialService`, `SupabaseBackend` | Nonce test; live sign-in not done | 🟡 |
| 26 | No service-role key in the app | Config, docs | Search of the repo: none present | ✅ |
| 27 | Universal Links for invites | `web/`, `Bodh-InviteLinks.entitlements` | Needs a domain | 🟡 |
| 28 | Verbatim public-domain quotes, full citations | `Scripts/build_quotes.py`, `QuoteDatasetTests` | Script + tests | ✅ |
| 29 | 365 verses | `Content/telang_gita_picks.tsv`, `Content/dutt_ramayana_picks.tsv` | QuoteDatasetTests | ✅ 366/365 |
| 30 | Editorial meanings, clearly labelled | `QuoteDetailView` (label ready) | — | ⛔ not written |
| 31 | Original or licensed artwork only | Drawn in code; ART_ASSET_MANIFEST.md | Manifest | ✅ |
| 32 | No ads, no loot boxes | — | No such code | ✅ |
| 33 | Brand: name, subtitle, taglines, colours, lotus icon, bundle ID | Theme, Info.plist, icon | Manual | ✅ |
| 34 | Required documentation | `README.md`, `docs/` | — | ✅ |
| 35 | Nothing uploaded, published or bought without approval | — | Nothing was | ✅ |
