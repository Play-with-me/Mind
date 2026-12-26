# Project Memory — c:\MInd

## Current Branch & Overhaul State
- **Active Development Branch:** `feat/visual-overhaul` (branched from `feat/mindustry-overhaul` @ `1466609`; `main` remains untouched at `58fb7bf` and `feat/mindustry-overhaul` remains untouched at `1466609`).
- **Completed Overhaul Phases:**
  - **Phase 1 (`6b3232d`), Phase 2 (`82b41a7`), Phase 3 (`1466609`):** Full Mindustry-feel core loop, Pixel Art UI/UX, 81-variant/21-resource/6-biome verification, Windows launchers (`PlayMInd.bat`, `PlayMInd.vbs`, `MInd.lnk`).
  - **Visual Overhaul Wave 0 (`f0734a9`):** `DESIGN.md v1.2`, 4 SIL OFL Vietnamese fonts (`BeVietnamPro-Regular/SemiBold/Bold.ttf`, `JetBrainsMono-Medium.ttf`) in `assets/fonts/`, `MANIFEST.json v1.2.0`.
  - **Visual Overhaul Wave 1 + Gate 0 (`7c15046`):** `tools/art_gen/pixel_forge.py`, 3-layer Core Slice (`_idle`/`_top`/`_turret`/`_emissive`), `project.godot` `hdr_2d=true`, `WorldRenderer` 3-layer + `EmissiveZ45` HDR Bloom (`glow_hdr_threshold=1.15`) + 4-edge auto-tile + `VfxManager` (pool `<= 180`) + `GameCamera` trauma shake, decluttered 5-button HUD + `[⚙]` popover, `BuildBar` duplicate `CN [T]` removed, Gate 0 real screenshot check PASS.
  - **Visual Overhaul Wave 2 (`1574f34`):** Full scale 81 buildings, 6 Biomes + water/lava shores + 7 props, 19 deposits, 108 resource icons (`12×12` & `24×24`), 17 units + `_emissive`, turret recoil/casings, `T11` hex shield dome, `D8` overheat pulse, `Inspector`/`TechTreePanel`/`MinimapPanel` polish.
  - **Visual Overhaul Wave 3 (FINAL PASS):** `514/514` `validate_visuals.py`, `207/207` `run_tests.gd` (`QA-P01 = 5.230 ms/tick`), `29/29` `self_check.gd`, `5/5` data mutation RED-proof, 5 final Vulkan screenshots (`main_menu_1080p`, `gameplay_base_1080p`, `gameplay_xray_1080p`, `gameplay_combat_1080p`, `gameplay_720p`) verified (`0 Blocker / 0 Major`), `qa-reports/visual-overhaul-report.md`.
  - **Black-Box Visual Playtest (`PT-01..PT-08` PASS):** Built `tests/player_bot_bridge.gd` (1:1 `1280×720` Vulkan, single-channel `Input.parse_input_event()`, `Engine.time_scale = 0.0` freeze) & `tests/bot_runner.py` (64px ruler PNGs, Pillow RMS diff, replayable JSON traces). Wave 2 Persona A+B caught & Wave 3 fixed `3 🔴 Blocker` + `2 🟡 Major` + `2 🟢 Polish` (`PA-B01` `InputController._pick_entity_at_tile` typed array crash, `PA-B02` `BuildBar._clamp_tooltip_to_viewport` infinite recursion, `PA-B03` `[⚙]` popover Minimap click-through & screen-persist, `PA-M01` `C1 Core` `160×160` solid white hit-flash, `PA-M02` `Kho Trung Tâm` 720p bottom clipping, `PB-P01` checkbox borders, `PA-P02` Core DB first-open latency). Wave 3 replay (`replay_a`, `replay_b`, `replay_verify_fixes`, `replay_verify_core_rts`) = `0 Blocker / 0 Major / 0 STDERR`; regression = `514/514` visual, `5/5` mutation, `29/29` sim, `207/207` suite (`QA-P01 = 6.060 ms/tick`). Report: `qa-reports/user-playtest-report.md`.

## Locked Product & Engine Contracts (UNCHANGED)
- **Frozen Core Logic:** `data/*`, `src/sim/*`, `src/combat/*` untouched across `feat/visual-overhaul`.
- **Engine & Rendering:** Godot `4.8.stable.official.6b1d9928d` (`C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd`), Typed GDScript, `32×32 px/tile`, `Nearest-Neighbor` (`default_texture_filter=0`), `hdr_2d=true`, `WorldEnvironment` (`glow_hdr_threshold=1.15`, `glow_intensity=0.45`, `glow_bloom=0.15`), `1920×1080` `canvas_items` + `expand`, `SIM_TPS = 60`.
- **Content & Rules (`GDD.md v1.1` / `DESIGN.md v1.2`):** 100% original SIL OFL/self-made assets; 1 Planet, 6 Biomes, 21 base resources (54 total), 40 recipes, 26 tech nodes, 74 GDD codes / 81 variants (`V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`); 3-Layer transport + Fog of War ON + RTS + `PlayerDrone` 3 actions.

## Canonical Verification & Launchers
- **Visual Check:** `python c:\MInd\tests\validate_visuals.py --scope all` (`514/514 PASS`)
- **Data + Mutation Check:** `powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` (`5/5 RED-proof`)
- **Sim Self-Check:** `godot --headless --path c:\MInd --script res://src/sim/self_check.gd` (`29/29 PASS`)
- **Full Suite:** `godot --headless --path c:\MInd --script res://tests/run_tests.gd` (`207/207 PASS`, `QA-P01 = 5.230 ms/tick < 10.0 ms/tick`)
- **Screenshot Capture:** `godot --path c:\MInd --script res://tests/capture_visual_slice.gd -- --slice final`
- **Windows Launchers:** `MInd.lnk`, `PlayMInd.vbs`, `PlayMInd.bat` → `%LOCALAPPDATA%\Programs\Godot\Godot_v4.8-stable_win64.exe --path "c:\MInd"`.
