# Architecture

## Overview

```
┌──────────────── iOS app (Bodh) ─────────────────┐     ┌──── Widget extension ────┐
│ SwiftUI views  ─ AppModel (@MainActor)          │     │ DailyProvider            │
│   Today / Friends / Collection / Settings       │     │   reads ledger + settings│
│   RevealStage ─ RevealStateMachine ─ RevealArt  │     └───────────┬──────────────┘
│ Services: Haptics, Audio, Motion, Notifications │                 │
│ SocialService ─ SocialBackend (protocol)        │        App Group container
│   ├ SupabaseBackend (HTTPS, no SDK)             │   group.com.pranav.bodh
│   └ InMemoryBackend (DEBUG + -UITestMode only)  │   ledger.json + UserDefaults
└───────────────┬─────────────────────────────────┘                 │
                │  BodhKit (Swift package, shared by app, widget, tests)
                │  Quote, QuoteLibrary (bundled quotes.json), AssignmentEngine,
                │  LedgerStore, LocalDay, StableRandom, SharedSettings, Theme
                ▼
        Supabase (free plan): Postgres + Auth (Sign in with Apple)
        Tables closed by RLS; all access via SECURITY DEFINER RPCs
```

## Daily assignment (the core)

* **Local-first.** The verse and reveal for a day are decided on the device, saved in a JSON
  ledger in the App Group container, and never change afterwards ("never reroll"). The network is
  never needed to see today's verse.
* **Per-person randomness.** Each ledger has a random `userSeed` (a UUID). `AssignmentEngine`
  derives a shuffled order of the whole verse pool and of the 24 reveals from that seed
  (FNV-1a 64-bit hash → SplitMix64 → Fisher–Yates). Different people have different seeds, so on a
  given day they get different verses and reveals. Swift's `hashValue` is never used because it
  changes between launches.
* **Rules.** No verse repeats until the pool is used up (cycle = one permutation of the pool), never
  the same verse two days running, avoids three days in a row from the same scripture, and the 24
  reveals work as a shuffle bag (each used once per 24 days, never the same twice in a row).
* **Days.** `LocalDay` is built from calendar components in the current time zone, so DST changes
  and travel cannot skip or repeat a day. Each assignment stores its time zone. A day is assigned
  the first time it is needed, using the history of earlier days.
* **Projection.** The widget and the "show the quote" notification schedule need future days.
  `LedgerStore.projectedAssignments` computes them with the same engine without saving them; when the
  day comes, the app saves exactly what was projected (covered by tests), unless the person changed
  their scripture preference in between.
* **Concurrency.** The app and widget share the ledger. Reads and writes go through
  `NSFileCoordinator` plus an in-process lock; writes are atomic.
* **Sync.** When signed in, each day is uploaded (`record_day`); the server keeps the first value and
  only ever fills in the first reveal time. On first sign-in on a new device, the account's seed and
  history are merged into the local ledger so a reinstall continues the same sequence.

## Reveals

`RevealStage` is one view used for today's reveal, replays and friends' reveals. It owns a
`RevealStateMachine` (ready → interacting → animating → revealing → completed) that fires the
"revealed" callback exactly once, at the moment the threshold is crossed, so closing the app during
the closing animation can't lose the reveal. Gesture progress only ever increases, and letting go
past 60% completes the reveal automatically, so no precise gesture is ever required.

Each of the 24 scenes is a pure function `(GraphicsContext, size, ArtState) -> Void` drawn in a
`Canvas` inside a `TimelineView` (`RevealExperiences/Experiences1–4.swift`). There are no image
assets: all artwork is drawn in code. Every reveal has a "Reveal wisdom" button and "Skip", haptic
ticks at 25/50/75/100%, optional synthesised bell sound, and a Reduce Motion path (fades instead of
motion, no particles, no tilt).

## Friends

`SocialService` (ObservableObject) wraps a `SocialBackend`. In Release builds the only backend is
`SupabaseBackend`, which uses plain `URLSession` against Supabase's REST endpoints:

* Auth: Sign in with Apple → `POST /auth/v1/token?grant_type=id_token` with a SHA-256 nonce. The
  session (access and refresh token) is stored in the Keychain, `ThisDeviceOnly`.
* Data: `POST /rest/v1/rpc/<function>` for everything. Tables are not reachable directly.

The server decides what a friend may see (`friend_feed`): the verse and the reveal emblem only if the
friend turned on "Share my daily verse" (off by default) **and** has revealed it; otherwise at most a
"revealed today" mark if they allow activity. A friend's reveal is replayed locally from the
bundled artwork, using the reveal kind and verse ID the server returned.

## Notifications

Local only (no push). Reminder-only mode (default) is one repeating calendar trigger with no
verse text. "Show the quote" mode schedules one request per day for 30 days (iOS allows 64), each
with that day's projected verse, refreshed whenever the app becomes active.

## Configuration

`Config/Base.xcconfig` → optional `Config/Secrets.xcconfig` (git-ignored) → Info.plist keys
`BodhSupabaseURL`, `BodhSupabaseAnonKey`, `BodhInviteHost`, `BodhAppGroup`. With no Supabase
values the app runs as an offline guest app and the Friends tab says it isn't set up.
