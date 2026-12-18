# Bodh (बोध)

**Bodh: Daily Indian Wisdom** — *Daily Gita & Ramayana Verses*

*Ancient wisdom. Modern living.*

A native iOS app (Swift, SwiftUI, iOS 17+) that gives each person one verse a day from the
Bhagavad Gita or the Valmiki Ramayana, revealed through one of 37 short animated paintings
inspired by Indian craft traditions. Each person gets their own random verse **and** reveal
each day, so friends rarely see the same one on the same day.

## What's here

| Path | What it is |
|---|---|
| `Bodh/` | The app: Today, Friends, Collection, Settings, onboarding, the reveal engine and 37 reveals |
| `BodhWidgets/` | Home Screen and Lock Screen widgets |
| `Packages/BodhKit/` | Shared Swift package: quote model and bundled dataset, assignment engine, ledger, settings, theme |
| `BodhTests/`, `BodhUITests/` | App unit tests and UI tests |
| `supabase/` | Database schema, Row Level Security, RPC functions, quote seed, local SQL tests |
| `.github/workflows/supabase-keepalive.yml` | Keeps the free Supabase project from pausing |
| `web/` | Invite landing page and Universal Links file, ready for GitHub Pages |
| `Scripts/` | Content pipeline (download parsing, verification, SQL generation) and icon renderer |
| `Content/` | Hand-picked verse lists and the generated verification report |
| `docs/` | Architecture, setup, privacy, testing, App Store checklist and more |

## The 37 reveals

Each reveal is a short animated painting (a 9:16 still animated in Google Vids, 6 to 8 seconds, with
sound). Your gesture drives the first part of the clip; once it crosses the threshold the clip plays
on, and the verse appears in the painting's empty space. Every gesture is chosen to act out what the
clip does, and one natural attempt is enough to start it, on the first reveal and on Replay.

| # | Reveal | Art style | Gesture | What the screen says |
|---|---|---|---|---|
| 1 | Royal Elephant | Rajput miniature | Swipe up | Swipe up along the trunk |
| 2 | Banana Leaf | Indian botanical | Pinch outward, or swipe | Pinch outward to unfold the leaf |
| 3 | Dancing Peacock | Pichwai | Pinch outward, or swipe | Spread two fingers to fan the tail |
| 4 | Royal Wisdom Pack | Royal textile ornament | Swipe across | Swipe across to open the seal |
| 5 | Blooming Lotus | Pichwai | Press and hold | Press and hold the bud |
| 6 | Flute of Wisdom | Pahari painting | Trace the path | Trace along the flute |
| 7 | Bengal Tiger | Gond | Swipe across | Swipe the leaves aside |
| 8 | Pichwai Cow | Pichwai | Tap | Tap to bring the flowers |
| 9 | Floating Diya | Festival lamp | Press and hold | Press and hold to light the lamp |
| 10 | Rangoli | Rangoli and kolam | Trace the path | Trace the circle |
| 11 | Palm-Leaf Manuscript | Palm-leaf manuscript | Swipe down | Swipe down to open the leaves |
| 12 | Monsoon | Rajput miniature | Tilt gently, or drag | Tilt gently, or drag the rain |
| 13 | Himalayan Sunrise | Pahari landscape | Swipe up | Swipe up to raise the sun |
| 14 | Ornamental Doors | Carved architecture | Swipe outward | Swipe outward to open the doors |
| 15 | Stepwell | Stepwell architecture | Swipe down | Swipe down into the well |
| 16 | Banyan Tree | Madhubani | Tap | Tap the tree to set the birds flying |
| 17 | River Journey | Kalamkari | Tilt gently, or drag | Tilt, or drag along the river |
| 18 | Jali Window | Mughal jali | Swipe across | Slide the lattice |
| 19 | Silk Textile | Banarasi brocade | Swipe down | Swipe down to unfold the silk |
| 20 | Potter's Wheel | Village pottery | Turn in a circle | Turn the wheel in a circle |
| 21 | Mango Grove | Indian botanical | Swipe across | Swipe through the leaves |
| 22 | Conch Shell | Coastal ornament | Turn in a circle | Circle the shell to wake its spiral |
| 23 | Golden Mandala | Geometric ornament | Turn in a circle | Turn the outer ring to open the lotus |
| 24 | Kite Festival | Uttarayan kite festival | Swipe up | Swipe up to fly the kite |
| 25 | Trishul | Pattachitra | Swipe up | Swipe up to raise the trishul |
| 26 | Shield and Sword | Thanjavur gold-leaf | Swipe up | Swipe up to draw the sword |
| 27 | Gada | Thanjavur gold-leaf | Swipe down | Swipe down to strike with the gada |
| 28 | Bow and Arrow | Kalamkari | Swipe down | Swipe down to draw the bow |
| 29 | Fish Target | Pattachitra | Tap | Tap to loose the arrow |
| 30 | Madhubani Fish | Madhubani | Swipe up | Swipe up to make the fish leap |
| 31 | Turtle | Gond | Swipe down | Swipe down to guide the turtle into the pond |
| 32 | Veena | Thanjavur gold-leaf | Trace the path | Trace across the strings |
| 33 | Warli Village | Warli | Trace the path | Trace the path to the well |
| 34 | River Crocodile | Gond | Swipe across | Swipe across to send the crocodile gliding |
| 35 | Spotted Deer | Kalamkari | Tap | Tap to wake the deer |
| 36 | Full Moon | Sanjhi paper-cut | Press and hold | Press and hold to fill the moonlight |
| 37 | Rising Sun | Indian miniature | Swipe up | Swipe up to lift the sun from the clouds |

Gestures with a fallback: "Pinch outward" also accepts a swipe, and "Tilt" also accepts a drag,
so every reveal works without two fingers or motion sensors. With Reduce Motion on, the reveal
jumps straight to the last frame. Each date is locked to its reveal, and no reveal repeats until
all 37 have had their day.

## Build and run

Requirements: Xcode 26 (this was built with Xcode 26.6 / iOS 26.5 SDK), iOS 17+ deployment target.

```sh
open Bodh.xcodeproj        # scheme "Bodh", run on any iPhone simulator
```

The app works fully offline as a guest with no configuration. To turn on friends and sync,
follow [docs/MANUAL_SETUP.md](docs/MANUAL_SETUP.md).

## Tests

```sh
cd Packages/BodhKit && swift test            # engine, dataset and reveal-layout tests (macOS)
supabase/tests/run_local.sh                    # SQL scenarios on a throwaway local Postgres (Docker)
xcodebuild test -project Bodh.xcodeproj -scheme Bodh -destination 'platform=iOS Simulator,name=iPhone 17'
```

See [docs/TESTING.md](docs/TESTING.md) for what each suite covers and what still needs a device.

## Status

Not yet ready for the App Store: the library has 366 quotes (Telang's Gita, Dutt's Ramayana), each with a
short plain-English meaning. See [docs/PROGRESS.md](docs/PROGRESS.md).
