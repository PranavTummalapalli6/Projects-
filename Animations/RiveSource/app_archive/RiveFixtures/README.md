# Rive test fixtures (test bundle only, never shipped)

- `banana_leaf.riv` — a copy of `Tests/Assets/data_binding_artboard.riv` from rive-ios 6.32.0
  (MIT License, Copyright (c) 2020 Rive). Named after a reveal only so the loader can find it by
  resource name. Used to prove the runtime loads a real file on the simulator.
- `royal_elephant.riv` — 15 bytes of text. Proves a corrupt file falls back to Canvas.
