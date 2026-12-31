# Project Memory — c:\MInd

## Current Branch & Overhaul State (`v7.2` — PLAYTEST FIXES + 2D ATMOSPHERE COMPLETE)
- **Active Branch:** `feat/v7-earth-planet` (branched from `feat/v6.1-standardize` `@ 3602d3d`; all prior branches preserved untouched).
- **Frozen Directories (0 lines changed in v7.2):** `data/*`, `src/sim/*`, `src/combat/*`, `assets/audio/*` (`58/58 PASS`).
- **Prior Milestones:** `v7.0` (`79885cd`: `192×128` 3D-sphere planet, 12 biomes, 70 res, 90 bldgs, naval/portals) → `v7.0.1` (`9e20608`: camera follow, robot/W10 inputs, L0 X-Ray, `MiningOrbVfx`, HDR VFX, `M17`) → `v7.1` (`fc75dcb`: UI scale `100/115/130%`, smart resource bar + `Kho`, `192×128` minimap w/ collapse, `BuildBar` VN names, `wood/stone/clay` hand-mining limit, `DepositPopupCard`).
- **v7.2 Fixes & 2D Atmosphere (`dept-4a`, `dept-4b`, `dept-6`):**
  - **Playtest Bug Fixes (`D-01` → `D-16`):**
    - `D-01` (P0): `inspector.gd` shared `_parse_cost_dict()` supporting `Array` & `Dictionary` (fixes `R1/R3/R4/R6/R7` crash).
    - `D-02/D-03` (P1): `deposit_popup.gd` locked wrapped label widths + `clip_contents` + height clamp (`seawater`: `2696 → 218 px`) + `avoid_rects` + `requires_deposit` guard (drops `K5/K6` from ores) + unlocked-only Campaign list.
    - `D-04/D-05` (P1): `planet_globe_preview.gd` slate `#1D2A36` + lat/lon graticule `#2D3F4F` for `UNEXPLORED` (zero FoW spoiler), ambient `0.95`, flush tangent pins (`1.002×`).
    - `D-06/D-07/D-08` (P1): `inspector.gd` compact scroll hint (`115%/130%`) + `+1/+5` padding `(3,1)` on ALL 5 button states (`38×24`); `hud.gd` `KEY_ESCAPE` closes `Kho` before Pause.
    - `D-09..D-16` (P2/P3): `build_bar.gd` fixed `_max_tab_slot_count` width (`V=R=C=1140.0`, `0` X-jump) + `98×76` cards (`hk_lbl 36px` fits `1·T1a/2·T1b`); `hud.gd` `_center_dot_sep` between dir/portal + toast dodges `Kho`; `minimap_panel.gd` full Sandbox reveal + hollow radar ring; `input_controller.gd` out-of-range hand-mine toast; `main_menu.gd` removed 1px globe frame; `renderer.gd` + `audio_manager.gd` pre-warmed `V1/V3/V12` textures & `build_place` SFX.
  - **2D Atmosphere (Zero `hint_screen_texture`, zero back-buffer copy):**
    - New `src/render/atmosphere_overlay.gd` (`z=64`): world-space `BLEND_MODE_MUL` NW→SE drifting soft cloud shadows + subtle biome Color Grade (`alpha<=0.065`) + camera-tracked vignette (`<=0.22`), faded out during `PIPE_XRAY`.
    - `terrain_splat.gdshader`: added `seawater_dep_idx = 26` so both `water` & `seawater` get 2D diagonal sky-reflection shimmer bands + `clamp(col, 0.0, 1.0)` HDR guard.
    - `renderer.gd`: tight contact AO rim under non-flat buildings (`offset=(0,1.5)`).
- **Final Verification Gate (`v7.2`):**
  - `godot --headless --import`: `EXIT=0` (`AtmosphereOverlay` registered)
  - `validate_data.ps1 -RunMutationCheck`: **`5/5 RED-PROOF PASS`**
  - `self_check.gd`: **`54/54 PASS`**
  - `run_tests.gd`: **`272/272 PASS`, `0 FAIL`**, **`QA-P01 = 2.982 ms/tick`**, `V720-D01..D10` & `V720-ATMOS` green.
- **Next Step:** User manual playtest via `PlayMInd.bat` (check `R1/R3/R7` → RTS/Naval, `DepositPopupCard`, `[M] 3D` globe, `115%` Inspector, `BuildBar` X stability, cloud shadows + ocean shimmer + contact AO). Merge `feat/v7-earth-planet` into `main` when approved.
