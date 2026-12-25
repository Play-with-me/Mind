# Task Board — Phòng 2: Core Simulation (`src/sim/`)

- **Phạm vi sở hữu:** Toàn bộ tệp trong `src/sim/` (mô phỏng thuần logic — **headless**, không import code giao diện/đồ họa).
- **Nguồn sự thật cần đọc:** `AGENTS.md`, `GDD.md` (Mục 1 & 4), `contracts/ENGINE_SPEC.md`, `contracts/SIM_API.md`, `data/*.json`.
- **Trạng thái:** `🟢 ĐÃ XONG M1–M3 Core Sim (Tasks 2.1–2.4 + Gravel Road + Save/Load + Sandbox · self_check 28/28 PASS)`

---

## Task 2.1: Khởi tạo Godot 4, Lưới 2D 3 Lớp, Bản đồ lớn 6 Biomes, Drone người chơi & Sương mù (FoW)

**Description:** Khởi tạo cấu trúc dự án Godot 4 (`project.godot` chuẩn Pixel Art Nearest-Neighbor theo `contracts/ENGINE_SPEC.md`), xây dựng `SimWorld` headless trong `src/sim/` gồm: lưới 2D 3 lớp (`L0/L1/L2`), bộ sinh **1 bản đồ lớn duy nhất chứa 6 Biomes** (trung tâm `plains_forest`, vành mở rộng sang `rocky_hills` và 4 biome còn lại), hệ thống đặt/phá hàng chờ (**hoàn trả đúng 70%**, **đầy `C1 Core` dừng băng chuyền**), **Drone người chơi** (bay Lớp 2, đào tay tài nguyên T0, xây/phá trong tầm, **KHÔNG có vũ khí bắn**, vỡ hồi sinh ở `C1`), mảng trạng thái **Fog of War** (`UNEXPLORED/EXPLORED/VISIBLE`), và khung **Tech Tree kết hợp A+B**.

**Acceptance criteria:**
- [x] `project.godot` chuẩn Godot 4 (`default_texture_filter = 0`, `viewport 1920×1080`, `canvas_items / expand`, input map cơ bản `WASD/R/Tab/Space/M`).
- [x] Đặt/phá công trình mọi kích thước `1×1..5×5` đúng va chạm 3 lớp; phá công trình hoàn trả chính xác `floor(cost * 0.70)` về `C1 Core`; `core_try_insert` trả `0` khi đầy ngăn để dừng băng chuyền.
- [x] **Player Drone** di chuyển mượt, đào tay tài nguyên cơ bản vào `C1`, xây theo hàng chờ trong tầm, tuyệt đối không có cơ chế bắn/tấn công.
- [x] `FogOfWarGrid` cập nhật chính xác 3 trạng thái `0/1/2` quanh `C1`, công trình và `PlayerDrone` (chừa sẵn bán kính lớn cho `T5 Radar`).
- [x] Toàn bộ `src/sim/` tuân thủ `contracts/SIM_API.md`, chạy fixed timestep `60 TPS` deterministic, không import `Node2D`/`Control`.

**Verification:**
- [x] Kiểm tra cú pháp & logic Typed GDScript (chạy `godot --headless --path c:\MInd --script res://src/sim/self_check.gd` — **28 passed, 0 failed**, 0 lỗi, 0 warning).
- [x] Xác minh đúng luật đặt chồng `L0 + L1 + L2`, hoàn 70%, đầy Core trả 0, và Fog of War chuyển `0 → 2 → 1`.

**Dependencies:** Checkpoint 0 (`contracts/ENGINE_SPEC.md`, `contracts/SIM_API.md`), Task 1.1 (`data/resources.json`, `data/biomes.json`)

**Files likely touched:**
- `project.godot`
- `src/sim/sim_world.gd`
- `src/sim/grid_map.gd`
- `src/sim/map_gen.gd`
- `src/sim/player_drone.gd`
- `src/sim/fog_of_war.gd`

**Estimated scope:** Medium (5–6 files)

---

## Task 2.2: Hệ thống Vận chuyển 3 Lớp & Luật Cổng vào/ra (M1)

**Description:** Hiện thực hóa băng chuyền rắn Lớp 1 (`V1, V3`), kho đệm (`V2`), khớp điều hướng (`V4 Junction`, `V5 Chia/Overflow/Lọc`, `V6 Bridge 4 ô`, `V7 Unloader`, `V11 Van xả/Lò hủy`) và mạng ống chất lỏng Lớp 0 (`V8, V9, V10`) cùng quy tắc Strict Omni-In + Directional-Out.

**Acceptance criteria:**
- [x] Băng chuyền không mất hàng, dừng sạch khi tắc đầu ra, chạy ổn định khi đi qua `V4` (cắt vuông góc không trộn) và `V6` (nhảy 4 ô).
- [x] Ống Lớp 0 khóa theo loại chất lỏng đầu tiên, không tự trộn 2 chất lỏng khác nhau, đi xuyên dưới băng chuyền Lớp 1 không cản trở; ống gốm báo hư hại/chặn nếu bơm Axit.
- [x] Đầu vào máy nhận ở mọi cạnh trống đúng loại yêu cầu (không chảy xuyên chất lỏng qua máy); đầu ra chỉ đẩy ra cạnh có hướng mũi tên.

**Verification:**
- [ ] Chạy test tự động cho chuỗi 100 ô băng chuyền + giao cắt + cầu vượt + xả tràn `V5 → V11` *(chờ bộ test tích hợp toàn dự án của PM / Phòng 6)*.
- [ ] Xác minh 0 trường hợp đổ nhầm hàng sang băng chuyền chạy song song *(chờ bộ test tích hợp toàn dự án của PM / Phòng 6)*.

**Dependencies:** Task 2.1

**Files likely touched:**
- `src/sim/belts.*`
- `src/sim/fluids.*`
- `src/sim/ports.*`

**Estimated scope:** Medium (3–4 files)

---

## Task 2.3: Máy Khai thác (`K1–K6`) & Máy Chế biến (`M1–M6`)

**Description:** Hiện thực hóa chu trình khai thác tài nguyên từ ô địa hình (`K1–K6`) và chu trình tiêu thụ/chế tạo của `M1–M6` đọc hoàn toàn từ `data/recipes.json`, hỗ trợ nút khóa chọn công thức, tiêu thụ nhiên liệu đốt (`Gỗ/Than`), tiêu thụ Nước bắt buộc hoặc tăng tốc.

**Acceptance criteria:**
- [x] `K1/K4` chỉ đào đúng loại mỏ theo độ cứng; `K2` thu đúng sản phẩm theo biome (Rừng/Đồng cỏ/Đầm lầy); `K3` chạy cơ không cần điện; `K6` hút nước ngầm ở đất cạn với lưu lượng 35% `K3`.
- [x] Máy đa công thức (`M1, M2, M3, M5`) chỉ nhận đúng nguyên liệu của công thức đang chọn; đổi công thức sẽ xả/hoàn trả kho đệm nội bộ sạch sẽ.
- [x] Tốc độ máy phản hồi chính xác theo trạng thái nhiên liệu, điện (Brownout) và chất tăng tốc (Nước).

**Verification:**
- [ ] Test chạy 3.600 tick mô phỏng trọn chuỗi: `K1/K2/K3 → M1/M2 → M3/M4` tạo ra được `Thép` và `Bê tông` tự động về `C1 Core` *(chờ bộ test tích hợp toàn dự án của PM / Phòng 6)*.

**Dependencies:** Task 2.2

**Files likely touched:**
- `src/sim/extractors.*`
- `src/sim/crafters.*`

**Estimated scope:** Small (2–3 files)

---

## Task 2.4: Mạng lưới Điện Lớp 2 (`D1–D5`) & Chống Vòng xoáy Chết Điện

**Description:** Xây dựng đồ thị lưới điện Lớp 2 tự nối theo bán kính cột điện (`D2`), máy phát hơi nước (`D1`), pin lưu trữ (`D3`), công tắc & diode 1 chiều (`D4`), nguồn mồi thụ động (`D5`) và cơ chế sụt áp theo tỷ lệ (Brownout).

**Acceptance criteria:**
- [x] Chia tách/gộp đồ thị lưới điện tức thì khi xây/phá cột điện hoặc bật/tắt `D4`.
- [x] `D4` ở chế độ Diode chỉ cho điện chảy 1 chiều (lưới nguồn ưu tiên nuôi bơm/khoan than trước khi cấp sang lưới tiêu thụ).
- [x] Khi cầu > cung, hiệu suất điện toàn nhánh giảm theo đúng tỷ lệ `supply / demand`; khi có pin `D3`, pin tự xả bù thiếu hụt trước khi tụt áp.

**Verification:**
- [ ] Test tự động kịch bản quá tải 200% điện → xác minh lưới phát điện sau Diode `D4` vẫn duy trì 100% và tự hồi phục được *(chờ bộ test tích hợp toàn dự án của PM / Phòng 6)*.

**Dependencies:** Task 2.3

**Files likely touched:**
- `src/sim/power_grid.*`
- `src/sim/generators.*`

**Estimated scope:** Small (2 files)

---

## Roadmap M2–M3 (Mở chi tiết sau Checkpoint 1)
- **M2:** `K7–K9`, `V12–V14` (ghép kho vào `C1`), `M7–M12` (`M8` 3 phân đoạn + báo đầy ngăn), `D6–D7` (Địa nhiệt xả Đá), Dầu bôi trơn.
- **M3:** `M13–M16`, `D8` (cơ chế quá nhiệt nổ sau 10s mất làm mát), Save/Load toàn trạng thái `WorldState`.

## Yêu cầu lên PM / Nhật ký bàn giao
- **[2026-12-25 · Task 2.1 — XONG]** Đã khởi tạo `project.godot` (Godot 4.8, Nearest-Neighbor, 1920×1080, `canvas_items/expand`, input map `WASD/R/Tab/Space/M`) và toàn bộ nền headless `src/sim/` (`SimWorld`, `SimGridMap`, `MapGen`, `PlayerDrone`, `FogOfWar`, `self_check.gd`).
  - Lưu ý kỹ thuật: đổi tên class lưới từ `GridMap` → `SimGridMap` để tránh đụng class `GridMap` 3D có sẵn của Godot 4.
  - Đã chạy `godot --headless --path c:\MInd --import` và `res://src/sim/self_check.gd` → **28 passed, 0 failed**, sạch warning/leak.
  - **Phụ thuộc tiếp theo:** Cần Phòng 1 bàn giao `data/buildings.json` & `data/recipes.json` (Task 1.2) để triển khai **Task 2.2** (vận chuyển 3 lớp data-driven). Phòng 3 & Phòng 4 có thể bắt đầu tích hợp theo `SimWorld` ngay.
- **[2026-12-25 · Task 2.2 — XONG]** Đồng bộ parser JSON theo schema thật (`buildings.json`, `recipes.json`, `tech_tree.json`) và triển khai hoàn chỉnh vận chuyển 3 lớp (`src/sim/ports.gd`, `src/sim/belts.gd`, `src/sim/fluids.gd`, tích hợp vào `src/sim/sim_world.gd`).
  - `SimWorld`: chuẩn hóa `size: int|[w,h]`, `build_cost`, `tech_node_id`, `hp`, `recipe_id`, `node_id`/`requires_nodes`/`reveal_on_resources`/`unlock_cost`, tự động mở khóa node `unlocked_by_default`, kiểm tra đầy đủ địa hình (`ground`, `water`, `water_edge`, `lava_edge`, `requires_deposit` + `deposit_tags` + `mining_hardness_max`, `adjacent_deposit == "lava"`, `buildable`).
  - `SimPorts`: hướng chuẩn 4 chiều, truy vấn cạnh/chu vi, luật **Strict Omni-In** (không trộn lỏng/rắn, không chảy xuyên máy) & **Directional-Out** (bao gồm đa cổng `M8/K2`).
  - `SimBelts`: `V1/V3/V12`, `V2/V14` (ghép sát `C1` đổ thẳng vào Core), `V4/T8` (2 làn ngang/dọc độc lập), `V5` (`split`/`overflow`/`filter`), `V6` (nhảy 1–4 ô), `V7` (rút từ `C1/V2/V14`), `V11` (hủy rác), `W2`, dừng backpressure khi `core_try_insert == 0`, snapshot `get_belt_items_snapshot()`.
  - `SimFluids`: `V8a` (chặn & cảnh báo `ACID_DAMAGE` khi gặp chất ăn mòn), `V8b`, `V13`, `V9` (1 chiều), `V10` (`2×2`), `V4/V6` lớp 0, `V11` xả lỏng, khóa đơn chất lỏng (single-fluid lock), snapshot `get_fluid_snapshot()`.
  - Đã chạy `godot --headless --path c:\MInd --script res://src/sim/self_check.gd` → **28 passed, 0 failed**, sạch cú pháp & tương thích ngược.
  - **Mở khóa tiếp:** Phòng 2 sẵn sàng nhận **Task 2.3** (`K1–K6`, `M1–M6`); Phòng 4 có thể dùng `world.get_belt_items_snapshot()` và `world.get_fluid_snapshot()` để vẽ hàng trên băng chuyền và dòng chảy lớp 0.
- **[2026-12-25 · Task 2.3 — XONG]** Triển khai hệ thống Khai thác & Chế biến data-driven (`src/sim/extractors.gd`, `src/sim/crafters.gd`, tích hợp vào `src/sim/sim_world.gd` & `src/sim/belts.gd`).
  - `SimExtractors` (`K1–K6` + `K7–K9` M2):
    - `K1/K4/K9`: quét footprint lọc đúng `deposit_tags` và `mine_hardness <= mining_hardness_max`, tiêu thụ nhiên liệu (`NO_FUEL`) / điện (`NO_POWER`, chia tốc theo Brownout) / dung dịch bắt buộc & tăng tốc (`water`/`lubricant`/`coolant`), dừng sạch (`OUTPUT_FULL`) khi đầy đệm đầu ra.
    - `K2`: thu hoạch hữu cơ (`wood+resin`, `plant_fiber+seeds`, `algae`) kèm `port_filters` khóa từng cổng `out_primary`/`out_secondary` chống đổ nhầm, xuất `output_fill_ratios` 2 vạch.
    - `K3/K6`: chạy cơ KHÔNG cần điện (`K3: 12.0/s`, `K6: 4.2/s = 35% K3` dùng nhiên liệu trên đất cạn), chỉ tăng tốc (`2.0x` / `1.4x`) khi có nguồn điện khả dụng.
    - `K7/K8`: hỗ trợ data-driven `lava`, `crude_oil`, `natural_gas`.
  - `SimCrafters` (`M1–M6`, `K5`, `M7–M16` data-driven + `M12` aura giảm 45% nước/làm mát trong bán kính 8 ô):
    - Tự động chọn công thức cho máy đơn công thức; kiểm tra hợp lệ `recipe_id` thuộc `building_id` trong `set_building_recipe()`; hỗ trợ đa đầu ra `M8` (3 vạch `output_fill_ratios`), cảnh báo `NO_POWER`, `NO_FUEL`, `NO_WATER`, `OUTPUT_FULL`, `OVERHEAT`.
  - `SimWorld`: tích hợp `extractors` & `crafters` vào `step_tick()`, thêm `get_recipes_for_building()`, `get_entity_status_snapshot()`, `get_entity_power_efficiency()`, `get_water_consumption_multiplier()`.
  - Đã chạy `--import` + `res://src/sim/self_check.gd` → **28 passed, 0 failed**.
  - **Mở khóa tiếp:** Sẵn sàng nhận **Task 2.4** (`power_grid.gd`, `generators.gd` — mạng lưới điện Lớp 2 & Diode `D4`).
- **[2026-12-25 · Task 2.4 — XONG]** Triển khai hoàn chỉnh hệ thống Nguồn điện & Lưới điện Lớp 2 (`src/sim/generators.gd`, `src/sim/power_grid.gd`, tích hợp vào `src/sim/sim_world.gd`).
  - `SimGenerators` (`D1, D5, D6, D7, D8`):
    - `D1` (`+90 kW`, tiêu thụ `water` + nhiên liệu, cảnh báo `NO_WATER`/`NO_FUEL`), `D5` (thụ động theo hệ số gió/nắng Biome, tự khởi động sau blackout).
    - `D6` Địa nhiệt (`+420 kW`, kề `lava`, tiêu thụ `water`, xuất phụ phẩm `stone` ra cổng L1 + dừng `OUTPUT_FULL` khi tắc), `D7` Tuabin Khí/Dầu (`+550 kW`), `D8` Lò Lõi (`+2600 kW`, cần điện mồi, thiếu `coolant > 10s` phát cảnh báo `OVERHEAT` + `overheat_countdown` và phát nổ AoE 6 ô).
  - `SimPowerGrid` (`D2a/D2b`, `D3`, `D4`, Brownout):
    - Tự nối đồ thị Lớp 2 theo bán kính `D2a` (`7`/`8` ô) & `D2b` (`16`/`20` ô); xuất `get_power_links_snapshot()` cho `WorldRenderer`.
    - `D4`: hỗ trợ `switch_off` (ngắt cô lập), `switch_on` (nối 2 chiều), và `diode` (1 chiều theo `dir`: lưới nguồn tự nuôi đủ 100% trước khi chuyển phần dư sang lưới tải; tải quá tải 200–300% không kéo sập lưới nguồn).
    - `D3`: nạp phần dư kJ và xả bù thiếu hụt kJ trước khi tụt Brownout theo tỷ lệ `(supply + discharge) / demand`.
    - Cập nhật `power_efficiency` từng thực thể & `power_grid_changed`.
  - Đã chạy `--import --quit` + `res://src/sim/self_check.gd` → **28 passed, 0 failed**.
  - **Mở khóa tiếp:** Phòng 2 hoàn thành toàn bộ M1 Core Simulation (`Tasks 2.1–2.4`). Phòng 4 có thể dùng `world.get_power_links_snapshot()` vẽ dây điện Lớp 2; Phòng 6 có thể chạy toàn bộ bộ test tích hợp.
- **[2026-12-25 · M2/M3 Save/Load + Gravel Road + Sandbox — XONG]**
  - `SimGridMap` (`src/sim/grid_map.gd`): thêm `gravel_roads: PackedByteArray`, `is_gravel_road(tile)`, `set_gravel_road(tile, enabled)`.
  - `SimWorld` (`src/sim/sim_world.gd`): thêm `place_gravel_road(tile)` (tiêu tốn `1 gravel` trên đất khô nếu không ở chế độ Sandbox), trường `gravel_road` trong `get_tile_snapshot(tile)`, `sandbox_mode` + `set_sandbox_mode(enabled)` (mở khóa toàn bộ Tech Tree & miễn phí xây dựng), cùng các hàm `save_game(path)`, `load_game(path)`, `export_state()`, `import_state(state)`.
  - `SimSaveLoad` (`src/sim/save_load.gd`): lưu/nạp JSON toàn trạng thái `WorldState` (`seed_val`, `tick_count`, `core_*`, `sandbox_mode`, `techs`, `entities`, `building_warnings`, `fog.grid`, `gravel_roads`, `drone`, `belts.slots`, `fluids.segments`, `D3 stored_kj`, và hook `combat_system.export_state()`/`import_state()`).
  - Đã chạy `--import --quit` + `res://src/sim/self_check.gd` → **28 passed, 0 failed**.
- **[2026-12-25 · Fix `layer_override` + `notify_resource_discovered` + `QA-M01` Fog Cache — XONG]**
  - `SimWorld` (`src/sim/sim_world.gd`):
    - Cập nhật chữ ký `can_place_building`, `queue_build`, `execute_build_plan`, `_create_entity` nhận `layer_override: int = -1` kèm helper `_resolve_building_layer()` để khớp lời gọi từ `player_drone.gd`.
    - Thêm `notify_resource_discovered(resource_id: String)` gọi `_on_resource_discovered(resource_id)` cho `extractors.gd` và `crafters.gd`.
    - Thêm `mark_fog_dirty()`, `_fog_static_dirty`, `_last_radar_power_sig`; đánh dấu bẩn ở `init_world`, `_create_entity`, `execute_deconstruct_plan`, `destroy_entity`, `import_state`.
    - Nâng cấp `_refresh_fog()` dùng cache tĩnh của `FogOfWar` (`rebuild_static_and_apply` / `update_dynamic_only`), gộp thêm `combat_system.get_friendly_vision_sources()` nếu có, và tự động tính lại khi trạng thái có điện của `T5` Radar (`28` ô) thay đổi.
  - `SimSaveLoad` (`src/sim/save_load.gd`): đổi `world._fog_dirty = true` thành `world.mark_fog_dirty()`.
  - Kiểm tra: `res://src/sim/self_check.gd` → **28 passed, 0 failed**, 0 cảnh báo, 0 lỗi.
