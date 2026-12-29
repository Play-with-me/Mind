# BALANCE.md — Tài liệu Cân bằng Kinh tế & Nhịp độ (Phòng 1)

> **Phiên bản:** v1.1 (Task 1.2) · **Nguồn sự thật:** `GDD.md v1.1`, `contracts/SIM_API.md`, `contracts/ENGINE_SPEC.md`  
> **Trạng thái:** `🟢 Đã kiểm chứng tự động (0 lỗi)`

---

## 1. Luật Kinh tế & Môi trường Đã Khóa
- **Mỏ tài nguyên vô hạn:** Không ép người chơi chạy theo mỏ cạn; áp lực chính là **lưu lượng vận chuyển**, **điện năng**, **nước/làm mát**, và **phòng thủ mỏ xa**.
- **Đầy `C1 Core` dừng băng chuyền (Backpressure):** `C1` sức chứa cơ sở `1,000`/ngăn (mở rộng khi ghép sát `V14` `+1,200`). Khi đầy, `core_try_insert()` trả `0` và dừng băng chuyền — không tự hủy hàng.
- **Phá công trình hoàn `70%` (`floor`):** Giảm ma sát khi tái cấu trúc dây chuyền nhưng vẫn có chi phí thật nếu phá/xây bừa.
- **`M12` Tháp giải nhiệt tuần hoàn:** Mô hình hóa là tiện ích `water_conservation_aura` (giảm `45%` hao Nước trong bán kính `8` ô), **không** tạo tài nguyên lỏng `Nước nóng` ma.

---

## 2. Nhịp độ Khởi đầu T0 → T1 (M1: Đồng bằng & Đồi đá)

| Giai đoạn | Mục tiêu sản xuất | Lưu lượng chuẩn | Lý do cân bằng |
|---|---|---|---|
| **T0 (0–3 phút)** | `K1/K2` + `M1/M2` + `V1` + `W1` | `K1`: `0.8/s` · `V1`: `2.0/s` · `M1`: `1.6s/mẻ` | 2 `K1` phủ gọn 1 băng chuyền `V1` (`1.6 ≤ 2.0/s`), chạy hoàn toàn bằng `Gỗ/Than`, **0 điện** — đảm bảo khởi động không tắc. |
| **Chuyển giao T1 (Điện & Nước)** | `K3/K6` + `D1` + `D2a/b` + `D5` | `K3`: `12.0/s` (`24.0/s` có điện) · `K6`: **`4.2/s` (`35%` `K3`)** · `D1`: `90 kW` (`3.0 Nước/s`) | 1 `K3` cơ nuôi được 4 `D1` (`360 kW`); ngay cả ở sa mạc chỉ có `K6` vẫn nuôi được 1 `D1` (`4.2 ≥ 3.0 Nước/s`) để tự khởi động lưới. |
| **Mở rộng T1 (Đồi đá)** | `K4` + `M3/M4/M5` + `V3–V11` + `D3` | `K4`: `1.6/s` (`-25 kW`) · `V3`: `4.5/s` · `M3`: `-35 kW` · `M4`: `-24 kW` · `M5`: `-42 kW` | 2 `D1` (`180 kW`) nuôi vừa đủ cụm mở rộng cơ bản (`K4 + M3 + M4 + M5 = 126 kW`), dư `54 kW` cho `T5 Radar` (`25 kW`) & `V5/V9/V11`. |
| **Phòng thủ & Robot M1** | `T1–T5`, `W1–W4`, `R1–R2` | `T5` tầm nhìn `28` ô · `R1/R2`: `-38 / -35 kW` | Buộc người chơi lên ít nhất 2–3 `D1` + `D3` (Pin `15,000 kJ`) trước khi mở rộng đội Drone. |

---

## 3. Cân bằng Chống Softlock & Luật Thiết kế Bắt buộc
1. **Sa mạc (`desert_salt_flats`):** `K6 Giếng khoan nước ngầm` chạy cơ/nhiên liệu **không cần điện**, lưu lượng `4.2/s = 35% K3 (12.0/s)` → luôn đủ khởi động `D1 (3.0/s)` hoặc `M4/M5` ban đầu.
2. **Đồi đá (`rocky_hills`) trong M1:** Có khe phụ trữ lượng nhỏ `sulfur` (`is_signature: false`, `richness_multiplier: 0.45`) để chế `Axit → Ắc quy` mở `D3/R1/R2` ngay ở M1 mà vẫn giữ nguyên chuỗi công nghiệp thật.
3. **Đồng bằng (`plains_forest`) trong M1:** Có bãi phụ `sand` nhỏ ven sông để chế `Thủy tinh` (`V8b`, `W4`, `K5`, `M5`, `T5`).
4. **Cơ chế `V5 Overflow` + `V11 Van xả`:** Mở ở `t1_logistics` (ngay sau `M3`), đảm bảo trước khi tới máy đa đầu ra `M8` (T2) và `D6` (T2) người chơi luôn có công cụ chống tắc.
5. **Tách riêng 7 mã biến thể đôi:** `V8a/V8b`, `T1a/T1b`, `T4a/T4b`, `D2a/D2b`, `T6a/T6b`, `T7a/T7b`, `T10a/T10b` → đúng **74 mã GDD / 81 `building_id`**.
6. **Quy tắc cổng `≤50%` cạnh:** Mọi công trình `2×2` (`≤4`), `3×3` (`≤6`), `4×4` (`≤8`), `5×5` (`C1` gốc `10/20` cổng cơ sở, omni-in tới `20` cạnh khi ghép `V14`).

---

## 4. Kết quả Kiểm chứng Tự động (Task 1.2)
- `data/resources.json`: `54` tài nguyên (`21` gốc + `33` chế tạo), đạt khả năng tiếp cận **`54/54`**.
- `data/biomes.json`: `6/6` Biomes khớp `GDD.md v1.1` & bảng màu `DESIGN.md`.
- `data/buildings.json`: `74` mã GDD / `81` biến thể duy nhất, `K6/K3 = 0.35`, **`0`** vi phạm cổng `≤50%`.
- `data/recipes.json`: `40` công thức, **`0`** nguyên liệu ma, **`0`** nguyên liệu cụt đường, **`0`** vòng lặp khóa chết ở đồ thị chính.
- `data/tech_tree.json`: `26` nút (Luật kết hợp A+B `reveal_on_resources` + `unlock_cost`), phủ **`81/81`** công trình, **`0`** vòng lặp, **`0`** nút tự khóa (`self-lock`).

---

## 5. Cân bằng Chiến đấu, Tháp pháo & 10 Sóng M1 (Task 1.3)

### 5.1. Công thức Sát thương & Thông số Tháp M1 (`W1–W4`)
- **Công thức sát thương chuẩn (`combat.json`):** `effective_damage = max(1.0, damage - max(0.0, target_armor - armor_pierce))`

| Tháp | Tầm (ô) | Lớp mục tiêu | Đạn | DPS cơ bản (Khô) | Hệ số Nước | DPS khi bơm Nước | Ghi chú chiến thuật |
|---|---:|---|---|---:|---:|---:|---|
| **`W1`** | `10.0` | `[1]` Mặt đất | `stone` | **`28.0`** *(22.0 vs giáp 3)* | `—` | `28.0` | 0 điện; đủ thủ Sóng 1 bằng 1–2 tháp |
| **`W1`** | `10.0` | `[1]` Mặt đất | `iron_ingot` | **`44.0`** *(42.0 vs giáp 3)* | `—` | `44.0` | Xuyên giáp `2`; gánh tốt Sóng 2–3 |
| **`W3`** | `12.5` | `[1]` Mặt đất | `iron_ingot` | **`81.0`** | `1.45×` (`2.0/s`) | **`117.45`** | Bắn nhanh `4.5/s` trị đàn `swarmer_ground` |
| **`W3`** | `12.5` | `[1]` Mặt đất | `steel` | **`135.0`** | `1.45×` (`2.0/s`) | **`195.75`** | Xuyên giáp `6`; trị `bruiser_ground` (giáp `3`) hiệu quả |
| **`W4`** | `14.5` | `[2]` Trên không | `glass` | **`70.4`** *(2 mảnh, nổ `1.8` ô)* | `1.40×` (`2.0/s`) | **`98.56`** | Mở khóa từ Sóng 4 để chặn `flier_scout` |
| **`W4`** | `14.5` | `[2]` Trên không | `lead_ingot` | **`114.4`** *(2 mảnh, nổ `1.8` ô)* | `1.40×` (`2.0/s`) | **`160.16`** | Xuyên giáp `4`; dọn bầy bay Sóng 6–10 |

- **Độ bền Tường & Phòng thủ bị động M1:**
  - `T1a` (`180 HP`, giáp `0`, cháy): chịu ~`13.6s` trước 1 `swarmer_ground` (`13.2 DPS`).
  - `T1b` (`260 HP`, giáp `1`, không cháy): chịu ~`19.7s` trước 1 `swarmer_ground` (`12.2 DPS`) hoặc ~`10.7s` trước `bruiser_ground` (`24.3 DPS`).
  - `T2` (`480 HP`, giáp `3`): giảm sát thương `swarmer` từ `12` → `9` (`10.8 DPS`, trụ `44.4s`) và `bruiser` từ `28` → `25` (`22.5 DPS`, trụ `21.3s`). Kết hợp `T4a` (`slow 45% / 3s`) tăng thời gian hỏa lực tháp thêm ~`45–80%`.

### 5.2. Đối chiếu DPS Tháp M1 vs Tổng HP 10 Sóng đầu (`waves.json`)
*(Giả định cửa sổ giao tranh trung bình khi địch đi qua tầm `10–12.5` ô + dừng trước tường `T1b/T2` là **`14s`–`20s`** tùy độ dài đợt spawn)*

| Sóng | Nghỉ (s) | Tổng HP Đất | Tổng HP Bay | Tổng HP Sóng | Đội hình phòng thủ chuẩn & Tổng sát thương ước tính | Kết luận |
|---:|---:|---:|---:|---:|---|---|
| **1** | `150` | `375` | `0` | **`375`** | `1× W1 (stone)` = `28 DPS × 14s ≈ 392 dmg` · `2× W1 (stone)` = `784 dmg` | Thủ gọn bằng `W1` + đạn Đá/Sắt |
| **2** | `90` | `1,080` | `0` | **`1,080`** | `2× W1 (iron)` = `88 DPS × 16s ≈ 1,408 dmg` + tường `T1b` | Khuyến khích chuyển sang đạn Sắt |
| **3** | `95` | `1,690` | `0` | **`1,690`** | `1× W3 (iron)` + `2× W1 (iron)` = `169 DPS × 16s ≈ 2,704 dmg` | Xuất hiện `ranger_ground` (tầm `6.5` ô) |
| **4** | `105` | `1,320` | `520` | **`1,840`** | Đất: `1× W3 + 2× W1` · Bay: `1× W4 (glass)` = `70.4 DPS × 12s ≈ 845 dmg` *(+splash)* | **Bắt buộc xây `W4`** trị `flier_scout` |
| **5** | `110` | `2,150` | `650` | **`2,800`** | Đất: `1× W3 (water)` + `2× W1` = `205 DPS` · Bay: `1× W4 (glass+water)` = `98.6 DPS` | Đủ giữ tuyến khi nâng cấp bơm Nước |
| **6** | `115` | `2,890` | `780` | **`3,670`** | Đất: `2× W3 (iron+water)` = `235 DPS × 18s ≈ 4,230 dmg` · Bay: `1× W4 (lead+water)` = `160 DPS` | Chuyển giao đạn `Chì` / `Thép` |
| **7** | `120` | `3,390` | `1,040` | **`4,430`** | Đất: `1× W3 (steel+water)` + `1× W3 (iron+water)` = `313 DPS` · Bay: `2× W4 (glass+water)` = `197 DPS` | Cần tường `T2` + `T4a` giữ chân |
| **8** | `125` | `4,240` | `1,300` | **`5,540`** | Đất: `2× W3 (steel+water)` = `391.5 DPS × 18s ≈ 7,047 dmg` · Bay: `2× W4 (lead)` = `229 DPS` | Ổn định nếu đủ sản lượng Thép |
| **9** | `130` | `5,000` | `1,560` | **`6,560`** | Đất: `2× W3 (steel+water)` + `2× W1 (iron)` = `479.5 DPS` · Bay: `2× W4 (lead+water)` = `320 DPS` | Áp lực đồng đều hai lớp 1 & 2 |
| **10** | `140` | `6,000` | `1,820` | **`7,820`** | Đất: `2× W3 (steel+water)` + `3× W1` (`523.5 DPS × 18s ≈ 9,423 dmg`) · Bay: `2× W4 (lead+water)` (`320 DPS × 12s ≈ 3,840 dmg`) | Cao trào M1 — vượt được trước khi mở M2 |

### 5.3. Quy mô M2–M3 (`Waves 11–15`) & Robot
- **Sóng 11–13 (`M2`):** Đưa vào `artillery_ground` (`projectile_interceptable: true`, tầm `12` ô), `heavy_tank_ground` (`850 HP`, giáp `9`), `bomber_air` (`420 HP`, giáp `4`) → ép người chơi lên `T6` Bê tông, `W5–W8`, `T9` Dập lửa/Sửa và đội Robot `R3/R4` (`affected_by_gravel: true`, `+25%` tốc trên đường Sỏi).
- **Sóng 14–15 (`M3`):** Sóng 15 có `boss_juggernaut` (`9,500 HP`, giáp `18`, đạn đánh chặn được bởi `W8`) + hộ tống; đối trọng bằng `W9` (`heavy_ammo`: `420 dmg`, xuyên giáp `24`, `273 DPS`), `T10` (`8,800 HP`), `T11` (`3,500` khiên) và Robot bậc 2–3 nâng cấp từ `R6` (`tank_t2`, `gunship_t3`).

---

## 6. Mở rộng V7.0 — Hành tinh Trái Đất (12 Biomes · 70 Tài nguyên · 90 Công trình · 20 Sóng)

- **Biomes (`data/biomes.json` v2.0.0 — 6 → 12):** Bổ sung 6 hệ sinh thái khí hậu Trái Đất (`polar_ice_cap`, `boreal_taiga`, `savanna_steppe`, `tropical_jungle`, `coastal_shallows`, `deep_ocean`), đồng bộ `k6_yield_mult` và `k5_yield_mult` cho toàn bộ 12 biome (vùng khô cằn giảm mạch nước ngầm `K6`, vùng ẩm tăng năng suất sinh học `K5`, `deep_ocean` chỉ cho hải quân/đơn vị bay).
- **Tài nguyên (`data/resources.json` v2.0.0 — 54 → 70):**
  - `+6` tài nguyên gốc T0 (`21 → 27`): `quartz`, `bauxite`, `titanium_ore`, `uranium_ore`, `seawater` (Lớp 0), `rare_earth`.
  - `+10` tài nguyên chế tạo (`33 → 43`): `optical_crystal`, `aluminum_ingot`, `aluminum_frame`, `titanium_ingot`, `titanium_armor`, `uranium_powder`, `nuclear_fuel` (`120 MJ`), `uranium_ammo`, `rare_oxide`, `quantum_chip`.
  - **0 tài nguyên cụt đường (`0 ZERO-SINK`):** mọi tài nguyên mới đều có đầu ra thực tế trong công thức, chi phí xây dựng, tech tree, đạn, nhiên liệu lò `D8`, hoặc đóng tàu `R7`.
- **Công trình (`data/buildings.json` v2.0.0 — 81 → 90 biến thể / 83 mã GDD):**
  - Thêm 9 công trình mới tuân thủ quy tắc cổng `≤50%`: `K10` (giàn khoan dầu ngoài khơi), `V15` (cầu phao nước nông), `M17` (khử mặn), `M18` (quang học & nhôm), `M19` (lò hồ quang titan, boost `lava +40%`), `M20` (ly tâm hạt nhân, bắt buộc `coolant`), `M21` (bán dẫn đất hiếm, bắt buộc `coolant`), `R7` (xưởng đóng tàu), `W10` (pháo bờ biển/ngư lôi).
  - Nâng cấp `D6` (`terrain: ["ground", "lava_edge"]` cho phép dẫn `lava` qua ống `K7 → V13 → D6`) và `D8` (chấp nhận `nuclear_fuel`).
- **Công thức (`data/recipes.json` v2.0.0 — 40 → 58) & Tech Tree (`data/tech_tree.json` v2.0.0 — 26 → 34 nút):** Thêm `18` công thức sạch DAG và `8` nút công nghệ liên thông từ `t0_starter`, phủ kín `90/90` công trình (`0` vòng lặp, `0` nút mồ côi).
- **Chiến đấu, Hải quân & 20 Sóng (`combat.json`, `robots.json`, `waves.json` v2.0.0):**
  - `W10` phòng thủ bờ biển/hải quân (`explosive` / `heavy_ammo` / `uranium_ammo`); `W9` mở thêm tùy chọn `uranium_ammo` (`640 dmg`, xuyên giáp `38`).
  - Địch mới: `raider_boat` (naval), `dreadnought_ship` (naval heavy/boss), `enemy_portal` (cấu trúc sinh địch `2,400 HP`, phá hủy được).
  - Buff `drone_cargo` (`R4`: tải `40`, tốc `6.2`, chở chất lỏng đóng gói); thêm 2 tàu `R7`: `ship_patrol` (T2) và `ship_destroyer` (T3).
  - Mở rộng `waves.json` từ `15 → 20` sóng với Sóng 16–20 phối hợp Lục quân + Không quân + Hải quân.
