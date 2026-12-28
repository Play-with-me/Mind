# Kế Hoạch Tổng Thể `c:\MInd v6.0` — Nordic Slate & Copper Clockwork + Hẻm Núi Đá (`3B`)

> **Nhánh triển khai mới:** `feat/v6-nordic-canyon` (tách từ `feat/earthy-diorama` `@ e135d28`).  
> **Nhánh bảo toàn 100%:** `main` (`58fb7bf`), `feat/mindustry-overhaul` (`1466609`), `feat/visual-overhaul` (`5bafb38`), `feat/earthy-diorama` (`e135d28`).  
> **Quyết định đã chốt bởi Sếp + Thẩm định `/ultrathinking-pro` (Phương án B):**
> 1. **Phong cách (`Style 2` bản tinh chỉnh chống trùng Mindustry):** **Nordic Slate & Copper Clockwork** (đá phiến xanh-xám mát + đồng đỏ chải + xanh patina gỉ đồng + rêu thông sáng thoáng, 6 phom kiến trúc riêng biệt, `0%` Bayer noise, `0%` khe ô đen).
> 2. **Độ phân giải (`P2`):** **`64×64 px/ô`** Hi-Bit Pixel Art (`TEX_DENSITY_SCALE = 2.0`, `Nearest-Neighbor`, giữ nguyên `TILE_SIZE = 32.0`).
> 3. **Địa hình (`3B` — Hẻm núi đá thật + Wall Darkness):** Mở khóa có kiểm soát `src/sim/` và `src/combat/` để bổ sung ô **núi đá bất khả xâm phạm (`is_rock_wall`)** có lõi tối `wall_darkness` (BFS `0..3`), kèm đầy đủ cơ chế chống softlock (`AStarGrid2D`, 1 vùng liên thông Flood-Fill, `SAVE_VERSION = 2`).
> 4. **Vùng đóng băng 100% (CẤM SỬA):** `data/*` và `assets/audio/*` (`58/58 PASS`).

---

## 1. Hợp Đồng Kỹ Thuật Bất Biến Cho `3B` (Khóa Trước Khi Các Phòng Chạy)

### 1.1. Lõi Mô Phỏng (`dept-2` · `src/sim/*`)
1. **`SimGridMap` (`src/sim/grid_map.gd`):**
   - Bổ sung 2 mảng `PackedByteArray` kích thước `width * height`:
     - `is_rock_wall`: `0` = thường, `1` = núi đá bất khả xâm phạm.
     - `wall_darkness`: `0..3` tính bằng BFS khoảng cách từ ô thường (`0` = không phải núi, `1` = rìa núi, `2` = sâu 2 ô, `3` = lõi sâu `>= 3` ô).
   - Bổ sung API: `is_rock_wall_tile(tile: Vector2i) -> bool`, `set_rock_wall(tile: Vector2i, enabled: bool) -> void` (tăng `grid_obstacle_version` khi thay đổi), `get_wall_darkness(tile: Vector2i) -> int`, `recompute_wall_darkness() -> void`.
2. **`MapGen` (`src/sim/map_gen.gd` — Chống Softlock 100%):**
   - **Bán kính sạch quanh Core co giãn:** `var rock_clear_r: int = mini(18, mini(grid.width, grid.height) / 4)` (với bản đồ `128×128` là `18` ô; bản đồ `64×64` như test `JX-05` là `16` ô).
   - **Thứ tự sinh chuẩn (bắt buộc):**
     1. Phân vùng 6 Biomes.
     2. Sinh cụm dải núi đá tự nhiên (cellular/noise clusters, độ dày `2–6` ô để lên rõ `wall_darkness` `1→2→3`, phủ khoảng **`12%–16%`** diện tích ngoài vùng Core — tuyệt đối KHÔNG vượt `18%` để tránh làm tụt `L_mean` toàn màn hình!).
     3. Khắc sẵn **4 đại lộ hướng chính (`N/E/S/W`) rộng `>= 8` ô** (đủ cho `boss_juggernaut` `72px` + tường thủ) từ Core thẳng ra vùng spawn `[0.25..0.75]` của 4 mép bản đồ.
     4. **Flood-Fill 1 thành phần liên thông duy nhất từ Core:** Quét BFS toàn bộ ô `not is_rock_wall`. Mọi "túi cụt ven biên" hoặc đảo cô lập không nối về Core phải bị **lấp thành `is_rock_wall = 1`** (nếu nhỏ `< 24` ô) hoặc **khắc rãnh rộng `4` ô nối về vùng chính** (nếu lớn). Đảm bảo **100% ô không phải núi đều liên thông về Core**.
     5. Gọi `grid.recompute_wall_darkness()`.
     6. **Rải mỏ tài nguyên & mỏ khởi đầu SAU khi sinh núi:** `_stamp_patch()` bỏ qua ô `is_rock_wall`; nếu 1 mỏ hiếm (`sand` ở `plains_forest`, `sulfur` ở `rocky_hills`, hoặc bất kỳ trong 21 loại) không tìm được ô đất sạch nào, tự động chọn ô gần nhất và dọn núi quanh bán kính 2 ô + gọi lại `recompute_wall_darkness()`.
3. **Luật đặt công trình & 3 Lớp qua núi đá (`src/sim/sim_world.gd`, `belts.gd`, `fluids.gd`, `save_load.gd`):**
   - **`sim_world.gd::_can_place_geometry_and_rules`:** Chặn mọi đặt công trình (cả Lớp 0, 1, 2) lên ô `is_rock_wall` với mã lỗi **`"INVALID_TERRAIN_ROCK"`**.
   - **`sim_world.gd::place_gravel_road`:** Chặn rải đường sỏi lên `is_rock_wall`.
   - **`sim_world.gd::get_tile_snapshot`:** Bổ sung `"is_rock_wall": grid.is_rock_wall_tile(tile)` và `"wall_darkness": grid.get_wall_darkness(tile)`.
   - **Cầu `V6` (`belts.gd:336-355`, `fluids.gd:212-226`):** Khi quét `1..max_span` ô phía trước, nếu gặp ô `is_rock_wall` ở giữa thì **`break` ngay** — CẤM cầu băng chuyền/ống đào hầm xuyên núi!
   - **Dây điện Lớp 2 (`D2a/D2b`, `power_grid.gd`):** Giữ nguyên nối theo khoảng cách — không đặt cột lên núi nhưng **dây cáp trên không ĐƯỢC kéo vượt qua khe đá hẹp** (đúng luật Lớp 2 Trên không).
   - **Tương thích Save cũ (`save_load.gd`):** Nâng `SAVE_VERSION = 2`. Khi nạp file save `save_version < 2`, tự động xóa sạch `is_rock_wall` (để nhà máy cũ không bị chôn vùi trong núi) + `recompute_wall_darkness()`. Save `v2` tái tạo núi xác định từ `seed_val`.

### 1.2. Chiến Đấu & Tìm Đường (`dept-3` · `src/combat/*`)
1. **Luật Tầm Nhìn & Đạn (Low Canyon Ridges — Khóa cứng):** Núi đá là **vách hẻm thấp**: chặn 100% di chuyển bộ & xây dựng Lớp 0/1, nhưng **đạn pháo / tia năng lượng bắn qua được** (tránh bug tháp pháo xả 100% đạn vào đá và khớp đúng Mindustry). Quân bay (`layer == 2`, `PlayerDrone`) bay tự do qua núi.
2. **`FlowField` (`src/combat/flow_field.gd`):**
   - Với mọi ô `is_rock_wall == 1`: gán **`tile_costs[i] = INF_DIST`** và **bỏ qua không đẩy vào heap Dijkstra** (cả 4 hướng chính lẫn 4 hướng chéo đều bị chặn cắt góc bởi điều kiện `tile_costs[...] < WALL_BASE_PENALTY`).
3. **`EnemyManager` (`src/combat/enemies.gd`):**
   - Kiểm tra va chạm ô kế tiếp với **`is_rock_wall`**. Nếu `next_tile` là đá, thử trượt 1 trục (`try_x`, `try_y`) theo `flow_dir` để không bao giờ kẹt cạnh; nếu `flow_dir` rỗng trên ô hợp lệ, dịch về ô láng giềng có `dist_grid < INF_DIST` nhỏ nhất (tuyệt đối không đi thẳng đâm vào đá).
4. **`WaveManager` (`src/combat/waves.gd`):**
   - `_pick_spawn_position()` cho quân bộ lọc ứng viên trên mép `[0.25..0.75]` thỏa **`not world.grid.is_rock_wall_tile(t)`** VÀ **`flow_field.get_distance(t) < FlowField.INF_DIST`** (fallback quét toàn mép nếu cần).
5. **`RobotManager` & `RobotStations` (`src/combat/robots.gd`, `robot_stations.gd`):**
   - Bổ sung **`AStarGrid2D`** (lớp built-in C++ headless của Godot 4.8) trong `RobotManager`, đồng bộ trạng thái `set_point_solid(t, is_rock_wall or solid_building)` CHỈ khi `grid_obstacle_version` thay đổi.
   - Khi quân bộ (`layer == 1`) nhận lệnh `move`, `attack_move`, `rally_default`, `attack_target`, hoặc quay về trạm sạc `R2/R5`: tính danh sách waypoint 1 lần trên `AStarGrid2D` và bám theo từng waypoint (tái tính chỉ khi đích đổi hoặc `grid_obstacle_version` đổi; chi phí `~0.1–0.2 ms`, không chạy mỗi tick).
   - `_can_ground_unit_stand_at()` kiểm thêm `if world.grid.is_rock_wall_tile(t): return false`.
   - `RobotStations`: khi sinh quân ở `R3/R6` hoặc tính điểm tập kết mặc định / `set_rally_point()` ở `R2`, kiểm tra xoắn ốc tìm ô trống gần nhất không phải `is_rock_wall` (không bao giờ sinh quân trong núi đá!).

---

## 2. Chuẩn Mỹ Thuật `v6.0` — Nordic Slate & Copper Clockwork (Chống Clone & Đạt 100% WCAG)

### 2.1. Bảng Màu Thế Giới & Tách Khỏi Mindustry Serpulo (`DESIGN.md v6.0`, `tools/blender_forge/nordic_palette.py`)
- **Nguyên tắc chống trùng Mindustry Serpulo (`AGENTS.md` Luật 1):** Giảm tỷ lệ thép gunmetal đơn điệu; đẩy mạnh **Đá phiến Bắc Âu xanh-lam (`#27303A → #C8D4DC`)** kết hợp **Đồng Đỏ Chải (`#C87654 → #E8A080`)**, **Xanh Patina Đồng Cổ (`#4E8E87 → #83C2BA`)**, và **6 Phom Kiến Trúc Cơ Khí Đồng Hồ Độc Bản** (`C1` Bát giác 4 cổng nhô · `K` Giàn 4 chân hở · `M` Cánh chữ L ống khói lệch · `K6/M8` Bồn trụ đai đồng nắp kính · `D` Thân thắt eo chữ H · `T` Lũy đá ghép mô-đun · `W` Pháo 2 nòng đồng).
- **4 Bậc Sáng Thân Máy (`Sat < 18%`, cách nhau `≥ 36 L`, `0%` Bayer noise):**
  - Bậc 1 (Rãnh/Đế): `#27303A` · Bậc 2 (Thân tối): `#4E5B69` · Bậc 3 (Thân sáng): `#82919E` · Bậc 4 (Mặt trên/Vát sáng): `#C8D4DC` · Rim vát NW `1px`: `#E2ECF2` · Viền màu sâu `1px`: `#1A2129` (CẤM `#000000`).
- **4 Màu Nhấn Chức Năng (`Sat ~30–42%`):**
  - **Đồng Đỏ Chải (`#C87654 / #E8A080`):** Core, Điện, Cáp Trụ–Trụ, Nòng pháo.
  - **Hổ Phách Lò (`#EB9C49 / #FAD987`):** Lửa lò, Nhiệt, Quặng đồng/hổ phách.
  - **Xanh Biển Bắc (`#4A8CAD / #86C3DE`):** Nước, Ống lỏng Lớp 0, Cửa sổ kính.
  - **Tím Khoáng Bắc Cực (`#7E87BA / #B0B8E3`):** Khí đốt, Hóa chất, Lọc tinh.
  - **Xanh Patina Đồng Cổ (`#4E8E87 / #83C2BA`):** Điểm nhấn nhận diện độc bản cho máy bậc cao & mái vòm.
- **6 Biomes Phẳng Êm Sáng Thoáng (`GroundEdge ≤ 20`, `L_mean 115–138`, `0%` Bayer, `0%` khe ô đen):**
  - `plains_forest` (Rêu thông sáng Bắc Âu `#60766D ↔ #7A9188`), `rocky_hills` (Đá phiến sáng `#6D7882 ↔ #828E99`), `desert_salt_flats` (Cát muối sáng `#B9B8AC ↔ #CDCBC0`), `swamp_wetlands` (Đầm rêu xanh-lam `#4B6769 ↔ #5E7D7F`), `volcanic_belt` (Bazan ấm `#524B4D ↔ #665E60` + dung nham tuần hoàn chuẩn `2πk/64`), `polar_tundra` (Tuyết đá xanh `#A4B4BE ↔ #BAC9D2`).
- **Tách rạch ròi Lõi Tối Núi vs Sương Mù FoW (Khắc phục lỗi `1.08:1`):**
  - **FoW `UNEXPLORED`:** **`#0C1015`** (tối sâu tuyệt đối, không dùng Bayer cạnh).
  - **Núi đá `is_rock_wall`:** Rìa (`d=1`) đá phiến chạm vát sáng `#5D6E7C / #99A9B5 / #C8D4DC` → Sâu (`d=2`) `#2C3A47` → Lõi (`d=3`) **`#1E2A34`** (có sọc vỉa đá nhạt `#263440` để không bao giờ nhầm với FoW `#0C1015` và giữ `L_mean >= 115`!).

### 2.2. Chuẩn Giao Diện `UI v6.0` (Nordic Slate & Copper — 100% WCAG 2.1 AA/AAA)
- **Đóng băng hình học & tọa độ nút:** Giữ nguyên 100% vị trí/kích thước `_card` (`MainMenu`), `_right_grid` (`5` nút, `_btn_sys_menu` tại `x≈1251`), `BuildBar` (`96px`), `Minimap`, `HUD` để **`trace_persona_a/b.json` và 221 test không vỡ**.
- **Bảng Token `ui_theme.gd` (đã chứng minh toán học WCAG 2.1):**
  - `COL_BG_BACKDROP = #0C1015` · `COL_BG_SLOT (S0) = #121820` · `COL_BG_PANEL (S1) = Color("#171E26", 0.95)` · `COL_BG_ELEVATED (S2) = #222B34` · `COL_BG_HOVER (S3) = #2D3844`
  - `COL_BORDER = #384757` (Viền đá phiến mặc định) · `COL_BORDER_TECH = #4C5E70`
  - `COL_FOCUS = #C87654` (Viền/Focus Đồng Đỏ — CHỈ dùng cho border/selected/active!)
  - `COL_FOCUS_LIGHT = #E8A88A` (Chữ Đồng Sáng — **`7.11:1` AAA** trên S2!)
  - `COL_TEXT_PRIMARY = #E8EEF2` (`12.26:1` AAA) · `COL_TEXT_SECONDARY = #B8C5CE` (`8.14:1` AAA) · `COL_TEXT_MUTED = #8EA0AD` (`5.32:1` AA)
  - `COL_OK = #4E8E87` / `COL_OK_TEXT = #7CB898` (`6.26:1` AA+)
  - `COL_WARN = #E0A458` · `COL_ERR = #C85E54` / `COL_ERR_TEXT = #EE9287` (`5.8:1` AA)
  - `COL_FLUID = #4A8CAD` / `COL_FLUID_TEXT = #7FB8D6` (`6.65:1` AA+)
  - `COL_POWER = #E8B878`
- **Tái sinh 7 ảnh 9-slice `assets/ui/*.png` (`NINE_SLICE_MARGIN = 6.0`):** Lõi `#171E26`/`#222B34`/`#121820`, viền đá phiến `#384757`, góc L-notch & thẻ chọn dùng Đồng Đỏ `#C87654`/`#E8A88A`.
- **Polish 2 hạng mục UI:** `MainMenu` nền sa bàn pixel tràn 100% (tông Nordic Slate & Copper, giữ nguyên tọa độ `_card` & `world == null`); `HUD` 5 icon pixel `20×20` sắc nét thay chữ chật (`CN / Ống / Map / || / Hệ`), dừng ghi đè `.text` ở `hud.gd:169,990`; `MinimapPanel` vẽ rõ vách núi đá `#3A4B5C` + đồng bộ bảng màu Nordic.

### 2.3. Nâng Cấp Render & Shader (`dept-4a` · `src/render/*`)
1. **`terrain_splat.gdshader`:**
   - **Xóa 100% `bayer2()`** trên bờ nước, bóng đổ và vách đá.
   - **Xóa vách cao độ giả `biome_elevation()`** (`:35-43, 379-435`).
   - Đọc `is_rock_wall` (`bit 1` của `terrain_data_tex.a`) & `wall_darkness` (`bits 2..3`, giá trị `0..3`): vẽ khối đá phiến rìa bo góc sắc nét (`d=1`) với vát sáng NW `1px` + bậc đá `d=2` + lõi `#1E2A34` (`d=3`), đổ bóng mềm xanh-đá `#151D24` xuống ô đất phía Đông-Nam!
2. **`renderer.gd`:**
   - Đóng gói `is_rock_wall` (`bit 1`) và `wall_darkness` (`bits 2..3`) vào kênh `A` của `terrain_data_tex`.
   - **Xóa 100% `bayer`** trong `FOG_SHADER_CODE`, đặt `col_unexplored = #0C1015`.
   - **`PointLight2D.range_layer_max = 0`** (chặn lọt sáng lên UI Layer 10).
   - **Bỏ rải `_terrain_props` lên ô `is_rock_wall`**; đa dạng hóa `3` prop/Biome có lật X ngẫu nhiên.
   - **Cáp điện Lớp 2 (`_draw_power_network`):** Chế độ `DEFAULT` chỉ vẽ cáp đồng chùng (catenary curve, `alpha = 0.36`, `coverage <= 6%`) nối **Trụ ↔ Trụ** (`from_eid` & `to_eid` đều là pole); chỉ hiện nhánh vào từng máy khi bật `POWER_GRID` hoặc đang chọn trụ điện.
   - **Ống Ngầm Lớp 0:** Vẽ mờ `~34%` dưới đất ở `DEFAULT`, gắn **cửa sổ kính tròn viền đồng sáng `100%`** thấy rõ màu chất lỏng; sáng `100%` khi bấm `Tab`.
   - Đồng bộ toàn bộ hằng số màu hardcoded trong `renderer.gd`, `layer_overlay.gd`, `vfx_manager.gd` sang bảng màu Nordic Slate & Copper + thêm khói lò pixel 3 sắc.

---

## 3. Lộ Trình 3 Cổng Kiểm Soát (Chống Lãng Phí Công Sức)

1. **GATE A (`NC-01` → `NC-03` — Sim `3B` + Combat `AStarGrid2D` + Test Suite):** Hoàn thiện lõi núi đá, flood-fill 1 thành phần, `V6` bị chặn, `SAVE_VERSION = 2`, `FlowField INF_DIST`, `RobotManager AStarGrid2D`, cập nhật `_clear_terrain_rect()` + thêm bài test `3B`. **Điều kiện qua cổng:** `self_check.gd` PASS + `tests/run_tests.gd` `>= 230 PASS`, `0 FAIL`, `QA-P01 < 10.0 ms/tick`.
2. **GATE B (`NC-04` → `NC-07` — Lát Cắt Dọc Đồ Họa Nordic `64×64` + UI v6.0 + Shader + Kiểm Định KPI):**
   - `dept-5-art`: `DESIGN.md v6.0`, `nordic_palette.py`, `pixel_shaper_v6.py` (Blender Zero-AA Multi-Pass → 4 bậc sáng, `0%` Bayer, `1px #1A2129`, `1px` vát NW), tái sinh `7` ảnh `assets/ui/*.png` + `5` icon HUD `20×20` + **6 Biomes + nước/dung nham tuần hoàn + 4 mỏ cốt lõi + 20 công trình M1 chủ lực + `player_drone`**.
   - `dept-4a`: `terrain_splat.gdshader` + `renderer.gd` + `layer_overlay.gd` + `vfx_manager.gd`.
   - `dept-4b`: `ui_theme.gd` + `minimap_panel.gd` + `main_menu.gd` + `hud.gd` + `inspector.gd` + `tech_tree_panel.gd` + `input_controller.gd`.
   - `dept-6` + **PM soi trực tiếp PNG `high`**: Chụp live Vulkan `v6_gate_b/` (`1080p`, `720p`, `X-Ray`, `PowerGrid`, `MainMenu`, `Minimap`) → đo tự động **5 KPI §3.E** (`GroundEdge ≤ 22`, `Ratio ≥ 2.5×`, `L_mean 115–138`, `Bright ≥ 8%`, `Neutral ≥ 35%`, `HighSat ≤ 5%`, `Wire ≤ 6%`), **3 Test Chống Clone** (Silhouette + Blur 8px vs Mindustry), và chạy `trace_persona_a/b.json` (`0 dead-clicks`). **CHỈ MỞ GATE C KHI GATE B ĐẠT 100%!**
3. **GATE C (`NC-08` → `NC-11` — Nhân Rộng 100% Tài Sản & Nghiệm Thu Cuối):**
   - `dept-5-art`: Chạy `pixel_shaper_v6.py` cho `61` công trình còn lại (đủ `81/81` + `81/81` icons), `17/17` đơn vị, `19/19` mỏ, `18` props (`3`/Biome), `54/54` tài nguyên (`64px` + `28px`), cập nhật `MANIFEST.json` v3.0.0 (`assets/ <= 45.0 MB`).
   - `dept-6`: Chạy đủ 9 cổng kiểm thử (`--import`, `validate_visuals.py --scope all --check-kpi-v6`, `build_audio.py --verify-only`, `validate_data.ps1 -RunMutationCheck`, `self_check.gd`, `run_tests.gd >= 230`, `--check-only`, Vulkan `v6_final/` 6 Biomes + Combat + X-Ray + 720p, Replay A/B) → viết `qa-reports/v6-nordic-canyon-report.md`.
   - PM: Cập nhật `README.md`, `.agents/PROJECT_MEMORY.md`, `tasks/v6-nordic-canyon-tasks.md`, commit từng cổng sạch sẽ & push `origin/feat/v6-nordic-canyon`.
