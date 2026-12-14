# Rive free plan: limits and branding

The budget for this overhaul is **$0**. Nothing has been purchased, upgraded or published. The Rive subscription
is not to be upgraded without the owner's explicit approval.

## What the free plan allows (as Rive documents it)

| Item | Free plan | Source |
|---|---|---|
| Local authoring, verify, test, screenshots (CLI) | Unlimited, no account needed | CLI 1.14.1 `docs/publishing.md` |
| `--publish` / `rive push` | 50 a month, pushes and publishes counted together | `docs/publishing.md`, "The monthly allowance" |
| Going past the allowance | The CLI stops with exit code 9 and writes nothing. Pay-per-use credits exist only on the Voyager plan, so nothing can be charged | `docs/publishing.md` |
| Published `.riv` | Watermarked with the **Rive splash screen** | `docs/publishing.md` |
| Runtime (rive-ios) | MIT licence; shipping it in an app is allowed | rive-ios `LICENSE` |
| Removing the splash | Needs a paid plan | rive.app/pricing |

The splash screen is Rive's branding. Bodh does not remove, hide, cover, crop, skip or otherwise alter it, and
no code in the app attempts to.

## Using the 50 monthly publishes

- About one publish per approved reveal (24 in all), plus a few re-publishes after corrections.
- Publish only after the art is approved and the local quality gate passes.
- Verify, test and preview locally first; local runs never count.

## Splash behaviour: known and not yet observed

**Known:** a `.riv` published on the free plan plays the Rive splash screen. Setting `alwaysWatermark` in
`rive.yaml` forces it on; otherwise the account's plan decides.

**Not yet observed:** no Bodh `.riv` has been published, so the splash has never been seen in the app. When the
first one is, record the following here, checked on a device:

1. **First load:** how long the splash plays and whether input is ignored while it plays.
2. **Replay:** Bodh loads the file each time a reveal opens and frees it on close
   (`RiveRevealController.load` / `unload`). Does the splash play again on every replay and every friend-emblem
   viewing?
3. **Switching:** does it play once per file, per artboard or per process?
4. **Reduce Motion and Skip:** the splash must still play (our code never skips it). How much time does it add
   before the quote?

**Decision this will force:** if the splash plays on every load, every daily reveal gets longer by its
duration. The honest options are:

- (a) accept the extra time;
- (b) upgrade the Rive plan, which needs approval and money;
- (c) keep the Canvas version for reveals where the delay hurts.

Hiding or bypassing the splash is not an option.
