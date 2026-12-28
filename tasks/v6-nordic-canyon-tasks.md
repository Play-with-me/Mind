# Danh Sách Task Nguyên Tử `v6.0` — Nordic Slate & Copper Clockwork + Hẻm Núi Đá (`NC-01` → `NC-11`)

> **Nhánh Git:** `feat/v6-nordic-canyon` (tách từ `feat/earthy-diorama` `@ e135d28`).  
> **Kế hoạch gốc:** `c:\MInd\tasks\plan-v6-nordic-canyon.md`.  
> **Vùng đóng băng 100%:** `data/*`, `assets/audio/*`.

---

## GATE A · Lõi Hẻm Núi Đá `3B` & Tìm Đường `AStarGrid2D` (Bắt Buộc Xanh Trước Khi Đổi Đồ Họa)

- [x] **`NC-01` (`PM` — Chuẩn bị nhánh & Hợp đồng):**
  - Tạo nhánh mới `feat/v6-nordic-canyon` từ `e135d28`; dọn ảnh scratch cũ không theo dõi ở `qa-reports/previews/compare_*.png`, `proof_minimalist_luxury_*.png`, và nháp cũ `tasks/plan-minimalist-luxury-overhaul.md`.
  - Cập nhật `contracts/ENGINE_SPEC.md` (`v6.0`: `Nordic Slate & Copper Clockwork`, `64×64`, `0% Bayer`, `is_rock_wall` + `wall_darkness` trong `terrain_data_tex.a`, `SAVE_VERSION = 2`, 5 KPI §3.E) & `contracts/SIM_API.md` (API `is_rock_wall_tile`, `set_rock_wall`, `get_wall_darkness`, `"INVALID_TERRAIN_ROCK"`).

- [x] **`NC-02` (`dept-2` · `src/sim/*` — Lõi Núi Đá, Flood-Fill 1 Thành Phần & `SAVE_VERSION = 2`):**
  - `src/sim/grid_map.gd`: Thêm `is_rock_wall`, `wall_darkness`, `is_rock_wall_tile()`, `set_rock_wall()`, `get_wall_darkness()`, `recompute_wall_darkness()`.
  - `src/sim/map_gen.gd`: Sinh cụm núi đá ngoài `mini(18, mini(w,h)/4)` phủ `12%–16%` diện tích, khắc 4 đại lộ `width >= 8` ô từ Core tới `[0.25..0.75]` của 4 mép, chạy **Flood-Fill 1 vùng liên thông** (lấp túi cụt `<24` ô / nối rãnh `4` ô đảo lớn), `recompute_wall_darkness()`, đặt toàn bộ mỏ & 5 mỏ khởi đầu **SAU** khi sinh núi (bảo đảm đủ 21/21 loại mỏ không bị xóa).
  - `src/sim/sim_world.gd`: Chặn đặt mọi công trình & `place_gravel_road()` lên `is_rock_wall` (`"INVALID_TERRAIN_ROCK"`), bổ sung `is_rock_wall`/`wall_darkness` vào `get_tile_snapshot()`.
  - `src/sim/belts.gd` & `src/sim/fluids.gd`: Chặn cầu `V6` bắc xuyên qua ô `is_rock_wall`.
  - `src/sim/save_load.gd`: Nâng `SAVE_VERSION = 2` (tương thích ngược `v1` bằng cách xóa núi khi nạp save `v1`).
  - `src/sim/self_check.gd`: Bổ sung kiểm chứng `is_rock_wall`, `wall_darkness`, liên thông 1 thành phần & chặn `V6` (`>= 33 PASS`, `0 FAIL`).

- [x] **`NC-03` (`dept-3` · `src/combat/*` + `dept-6` · `tests/run_tests.gd` — Cổng Gate A):**
  - `dept-3`:
    - `src/combat/flow_field.gd`: Gán `tile_costs[rock] = INF_DIST`, không đẩy vào heap, chặn cắt chéo góc đá.
    - `src/combat/enemies.gd`: Chặn bước vào `is_rock_wall`, thêm trượt trục X/Y & thoát ô `flow_dir == ZERO` (0 softlock Victory).
    - `src/combat/waves.gd`: Lọc spawn quân bộ theo `not is_rock_wall_tile(t)` VÀ `flow_field.get_distance(t) < INF_DIST`.
    - `src/combat/robots.gd` & `robot_stations.gd`: Tích hợp `AStarGrid2D` cache theo `grid_obstacle_version` cho quân bộ RTS + tìm ô trống xoắn ốc không dính đá khi spawn ở `R3/R6` hoặc đặt Rally ở `R2`.
  - `dept-6`:
    - `tests/run_tests.gd`: Mở rộng `_clear_terrain_rect()` xóa luôn `is_rock_wall` + `recompute_wall_darkness()` cho các test cũ; thêm mới **`>= 9` test `3B`** (1 vùng liên thông, đủ 21/21 mỏ, `INVALID_TERRAIN_ROCK`, chặn cầu `V6`, `FlowField` vòng qua hẻm, `WaveManager` không spawn trong túi cụt, `AStarGrid2D` robot vòng qua hẻm không kẹt, `R2/R3` spawn an toàn, tương thích ngược `SAVE_VERSION = 1 -> 2`).
  - **Nghiệm thu Gate A:** `self_check.gd` PASS + `run_tests.gd` **`>= 230 PASS`, `0 FAIL`, `QA-P01 < 10.0 ms/tick`**.

---

## GATE B · Lát Cắt Dọc Đồ Họa `Nordic Slate & Copper` (`64×64`, `0% Bayer`) + UI `v6.0` + Shader

- [x] **`NC-04` (`dept-5-art` — Hệ Pipeline `Pixel Shaper v6` & Lát Cắt Dọc 20 Công Trình + UI 9-Slice):**
  - Cập nhật `DESIGN.md` lên **`v6.0`** (Nordic Slate & Copper Clockwork + Xanh Patina, `64×64`, `0% Bayer`, bảng token WCAG).
  - Tạo `tools/blender_forge/nordic_palette.py`, `tools/blender_forge/pixel_shaper_v6.py` (Blender Zero-AA Multi-Pass `ID+Height+Normal` → 4 bậc sáng `≥36 L`, `1px #1A2129`, `1px` vát NW `#E2ECF2`, `0%` Bayer), và `tools/blender_forge/terrain_v6.py`.
  - Tái sinh **`7` khung 9-slice `assets/ui/*.png`** (`NINE_SLICE_MARGIN = 6.0`, lõi đá phiến `#171E26`/`#222B34`, góc L-notch Đồng Đỏ `#C87654`) + **`5` icon HUD `20×20` (`assets/ui/icon_hud_*.png`)**.
  - Render Lát cắt dọc **`64×64`**: `6` Biomes (`×4` biến thể phẳng êm `GroundEdge ≤ 18`), nước + dung nham tuần hoàn (`2πk/64`), `4` mỏ nền cốt lõi (`stone, iron_ore, copper_ore, coal`), `20` công trình M1 chủ lực (`C1, K1, K2, K3, K6, V1 6 dáng+8f, V4, V5, V6, V8b 6 dáng+sight-glass, V9, M1, M2, D1, D2a, T1b atlas, T2 atlas, W1, W3, R2` + icon) & `player_drone` — đạt **6 phom độc bản** (C1 bát giác, K 4 chân hở, M cánh L, K6 bồn trụ, D chữ H, T lũy đá, W 2 nòng).

- [x] **`NC-05` (`dept-4a` · `src/render/*` — Shader Không Bayer, Núi Đá Thật & Cáp Trụ–Trụ):**
  - `src/render/terrain_splat.gdshader`: Xóa 100% `bayer2()`, xóa vách giả `biome_elevation`, đọc `is_rock_wall` + `wall_darkness (0..3)` từ `terrain_data_tex.a` vẽ khối đá phiến rìa bo góc sắc nét (`d=1`) → bậc (`d=2`) → lõi `#1E2A34` có vỉa nhẹ (`d=3`) + bóng đổ xanh-đá mềm SE.
  - `src/render/renderer.gd`: Đóng gói `is_rock_wall` (`bit 1`) & `wall_darkness` (`bits 2..3`) vào `terrain_data_tex.a`; xóa `bayer` khỏi `FOG_SHADER_CODE` & đổi `col_unexplored = #0C1015`; đặt `PointLight2D.range_layer_max = 0`; bỏ `_terrain_props` trên `is_rock_wall`; sửa `_draw_power_network()` chế độ `DEFAULT` chỉ vẽ cáp đồng chùng **Trụ ↔ Trụ** (`alpha 0.36`, `<= 6%`), hiện nhánh vào máy ở `POWER_GRID`; vẽ ống Lớp 0 mờ `~34%` + sight-glass sáng `100%`; đồng bộ màu hardcoded sang Nordic Slate & Copper.
  - `src/render/layer_overlay.gd` & `src/render/vfx_manager.gd`: Đồng bộ màu Nordic Slate & Copper, chặn ghost rải sỏi lên `is_rock_wall`, thêm khói lò pixel 3 sắc.

- [x] **`NC-06` (`dept-4b` · `src/ui/*` — UI `v6.0` Nordic Copper + Full-Bleed Menu + 5 HUD Icons + Minimap Núi Đá):**
  - `src/ui/ui_theme.gd`: Cập nhật bảng token Nordic Slate & Copper tách riêng viền vs chữ (`COL_FOCUS #C87654`, `COL_FOCUS_LIGHT #E8A88A`, `COL_FLUID_TEXT #7FB8D6`, `COL_TEXT_PRIMARY #E8EEF2`, `COL_TEXT_MUTED #8EA0AD` — 100% WCAG AA/AAA).
  - `src/ui/minimap_panel.gd`: Vẽ rõ ô `is_rock_wall` (`#3A4B5C`) trên Minimap + bảng mở rộng `[M]` + đồng bộ màu 6 Biomes Nordic.
  - `src/ui/main_menu.gd`: Nâng nền sa bàn pixel tràn 100% màn hình tông Nordic Slate & Copper (GIỮ NGUYÊN tọa độ Y của `_card` `310, 360, 452` & `world == null` test).
  - `src/ui/hud.gd`: Thay nhãn chữ chật 5 nút góc phải bằng 5 icon `20×20` (`assets/ui/icon_hud_*.png`), giữ `_right_grid.get_child_count() == 5`, `_btn_sys_menu` tại `x≈1251`, bỏ ghi đè `.text` ở `:169,990`.
  - `src/ui/inspector.gd`, `src/ui/tech_tree_panel.gd`, `src/ui/input_controller.gd`: Đồng bộ mã màu Nordic + thêm chuỗi dịch `"INVALID_TERRAIN_ROCK"` (*"Không thể xây trên vách núi đá"*).

- [x] **`NC-07` (`dept-6` + `PM` — CỔNG GATE B BẮT BUỘC TRƯỚC KHI NHÂN RỘNG):**
  - Chạy `--import` → cập nhật `tests/capture_visual_slice.gd` (`v6_gate_b`, xóa fake biome cliffs test paint, chụp rõ hẻm núi thật + ống Lớp 0 + cáp Trụ–Trụ + Minimap + MainMenu + `720p`) → cập nhật `tests/validate_visuals.py` dùng `nordic_palette.py` + **5 KPI định lượng §3.E + Test Chống Clone (Blur 8px vs Mindustry & Silhouette)**.
  - Chạy `run_tests.gd` (`>= 230 PASS`) + phát lại `trace_persona_a/b.json` (`0 dead-clicks`, `0 B STDERR`).
  - **PM soi trực tiếp từng PNG `v6_gate_b/` bằng `read_file(high)`:** Chỉ mở Gate C khi đạt **100% 5 KPI + 0% Bayer + FoW tách rõ lõi núi + 0 lỗi UI WCAG + 0 giống Serpulo**!

---

## GATE C · Nhân Rộng 100% Tài Sản & Nghiệm Thu Toàn Game

- [ ] **`NC-08a` (`dept-5-art` — `K` + `D` + `V` còn lại):** Render toàn bộ nhóm Khai thác (`K4, K5, K7–K9`), Điện (`D2b, D3–D8`), Vận chuyển (`V2, V3 6 dáng+8f, V7, V8a 6 dáng, V10–V14`) + icon `64×64` qua `pixel_shaper_v6.py`.
- [ ] **`NC-08b` (`dept-5-art` — `M` + `T` + `W` + `R` còn lại = đủ `81/81`):** Render toàn bộ `M3–M16`, `T1a, T3–T11` (đủ `7` wall atlas `4×4`), `W2, W4–W9` (+ đủ `_turret`), `R1, R3–R6` + đủ `81/81` icon công trình `64×64`. Xuất Contact Sheet #1 (`qa-reports/previews/v6_buildings_81_sheet.png`).
- [ ] **`NC-09` (`dept-5-art` — `17/17` Đơn vị, `19/19` Mỏ, `18` Props, `54/54` Tài nguyên & `MANIFEST v3.0.0`):**
  - Render đủ `16` đơn vị còn lại (`2×` + `_emissive`), `15` mỏ còn lại (`64×64`), `18` props (`3`/Biome @ `64×64`), `54/54` icon tài nguyên (`64×64` + `28×28` `_belt`).
  - Xuất Contact Sheet #2 (`qa-reports/previews/v6_world_units_sheet.png`). Cập nhật `assets/MANIFEST.json` (`schema_version: 3.0.0`, `source_of_truth: DESIGN.md v6.0`, bảo toàn `58/58` audio). Xác nhận `assets/ <= 45.0 MB`.

- [ ] **`NC-10` (`dept-6` — Kiểm Định Toàn Diện 9 Cổng & Báo Cáo Nghiệm Thu):**
  - Chạy Exit `0` toàn bộ: `--import`, `validate_visuals.py --scope all --check-kpi-v6`, `build_audio.py --verify-only` (`58/58`), `validate_data.ps1 -RunMutationCheck` (`5/5`), `self_check.gd` (`>= 33`), `run_tests.gd` (`>= 230`, `QA-P01 < 10 ms/tick`), `--check-only` tất cả `.gd`, Vulkan `v6_final/` (6 Biomes + Gameplay + X-Ray + PowerGrid + Combat + MainMenu + `720p`, `0 B STDERR`), `bot_runner.py replay` cho `trace_persona_a/b.json` (`0 dead-clicks`, `p95 < 16.6 ms`).
  - Xuất báo cáo chi tiết `qa-reports/v6-nordic-canyon-report.md` (có bảng 5 KPI đo trên ảnh Vulkan thật + 3 Test Chống Clone + bảng WCAG UI `v6.0`).

- [ ] **`NC-11` (`PM` — Bàn Giao Cuối, README & Push GitHub):**
  - Xác nhận `git diff -- data assets/audio` = `0` dòng, `PlayMInd.bat` mở chơi sạch không lỗi.
  - Cập nhật `README.md`, `tasks/v6-nordic-canyon-tasks.md`, `.agents/PROJECT_MEMORY.md`. Commit sạch từng Gate & push **`origin/feat/v6-nordic-canyon`** lên `https://github.com/Play-with-me/Mind.git`.
