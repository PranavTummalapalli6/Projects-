# Implementation plan

| Phase | Scope | Status |
|---|---|---|
| 1. Foundation | Xcode project (app, widget, tests), BodhKit package, config and secrets, brand theme | Done |
| 2. Content | Download sources, parse, pick verses, verbatim verification, bundled dataset | Done: 366 quotes from Telang and Dutt (13 Dec) |
| 3. Daily engine | Deterministic per-person verse and reveal, ledger, never reroll, DST/time zones, projection | Done |
| 4. Reveals | Stage, state machine, haptics, sound, motion, Reduce Motion, 24 scenes | Done |
| 5. Personal features | Today, detail, collection, favourites, filters, share cards, notifications, widgets, settings | Done |
| 6. Social | Supabase schema, RLS, RPCs, rate limits, REST client, Sign in with Apple, friends, invites, reactions, block/report, delete account, friend reveal replay | Done in code; not yet run against a live project |
| 7. Ops | Keep-alive workflow, invite page and Universal Links file | Done; needs your accounts |
| 8. Quality | Unit, UI, SQL and render tests; docs | Done for what a simulator can check |
| 9. Release | Remaining content, device testing, App Store metadata, TestFlight | Not started |

## Suggested next steps

1. Finish the verse library (136 more) and write the editorial meanings.
2. Decide whether 1.0 includes friends. If yes, set up Supabase (MANUAL_SETUP.md) and test sign-in
   on your phone; if no, hide the Friends tab for 1.0.
3. Device pass: notifications, widgets, haptics, tilt reveals, VoiceOver, largest text sizes.
4. App Store metadata and TestFlight.
