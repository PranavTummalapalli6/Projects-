"""Convert the pinned source weights to Core ML and verify them against PyTorch.

Outputs (in Models/): GarmentInstance.mlpackage (DINOv2-S), GarmentSemantics.mlpackage
(FashionSigLIP image tower, 8-bit palettised), taxonomy.json (precomputed text vectors).
"""
import json, math, sys
from pathlib import Path
import numpy as np, torch, torch.nn as nn, torch.nn.functional as F
import coremltools as ct
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC, OUT = ROOT / ".model-cache", ROOT / "Models"
SIZE = 224


class Instance(nn.Module):
    """CLS token plus mask-weighted mean of patch tokens, each L2-normalised, concatenated."""
    def __init__(self):
        super().__init__()
        from transformers import Dinov2Model
        self.m = Dinov2Model.from_pretrained(SRC / "dinov2-small", attn_implementation="eager").eval()
        # Positions are fixed at 224 px (16x16 patches), so interpolate once, here.
        e = self.m.embeddings
        with torch.no_grad():
            pos = e.interpolate_pos_encoding(torch.zeros(1, 257, 384), SIZE, SIZE)
        self.register_buffer("pos", pos)
        self.register_buffer("mean", torch.tensor([0.485, 0.456, 0.406]).view(1, 3, 1, 1))
        self.register_buffer("std", torch.tensor([0.229, 0.224, 0.225]).view(1, 3, 1, 1))

    def forward(self, image, patchMask):  # image 0...1, patchMask 1x256
        e = self.m.embeddings
        x = (image - self.mean) / self.std
        x = e.patch_embeddings.projection(x).flatten(2).transpose(1, 2)
        x = torch.cat([e.cls_token, x], 1) + self.pos
        x = self.m.layernorm(self.m.encoder(x)[0])
        cls = F.normalize(x[:, 0], dim=-1)
        w = patchMask.unsqueeze(-1)
        patch = F.normalize((x[:, 1:] * w).sum(1) / (w.sum(1) + 1e-4), dim=-1)
        return torch.cat([cls, patch], -1)


class Semantics(nn.Module):
    def __init__(self, model):
        super().__init__(); self.v = model.visual

    def forward(self, image):
        return F.normalize(self.v((image - 0.5) / 0.5), dim=-1)


def load_siglip():
    import open_clip
    from open_clip.factory import _MODEL_CONFIGS
    cfg = json.loads((SRC / "marqo-fashionSigLIP/open_clip_config.json").read_text())["model_cfg"]
    cfg["text_cfg"]["hf_tokenizer_name"] = str(SRC / "marqo-fashionSigLIP")
    cfg["vision_cfg"]["timm_model_pretrained"] = False
    _MODEL_CONFIGS["wearstill-siglip"] = cfg
    m = open_clip.create_model("wearstill-siglip", pretrained=str(SRC / "marqo-fashionSigLIP/open_clip_model.safetensors"))
    return m.eval(), open_clip.get_tokenizer("wearstill-siglip")


# Hierarchical taxonomy: slot -> category -> prompts.
TAXONOMY = {
    "upper": {
        "T-shirt": ["a t-shirt", "a short sleeve tee"], "Shirt": ["a button-up shirt", "a dress shirt"],
        "Polo": ["a polo shirt"], "Tank top": ["a tank top", "a sleeveless top"], "Blouse": ["a blouse"],
        "Sweater": ["a knitted sweater", "a pullover jumper"], "Cardigan": ["a cardigan"],
        "Sweatshirt": ["a crewneck sweatshirt"], "Hoodie": ["a hoodie", "a hooded sweatshirt"],
        "Jacket": ["a jacket", "a denim jacket", "a bomber jacket", "a leather jacket"],
        "Coat": ["a coat", "a long overcoat", "a puffer coat"], "Blazer": ["a blazer", "a suit jacket"]},
    "lower": {
        "Jeans": ["a pair of jeans", "denim jeans"], "Trousers": ["a pair of trousers", "chino pants", "dress pants"],
        "Cargo pants": ["cargo pants"], "Shorts": ["a pair of shorts"], "Joggers": ["jogger sweatpants"],
        "Skirt": ["a skirt"], "Leggings": ["a pair of leggings"]},
    # Things a mask can grab by mistake. A piece that looks most like one of these is dropped.
    "reject": {"Bare legs": ["bare legs", "naked legs, skin"], "Hair": ["long hair", "a wig"],
               "Bag": ["a handbag", "a backpack"], "Instrument": ["an electric guitar", "a drum"], "Furniture": ["a sofa cushion"]},
    "full": {"Dress": ["a dress", "a long dress"], "Jumpsuit": ["a jumpsuit"]},
}


def convert(model, inputs, example, name, palettize=False):
    with torch.no_grad():
        ts = torch.jit.trace(model, example)
    ml = ct.convert(ts, inputs=inputs, outputs=[ct.TensorType(name="embedding", dtype=np.float32)],
                    minimum_deployment_target=ct.target.iOS17, compute_units=ct.ComputeUnit.CPU_ONLY, compute_precision=ct.precision.FLOAT16)
    if palettize:
        from coremltools.optimize.coreml import OpPalettizerConfig, OptimizationConfig, palettize_weights
        ml = palettize_weights(ml, OptimizationConfig(global_config=OpPalettizerConfig(mode="kmeans", nbits=8)))
    ml.author = "Wearstill conversion; see docs/MODEL_LICENSES.md"; ml.license = "Apache-2.0"
    ml.save(str(OUT / f"{name}.mlpackage"))
    return ml


def cos(a, b):
    a, b = np.ravel(a), np.ravel(b)
    return float(a @ b / np.linalg.norm(a) / np.linalg.norm(b))


def write_taxonomy(model, tok):
    out = []
    with torch.no_grad():
        for slot, cats in TAXONOMY.items():
            for name, prompts in cats.items():
                e = F.normalize(model.encode_text(tok(prompts)), dim=-1).mean(0)
                out.append({"slot": slot, "name": name, "vector": [round(float(v), 6) for v in F.normalize(e, dim=0)]})
    (OUT / "taxonomy.json").write_text(json.dumps({"model": "marqo-fashionSigLIP@c56244cc94",
        "logitScale": float(model.logit_scale.exp()), "categories": out}))
    print("taxonomy categories:", len(out))


def main():
    if "--taxonomy" in sys.argv: return write_taxonomy(*load_siglip())
    rng = np.random.default_rng(0)
    base = rng.integers(0, 255, (7, 7, 3), dtype=np.uint8)
    img = Image.fromarray(base).resize((SIZE, SIZE), Image.BICUBIC)
    t = torch.tensor(np.asarray(img)).permute(2, 0, 1)[None].float() / 255
    image = ct.ImageType(name="image", shape=(1, 3, SIZE, SIZE), scale=1 / 255.0, color_layout=ct.colorlayout.RGB)

    inst = Instance().eval(); mask = torch.ones(1, 256); mask[:, :60] = 0
    ml = convert(inst, [image, ct.TensorType(name="patchMask", shape=(1, 256))], (t, mask), "GarmentInstance")
    ref = inst(t, mask).detach().numpy()
    print("GarmentInstance cosine vs PyTorch:", cos(ml.predict({"image": img, "patchMask": mask.numpy()})["embedding"], ref))

    model, tok = load_siglip(); sem = Semantics(model).eval()
    ml = convert(sem, [image], (t,), "GarmentSemantics", palettize=True)
    ref = sem(t).detach().numpy()
    print("GarmentSemantics cosine vs PyTorch:", cos(ml.predict({"image": img})["embedding"], ref))

    write_taxonomy(model, tok)


if __name__ == "__main__":
    main()
