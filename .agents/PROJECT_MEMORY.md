# Project Memory — c:\MInd

## Current Branch & Overhaul State (`v8.0` — GLOSS PBR 2D/3D + FULL UI OVERHAUL COMPLETE)
- **Active Branch:** `feat/v8-gloss-ui` (branched from `feat/v7-earth-planet` `@ dcc07c1`; all prior branches preserved untouched).
- **Frozen Directories (0 lines changed in v8.0):** `data/*`, `src/sim/*`, `src/combat/*`, `assets/audio/*` (`58/58 PASS`).
- **Prior Milestones:** `v7.0` (`79885cd`) → `v7.0.1` (`9e20608`) → `v7.1` (`fc75dcb`) → `v7.2` (`dcc07c1`: Playtest fixes + 2D cloud shadows/biome tint/contact AO, `272/272 PASS`).
- **v8.0 Gloss PBR & Full Outside→Inside UI Overhaul (`bbaaa98`):**
  - **2D/3D Gloss & 12 Video Keywords (`dept-4a`):**
    - Split clean sprite relays in `renderer.gd` (`Layer1GroundDecalsZ29`/`Layer1GroundOverlayZ31`/`Layer1ActorShadowsZ34` unshaded; `Layer1GroundZ30`/`Layer1ActorsZ35` gloss-shaded).
    - New `src/render/sprite_gloss.gdshader` + `surface_gloss_helper.gd`: world-space Jacobian normal (`dFdx`/`dFdy`, fixed NW 315° sun across rotations), outline guard (`luma < 0.06`), Nordic material roughness tiers (copper/steel/glass vs matte stone/wood), parallax HDRI sheen, `void light()` for `PointLight2D` pool, hard-clamp `<= 1.12` (below Bloom `1.20`), auto-off in `PIPE_XRAY`.
    - Upgraded `terrain_splat.gdshader` (smooth Nordic water gradient, sky-reflection ribbons, NW wave glints, wet shore rim, subtle ore/ice facet glint, lava/flora rim), `atmosphere_overlay.gd` (soft NW→SE diagonal volumetric sunbeams `<= 0.055`), `vfx_manager.gd` (speed-streak trails within `MAX_PARTICLES <= 420`).
    - Upgraded `planet_globe_preview.gd` + `planet_globe.gdshader` + `planet_atmo_halo.gdshader`: `128×64` smooth blended seed map, 3D FBM domain-warp coasts (0% FoW spoiler), silky PBR ocean (`ROUGHNESS=0.28, SPECULAR=0.52`), drifting clouds, Fresnel rim + `AtmoHalo` (`r=1.07`), night fill `#162436`, sphere pins `r=0.032/0.022` at `1.005*R`.
  - **UI Assets & Outside→Inside Metallic-Glass UI (`dept-5-art` + `dept-4b`):**
    - `tools/blender_forge/gen_nordic_ui.py` + 12/12 `assets/ui/*.png` (`0 ALPHA_FRINGE`, `0% Bayer`, flat `[6..57]` core, 6px machined slate/copper bevels, polished 20×20 HUD icons) + `DESIGN.md §10`.
    - New `src/ui/ui_sheen.gdshader` + `ui_surface_fx.gd`: wide silky Gaussian sheen (`<= 0.065`), soft drop shadows, glossy `ProgressBar` highlights, `SettingsModal` toggle `Độ bóng 2D PBR & Tia nắng` (`gloss_pbr` persisted in `settings.cfg`), wired to `renderer`/`atmosphere_overlay` & `vfx_manager.set_renderer()`.
    - `main_menu.gd`: smooth `GradientTexture2D` deep orbital backdrop (0 banding) + stars + reticle framing glowing 3D globe + smoked-glass menu card.
    - `inspector.gd`: `_clear_children()` + synchronous `_fit_height_to_content()` eliminating empty black void (`K1=389px`, `T1b=281px`, `M1=752px`, accurate `_scroll_hint_lbl`), keeping `+1/+5` `StyleBoxFlat`.
    - Preserved all 8 `run_tests.gd` UI/layout/Bloom invariants (`_right_grid==5`, `BuildBar` child tree & fixed width, `Minimap<=204×140`, `DepositPopup<=320`, `glow_hdr_threshold=1.20`, `glow_bloom=0.0`).
- **Final Verification Gate (`v8.0`):**
  - `godot --headless --import`: `EXIT=0` · `validate_data.ps1 -RunMutationCheck`: `EXIT=0` · `self_check.gd`: `EXIT=0` · `--check-only` (16 `.gd`): `0` errors
  - `run_tests.gd`: **`278 passed, 0 failed`**, **`QA-P01 = 2.877 ms/tick`**, all 6 `V800-*` PASS
  - Live Vulkan captures (`qa-reports/screenshots/v8_final/`, 9 PNGs): **`vulkan_stderr.log = 0 B`**, visually verified at `high` resolution.
- **Next Step:** User manual playtest via `PlayMInd.bat` (check `MainMenu` 3D globe, `C1/K1/M1/V8a` gloss & water close-up, `K1/M1` Inspector, `Settings` PBR toggle, `[Tab]` X-Ray). Merge `feat/v8-gloss-ui` into `main` when approved.
