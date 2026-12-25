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
