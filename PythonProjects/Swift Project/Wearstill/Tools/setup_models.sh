#!/bin/bash
# One-time setup: downloads the pinned Apache-2.0 weights and converts them into Models/.
# Needs about 1.1 GB of downloads and Python 3.11 (PYTHON=/path/to/python3.11 to choose one).
set -euo pipefail
cd "$(dirname "$0")/.."
Tools/download_models.sh
if [ ! -x .venv/bin/python ]; then
  "${PYTHON:-python3.11}" -m venv .venv
  .venv/bin/pip install -q "torch==2.2.2" "numpy<2" "transformers==4.51.3" "coremltools==8.3.0" open_clip_torch timm pillow
fi
.venv/bin/python Tools/convert_models.py
