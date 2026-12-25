# Task Board — Phòng 6: QA & Verification (`tests/`, `qa-reports/`)

- **Phạm vi sở hữu:** Toàn bộ tệp trong `tests/` và `qa-reports/`. **Không sửa mã nguồn sản phẩm (`src/`, `data/`, `assets/`)** — khi phát hiện lỗi phải lập phiếu lỗi rõ tái hiện để PM giao đúng phòng sửa.
- **Nguồn sự thật cần đọc:** `AGENTS.md`, `GDD.md` (đặc biệt Mục 5 Pre-Mortem Guardrails), `contracts/*`.
- **Trạng thái:** `🟢 ĐÃ MỞ KHÓA Task 6.1 (data/*.json 81 biến thể + SimWorld Godot 4.8 đã sẵn sàng)`

---

## Task 6.1: Bộ Kiểm tra Tự động Toàn vẹn Dữ liệu & Luật GDD

**Description:** Viết bộ test tự động kiểm tra toàn bộ `data/*.json` ngay khi Phòng 1 bàn giao, đảm bảo không còn lỗi nguyên liệu ma, nguyên liệu cụt đường, vi phạm tỷ lệ cổng ≤50%, hay khóa chết tiến trình T0→T3.

**Acceptance criteria:**
- [ ] Tự động kiểm tra đủ 21 tài nguyên cơ bản + 74 mã công trình duy nhất.
- [ ] Tự động kiểm tra đồ thị phụ thuộc công thức: mọi nguyên liệu đầu vào đều đạt được từ 21 tài nguyên gốc theo thứ tự tầng `T0 → T1 → T2 → T3` (phát hiện ngay nếu có vòng lặp phụ thuộc chéo tầng).
- [ ] Tự động kiểm tra mọi công trình `2×2` dùng ≤4 cổng, `3×3` dùng ≤6 cổng.

**Verification:**
- [ ] Chạy test trên dữ liệu thật báo `PASS`, và thử cố tình làm hỏng 1 công thức để chắc chắn test bắt được lỗi (`RED`).

**Dependencies:** Task 1.2, Task 1.3

**Files likely touched:**
- `tests/data_integrity.test.*`

**Estimated scope:** Small (1–2 files)

---

## Task 6.2: Bộ Test Tích hợp Lõi Mô phỏng & Chống Phá Game (Pre-Mortem M1)

**Description:** Viết các kịch bản kiểm thử headless cho `src/sim/` và `src/combat/` đánh thẳng vào 5 rủi ro chí mạng trong Mục 5 `GDD.md`.

**Acceptance criteria:**
- [ ] **Test Zero-Softlock Sa mạc:** Khởi đầu không có sông/hồ → xây `K6` chạy gỗ/than → cấp nước `D1` → tạo điện thành công.
- [ ] **Test Chống Power Death Spiral:** Tạo nhánh tiêu thụ quá tải 300% sau `D4 Diode` → nhánh phát điện `K1+K3+D1` vẫn chạy 100%, không chết dây chuyền.
- [ ] **Test 3 Lớp & Chống trộn chất:** Xếp ống Nước + ống Axit + băng chuyền cắt nhau, máy đa công thức đổi công thức → 0 trộn chất lỏng, 0 rơi đồ sang băng chuyền kế bên.
- [ ] **Test Sóng địch M1:** Mô phỏng liên tục 5 sóng đầu + Drone sửa chữa + điều kiện Thắng/Thua khi vỡ Core.

**Verification:**
- [ ] Toàn bộ test chạy tự động trong <10 giây và xuất báo cáo rõ ràng.

**Dependencies:** Task 2.4, Task 3.3

**Files likely touched:**
- `tests/sim_pre_mortem.test.*`
- `tests/combat_m1.test.*`

**Estimated scope:** Medium (2–3 files)

---

## Task 6.3: Nghiệm thu Chơi thử Toàn luồng M1 & Báo cáo Checkpoint 1

**Description:** Chạy kiểm thử end-to-end bản dựng M1 (kết nối đủ Data + Sim + Combat + UI/Render + Art/Audio), đo FPS, kiểm tra độ dễ đọc của chế độ Lớp 0 (`Tab`), và xuất báo cáo nghiệm thu chuẩn cho PM & Sếp.

**Acceptance criteria:**
- [ ] Kiểm thử đủ luồng người chơi mới: đặt `K1–K6` → kéo băng chuyền & ống 3 lớp → lên điện `D1–D5` → luyện Thép/Bê tông → thủ qua sóng 5 bằng `W1–W4` + `R1–R2`.
- [ ] Đo hiệu năng: ≥60 FPS với 300 công trình + 100 vật phẩm + 50 địch.
- [ ] Xuất `qa-reports/m1-report.md` phân loại lỗi rõ `🔴 Chặn phát hành / 🟡 Cần sửa sớm / 🟢 Nhỏ` kèm bước tái hiện và chỉ định đúng phòng phụ trách.

**Verification:**
- [ ] Báo cáo hoàn chỉnh không còn lỗi `🔴` trước khi PM đề xuất Sếp duyệt Checkpoint 1.

**Dependencies:** Task 4.2, Task 5.3, Task 6.2

**Files likely touched:**
- `qa-reports/m1-report.md`

**Estimated scope:** Small (1 file)

---

## Yêu cầu lên PM / Nhật ký bàn giao

### Cập nhật chuẩn bị Phase 0 (Chờ phụ thuộc — trước `Task 6.1`)
- **Trạng thái phụ thuộc:** `🔴 CHƯA SẴN SÀNG CHẠY Task 6.1` — Kiểm tra workspace `c:\MInd` xác nhận chưa tồn tại thư mục `data/` (`data/buildings.json`, `data/recipes.json`, `data/resources.json`, `data/biomes.json`) và chưa tồn tại thư mục `contracts/` (`ENGINE_SPEC.md`, `DATA_SCHEMA.md`, `SIM_API.md`).
- **Files đã tạo/sửa:**
  - `qa-reports/acceptance-checklist.md` (Khung checklist nghiệm thu 3 cổng: `QA-D01..D08`, `QA-S01..S05`, `QA-C01`, `QA-E01..E03`, `QA-P01`, kèm yêu cầu mutation `RED` proof và rubric phân loại `🔴/🟡/🟢`).
  - `tasks/dept-06-qa-verify.md` (cập nhật trạng thái phụ thuộc & yêu cầu lên PM).
- **Lệnh kiểm chứng & kết quả:** Kiểm kê tệp workspace (`Get-ChildItem`) xác nhận chỉ có `AGENTS.md`, `GDD.md`, `.agents/PROJECT_MEMORY.md`, `tasks/*`; đối chiếu thủ công đủ 21 tài nguyên gốc và 74 mã công trình trong `GDD.md`.
- **Vấn đề / Yêu cầu lên PM trước khi Phòng 1 chốt `data/*.json`:**
  1. `🔴` **Chặn M1 (`QA-D06`):** `D3`, `R1`, `R2` (và `T4`) thuộc M1 (chỉ có 2 Biomes: Đồng bằng & Đồi đá), nhưng `GDD.md` đòi `Ắc quy` (cần `Axit` từ `Lưu huỳnh` ở Biome 5 Núi lửa — M2) / `Thuốc súng` / `Nhựa` / `Xăng`. Đề nghị PM chốt phương án cho Phòng 1 trước khi sinh `data/buildings.json`.
  2. `🔴` **Nguy cơ Softlock Sa mạc (`QA-S01`):** `K6 Giếng nước ngầm` đòi `Đồng thanh` (cần `K4` điện + `M3` điện + mỏ `Thiếc`). Đề nghị PM xác nhận đổi chi phí `K6` về T0–T1 không cần điện, hay chốt lộ trình mồi bằng `D5` để QA viết đúng test.
  3. `🟡` **Nguy cơ Ghost IDs (`QA-D04`):** Chi phí xây của `K5`, `K8`, `M12`, `W5`, `R5` đang ghi `Ống` / `Ống áp suất` (tên công trình `V8`/`V13`, không phải tài nguyên). Cần PM khóa quy ước `resource_id` trong `contracts/DATA_SCHEMA.md`.
  4. `🟡` **Quy ước đếm 74 mã (`QA-D03`):** `D2`, `T6`, `T7`, `T10` có 2 cỡ `1×1 / 2×2` — cần khóa cách biểu diễn trong schema để giữ đúng chuẩn 74 mã duy nhất.
- **Bước tiếp theo:** Ngay khi Phòng 1 bàn giao `data/*.json` (Task 1.1–1.3) và PM khóa `contracts/ENGINE_SPEC.md` + `contracts/DATA_SCHEMA.md`, Phòng 6 sẽ viết ngay bộ test tự động `Task 6.1` (`tests/data_integrity.test.*`) kèm chứng minh mutation `RED → GREEN`.
