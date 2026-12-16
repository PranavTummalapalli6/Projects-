# Performance report

Only measured numbers appear here. Anything not measured is listed as not measured.

## App size (measured 12 Dec 2026)

This is a Release build for generic iOS (arm64) built with Xcode 26.6, unsigned (`CODE_SIGNING_ALLOWED=NO`),
measured with `du -sk`.

| Item | Size |
|---|---|
| `Bodh.app` after integrating rive-ios 6.32.0 | 11,304 KB (11.0 MiB) |
| of which `Frameworks/RiveRuntime.framework` (arm64 only) | 5,892 KB (5.75 MiB) |
| of which the `Bodh` executable | 3,468 KB |
| **Before** the integration (estimate) | about 5,412 KB (5.3 MiB): the "after" size minus the framework |

The "before" figure is **estimated by subtraction**, not taken from a separate build. It ignores the few KB of
new Swift code. No `.riv` or artwork is bundled yet. Each approved reveal will add its `.riv` with embedded
images; record each one here as it lands. App Store thinning and compression will change the download size.

## Runtime (not measured yet)

| Metric | Status |
|---|---|
| Frame rate during a Rive reveal | Not measured: no Bodh `.riv` yet; needs a device |
| Memory while a reveal plays / after unload | Not measured: needs a device and Instruments |
| Load time of a reveal file | Not measured. The MIT fixture loaded in about 0.05 s on the simulator, which says nothing about real art |
| Battery | Not measured |

## Design choices for performance

- Only the current reveal's `.riv` is loaded, and it is released when the stage closes.
- The Rive view is paused when the scene is not active.
- Layers are trimmed to their opaque bounds, with offsets kept, so textures are no larger than needed.
- Water, light, dust and ripples are vector or Rive effects, not raster sequences.
- Original artwork stays in `Artwork/` and is never added to the app target.
