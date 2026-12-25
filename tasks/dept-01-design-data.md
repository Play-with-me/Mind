# Task Board — Phòng 1: Design & Data (`data/`)

- **Phạm vi sở hữu:** Toàn bộ tệp trong `data/` (JSON/YAML dữ liệu chuẩn hóa & tài liệu cân bằng `data/BALANCE.md`).
- **Nguồn sự thật cần đọc:** `AGENTS.md`, `GDD.md` (Mục 2, 3, 4).
- **Trạng thái:** `🟢 SẴN SÀNG CHẠY NGAY (không phụ thuộc Engine)`

---

## Task 1.1: Chuẩn hóa dữ liệu 21 Tài nguyên cơ bản, Tài nguyên chế tạo & 6 Biomes

**Description:** Tạo bộ dữ liệu chuẩn máy đọc cho toàn bộ 21 tài nguyên gốc, toàn bộ tài nguyên chế tạo (T1–T3) và bảng phân bố 6 vùng sinh thái (Biomes) từ `GDD.md` kèm các thuộc tính vật lý (trạng thái rắn/lỏng/khí, độ cứng mỏ, chỉ số cháy/nổ/làm mát/nhiên liệu, màu gợi ý).

**Acceptance criteria:**
- [x] Đủ chính xác 21 tài nguyên cơ bản (`Thiếc` và `Chì` tách riêng; có `Sỏi`, `Dầu bôi trơn`, `Hóa chất điện phân`).
- [x] Mỗi tài nguyên có `id` duy nhất (snake_case không dấu), `name_vi`, `tier` (0–3), `state` (`solid` | `liquid` | `gas`), và thuộc tính vật lý rõ ràng.
- [x] File `data/biomes.json` mô tả đủ 6 Biomes khớp 100% bảng Mục 2.2 của `GDD.md` (có tỷ lệ xuất hiện mỏ & đặc điểm môi trường như độ ẩm/khô hạn).

**Verification:**
- [x] Kiểm tra JSON hợp lệ (0 lỗi cú pháp).
- [x] Chéo lại mọi `id` tài nguyên đều tồn tại khi tham chiếu trong `biomes.json`.

**Dependencies:** None

**Files likely touched:**
- `data/resources.json`
- `data/biomes.json`

**Estimated scope:** Small (2 files)

**Bàn giao Task 1.1:**
- **Files đã tạo/sửa:** `data/resources.json` (54 tài nguyên: 21 gốc + 33 chế tạo T1–T3), `data/biomes.json` (6 Biomes khớp 100% GDD §2.2), `tasks/dept-01-design-data.md`.
- **Lệnh kiểm chứng & kết quả:** PowerShell `ConvertFrom-Json` + script kiểm tra schema & tham chiếu chéo → `PASS (0 errors; Resources: total=54 base=21 crafted=33; Biomes: count=6 covered_base=21/21)`.
- **Vấn đề/Phụ thuộc mới:** Phát hiện 3 điểm lệch tầng/biome liên quan M1 (`Lưu huỳnh/Ắc quy`, `Cát ven sông`, `T4 vs M11` & `M12`) — đã ghi ở mục *Yêu cầu lên PM* bên dưới để PM chốt trước/trong Task 1.2.
- **Bước tiếp theo:** Chờ PM nghiệm thu Task 1.1 và phản hồi 3 điểm đề xuất, sau đó triển khai `Task 1.2` (`buildings.json`, `recipes.json`, `BALANCE.md`).

---

## Task 1.2: Chuẩn hóa dữ liệu 74 Công trình & Công thức chế biến (đầy đủ số liệu M1)

**Description:** Chuyển toàn bộ 8 bảng (74 công trình `C1`, `K1–K9`, `V1–V14`, `M1–M16`, `D1–D8`, `T1–T11`, `W1–W9`, `R1–R6`) thành dữ liệu cấu trúc trong `data/buildings.json` và `data/recipes.json`. Gán thông số cân bằng chính xác (chi phí xây, tốc độ item/giây, điện năng kW, lưu lượng lỏng/giây, kích thước ô, danh sách cổng) cho toàn bộ khối M1 (T0–T1) và khung đầy đủ cho T2–T3.

**Acceptance criteria:**
- [x] Đủ chính xác 74 mã công trình duy nhất khớp `GDD.md` (81 biến thể `building_id` tách rõ 7 mã đôi: `V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`).
- [x] Mọi công trình đều khai báo `size` (`1..5`), `layer` (`0|1|2`), `max_ports`, và chứng minh `ports_used <= (size * 4) / 2` (trừ khối vận chuyển `1×1`).
- [x] Không có nguyên liệu "ma" (mọi đầu vào trong `recipes.json` & `buildings.json` đều có nguồn sinh ra) và không có nguyên liệu cụt đường (mọi đầu ra đều có nơi tiêu thụ).
- [x] Đảm bảo chuỗi khởi động T0→T1 không softlock ngay cả ở biome sa mạc (`K6` chạy không cần điện, lưu lượng = 35% `K3`).

**Verification:**
- [x] Chạy script kiểm tra đồ thị công thức (0 nguyên liệu mồ côi, 0 lỗi tham chiếu `id`, 0 vi phạm tỷ lệ cổng ≤50%).
- [x] Ghi chú lý do cân bằng nhịp độ T0–T1 vào `data/BALANCE.md`.

**Dependencies:** Task 1.1

**Files likely touched:**
- `data/buildings.json`
- `data/recipes.json`
- `data/tech_tree.json`
- `data/BALANCE.md`

**Estimated scope:** Medium (4 files)

**Bàn giao Task 1.2:**
- **Files đã tạo/sửa:** `data/resources.json` (đồng bộ màu `natural_gas`), `data/biomes.json` (thêm khe phụ `sulfur` ở `rocky_hills` + đồng bộ màu `desert_salt_flats`/`polar_tundra`), `data/buildings.json` (74 mã GDD / 81 biến thể), `data/recipes.json` (40 công thức), `data/tech_tree.json` (26 nút A+B), `data/BALANCE.md`.
- **Lệnh kiểm chứng & kết quả:** Script PowerShell kiểm tra JSON + cổng `≤50%` + DAG + BFS tiếp cận + chống self-lock Tech Tree → `VALIDATION: PASS (0 errors; Resources=54/54, GDD=74, Variants=81, K6/K3=0.35, Recipes=40, TechNodes=26, Mapped=81/81)`.
- **Vấn đề/Phụ thuộc mới:** Không có. Trong quá trình kiểm chứng đã tự phát hiện và sửa 1 lỗi `reveal_on_resources` của `t2_electronics` (`silicon` → `plastic`).
- **Bước tiếp theo:** Sẵn sàng mở khóa `Task 1.3` (`combat.json`, `robots.json`, `waves.json`) sau khi PM nghiệm thu `Task 1.2`.

---

## Task 1.3: Dữ liệu Chiến đấu, Sóng địch & Robot cho M1 (Waves 1–10)

**Description:** Thiết kế thông số cân bằng cho đạn dược, tường, tháp pháo (`T1–T5`, `W1–W4`), Robot hỗ trợ (`R1–R2`), kẻ địch cơ bản (đi bộ, tầm xa, bay) và lịch 10 sóng địch đầu tiên để Phòng 3 triển khai ngay ở M1.

**Acceptance criteria:**
- [x] `data/combat.json` có thông số rõ: HP/giáp tường, tầm bắn/tốc độ bắn/sát thương theo từng loại đạn của `W1–W4`, hệ số tăng tốc khi bơm Nước.
- [x] `data/robots.json` định nghĩa Robot hỗ trợ M1 (Drone đào mỏ, Drone xây/sửa) và khung mở rộng cho Robot T2–T3 (tốc độ, năng lượng pin/xăng, sức chứa).
- [x] `data/waves.json` thiết kế nhịp 10 sóng có thời gian nghỉ xây dựng hợp lý (sóng 1 thủ được bằng `W1` + đạn Đá/Sắt; sóng 4 giới thiệu địch bay để ép người chơi xây `W4`).

**Verification:**
- [x] Tính DPS tháp M1 vs tổng HP mỗi sóng trong `data/BALANCE.md` để đảm bảo không quá dễ cũng không bất khả thi.
- [x] Mọi `ammo_id` và `building_code` khớp `data/resources.json` & `data/buildings.json`.

**Dependencies:** Task 1.2

**Files likely touched:**
- `data/combat.json`
- `data/robots.json`
- `data/waves.json`
- `data/BALANCE.md`

**Estimated scope:** Medium (4 files)

---

## Yêu cầu lên PM / Nhật ký bàn giao

### Nhật ký bàn giao
- **Task 1.1 (Đã PM nghiệm thu `🟢`):** Đã tạo `data/resources.json` (21 gốc + 33 chế tạo = 54) và `data/biomes.json` (6 Biomes).
- **Task 1.2 (Đã PM nghiệm thu `🟢`):** Đã đồng bộ `resources.json`/`biomes.json` theo `DESIGN.md` & `GDD.md v1.1`; tạo `buildings.json` (74 mã GDD / 81 biến thể), `recipes.json` (40 công thức), `tech_tree.json` (26 nút A+B), và `BALANCE.md`; kiểm chứng tự động đạt `PASS (0 errors)`.
- **Task 1.3 (Hoàn thành):** Đã tạo `data/combat.json` (9 tháp `W1–W9`, 16 khối phòng thủ `T1a–T11`, 8 loại địch M1–M3 gồm `boss_juggernaut`), `data/robots.json` (`player_drone` không tấn công + 8 đơn vị `R1–R6` + 2 trạm `R2/R5`), `data/waves.json` (15 sóng: Sóng 1–10 M1 có Sóng 4 mở địch bay `flier_scout`, Sóng 11–15 M2–M3 có Boss ở Sóng 15), và bổ sung Mục 5 tính toán DPS vs Wave HP vào `data/BALANCE.md`. Kiểm tra JSON & tham chiếu chéo `resources.json`/`buildings.json`: `VALIDATION_OK (0 errors)`. Lưu ý cho Phòng 3/6: `W6` trong `combat.json` chấp nhận cả `gunpowder` và `explosive` (bổ sung `gunpowder` so với `buildings.json` cũ theo yêu cầu Task 1.3).

### Yêu cầu lên PM (Cần chốt trước/trong Task 1.2 — không tự sửa `GDD.md`)
1. **Nguồn `Lưu huỳnh` cho `Ắc quy` ở M1 (2 Biomes: Đồng bằng + Đồi đá):** `D3`, `R1`, `R2` thuộc T1 nhưng cần `Ắc quy` (`Chì + Axit` từ `Lưu huỳnh` ở Vành đai Núi lửa M2). Đề xuất: **(A — Khuyến nghị)** cho phép xuất hiện mỏ phụ nhỏ `sulfur` (khe khoáng) tại `rocky_hills` để giữ nguyên chuỗi công nghiệp thật mà không khóa `R1/R2/D3` ở M1; hoặc **(B)** lùi `D3/R1/R2` sang M2 / tách công thức sơ cấp.
2. **Nguồn `Cát` ven sông ở `plains_forest` cho M1:** Nhiều công trình T1 (`V8`, `W4`, `K5`, `M5`...) cần `Thủy tinh` từ `Cát` (đặc trưng Sa mạc M2). Hiện `biomes.json` đã thêm mỏ phụ `sand` (`is_signature: false`, tỷ lệ thấp) ở `plains_forest` bám theo GDD §2.1 (*"Sa mạc & Bờ biển"*). Đề nghị PM xác nhận giữ phương án này.
3. **Lệch tầng `T4` (T1) vs `M11/M8` (T2) & cơ chế `M12`:**
   - `T4` (T1) cần `Thuốc súng / Nhựa`, nhưng `M11` & `M8` thuộc T2. Đề xuất bản T1 của `T4` dùng `Sắt + Nhựa cây` (`resin`, bẫy làm chậm) và biến thể mìn nổ dùng `Thuốc súng` khi mở `M11`.
   - `M12` (Tháp giải nhiệt tuần hoàn) không có chất lỏng trung gian `Nước nóng` trong GDD §3 → đề xuất ở Task 1.2 mô hình hóa `M12` là công trình tiện ích hồi mát/giảm hao nước cục bộ (không tạo tài nguyên lỏng ma).
