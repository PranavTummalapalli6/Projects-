# Architecture
```
photo -> Vision pose + person mask -> SAM 2.1 candidates -> choose garment masks
      -> embeddings + colour -> GarmentMatcher (sure / ask / new) -> review -> Wardrobe
      -> FormRenderer (The Form)
```
- `Packages/WearstillVision`: all analysis, matching, wardrobe rules and rendering. No UI. Runs on iOS and macOS, so the same code is tested and benchmarked.
- `Wearstill/`: SwiftUI app. `Studio` holds state, `Library` reads and writes files.
- `Tools/`: model setup, evaluation, project generation.

**Cutting out.** Points from the body pose prompt SAM. Each candidate is scored against the body region it should cover, with skin, head and shoes blocked. Pieces that look more like bare legs, bags or instruments than clothes are dropped.

**Recognising.** DINOv2 (whole and patches), FashionSigLIP and colour are blended. A match is automatic only above a limit, with a clear lead, and when the garment is fully visible.

**The Form.** A figure drawn in code takes the wearer's limb pose. Each output pixel is traced back to the photo bone by bone. Parts the photo did not show stay bare.

**Storage.** `Application Support/Wardrobe`: `wardrobe.json`, plus a folder per outfit with photo, cut-outs and saved render. Photos are stored without location data. Deleting an outfit deletes its folder.
