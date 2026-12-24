#!/bin/bash
# Downloads the pinned, Apache-2.0 source weights. See docs/MODEL_LICENSES.md.
set -euo pipefail
cd "$(dirname "$0")/.."; mkdir -p .model-cache Models; cd .model-cache
get() { # repo revision file
  local out="$(basename "$1")/$3"
  [ -s "$out" ] && return
  mkdir -p "$(dirname "$out")"
  echo "Downloading $1/$3"
  curl -fsSL --retry 3 -o "$out.part" "https://huggingface.co/$1/resolve/$2/$3" && mv "$out.part" "$out"
}
SAM=39ae0a8a83
for p in ImageEncoder MaskDecoder PromptEncoder; do
  for f in Manifest.json Data/com.apple.CoreML/model.mlmodel Data/com.apple.CoreML/weights/weight.bin; do
    get apple/coreml-sam2.1-tiny $SAM "SAM2_1Tiny${p}FLOAT16.mlpackage/$f"
  done
  rm -rf "../Models/SAM2_1Tiny${p}FLOAT16.mlpackage"
  cp -R "coreml-sam2.1-tiny/SAM2_1Tiny${p}FLOAT16.mlpackage" ../Models/
done
for f in config.json preprocessor_config.json model.safetensors; do get facebook/dinov2-small ed25f3a31f $f; done
for f in open_clip_config.json open_clip_model.safetensors tokenizer.json tokenizer_config.json special_tokens_map.json spiece.model; do
  get Marqo/marqo-fashionSigLIP c56244cc94 $f
done
