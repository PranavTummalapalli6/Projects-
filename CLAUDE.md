# Wearstill — instructions for every session

**Phase 0 only.** Do not start Phase 1 (accounts, social, notifications, archive, analytics, backend) or Phase 2 (shopping, Face-Off, Weekly Edit…) without the owner's explicit approval.

- Name **Wearstill**, wordmark **wearstill.**, tagline **Every fit tells a story.** Look: Living Gallery + Modern Editorial. Icon: The Form.
- Top priorities: The Form (real clothes on a mannequin) and same-garment recognition. Everything runs on the device.
- Full specification: `docs/PRODUCT_REQUIREMENTS.md` (this Mac only, git-ignored: the repository is public). Status and next step: `docs/PROGRESS.md`. Results: `docs/FEASIBILITY.md`, `docs/BENCHMARKS.md`.

## Rules
- Never invent results, confidence or garments. Uncertain match = ask. Never paint cloth the camera did not see.
- No paid services, hosted AI or new dependencies without approval. Check weights' licences, not just code (`docs/MODEL_LICENSES.md`).
- **Photos of people never go to GitHub.** `Evaluation/private/`, `Evaluation/public/images/` and rendered results are git-ignored. The GitHub repository is public.
- Interface stays uncluttered. No body or attractiveness ratings, ever.

## Build
- Models are not in git: run `Tools/setup_models.sh` once.
- `DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer`; scheme `Wearstill`; iOS 17+.
- Tests: `cd Packages/WearstillVision && swift test`
- Mac benchmark: `Tools/evaluate.sh RUN photos…`, then `.venv/bin/python Tools/analyze_matching.py RUN`
- iPhone benchmark: copy photos to the app's `Documents/Benchmark`, launch with `-WearstillBenchmark`, read `Documents/benchmark.json` with `Tools/summarize_device.py`.
- `Tools/make_project.py` regenerates the Xcode project; new files are picked up automatically.

## Traps
- Core ML gives **wrong numbers** for these models on Intel Mac GPUs and in every simulator on this Mac. Mac tools use the CPU; the app proves itself with `SelfCheck` at launch. To check screens in a simulator, launch with `-WearstillReplay a.analysis b.analysis` (files from `Tools/evaluate.sh`).
- Adding photos to a new simulator makes it use every CPU core for minutes.
