# Project Memory — c:\MInd

## Current Stage & Role
- **This Session Role:** Dedicated **Project Manager (PM)** — coordinates 6 independent departments without directly writing game code or art assets. Manages `GDD.md`, `AGENTS.md`, `contracts/`, `tasks/`, `README.md`, launcher, and GitHub sync (`https://github.com/Play-with-me/Mind.git`).
- **Status (`🟢 COMPLETE & VERIFIED`):**
  - All 6 departments completed full playable M1–M3 implementation on **Godot 4.8 Stable (Typed GDScript)** + **Pixel Art (`32×32 px/ô`, `Nearest-Neighbor`)** with **394 PNGs + 58 WAVs**.
  - **Gate 1 Re-Verification PASS (`🟢`):**
    - `tests/validate_data.ps1 -RunMutationCheck`: **PASS** (54 resources / 21 base, 6 biomes, 81 variants / 74 GDD codes, 40 recipes, 26 tech nodes, 5/5 mutation RED-proof).
    - `src/sim/self_check.gd`: **28/28 PASS**.
    - `tests/run_tests.gd`: **111/111 PASS**, 0 script errors, `QA-P01` benchmark = **`4.941 ms/tick`** (`< 10.0 ms/tick`).
    - All 35 `.gd` files pass Godot 4.8 `--check-only`.
  - **Windows Launcher:** `PlayMInd.bat`, `PlayMInd.vbs`, and local shortcut `MInd.lnk` launch the playable game directly on Windows.
  - **GitHub Sync:** All tasks committed cleanly and pushed to `https://github.com/Play-with-me/Mind.git` (`main`).

## Locked Product & Design Decisions
1. **Engine & Art:** Godot 4.8 Stable (`C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd`) + Pixel Art flexible sizing (`32×32 px` base tile, `Nearest-Neighbor`), `run/main_scene="res://src/ui/main.tscn"`.
2. **Original IP (1 Planet, 6 Biomes):** 21 Base Resources (`Thiếc`/`Chì` separate, `Sỏi`→`Bê tông`, `M8` 3-fraction Oil incl. `Dầu bôi trơn`, `Hóa chất điện phân`→`M13`/`M16`), 74 GDD codes / 81 variants, ≤50% edge occupancy.
3. **Gameplay & 3-Layer Rules:** Layer 0 Sub-ground Pipes (~35% ghosting, 100% on Pipe tool/`Tab`), Layer 1 Ground Belts/Buildings, Layer 2 Overhead Power/Drones; Fog of War ON (`UNEXPLORED/EXPLORED/VISIBLE`); Player Drone builds & hand-mines (NO combat weapon); infinite ores, full Core stalls belts, deconstruct refunds 70%, Hybrid Tech Tree (A+B), RTS Box-Select for combat robots.
