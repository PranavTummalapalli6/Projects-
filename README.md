# Bodh (बोध)

**Bodh: Daily Indian Wisdom** — *Daily Gita & Ramayana Verses*

*Ancient wisdom. Modern living.*

A native iOS app (Swift, SwiftUI, iOS 17+) that gives each person one verse a day from the
Bhagavad Gita or the Valmiki Ramayana, revealed through one of 24 small interactive scenes
inspired by Indian craft traditions. Each person gets their own random verse **and** reveal
each day, so friends rarely see the same one on the same day.

## What's here

| Path | What it is |
|---|---|
| `Bodh/` | The app: Today, Friends, Collection, Settings, onboarding, the reveal engine and 24 reveals |
| `BodhWidgets/` | Home Screen and Lock Screen widgets |
| `Packages/BodhKit/` | Shared Swift package: quote model and bundled dataset, assignment engine, ledger, settings, theme |
| `BodhTests/`, `BodhUITests/` | App unit tests and UI tests |
| `supabase/` | Database schema, Row Level Security, RPC functions, quote seed, local SQL tests |
| `.github/workflows/supabase-keepalive.yml` | Keeps the free Supabase project from pausing |
| `web/` | Invite landing page and Universal Links file, ready for GitHub Pages |
| `Scripts/` | Content pipeline (download parsing, verification, SQL generation) and icon renderer |
| `Content/` | Hand-picked verse lists and the generated verification report |
| `docs/` | Architecture, setup, privacy, testing, App Store checklist and more |

## Build and run

Requirements: Xcode 26 (this was built with Xcode 26.6 / iOS 26.5 SDK), iOS 17+ deployment target.

```sh
open Bodh.xcodeproj        # scheme "Bodh", run on any iPhone simulator
```

The app works fully offline as a guest with no configuration. To turn on friends and sync,
follow [docs/MANUAL_SETUP.md](docs/MANUAL_SETUP.md).

## Tests

```sh
cd Packages/BodhKit && swift test            # 17 engine and dataset tests (macOS)
supabase/tests/run_local.sh                    # SQL scenarios on a throwaway local Postgres (Docker)
xcodebuild test -project Bodh.xcodeproj -scheme Bodh -destination 'platform=iOS Simulator,name=iPhone 17'
```

See [docs/TESTING.md](docs/TESTING.md) for what each suite covers and what still needs a device.

## Status

Not yet ready for the App Store: the library has 366 quotes (Telang's Gita, Dutt's Ramayana), each with a
short plain-English meaning. See [docs/PROGRESS.md](docs/PROGRESS.md).
