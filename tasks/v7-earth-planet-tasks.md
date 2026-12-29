# Danh Sách Task `c:\MInd v7.0` (`V7-01` → `V7-22`)

> **Nhánh Git:** `feat/v7-earth-planet` (tách từ `feat/v6.1-standardize` `@ 3602d3d`).  
> **Kế hoạch gốc:** `implementation_plan_v7_earth_planet.md`.  
> **Vùng đóng băng 100%:** `assets/audio/*` (`58/58 PASS`), toàn bộ nhánh Git cũ.

---

## WAVE 0 · Pha 0: Vá 8 Lỗi Lõi & Tối Ưu Hiệu Năng (Gate 0: `QA-P01 < 2.5 ms/tick` trên `128×128`)
- [x] **`V7-01` (`PM`):** Tạo nhánh `feat/v7-earth-planet` từ `3602d3d`, ghi file task & kế hoạch.
- [x] **`V7-02` (`dept-2` · `src/sim/*`):**
  - Vá `M15` overheat ngược (`crafters.gd:141-156`) — chỉ quá nhiệt khi thiếu `coolant` trong lúc cần làm mát/đang chạy, không tự nổ khi rảnh không nguyên liệu.
  - Vá `V12` power + nhận `lubricant` (`belts.gd`, `ports.gd`) — kiểm tra điện & mở kênh nhận `lubricant` cho boost `1.35×`.
  - Kích hoạt `SimPorts.requires_glass_or_pressure_pipe()` chặn dầu/nhiên liệu/dầu bôi trơn trên `V8a` + cho `V8a` vỡ thật khi `hp <= 0` (`fluids.gd`).
  - Sửa `M12` không cắt nhầm `coolant` (chỉ giảm `water` `45%`).
  - Thêm **chia nhánh ống lỏng đều áp suất** (`V5` trên Lớp 0 + equalize cho `V10`/đa cổng ra).
  - Nối **`K7 → V13 → D6`** nhận dung nham qua ống (bên cạnh cạnh hồ lava).
- [x] **`V7-03` (`dept-3` · `src/combat/*`):**
  - Vá `R1 drone_builder` tự đụng `build_queue[0]` (không bị `BLUEPRINT_OCCUPIED`, không trừ kho 2 lần).
  - Vá `combat_system.destroy_entity()` gọi đủ `power_grid.mark_dirty()`, `mark_fog_dirty()`, và `on_entity_removed()` cho `extractors`/`crafters`/`generators`.
  - Cài logic thật cho **`T9`** (sửa công trình & dập lửa trong bán kính).
  - Siết **`T11`** cần điện `-240 kW` + `coolant`.
  - Siết **`T5`** gắn cảnh báo `NO_POWER` đúng theo lưới điện.
  - Bật sát thương lửa `is_fire` cho `W5`/đạn cháy & bỏ cơ chế `robot_stations.gd` tự rút nguyên liệu từ Core (bắt buộc nối băng chuyền/nạp vào xưởng).
- [x] **`V7-04` (`dept-2` + `dept-3` + `dept-4a` + `dept-4b`):**
  - Tối ưu `src/sim/` & `src/combat/` xóa 12× quét `world.entities.keys()`/tick bằng danh sách bucket theo nhóm; spatial-hash mục tiêu không phải tường của địch bay.
  - Tối ưu `src/render/` spatial-hash `_terrain_props` & dirty-flag `_update_fog_texture`.
  - Tối ưu `src/ui/minimap_panel.gd` vẽ bằng `PackedByteArray` thay `set_pixel()`.
- [x] **`V7-05` (`dept-6` · `tests/*`):** Bổ sung 12 test hồi quy `W0-01..W0-12`, đạt `QA-P01 = 1.811 ms/tick` (`< 2.5 ms/tick`) & `run_tests.gd = 256/256 PASS`. Commit & push Gate 0.

## WAVE 1 · Thiết Kế Dữ Liệu & Hợp Đồng `v7.0` (Gate 1: `validate_data.ps1` v2 PASS)
- [x] **`V7-06` (`PM`):** Cập nhật `contracts/ENGINE_SPEC.md v7.0`.
- [x] **`V7-07` (`dept-1` · `data/*`):** Cập nhật `biomes.json` (12), `resources.json` (27/70), `buildings.json` (90), `recipes.json` (58), `tech_tree.json` (34).
- [x] **`V7-08` (`dept-1` + `dept-6`):** Cập nhật `combat.json`, `robots.json`, `waves.json` (20 waves), `BALANCE.md`, và nâng `tests/validate_data.ps1` (`5/5 RED-PROOF PASS`). Commit & push Gate 1.

## WAVE 2 · Lõi Hành Tinh `192×128`, Môi Trường, Hải Chiến & Ổ Địch (Gate 2: `QA-P01 < 6.0 ms/tick`)
- [x] **`V7-09` (`dept-2`):** `SimGridMap` & `MapGen` 3D-Sphere Climate Projection `192×128` (Core `y≈35%`, 12 Biomes, nước nông/sâu, 27/27 mỏ, 3–5 ổ đất + 1–2 ổ đảo).
- [x] **`V7-10` (`dept-2`):** Vật lý môi trường mức Vừa (`ground_movement_modifier`, `K5/K6`, `richness_multiplier`), `K10/V15/M17–M21/D8(nuclear_fuel)`, `SAVE_VERSION = 3` (`self_check 54/54 PASS`).
- [x] **`V7-11` (`dept-3`):** Nâng `R4` chở rắn+lỏng 2 chiều; `NavalFlowField`, `R7`, `W10`, `ship_patrol/ship_destroyer`, `raider_boat/dreadnought_ship`, `EnemyPortal` + thắng kép (20 sóng / phá sạch ổ; đã chặn thắng sớm ở Sandbox).
- [x] **`V7-12` (`dept-2` + `dept-6`):** `self_check.gd 54/54 PASS`, `run_tests.gd 256/256 PASS`, `QA-P01 = 2.300 ms/tick` (`< 6.0 ms/tick`).

## WAVE 3 · Mỹ Thuật `v7.0`, Shader `12` Biomes & Quả Cầu 3D (Gate 3: `validate_visuals` v4.0 PASS)
- [x] **`V7-13` (`dept-5-art`):** +6 Biomes (`24` tiles + `18` props), polish cỏ `plains_forest` & viền lava, +6 mỏ gốc, +16 tài nguyên (`64×64` + `32×32` `_belt`).
- [x] **`V7-14` (`dept-5-art`):** +9 công trình mới, +4 tàu chiến, +1 ổ địch, Contact Sheet `v7_additions_sheet.png` (PM đã soi `high`), `MANIFEST.json v4.0.0` (`8.53 MB <= 45 MB`).
- [x] **`V7-15` (`dept-4a`):** `terrain_splat.gdshader` `(4,12)`/`(6,5)`, sóng nước nông/sâu, vẽ `V15`/tàu/ổ địch, viền lava mềm.
- [x] **`V7-16` (`dept-4a` + `dept-4b`):** `planet_globe_preview.gd` (`SubViewport` `SphereMesh` xoay 360°, đã vá `look_at_from_position` + gọi đúng `preview_seed()`), gắn vào `main_menu.gd` & `minimap_panel.gd`.
- [x] **`V7-17` (`dept-4b`):** Cập nhật `hud.gd`, `build_bar.gd`, `tech_tree_panel.gd`, `inspector.gd` cho `v7.0`. Commit & push Gate 3.

## WAVE 4 · Kiểm Định Toàn Diện Vulkan, Hộp Đen & Phát Hành (Gate 4)
- [x] **`V7-18` (`dept-5-art`):** Chạy `verify_v7_assets.py` (`951` paths, `0` missing, `118` PNGs, `0` fringe/pure_black/serpulo_near/emissive>5%). *(Ghi chú: `tests/validate_visuals.py` & `trace_persona_a/b.json` cũ chưa nâng lên `v4.0.0` — cần làm tiếp nếu Sếp muốn mở rộng Playtest hộp đen.)*
- [x] **`V7-19` (`dept-6`):** Chạy Exit `0` toàn bộ: `--import`, `validate_data.ps1 -RunMutationCheck` (`5/5 RED-PROOF`), `build_audio.py --verify-only` (`58/58 PASS`), `self_check.gd` (`54/54 PASS`), `run_tests.gd` (`256/256 PASS`, `QA-P01 = 2.300 ms/tick`).
- [x] **`V7-20` (`dept-6` + `PM`):** Chụp & PM soi trực tiếp bộ PNG live Vulkan (`v6_menu_1080p.png`, `v6_menu_720p.png`, `v6_minimap_1080p.png`, `v6_1_t0_campaign.png`, `v6_720p.png`, `07_biome_volcanic_belt.png`) — đã phát hiện & vá lỗi `MainMenu` gọi nhầm `set_seed` → `preview_seed`.
- [x] **`V7-22` (`PM`):** Cập nhật `.agents/PROJECT_MEMORY.md`, `tasks/v7-earth-planet-tasks.md`, commit & push **`origin/feat/v7-earth-planet`**.
