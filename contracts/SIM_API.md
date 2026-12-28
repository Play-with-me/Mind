# SIM_API.md — Giao ước Interface Liên Phòng (`src/sim` ↔ `src/combat` ↔ `src/render`/`src/ui`)

> **Trạng thái:** v2.0 (`v6.0 3B` — Canyon Rock Walls `is_rock_wall` + `wall_darkness`, `SAVE_VERSION = 2`, `AStarGrid2D`) · **Chủ sở hữu:** PM (`contracts/`)
> Mọi phòng chỉ gọi đúng các kiểu dữ liệu, hàm lệnh và tín hiệu dưới đây. Khi cần bổ sung API, ghi đề xuất lên PM cập nhật tệp này trước khi sửa chéo thư mục.

---

## 1. Quy ước Chung & Tọa độ
- **Tọa độ ô (Tile):** `Vector2i(x, y)` với `0 <= x < map_width`, `0 <= y < map_height`.
- **Tọa độ thế giới (World px):** `Vector2(x * 32.0, y * 32.0)`.
- **Hướng xoay (`Direction` enum):** `0 = EAST (+X)`, `1 = SOUTH (+Y)`, `2 = WEST (-X)`, `3 = NORTH (-Y)`.
- **3 Lớp bản đồ (`Layer` enum):** `LAYER_FLUID = 0` (Ống ngầm), `LAYER_GROUND = 1` (Băng chuyền, Máy, Tường, Tháp), `LAYER_AIR = 2` (Dây điện, Drone, Quân bay).
- **Trạng thái Sương mù (`FogState` enum):** `UNEXPLORED = 0` (đen đặc), `EXPLORED = 1` (đã qua — thấy địa hình tối mờ, không thấy địch di chuyển), `VISIBLE = 2` (trong tầm nhìn sống của Drone / Công trình / `T5 Radar`).

## 2. Quy ước Mã Công trình (74 mã GDD → 81 biến thể thực tế)
Toàn bộ `data/buildings.json`, `assets/MANIFEST.json` và mã nguồn dùng `building_id` (định danh duy nhất) kèm trường `gdd_code`:
- Các mã đơn giữ nguyên (`C1`, `K1`..`K9`, `M1`..`M16`, `W1`..`W9`, `R1`..`R6`...).
- **7 mã biến thể đôi bắt buộc tách rõ `building_id`:**
  - `V8` → `V8a` (Ống gốm — chịu Nước, hỏng vì Axit) · `V8b` (Ống thủy tinh — chịu Axit/Dầu)
  - `T1` → `T1a` (Tường Gỗ — dễ cháy) · `T1b` (Tường Đá — không cháy)
  - `T4` → `T4a` (T1 Bẫy nhựa làm chậm — `Sắt + Nhựa cây`) · `T4b` (T2 Mìn nổ — `Sắt + Thuốc súng`)
  - `D2` → `D2a` (Cột điện `1×1`) · `D2b` (Tháp truyền xa `2×2`)
  - `T6` → `T6a` (`1×1`) · `T6b` (`2×2`)
  - `T7` → `T7a` (`1×1`) · `T7b` (`2×2`)
  - `T10` → `T10a` (`1×1`) · `T10b` (`2×2`)

---

## 3. Core Interface của Phòng 2 (`SimWorld` trong `src/sim/sim_world.gd`)
*(Lưu ý Godot 4: lớp lưới nội bộ đặt tên là `SimGridMap` trong `src/sim/grid_map.gd` để tránh trùng lớp built-in 3D `GridMap` của Godot 4. Khóa schema JSON từ `data/` của Phòng 1: `buildings.json` dùng `building_id`, `size: int`, `build_cost: [{resource_id, amount}]`, `placement: {terrain, requires_deposit, ...}`, `tech_node_id`; `tech_tree.json` dùng `node_id`, `unlocked_by_default`, `requires_nodes`, `reveal_on_resources`, `unlock_cost: [{resource_id, amount}]`, `unlocks_buildings`.)*

### 3.1. Vòng đời & Bước mô phỏng
- `load_data(data_dir: String) -> Error`: Nạp toàn bộ `data/*.json`.
- `init_world(seed_val: int, map_size: Vector2i) -> void`: Sinh 1 bản đồ lớn duy nhất chứa 6 Biomes (trung tâm `plains_forest`, vành mở rộng `rocky_hills` → `desert_salt_flats`/`swamp_wetlands` → `volcanic_belt`/`polar_tundra`), đặt `C1 Core` (kho khởi đầu T0 tối thiểu) và sinh `PlayerDrone`.
- `step_tick() -> void`: Chạy đúng 1 tick cố định (`1/60s`): cập nhật Drone người chơi → Khai thác → Vận chuyển 3 lớp → Máy chế biến → Lưới điện → Tầm nhìn Fog of War → gọi hook `combat_system.step_tick(self)`.

### 3.2. Lệnh Tương tác từ UI/Input (`src/ui/` gọi vào `SimWorld`)
- `can_place_building(building_id: String, origin: Vector2i, dir: int, layer_override: int = -1) -> Dictionary`: Trả `{ ok: bool, reason: String, blocked_tiles: Array[Vector2i] }`. Kiểm tra: đã mở khóa Tech Tree, đủ tài nguyên Core, hợp lệ theo Lớp (`L0` đặt chồng dưới `L1`), đúng địa hình mỏ/nước, và chặn toàn bộ `L0/L1/L2` trên ô núi đá `is_rock_wall` với `reason == "INVALID_TERRAIN_ROCK"`.
- `place_gravel_road(tile: Vector2i) -> bool`: Rải đường sỏi (+25% tốc độ Robot bộ); trả `false` nếu ô là nước, dung nham hoặc `is_rock_wall`.
- `execute_build_plan(building_id: String, origin: Vector2i, dir: int, layer_override: int = -1) -> int`: Giữ nguyên cho đặt tức thì qua API/test (kiểm tra `can_place_building`, trừ `build_cost` và đặt ngay).
- `queue_build(building_id: String, origin: Vector2i, dir: int, layer_override: int = -1) -> int`: Đưa vào **Hàng chờ xây dựng đa tick** của `PlayerDrone` (chạy được cả khi Tactical Pause). Kiểm tra hợp lệ + va chạm blueprint chờ khác trên cùng `(tile, layer)`, giữ chỗ & trừ trước `build_cost` (`prepaid_cost`, trừ khi `sandbox_mode`). `PlayerDrone` chỉ tăng `progress` khi nằm trong `BUILD_RANGE_TILES` (tạm dừng nếu ra khỏi tầm, hoàn tất gọi commit nội bộ không trừ tiền lần 2). Trả `plan_id > 0` (hoặc `-1`).
- `queue_deconstruct(tile: Vector2i, layer: int) -> bool`: Nếu có blueprint `build` đang chờ tại `(tile, layer)` thì hủy ngay qua `cancel_build_plan` (hoàn 100%); ngược lại khử trùng lặp plan phá tại `(tile, layer)` và phá đa tick (chỉ tăng `progress` trong `BUILD_RANGE_TILES`), khi phá xong **hoàn trả đúng `70%` tài nguyên** về `C1 Core` (làm tròn xuống `floor`), hoặc hủy sạch với 0 hoàn trả nếu công trình đã vỡ trước khi xong.
- `cancel_build_plan(plan_id: int) -> bool`: Hủy một blueprint `build` hoặc `deconstruct` đang chờ; nếu là `build`, hoàn trả **100%** `prepaid_cost` về `C1 Core` (bỏ qua trần kho để không thất thoát vật liệu đã tạm ứng).
- `update_queued_build_dir(plan_id: int, new_dir: int) -> bool`: Cập nhật hướng xoay (`0..3`) cho blueprint băng chuyền/ống đang chờ trước khi hoàn thành (hỗ trợ auto-cornering khi kéo đường).
- `get_build_queue_snapshot() -> Array[Dictionary]`: Trả danh sách `[{ plan_id, action, building_id, origin, tile, size, dir, layer, progress, total_time_s }]` để Renderer vẽ ghost blueprint và thanh tiến độ.
- `transfer_core_to_entity(entity_id: int, resource_id: String, amount: int) -> int`: Yêu cầu `PlayerDrone.alive` và tâm công trình nằm trong `BUILD_RANGE_TILES`; kiểm tra nhận hàng rắn hợp lệ (`SimPorts.can_accept_item(..., false)`) và nạp tối đa `amount` từ `C1 Core` vào `input_buffer` (hoặc `storage`) công trình. Trả số lượng thực chuyển.
- `transfer_entity_to_core(entity_id: int, resource_id: String, amount: int) -> int`: Yêu cầu `PlayerDrone.alive` và trong `BUILD_RANGE_TILES`; rút hàng rắn từ `output_buffer` / `storage` công trình đưa về `C1 Core` qua `core_try_insert`. Trả số lượng thực chuyển.
- `set_building_recipe(entity_id: int, recipe_id: String) -> bool`: Khóa chọn công thức cho máy đa công thức (`M1, M2, M3, M5, M9`), xả kho đệm cũ an toàn.
- `set_building_mode(entity_id: int, mode: String, filter_resource_id: String = "") -> bool`: Đổi chế độ cho `V5` (`split`/`overflow`/`filter`), `V7` (`resource_id`), `D4` (`switch_on`/`switch_off`/`diode`).
- `set_player_drone_input(move_dir: Vector2, mine_tile: Vector2i, aim_world_pos: Vector2 = Vector2.INF, combat_fire: bool = false, auto_combat: bool = true) -> void`: Điều khiển `PlayerDrone` thực hiện đầy đủ **3 hành động kiểu Mindustry**:
  1. **Đào tay (Hand-mining):** Đào các mỏ tài nguyên T0 vô hạn (`mine_tile`, tia `#FFE047`) đưa thẳng về `C1 Core`.
  2. **Xây dựng & Phá công trình (Multi-tick Build/Deconstruct):** Tiêu hóa `build_queue` theo `build_time_s` trong `BUILD_RANGE_TILES` (tia `#38BDF8` / `#FF6B6B`).
  3. **Hỗ trợ chiến đấu (Combat Assist):** `CAN_ATTACK = true` (thông số trong `data/robots.json` mục `player_drone`: `damage: 12.0`, `armor_pierce: 1.0`, `range_tiles: 7.5`, `fire_rate_per_s: 3.5`, `target_layers: [1, 2]`, `projectile_speed_px_s: 640.0`). Khi `auto_combat = true` tự khóa địch `FogState.VISIBLE` gần nhất trong tầm; khi `combat_fire = true` bắn đạn xung về `aim_world_pos` (khóa địch `VISIBLE` gần tâm ngắm hoặc bắn theo tia ngắm). Có thể vừa đào/xây vừa hỗ trợ bắn.
- `unlock_tech_node(node_id: String) -> bool`: Tiêu tài nguyên trong `C1 Core` để mở khóa nhánh đã được hé lộ (Luật Tech Tree kết hợp A+B).

### 3.3. Luật Kho `C1 Core` & Truy vấn Trạng thái (Read-Only cho Phòng 3 & 4)
- **Luật đầy Core:** `core_try_insert(resource_id: String, amount: int) -> int`: Trả số lượng thực nhận. Nếu ngăn chứa của `resource_id` đạt `core_capacity`, trả `0` → **băng chuyền đổ vào Core PHẢI DỪNG (backpressure)**, không hủy tự động.
- `get_core_inventory() -> Dictionary` & `get_core_capacity() -> int` (tự cộng thêm khi ghép `V14` sát vách `C1`).
- `get_tile_snapshot(tile: Vector2i) -> Dictionary`: Trả biome, mỏ tài nguyên, `fog_state`, `gravel_road`, `is_rock_wall` (`bool`), `wall_darkness` (`0..3`), và tham chiếu thực thể ở `L0`, `L1`, `L2`.
- **`SimGridMap` Canyon Rock API (`src/sim/grid_map.gd`):**
  - `is_rock_wall_tile(tile: Vector2i) -> bool`: `true` nếu ô là núi đá bất khả xâm phạm (chặn L0/L1/L2 & di chuyển bộ, **không** chặn đạn/quân bay).
  - `set_rock_wall(tile: Vector2i, enabled: bool) -> void`: Cập nhật `is_rock_wall` và tự động tăng `grid_obstacle_version` khi thay đổi.
  - `get_wall_darkness(tile: Vector2i) -> int`: Độ sâu núi `0..3` (`0` = thường, `1` = rìa núi, `2` = sâu 2 ô, `3` = lõi sâu `>= 3` ô).
  - `recompute_wall_darkness() -> void`: BFS 4 hướng tính lại toàn bộ `wall_darkness`.
- **Save/Load `SimSaveLoad` (`src/sim/save_load.gd`):** `SAVE_VERSION = 2` (lưu `is_rock_wall_b64`, tương thích ngược save `save_version < 2` bằng cách xóa sạch `is_rock_wall` + `recompute_wall_darkness()`).
- `get_fog_grid() -> PackedByteArray`: Mảng `map_width * map_height` chứa `FogState (0/1/2)` để Phòng 4 vẽ Fog of War tốc độ cao.
- `get_power_summary() -> Dictionary`: `{ supply_kw, demand_kw, efficiency, stored_kj, max_kj, is_brownout }`.
- `get_building_warnings(entity_id: int) -> Array[String]`: Trả danh sách cờ (`NO_POWER`, `NO_WATER`, `NO_FUEL`, `OUTPUT_FULL`, `OVERHEAT`, `ACID_DAMAGE`).

---

## 4. Interface Chiến đấu & RTS Robot của Phòng 3 (`CombatSystem` trong `src/combat/combat_system.gd`)
- `step_tick(world: SimWorld) -> void`: Cập nhật sóng địch, Flow-field (chỉ tính lại khi `grid_obstacle_version` đổi), địch tiến công (bắn hạ công trình/mỏ cản đường hoặc trong tầm bắn), tháp pháo, đạn, hỗ trợ bắn của `PlayerDrone` (`step_player_drone_combat`), và Robot phe mình.
- `step_player_drone_combat(world: SimWorld, dt: float) -> void`: Xử lý cooldown & bắn đạn xung từ `PlayerDrone` nhắm vào địch Lớp `1, 2` trong tầm (`range_tiles: 7.5`); `auto_combat` chỉ tự ngắm địch ở ô `FogState.VISIBLE`; bắn thủ công (`combat_fire`) ưu tiên khóa địch `VISIBLE` gần `aim_world_pos` hoặc bắn dọc tia ngắm với va chạm đoạn-tròn (`16px`).
- `select_units_in_rect(world_rect: Rect2) -> Array[int]`: Trả danh sách `unit_id` Robot phe mình trong vùng khoanh chuột RTS.
- `issue_rts_command(unit_ids: Array[int], cmd_type: String, target_pos: Vector2, target_entity_id: int = -1) -> void`:
  - `cmd_type`: `"move"` | `"attack_move"` | `"attack_target"` | `"hold"` | `"rally_default"`.
- `call_next_wave_early() -> bool`: Gọi sóng kế tiếp sớm từ nút HUD.
- `get_combat_snapshot() -> Dictionary`: `{ wave_index, wave_countdown, active_enemies, next_wave_direction, next_wave_preview, game_result }` (`"PLAYING"` | `"VICTORY"` | `"DEFEAT"`).

---

## 5. Tín hiệu Sự kiện cho HUD (Event-Driven, không poll thừa mỗi frame)
`SimWorld` phát (emit) các tín hiệu sau để `src/ui/` lắng nghe:
- `core_inventory_changed(resource_id: String, new_amount: int, capacity: int)`
- `power_grid_changed(summary: Dictionary)`
- `tech_node_revealed(node_id: String)` *(khi lần đầu chạm/chế tài nguyên mới)*
- `tech_node_unlocked(node_id: String)` *(khi tiêu tài nguyên ở Core mở khóa)*
- `wave_state_changed(wave_index: int, countdown: float, warning_dir: Vector2i)`
- `building_warning_changed(entity_id: int, warnings: Array)`
- `game_over(result: String, reason: String)`
