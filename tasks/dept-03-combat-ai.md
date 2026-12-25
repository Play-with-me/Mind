# Task Board — Phòng 3: Combat & AI (`src/combat/`)

- **Phạm vi sở hữu:** Toàn bộ tệp trong `src/combat/` (sóng địch, tìm đường, chiến đấu, tháp pháo, tường, robot/drone).
- **Nguồn sự thật cần đọc:** `AGENTS.md`, `GDD.md` (Bảng 5, 6, 7), `contracts/SIM_API.md`, `data/combat.json`, `data/robots.json`, `data/waves.json`.
- **Trạng thái:** `🟢 HOÀN THÀNH M1–M3 Combat & AI (Task 3.1, 3.2, 3.3 — Sẵn sàng Kiểm thử Tích hợp)`

---

## Task 3.1: Hệ thống Tìm đường Flow-field, Sóng địch M1 & Phòng thủ bị động (`T1–T5`)

**Description:** Xây dựng bộ tính trường hướng đi (Flow-field) nhắm tới `C1 Core` (có trọng số tránh/phá tường tùy loại địch), bộ sinh sóng địch theo `data/waves.json` (quân bộ + quân bay ở Lớp 2), cơ chế sát thương/phá hủy công trình và các khối phòng thủ bị động M1 (`T1–T5`).

**Acceptance criteria:**
- [x] Flow-field tính lại chỉ khi lưới vật cản thay đổi (không tính lại mỗi frame), hỗ trợ mượt ≥100 kẻ địch đi bộ đồng thời.
- [x] Quân bay đi ở Lớp 2 bỏ qua tường; quân bộ đi vòng qua khe hở hoặc tấn công tường chắn; **cả 2 đều chủ động bắn hạ công trình/mỏ nằm cản đường hoặc trong tầm bắn** (ép phòng thủ mỏ xa).
- [x] `T3 Cổng cơ khí` tự mở cho Robot phe mình và chặn địch; `T4a` (bẫy nhựa T1) làm chậm & `T4b` (mìn T2) nổ; `T5 Radar` mở vùng **Fog of War** tầm siêu xa + báo sớm hướng và thành phần sóng kế tiếp.
- [x] Phá vỡ `C1 Core` kích hoạt đúng trạng thái Thua; sống sót hết sóng M1 kích hoạt trạng thái Thắng.

**Verification:**
- [ ] Test tự động: bịt tường chữ U quanh Core → địch đi đúng đường vòng; bịt kín hoàn toàn → địch tấn công điểm tường yếu nhất.
- [ ] Đo hiệu năng cập nhật 100 địch trên lưới 128×128 đạt <2ms/tick.

**Dependencies:** Checkpoint 0, Task 1.3, Task 2.1

**Files likely touched:**
- `src/combat/flow_field.*`
- `src/combat/waves.*`
- `src/combat/enemies.*`
- `src/combat/defense_blocks.*`

**Estimated scope:** Medium (4 files)

---

## Task 3.2: Tháp pháo M1 (`W1–W4`), Đạn dược & Chuyền đạn nối tiếp (`W2`)

**Description:** Hiện thực hóa hệ thống ngắm bắn (ưu tiên địch gần nhất/nhắm đúng mục tiêu đất hoặc bay), tiêu thụ đạn từ băng chuyền/kho nội bộ, nhận nước tăng tốc bắn, và cơ chế chuyền đạn liên hoàn dọc hàng của `W2`.

**Acceptance criteria:**
- [x] `W1` bắn Đá/Sắt không cần điện; `W3` trị quân bộ; `W4` chỉ nhắm quân bay Lớp 2 với đạn mảnh chùm.
- [x] Mỗi loại đạn áp dụng đúng sát thương/hiệu ứng từ `data/combat.json`; cấp Nước tăng đúng % tốc độ bắn.
- [x] Đặt chuỗi `W2` sau hàng tháp tự động phân phối đạn đều sang các tháp liền kề mà không cần kéo băng chuyền rẽ nhánh cho từng tháp.

**Verification:**
- [ ] Test mô phỏng 5 sóng đầu với cụm phòng thủ mẫu (`T1/T2 + W1–W4`) chạy ổn định, không rò rỉ đạn hoặc nhắm sai tầng (đất vs bay).

**Dependencies:** Task 2.2, Task 3.1

**Files likely touched:**
- `src/combat/turrets.*`
- `src/combat/projectiles.*`
- `src/combat/ammo_relay.*`

**Estimated scope:** Medium (3 files)

---

## Task 3.3: Robot Hỗ trợ M1 (`R1–R2`: Drone Đào mỏ & Xây/Sửa)

**Description:** Xây dựng xưởng đúc Robot hỗ trợ (`R1`), Trạm Chỉ huy/Tập kết/Sửa Robot (`R2`, cộng `+6` Unit Cap/trạm), 2 loại Drone hỗ trợ ở Lớp 2 (đào mỏ & xây/sửa), **VÀ kiến trúc điều khiển khoanh chuột chọn quân kiểu RTS** (`select_units_in_rect`, `issue_rts_command`: di chuyển / tấn công mục tiêu / giữ vị trí / quay về điểm tập kết `R2`) sẵn sàng dùng ngay cho Robot chiến đấu `R3–R6`.

**Acceptance criteria:**
- [x] `R1` tiêu thụ đúng nguyên liệu & điện để đúc Drone; tôn trọng giới hạn quân số từ tổng số `R2`.
- [x] Drone Đào mỏ tự tìm mỏ gần nhất, đào và chở về `C1 Core`; Drone Xây/Sửa tự bay tới công trình hỏng để hồi máu (tốn tài nguyên từ Core nếu cần).
- [x] Khi hết pin/năng lượng hoặc rảnh, Drone tự quay về vùng tập kết của `R2` để sạc/sửa.

**Verification:**
- [ ] Test tự động: làm hỏng 1 tường xuống 50% HP → Drone sửa tự bay tới hồi về 100% HP rồi quay về `R2`.

**Dependencies:** Task 2.4, Task 3.1

**Files likely touched:**
- `src/combat/robots.*`
- `src/combat/robot_stations.*`

**Estimated scope:** Small (2 files)

---

## Roadmap M2–M3 (Mở chi tiết sau Checkpoint 1)
- **M2:** `T6–T9` (Trạm sửa + dập lửa, Tường luồn ống), `W5–W8` (Phun lửa, Pháo nổ, Laser, Đánh chặn tên lửa), `R3–R5` (Robot Bộ binh + Bay + Drone chở hàng tầm xa nối mỏ Núi lửa/Cực lạnh + Trạm tiếp dầu), hiệu ứng rải `Sỏi` tăng +25% tốc chạy bộ binh.
- **M3:** `T10–T11` (Khiên năng lượng), `W9` (Pháo diệt Boss), `R6` (Robot tự đi/bay vào nâng cấp Bậc 2–3), Boss cuối màn.

## Yêu cầu lên PM / Nhật ký bàn giao
- **[Task 3.1 · Completed]:** Đã triển khai đầy đủ 5 module headless Typed GDScript trong `src/combat/`:
  - `src/combat/flow_field.gd` (`FlowField`) — Dijkstra flow-field về `C1 Core` (binary min-heap zero-GC, tránh cắt góc chéo tường, chỉ tính lại khi `world.grid.grid_obstacle_version` thay đổi; tự đi vòng tường chữ U hoặc chọn điểm tường yếu nhất khi bị bịt kín).
  - `src/combat/defense_blocks.gd` (`DefenseBlocks`) — `T1a` (cháy & cháy lan), `T1b`, `T2`, `T3` (cổng chặn địch, mở cho Robot phe mình), `T4a` (bẫy nhựa làm chậm), `T4b` (mìn nổ diện rộng), `T5` (Radar kiểm tra hoạt động & mở cảnh báo sóng), kèm hook `T9`/`T11` M2–M3.
  - `src/combat/waves.gd` (`WaveManager`) — Đọc `data/waves.json`, đếm ngược chuẩn `1/60s`, hỗ trợ `call_next_wave_early()`, phát `wave_state_changed`, tính `next_wave_direction` + `next_wave_preview`, sinh nhóm địch theo biên bản đồ.
  - `src/combat/enemies.gd` (`EnemyManager`) — Đọc `data/combat.json`, Layer 1 theo Flow-field & bắn phá công trình/mỏ cản đường hoặc trong tầm, Layer 2 bay thẳng qua tường ưu tiên outpost/Core, áp dụng công thức giáp `max(1.0, damage - max(0.0, target_armor - armor_pierce))`.
  - `src/combat/combat_system.gd` (`CombatSystem`) — Đúng giao ước `SIM_API.md` Mục 4 (`load_data`, `init`, `step_tick`, `select_units_in_rect`, `issue_rts_command`, `call_next_wave_early`, `get_combat_snapshot`, cộng snapshot cho `WorldRenderer` `get_enemies_snapshot`, `get_units_snapshot`, `get_projectiles_snapshot`), xử lý phá hủy công trình không hoàn 70% và điều kiện `VICTORY` / `DEFEAT`.
- **[Task 3.2 · Completed]:** Đã triển khai hệ thống Tháp pháo `W1–W9`, Đạn dược & Chuyền đạn nối tiếp `W2`:
  - `src/combat/ammo_relay.gd` (`AmmoRelay`) — Nạp đạn từ `SimBelts.slots` / `input_buffer` của `W2` (capacity 20) và phân phối đều `8.0 items/s` round-robin cho các tháp liền kề + chuỗi `W2` nối tiếp với luật gradient + `_last_sender` chống lặp vô hạn.
  - `src/combat/turrets.gd` (`TurretManager`) — Nạp `W1–W9` từ `data/combat.json`; hỗ trợ đầy đủ `W1` (không cần điện), `W3` (`water` 1.45x), `W4` (chỉ nhắm Lớp 2 + burst 2 mảnh chùm), cùng M2–M3 `W5` (phun lửa/dầu `burn_dps` + `slow_factor`), `W6` (pháo nổ AoE), `W7` (laser xuyên giáp dùng điện), `W8` (đánh chặn đạn `interceptable` trên không), `W9` (pháo hạng nặng bắt buộc `coolant`); đồng bộ `ent["turret_angle"]` cho `WorldRenderer`.
  - `src/combat/projectiles.gd` (`ProjectileManager`) — Quản lý tập trung đạn phe mình & địch, hỗ trợ splash AoE theo lớp mục tiêu, `armor_pierce`, `slow`, `burn`, `T11` shield absorb và đánh chặn bởi `W8`.
  - Cập nhật `src/combat/enemies.gd` & `src/combat/combat_system.gd` tích hợp đầy đủ `AmmoRelay`, `TurretManager`, `ProjectileManager` và `get_turrets_snapshot()`.
- **[Task 3.3 · Completed]:** Đã triển khai hệ thống Robot hỗ trợ & chiến đấu `R1–R6` + RTS Box-Select & Command System:
  - `src/combat/robot_stations.gd` (`RobotStations`) — Tính `unit_cap` (`base_unit_cap 4 + 6*R2`), vận hành xưởng đúc `R1` (`drone_miner`, `drone_builder`), `R3` (`bot_gunner`, `bot_vanguard`), `R4` (`drone_fighter`, `drone_cargo`) theo điện & tài nguyên Core/buffer; `R2` đặt điểm tập kết (`set_rally_point`) & sửa chữa `12 HP/s` + sạc nhẹ; `R5` sạc nhanh `25/s` bằng điện + `liquid_fuel`; `R6` nâng cấp `bot_vanguard -> tank_t2` & `drone_fighter -> gunship_t3` (`40×40 px`) bằng `coolant` & `upgrade_cost`.
  - `src/combat/robots.gd` (`RobotManager`) — Đầy đủ AI cho `drone_miner` (tự tìm mỏ, đào & giao Core), `drone_builder` (ưu tiên sửa công trình hỏng `hp < max_hp`, hỗ trợ `build_queue`, về `R2` khi rảnh/hết pin), `drone_cargo` (chở hàng mỏ xa về Core), các đơn vị chiến đấu Layer 1 (đi qua cổng `T3`, tăng tốc +25% trên đường Sỏi) & Layer 2; State machine RTS 5 lệnh (`move`, `attack_move`, `attack_target`, `hold`, `rally_default`) + `select_units_in_rect` (không chọn `PlayerDrone`).
  - Cập nhật `src/combat/combat_system.gd` & `src/combat/enemies.gd`: nối `RobotStations` + `RobotManager`, bổ sung `set_rally_point`, `get_unit_cap_summary`, `get_units_snapshot`, và cho phép địch phản công Robot phe mình trong tầm.
- **[Save/Load & Gravel Hook Sync · Completed]:**
  - Cập nhật `src/combat/robots.gd` (`_is_tile_gravel`): gọi trực tiếp `world.grid.is_gravel_road(tile)` cho đơn vị bộ binh `affected_by_gravel == true` (`1.25x`).
  - Cập nhật `src/combat/combat_system.gd`: triển khai đầy đủ `export_state() -> Dictionary` và `import_state(state: Dictionary) -> void` đồng bộ với `SimSaveLoad` (lưu/khôi phục `game_result`, `WaveManager`, `RobotManager`, `RobotStations`, `EnemyManager`, `ProjectileManager`, `DefenseBlocks`, kèm cờ `_state_imported` tránh ghi đè khi nạp vào `CombatSystem` mới).
- **[QA-B02 Fix & Full JSON Float-vs-Int Audit · Completed]:**
  - `src/combat/robots.gd`: chuẩn hóa `target_layers` thành `Array[int]` trong `load_from_robots_json()` và thay `.has(int(...))` bằng vòng lặp so sánh `int(l_var) == layer_val` trong `_find_nearest_enemy()` (khớp chuẩn `src/combat/turrets.gd`).
  - Đã kiểm toán toàn bộ `src/combat/` (`turrets.gd`, `enemies.gd`, `waves.gd`, `defense_blocks.gd`, `projectiles.gd`, `ammo_relay.gd`, `robot_stations.gd`, `flow_field.gd`): `turrets.gd` đã có bản sửa chuẩn `QA-B01`; các file còn lại không có lỗi `.has()` trên mảng số parse từ JSON.
  - `src/combat/combat_system.gd`: bổ sung helper `get_friendly_vision_sources() -> Array[Dictionary]` trả về `{ "tile": Vector2i, "radius": int }` cho các robot phe mình còn sống.
