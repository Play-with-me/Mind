# SIM_API.md — Giao ước Interface Liên Phòng (`src/sim` ↔ `src/combat` ↔ `src/render`/`src/ui`)

> **Trạng thái:** v1.0 ĐÃ KHÓA (Checkpoint 0) · **Chủ sở hữu:** PM (`contracts/`)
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
- `can_place_building(building_id: String, origin: Vector2i, dir: int) -> Dictionary`: Trả `{ ok: bool, reason: String, blocked_tiles: Array[Vector2i] }`. Kiểm tra: đã mở khóa Tech Tree, đủ tài nguyên Core, hợp lệ theo Lớp (`L0` đặt chồng dưới `L1`), đúng địa hình mỏ/nước.
- `queue_build(building_id: String, origin: Vector2i, dir: int) -> int`: Đưa vào **Hàng chờ xây dựng** của `PlayerDrone` (chạy được cả khi Tactical Pause). Trả `plan_id` (hoặc `-1`).
- `queue_deconstruct(tile: Vector2i, layer: int) -> bool`: Đưa vào hàng chờ phá; khi phá xong **hoàn trả đúng `70%` tài nguyên** về `C1 Core` (làm tròn xuống `floor`).
- `set_building_recipe(entity_id: int, recipe_id: String) -> bool`: Khóa chọn công thức cho máy đa công thức (`M1, M2, M3, M5, M9`), xả kho đệm cũ an toàn.
- `set_building_mode(entity_id: int, mode: String, filter_resource_id: String = "") -> bool`: Đổi chế độ cho `V5` (`split`/`overflow`/`filter`), `V7` (`resource_id`), `D4` (`switch_on`/`switch_off`/`diode`).
- `set_player_drone_input(move_dir: Vector2, mine_tile: Vector2i) -> void`: Điều khiển bay & đào tay tài nguyên T0 (cấm bắn/tấn công).
- `unlock_tech_node(node_id: String) -> bool`: Tiêu tài nguyên trong `C1 Core` để mở khóa nhánh đã được hé lộ (Luật Tech Tree kết hợp A+B).

### 3.3. Luật Kho `C1 Core` & Truy vấn Trạng thái (Read-Only cho Phòng 3 & 4)
- **Luật đầy Core:** `core_try_insert(resource_id: String, amount: int) -> int`: Trả số lượng thực nhận. Nếu ngăn chứa của `resource_id` đạt `core_capacity`, trả `0` → **băng chuyền đổ vào Core PHẢI DỪNG (backpressure)**, không hủy tự động.
- `get_core_inventory() -> Dictionary` & `get_core_capacity() -> int` (tự cộng thêm khi ghép `V14` sát vách `C1`).
- `get_tile_snapshot(tile: Vector2i) -> Dictionary`: Trả biome, mỏ tài nguyên, `fog_state`, và tham chiếu thực thể ở `L0`, `L1`, `L2`.
- `get_fog_grid() -> PackedByteArray`: Mảng `map_width * map_height` chứa `FogState (0/1/2)` để Phòng 4 vẽ Fog of War tốc độ cao.
- `get_power_summary() -> Dictionary`: `{ supply_kw, demand_kw, efficiency, stored_kj, max_kj, is_brownout }`.
- `get_building_warnings(entity_id: int) -> Array[String]`: Trả danh sách cờ (`NO_POWER`, `NO_WATER`, `NO_FUEL`, `OUTPUT_FULL`, `OVERHEAT`, `ACID_DAMAGE`).

---

## 4. Interface Chiến đấu & RTS Robot của Phòng 3 (`CombatSystem` trong `src/combat/combat_system.gd`)
- `step_tick(world: SimWorld) -> void`: Cập nhật sóng địch, Flow-field (chỉ tính lại khi `grid_obstacle_version` đổi), địch tiến công (bắn hạ công trình/mỏ cản đường hoặc trong tầm bắn), tháp pháo, đạn, và Robot phe mình.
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
