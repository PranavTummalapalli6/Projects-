# Artwork generation guide (for the owner)

You generate the pictures in ChatGPT; everything else (processing, checking, Rive, the app) is done in the repo.
No paid tools, no API key, nothing at runtime.

## One reveal at a time

1. Open `Artwork/GenerationPrompts/NN_slug.md` (for example `01_royal_elephant.md`).
2. **Step 1, master concept.** Start a new ChatGPT image chat, choose portrait if it asks, and paste prompt 1
   as it is. Save the image as the exact filename shown (for example `elephant_concept.png`) into
   `Artwork/Generated/NN_slug/`.
3. **Stop and send it back for review.** Nothing else is requested until the master is approved. If it misses
   the brief, you'll get a corrective prompt to paste into the same chat.
4. When the master is approved, it is copied to `Artwork/Approved/NN_slug/`.
5. **Components.** In the same chat (or a new one with the approved master uploaded), paste prompts 2, 3, ...
   in order. Each asks ChatGPT to edit the master: to isolate one moving part on a transparent (or flat
   magenta #FF00FF) background, or to make a "clean plate" with the moving parts removed. Save each with
   its filename into the same `Generated` folder.
6. Tell Claude Code the files are there. It runs:
   ```bash
   python3 Scripts/ProcessArtwork/process_artwork.py 01_royal_elephant
   python3 Scripts/ValidateAssets/validate_assets.py 01_royal_elephant
   ```
   and reports what passed, and gives a correction prompt for anything that failed.

## Why components are edits of the master

AI images do not line up by themselves. Asking ChatGPT to *edit the uploaded master* and keep the element in
the same position on the same 1024 x 1536 canvas makes the layers register almost exactly. The validator then
compares each layer with the master pixel by pixel and flags any drift. Movable parts are asked for with
extra overlap at the joint, and clean plates are asked to paint in what was behind them, so no hole or seam
shows when a part moves.

## Rules every prompt already contains

- Exact canvas size, the action-safe column and the calm safe text area.
- Tradition, subject, composition, palette, light and perspective.
- Never: text, letters, numerals, script-like marks, scripture, captions, signatures, watermarks, logos,
  UI or buttons, whole-image borders, neon, glitter, lens flares, photo-realism, 3D-render look, cartoon or
  clip-art style, deities or religious figures.

## If ChatGPT will not do something

- **No transparent background:** the prompts ask for flat #FF00FF instead, which the script removes.
- **Wrong size:** ask "Please output exactly 1024 x 1536 pixels, portrait." The processor rejects other sizes.
- **Lettering appears:** paste "Remove every letter, number and text-like mark. Keep everything else identical."
- **It restyles the element:** use the correction prompt at the end of the spec.

## Where files go

| Folder | What |
|---|---|
| `Artwork/Generated/NN_slug/` | What you save from ChatGPT (originals, never edited) |
| `Artwork/Processed/NN_slug/` | Keyed, trimmed layers + `NN_slug.layers.json` offsets + edge-check sheets |
| `Artwork/Approved/NN_slug/` | Only what you have approved |
| `Resources/Artwork/` | Runtime-optimised copies actually bundled (only approved art) |
| `docs/ART_ASSET_MANIFEST.json` | Provenance and status of every asset |

Originals are never bundled into the app.

## Terms of use

The images are made with your ChatGPT account. Check OpenAI's current terms for commercial use of generated
images before release; the manifest records the source of every asset for that review. Do not upload
photographs or other artists' work as references.
