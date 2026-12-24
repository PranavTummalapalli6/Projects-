# wearstill.

*Every fit tells a story.*

Wearstill turns a photo of today's outfit into a digital wardrobe. It cuts out each piece of clothing, dresses a mannequin called **The Form** in the real cloth, and recognises a garment when you wear it again. Everything runs on the iPhone.

**Status: Phase 0, technical proof.** See [the feasibility report](docs/FEASIBILITY.md).

| Step | How |
|---|---|
| Find the person | Apple Vision body pose and person mask |
| Cut out garments | SAM 2.1 Tiny, prompted from body landmarks |
| Name the type and colour | FashionSigLIP embeddings, Lab colour |
| Recognise the same garment | DINOv2 + FashionSigLIP + colour, with an "ask me" answer when unsure |
| Dress The Form | Bone-by-bone warp of the photographed cloth onto a sculpted figure |

## Run it
Needs Xcode 26, Python 3.11 and an iPhone on iOS 17 or later.

```bash
Tools/setup_models.sh
```

Then open `Wearstill.xcodeproj` and run on an iPhone. `CLAUDE.md` lists test and benchmark commands.
