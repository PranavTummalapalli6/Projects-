# Model licences
Checked 23 December 2026 against each repository's published licence. This is an engineering check, not legal advice.

| Model | Source, pinned revision | Licence | Use |
|---|---|---|---|
| SAM 2.1 Tiny (Core ML) | `apple/coreml-sam2.1-tiny` @ 39ae0a8a83 | Apache-2.0 | Garment masks |
| DINOv2 Small | `facebook/dinov2-small` @ ed25f3a31f | Apache-2.0 | Same-garment embedding |
| Marqo FashionSigLIP | `Marqo/marqo-fashionSigLIP` @ c56244cc94 | Apache-2.0 | Garment type, second embedding |
| Body pose, person mask | Apple Vision | Part of iOS | Landmarks |

The licences cover the weights. Before release, include Apache-2.0 notices in the app and have the training-data provenance of each model reviewed.

## Rejected
- `mattmdjaga/segformer_b2_clothes`, `sayeed99/segformer-b3-fashion`: listed as licence "other". They derive from NVIDIA SegFormer weights, whose source licence limits use to non-commercial research or evaluation.
- MediaPipe multiclass selfie segmenter: one "clothes" class, no separate garments, and its licence was not confirmed.

## Test photos
54 photos from Wikimedia Commons, each under the open licence listed in `Evaluation/public/sources.json` with its author. Used locally only; not in git and not in the app.
