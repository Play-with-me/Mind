# Project Memory — c:\MInd

## Current Branch & Overhaul State
- **Active Development Branch:** `feat/mindustry-overhaul` (branched from `main` @ `58fb7bf`; `main` remains untouched at `58fb7bf`).
- **Completed Overhaul Phases:**
  - **Phase 1 (`6b3232d`):** Mindustry-feel core loop — `PlayerDrone` 3 actions (hand-mining infinite T0 ores, multi-tick `build_queue` with out-of-range pause + 100% cancel refund + 70% deconstruct refund, `CAN_ATTACK = true` combat assist `[Q]` auto / `[E]` & `Shift+LMB` manual with segment-to-circle hit detection), Core↔Entity transfers, Manhattan L-path drag-build with auto-cornering + guarded `V4` auto-junction, directional rotated sprites + smooth corner item interpolation.
  - **Phase 2 (`82b41a7`):** Complete Pixel Art UI/UX overhaul — shared `UITheme` (`Nearest-Neighbor`, WCAG AA/AAA), `MainMenu` (Campaign/Sandbox/Continue/Seed), `SettingsModal` (`user://settings.cfg`), `MinimapPanel` (compact + `[M]` expanded), non-overlapping 3-cluster `GameHUD`, categorized `T0..T3` `BuildBar` (`[1..9]`, `R`/`F`, clamped tooltips), `BuildingInspector` (Core transfer buttons, buffers, multi-output gauges), `TechTreePanel` (graph connectors + Core Database encyclopedia). Verified 0 overlap/clipping across `1280×720`, `1920×1080`, `2560×1080`.
  - **Phase 3 (Final Gate 1 & 2 PASS):** Fixed turret barrel `-90°` alignment, `D2a/D2b/D4` Layer 2 PNG rendering, `M8/D6/K2` multi-output gauges, `12×12` belt icons & `T11` shield dome; verified `394 PNG + 58 WAV` 100% original (`qa-reports/asset-audit.md`); expanded `tests/run_tests.gd` to `201/201 PASS` (`QA-P01 = 5.503 ms/tick`, `39/39 --check-only`, `1280×720` & `1920×1080` smoke PASS); verified Windows launchers (`PlayMInd.bat`, `PlayMInd.vbs`, `MInd.lnk`), updated Vietnamese `README.md`, and created `qa-reports/phase3-handover.md`.

## Locked Product & Engine Contracts
- **Engine & Rendering:** Godot `4.8.stable.official.6b1d9928d` (`C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd`), Typed GDScript, `32×32 px/tile`, `Nearest-Neighbor` (`default_texture_filter=0`), `1920×1080` `canvas_items` + `expand`, deterministic `SIM_TPS = 60` headless sim (`src/sim/`, `src/combat/` extend `RefCounted`).
- **Content & Rules (`GDD.md v1.1`):** 100% original assets/names; 1 Planet, 6 Biomes, 21 base resources (54 total), 40 recipes, 26 tech nodes, 74 GDD codes / 81 variants (`V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`); `≤ 50%` edge ports; Strict Omni-In + Directional-Out; 3-Layer transport (`L0` under `L1`, `L2` overhead) + Fog of War ON + RTS box-select (`move`, `attack_move`, `attack_target`, `hold`, `rally_default`); `K3/K6` unpowered; full Core stalls belts; `PlayerDrone` supports all 3 actions.

## Canonical Verification & Launchers
- **Data + Mutation Check:** `powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` (`54` res / `21` base, `6` biomes, `81` buildings, `40` recipes, `26` tech, `5/5` RED-proof).
- **Sim Self-Check:** `godot --headless --path c:\MInd --script res://src/sim/self_check.gd` (`29/29 PASS`).
- **Full Suite:** `godot --headless --path c:\MInd --script res://tests/run_tests.gd` (`201/201 PASS`, `QA-P01 = 5.503 ms/tick < 10.0 ms/tick`, `39/39 --check-only`, `1280×720` & `1920×1080` smoke PASS).
- **Windows Launchers:** `MInd.lnk`, `PlayMInd.vbs`, `PlayMInd.bat` → `%LOCALAPPDATA%\Programs\Godot\Godot_v4.8-stable_win64.exe --path "c:\MInd"`.
