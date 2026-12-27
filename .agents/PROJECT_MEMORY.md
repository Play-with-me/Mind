# Project Memory — c:\MInd

## Current Branch & Overhaul State
- **Active Development Branch:** `feat/earthy-diorama` (main, `feat/mindustry-overhaul`, `feat/visual-overhaul` untouched).
- **Art Lock (`ED-01`..`ED-05`) PASS:** `Crisp Earthy Pixel-Diorama` v5.0 (`64×64 px/tile`, `Nearest-Neighbor`, 57-color Earthy Tactical palette, Bayer `4×4` dither, `0 ALPHA_FRINGE`, `glow_hdr_threshold=1.32`).
- **UI/UX Overhaul `v5.1` (`UI-AUDIT-S1` & `UI-AUDIT-S2` — `🟢 PASS`):**
  - **Approved Option B-Hybrid (`dept-5-art`, `dept-4b`, `dept-6`, Gate 2 Review):**
    - `assets/ui/*.png` regenerated via `gen_earthy_ui.py`: stone-first default borders (`#3A414A`), brass `#C69B53` reserved for elevated/hover/selected/active, clean `[6..57]` stretch core (`NINE_SLICE_MARGIN = 6.0`).
    - `DESIGN.md` unified to `v5.1` (`57` colors, `64×64`, `Nearest-Neighbor`, `glow_hdr_threshold=1.32`, archived `v3.0`/`v4.0` Cyber contradictions).
    - `src/ui/*.gd` upgraded: Hybrid `StyleBoxFlat` (`<28px` buttons, `HSlider`, `CheckBox`, `ScrollBar`, `ProgressBar`, `SpinBox`, inner `S0` sections) vs `StyleBoxTexture` (`margin=6.0`); fixed `BuildTooltip` (`top_level=true`, `BuildBar = 96px`), `HUD_SystemPopover` (`10px` left of Minimap), `TechTreePanel` (`0.88` backdrop + `720p` fit), `Kho` (2 cols, 0 clip), `Inspector` (highlighted active recipe + `_craft_bar` + danger button), `MainMenu` asymmetric `38/62` (`42/58` @ `720p`) with lightweight sprite diorama (`world == null` preserved), removed `<11px` fonts and OS emojis.
    - `tests/capture_visual_slice.gd`: added `linear_to_srgb()` when `hdr_2d == true` + `--slice ui_audit_v5_after`.
    - **Verification Evidence:** `190/190` `validate_visuals.py --scope art_lock_earthy`, `5/5` RED-proof `validate_data.ps1`, `29/29` `self_check.gd`, `221/221` `run_tests.gd` (`QA-P01 = 5.045 ms/tick`), `43/43` `--check-only`, `12/12` Vulkan `ui_audit_v5_after/` (`STDERR = 0`, WCAG `4.85–14.05:1`), Gate 2 Review `0 High / 0 Medium`.
    - **Stage 1 Approved & Stage 2–3 Plan Locked:** User approved Stage 1 (`Art Lock` + `UI v5.1`) & Stage 2 rollout. `contracts/ENGINE_SPEC.md` synced to `v5.1`. Detailed Red-Team-hardened plan at `tasks/plan-earthy-stage2-full-rollout.md` (`ED-06a` → `ED-11`: fixes `R1` legacy `*_active.png` hijack, `R2` `hdr_2d` `: source_color` double-gamma on FoW/terrain/water/lava/rock_tint, `R3` belt straight tread & curved emissives, `R4` audio `.wav`/`.ogg` + `MANIFEST v2.0` lockstep, `R5` fresh `<50 KB` `trace_persona_a/b.json`).

## Locked Product & Engine Contracts (UNCHANGED)
- **Frozen Core Logic (`221/221 PASS`):** `data/*`, `src/sim/*`, `src/combat/*` strictly untouched.
- **Engine & Rendering:** Godot `4.8.stable.official.6b1d9928d` (`C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd`), Typed GDScript, `TILE_SIZE = 32.0` (`64×64 px/tile`, `TEX_DENSITY_SCALE = 2.0`), `Nearest-Neighbor` (`default_texture_filter=0`), `hdr_2d=true`, `WorldEnvironment` (`glow_hdr_threshold=1.32`, `glow_intensity=0.22`, `glow_bloom=0.03`), `1920×1080` `canvas_items` + `expand`, `SIM_TPS = 60`.
- **UI Test Assertions (`tests/run_tests.gd`):** `_right_grid.get_child_count() == 5`, `_orient_lbl`, no `CN`/`Công nghệ` in `BuildBar`, `_btn_auto_combat`, `_btn_freecam`, `_chk_glow`, `_chk_shake`, `_card`, `world == null` Core DB test, zero-overlap `720p/1080p/2560x1080`.
