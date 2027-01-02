# Project Memory — c:\MInd

## Current Branch & Overhaul State (`v8.0.1` — QA v2.0 + P0 FLOWFIELD FREEZE FIX COMPLETE)
- **Active Branch:** `feat/v8-gloss-ui` (branched from `feat/v7-earth-planet` `@ dcc07c1`; all prior branches preserved untouched).
- **Prior Milestones:** `v7.0` (`79885cd`) → `v7.0.1` (`9e20608`) → `v7.1` (`fc75dcb`) → `v7.2` (`dcc07c1`, `272/272`) → `v8.0` (`bbaaa98`/`70f5a97`: 2D/3D Gloss PBR + UI overhaul, `278/278`) → QA v2.0 (`3426211`).
- **v8.0.1 Fixes (`dept-4b`, `dept-4a`, `dept-6`, + P0 `flow_field.gd`):**
  - **P0 Freeze Fix (`src/combat/flow_field.gd`):** Upgraded `dist_grid`/`tile_costs`/`_heap_dists` from `PackedFloat32Array` to `PackedFloat64Array` + `DIST_EPS = 1e-4` (killed infinite Dijkstra oscillation when sealing Core behind walls at `dist > ~1024`).
  - **QA8-01 (`ui_surface_fx.gd`, `ui_theme.gd`, `build_bar.gd`):** Guarded every `get_meta(..., default)` with `has_meta()` (`0` runtime hover `STDERR`).
  - **QA8-02 (`minimap_panel.gd`):** Gated `ping_pt` on `(has_radar or has_active_wave_enemy)` ignoring dormant `enemy_portal`s (Campaign T0 FoW clean).
  - **QA8-04 (`inspector.gd`):** Matched `StyleBoxFlat` horiz margin `4.0` on all 5 states for `V2`/`V14` `Nạp +1`/`Nạp +5`.
  - **QA8-05 (`renderer.gd`, `input_controller.gd`, `main_menu.gd`):** Removed 10 dead `has_method`/`.call` fallbacks.
  - **QA8-06 (`planet_globe.gdshader`, `bot_runner.py`):** Ocean `rough=0.36, spec=0.38`, `night_fill=#1B2E42`; `utf-8-sig` JSON read in `bot_runner.py`.
  - **QA v2.0 Upgrades (`tests/*`):** `static_contract_lint.py` (adds `unsafe_get_meta_default`), `soak_invariants_v2.gd` (fixed B/C/E fixtures, 10k ticks + 10× Heavy Save/Load), `smoke_all_90_ui.gd` (handles `V15` pontoon flag), `run_tests.gd` (adds `V801-HOVER-META`, `V801-MINIMAP-FOW`, `V801-V14-PAD`).
- **Frozen Directories (0 lines changed in v8.0.1):** `data/*`, `src/sim/*`, `assets/*`, `project.godot`, `DESIGN.md`.
- **Final Verification Gate (`v8.0.1`):**
  - `static_contract_lint.py`: **`EXIT 0` (`HIGH=0 MED=0 INFO=0 CLEAN`)**
  - `validate_data.ps1 -RunMutationCheck`: **`EXIT 0` (`5/5 RED-PROOF`)**
  - `self_check.gd`: **`EXIT 0` (`54/54 PASS`)**
  - `soak_invariants_v2.gd`: **`EXIT 0` (`5/5 PASS`, `10,000` ticks, `10×` Save/Load, `delta=0.0%`, `avg=3.571ms, p95=5.463ms`)**
  - `smoke_all_90_ui.gd`: **`EXIT 0` (`2/2 PASS`, `270/270`, `0` errors, `0` orphans)**
  - `run_tests.gd`: **`EXIT 0` (`281 passed, 0 failed`, `QA-P01 = 3.740 ms/tick`)**
  - Live Vulkan `V801-SBTM-02` (`1280×720`): **`actions=18, failed=0, dead_clicks=0, 0 runtime errors`** (only 251B exit leak warning).
- **Next Step:** User 15-min manual playtest via `PlayMInd.bat` (Save→Continue, RTS, Naval, audio, IME Telex/VNI). Merge `feat/v8-gloss-ui` into `main` when approved.
