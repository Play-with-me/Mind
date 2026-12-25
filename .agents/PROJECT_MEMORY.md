# Project Memory — c:\MInd

## Current Stage & Role
- **This Session Role:** Dedicated **Project Manager (PM)** — does NOT write game implementation code/art/audio directly. Manages `GDD.md`, `AGENTS.md`, `contracts/`, `tasks/`, checkpoint reviews, and cross-department coordination.
- **PM Dispatch Rule (Permanent):** After every Boss decision/approval, ALWAYS output the ready-to-copy prompt(s) and explicitly label which department each prompt belongs to (`📌 [GỬI PHÒNG X · TÊN PHÒNG]`).
- **Department Handoff Rule (Permanent):** Every department session must end each task with (1) a concise BLUF report for the Boss AND (2) a copy-pasteable `📩 LỜI NHẮN GỬI PM` block for the Boss to relay back to this PM session.
- **Checkpoint 0 COMPLETED (`🟢 100%`):**
  - `GDD.md v1.1`, `contracts/ENGINE_SPEC.md` (Godot 4.8 connected), `contracts/SIM_API.md` (updated with `SimGridMap` & Dept 1 JSON keys), `AGENTS.md` locked.
  - **Completed & Verified PASS:** `D1-1` (54 res, 6 biomes), `D1-2` (81 variants / 74 GDD codes, 40 recipes, 26 tech nodes, 0 errors), `D5-1 v1.1` (`DESIGN.md` Pixel Art 32px flexible + FoW + 81 variants), `D2-1` (`project.godot` + `SimWorld` 28/28 Godot 4.8 headless PASS).
  - **Currently Dispatched (5 Departments running in parallel!):**
    1. **Phòng 1:** `Task 1.3` (`combat.json`, `robots.json`, `waves.json` M1 + `BALANCE.md`).
    2. **Phòng 2:** `Task 2.2` (sync `sim_world.gd` parser to exact `buildings.json`/`tech_tree.json` schema + 3-layer logistics `V1–V11`, `V8a/V8b`, Strict Omni-In/Directional-Out).
    3. **Phòng 4:** `Task 4.1` (Godot 4 Pixel Art 32px viewport, Camera, 3-layer X-Ray `Tab`, Fog of War overlay, Player Drone, RTS Box-Select, preview `R`).
    4. **Phòng 5:** `Task 5.2` (`assets/MANIFEST.json` 1:1 with 81 `building_id` + `assets/AUDIO_SPEC.md`).
    5. **Phòng 6:** `Task 6.1` (`tests/validate_data.ps1` + `tests/run_tests.gd` headless suite verifying data integrity & `SimWorld` RED/GREEN).
  - **Next to unlock:** **Phòng 3** (`Task 3.1`) immediately after Phòng 1 delivers `Task 1.3`.

## Locked Product & Design Decisions (Boss Confirmed)
1. **Engine & Art:** **Godot 4.8 Stable (`4.8.stable.official.6b1d9928d`, Typed GDScript)** + **Pixel Art** with Mindustry-style flexible per-entity sprite sizing (`32×32 px` base tile, `10–14 px` belt items, `32/64/96/128/160 px` buildings, Nearest-Neighbor). **Connected locally at `C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd` (added to User PATH as `godot`).**
2. **Player & T0 Loop:** Controllable **Player Drone** (Layer 2 fly, hand-mine base ores, build/deconstruct in range via build queue) — **NO combat weapon** (pure builder/miner; respawns at `C1`).
3. **World & Map:** **1 giant continuous map containing all 6 Biomes** (expanding outward from `plains_forest`).
4. **Economy Rules:** **Infinite ore deposits** · **Full `C1 Core` stalls incoming belts** · **Deconstruct refunds 70%** · **74 GDD codes split cleanly into 81 buildable variants** (`V8a/b, T1a/b, T4a/b, D2a/b, T6a/b, T7a/b, T10a/b`).
5. **Progression:** **Hybrid Tech Tree (A+B)** — crafting/delivering a new resource reveals the branch; spending Core resources unlocks buildings/upgrades.
6. **Combat & Vision:** **Fog of War ON** (`UNEXPLORED/EXPLORED/VISIBLE`; `T5 Radar` extends vision + wave warning) · **RTS box-select Robot control** (`R3–R6` move/attack/hold + default `R2` rally) · Enemies attack outposts/mines in path.
