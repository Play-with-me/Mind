# Khung Checklist Nghiệm Thu Độc Lập (QA Acceptance Framework)

- **Phòng phụ trách:** Phòng 6 — QA & Verification (`tests/`, `qa-reports/`)
- **Nguồn sự thật đối chiếu:** `AGENTS.md`, `GDD.md` (v1.0), `tasks/dept-06-qa-verify.md`, `tasks/plan.md`
- **Trạng thái hiện tại:** `🟡 CHỜ PHỤ THUỘC` — Chưa có `data/buildings.json`, `data/recipes.json` (Phòng 1) và `contracts/*` (PM / Checkpoint 0).
- **Nguyên tắc Red-First:** Mọi bài test tự động chỉ được tính hợp lệ khi đã chạy kiểm chứng đột biến (mutation check): cố tình làm sai dữ liệu/logic → test phải báo **`RED`**, sửa lại đúng → **`GREEN`**.

---

## 1. Cổng Nghiệm thu 0 — Toàn vẹn Dữ liệu & Luật GDD (`Task 6.1`)

**Phụ thuộc để chạy:** `data/resources.json`, `data/biomes.json`, `data/buildings.json`, `data/recipes.json`, `data/combat.json`, `data/robots.json`, `data/waves.json`, `contracts/DATA_SCHEMA.md`.

| Mã | Hạng mục kiểm tra | Điều kiện `PASS` | Mutation Test bắt buộc (`RED` proof) | Phòng chịu trách nếu `FAIL` |
|---|---|---|---|---|
| `QA-D01` | Đủ 21 tài nguyên cơ bản | Chính xác 21 `tier: 0`, `id` duy nhất `snake_case`, tách riêng `Thiếc`/`Chì`, đủ `state` (`solid`/`liquid`/`gas`) | Xóa 1 tài nguyên gốc hoặc trùng `id` → phải `RED` | Phòng 1 (`data/`) |
| `QA-D02` | Đủ 6 Biomes & tham chiếu hợp lệ | Đủ 6 biome khớp Mục 2.2 `GDD.md`; 100% `resource_id` trong `biomes.json` tồn tại ở `resources.json` | Đổi sai 1 `resource_id` trong biome → phải `RED` | Phòng 1 (`data/`) |
| `QA-D03` | Đủ 74 mã công trình duy nhất | Chính xác 74 mã (`C1`, `K1–K9`, `V1–V14`, `M1–M16`, `D1–D8`, `T1–T11`, `W1–W9`, `R1–R6`), không trùng/thiếu | Xóa 1 mã hoặc nhân đôi `T6` thành 2 mã riêng → phải `RED` | Phòng 1 (`data/`) |
| `QA-D04` | Nguyên liệu ma (Ghost IDs) | 100% đầu vào (`recipes`, `build_cost`, `operation`, `ammo_id`, `robots`) tồn tại trong `resources.json` và có nguồn sinh ra | Gắn ID không tồn tại (vd `"ong_ap_suat"`) vào `build_cost` → phải `RED` | Phòng 1 (`data/`) |
| `QA-D05` | Nguyên liệu cụt đường (Dead-end) | 100% sản phẩm đầu ra đều được tiêu thụ ở ít nhất 1 recipe, `build_cost`, đạn, nhiên liệu, làm mát, hoặc mục tiêu cuối T3 | Thêm 1 sản phẩm trung gian không có nơi dùng → phải `RED` | Phòng 1 (`data/`) |
| `QA-D06` | Đồ thị tiến trình T0→T3 không vòng lặp chết | Reachability BFS từ 21 tài nguyên gốc + `C1` đạt 100% công trình & sản phẩm; không có phụ thuộc vòng chéo tầng (đặc biệt M1 chỉ dùng Biome 1–2) | Tạo phụ thuộc vòng `A cần B, B cần A` hoặc công trình T1 đòi nguyên liệu Biome T2 → phải `RED` | Phòng 1 (`data/`) / PM (`GDD.md`) |
| `QA-D07` | Luật cổng ≤50% cạnh | `2×2` ≤ 4 cổng; `3×3` ≤ 6 cổng; `4×4` ≤ 8 cổng (trừ ngoại lệ GDD: `C1 5×5` nhận 10–20 cổng và khớp vận chuyển `1×1`) | Tăng cổng 1 máy `2×2` lên 5 hoặc `3×3` lên 7 → phải `RED` | Phòng 1 (`data/`) |
| `QA-D08` | Cân bằng tối thiểu M1 | `K6` chạy không cần điện & lưu lượng = 35% `K3`; `K3` chạy không cần điện; sóng 1 thủ được bằng `W1` + Đá/Sắt; sóng 4 có địch bay | Đặt `K6.requires_power = true` hoặc `K6.rate != 0.35 * K3.rate` → phải `RED` | Phòng 1 (`data/`) |

---

## 2. Cổng Nghiệm thu 1 — Lõi Mô phỏng, 3 Lớp & Chống Phá Game (`Task 6.2`)

**Phụ thuộc để chạy:** `contracts/ENGINE_SPEC.md`, `contracts/SIM_API.md`, `src/sim/*` (Task 2.4), `src/combat/*` (Task 3.3).

| Mã | Kịch bản Pre-Mortem | Điều kiện `PASS` | Phòng chịu trách nếu `FAIL` |
|---|---|---|---|
| `QA-S01` | **Zero-Softlock Sa mạc** | Bản đồ không có sông/hồ → xây `K1/K2` → `M1/M2` → đặt `K6` chạy Gỗ/Than → cấp nước vào `D1` → sinh điện dương ổn định (0 cần mồi ngoài luật GDD) | Phòng 2 (`src/sim/`) / Phòng 1 (`data/`) |
| `QA-S02` | **Chống Power Death Spiral** | Lưới phát điện (`K1+K3+D1`) tách nhánh xưởng quá tải 300% qua `D4 Diode 1 chiều`: nhánh xưởng giảm tốc Brownout đúng %, nhánh phát điện giữ 100% công suất, không tắt dây chuyền | Phòng 2 (`src/sim/`) |
| `QA-S03` | **3 Lớp & Chống trộn chất lỏng** | Ống Nước (`L0`) + Ống Axit (`L0`) + Băng chuyền (`L1`) + Dây điện (`L2`) chồng/cắt nhau; đổi công thức trên máy đa công thức (`M1/M2/M3/M5`): 0 trộn chất, 0 chảy xuyên máy, 0 rơi đồ sang băng chuyền cạnh bên | Phòng 2 (`src/sim/`) |
| `QA-S04` | **Directional-Out & Máy đa đầu ra** | Xoay/lật gương máy; làm tắc 1 đầu ra của máy đa đầu ra (`K2`, `M8`, `D6`) → máy báo đầy đúng ngăn, dừng sạch không rò rỉ; gắn `V5 Overflow` hoặc `V11 Van xả` → máy hồi phục 100% | Phòng 2 (`src/sim/`) |
| `QA-S05` | **Tính tất định (Determinism) & Tốc độ Headless** | Chạy 2 lần cùng seed 10.000 tick cho state hash trùng khớp 100%; toàn bộ bộ test chạy < 10 giây | Phòng 2 (`src/sim/`) |
| `QA-C01` | **Chiến đấu M1 (5 sóng) & Thắng/Thua** | Mô phỏng 5 sóng đầu gồm địch đi bộ + bay; `T3 Cổng` mở cho Robot mình, chặn địch; `W1–W4` tiêu thụ đúng đạn/nước; `R1` sửa công trình hỏng; Core vỡ kích hoạt trạng thái Thua chuẩn xác | Phòng 3 (`src/combat/`) |

---

## 3. Cổng Nghiệm thu 2 — Chơi thử E2E, Đọc Lớp 0 & Hiệu năng M1 (`Task 6.3`)

**Phụ thuộc để chạy:** `src/render/*`, `src/ui/*` (Task 4.2), `assets/*` (Task 5.3), `QA-S*` & `QA-C*` xanh 100%.

| Mã | Hạng mục nghiệm thu | Điều kiện `PASS` | Phòng chịu trách nếu `FAIL` |
|---|---|---|---|
| `QA-E01` | Luồng người chơi mới (15 phút M1) | Chơi liền mạch từ tay trắng: `K1–K6` → băng chuyền & ống 3 lớp → `D1–D5` → Thép & Bê tông → thủ xong sóng 5 bằng `W1–W4` + `R1–R2`, 0 crash, 0 kẹt mềm | Đa phòng (chỉ định theo bước lỗi) |
| `QA-E02` | Độ dễ đọc Lớp 0 (`Tab` & Tool Ống) | Ống `L0` hiện bóng mờ ~35% dưới băng chuyền mặc định; khi chọn công cụ ống hoặc bấm `Tab` sáng 100% kèm mũi tên dòng chảy rõ ràng | Phòng 4 (`src/render/`, `src/ui/`) / Phòng 5 (`DESIGN.md`) |
| `QA-E03` | Biểu diễn cổng & trạng thái máy | Bóng mờ đặt khối hiện rõ mũi tên đầu ra xoay 4 hướng; máy đa công thức khóa chọn công thức trên Inspector; không có lỗi UI tràn khung | Phòng 4 (`src/ui/`) |
| `QA-P01` | Hiệu năng Stress Test M1 | Giữ **≥ 60 FPS** ổn định với **300 công trình + 100 vật phẩm trên băng chuyền + 50 địch** đồng thời | Phòng 4 (`src/render/`) / Phòng 2–3 |

---

## 4. Quy chuẩn Phân loại Lỗi & Bàn giao

- **`🔴 Chặn phát hành (Blocker):`** Crash, softlock, trộn chất lỏng, sai luật bất biến GDD (`≤50%` cổng, 3 lớp), vòng lặp phụ thuộc công thức, FPS < 45 ở bài test tải M1. **Bắt buộc sửa hết trước Checkpoint.**
- **`🟡 Cần sửa sớm (Major):`** Sai lệch cân bằng rõ rệt, cảnh báo UI thiếu rõ ràng, FPS 45–59, lỗi cạnh biên không chặn hoàn toàn luồng chơi.
- **`🟢 Nhỏ (Minor):`** Lỗi hiển thị nhẹ, câu chữ, đề xuất tối ưu.

Mỗi phiếu lỗi trong `qa-reports/m1-report.md` phải đủ 5 trường: **Mã & Mức độ · Phòng phụ trách · Bước tái hiện · Kết quả thực tế vs Kỳ vọng GDD · Bằng chứng (log/test case/seed)**.

---

## 5. Cảnh báo Pre-Mortem Sớm phát hiện khi kiểm duyệt `GDD.md` & `tasks/plan.md` (Gửi PM trước khi Phòng 1 chốt `data/*.json`)

> Ghi nhận độc lập từ rà soát tĩnh `GDD.md` v1.0 & `tasks/plan.md` nhằm tránh `FAIL` hàng loạt ngay khi chạy `Task 6.1`.

1. **🔴 Rủi ro chặn M1 — Thiếu nguồn `Lưu huỳnh` cho `Ắc quy` ở M1 (2 Biomes):**
   - **Bằng chứng:** `tasks/plan.md` & `tasks/todo.md` chốt M1 chỉ có 2 Biomes (`Đồng bằng & Rừng` + `Đồi đá & Mỏ sâu`) nhưng bao gồm `D3` (Pin), `R1`, `R2` (Robot T1) và `T4` (Mìn). Trong `GDD.md`, `D3/R1/R2` đòi **`Ắc quy`** (`M5: Chì + Axit`, mà `Axit` cần **`Lưu huỳnh`** ở Biome 5 Vành đai Núi lửa — phạm vi M2); `T4` đòi `Thuốc súng` (T2) hoặc `Nhựa` (T2); `R1` vận hành bằng `Xăng / Pin`.
   - **Hệ quả nếu không chốt trước:** Bài test `QA-D06` (reachability M1) sẽ lập tức báo **`RED`** vì không thể chế `D3`, `R1`, `R2`, `T4` trong bản đồ 2 Biomes M1.
   - **Đề xuất lên PM / Phòng 1:** Quyết định rõ 1 trong 2 phương án trong `GDD.md` / `data/`: (a) cho công thức `Ắc quy` T1 dùng `Muối`/`Than` hoặc bổ sung mỏ `Lưu huỳnh` phụ ở Đồi đá; hoặc (b) thay chi phí xây M1 của `D3/R1/R2/T4` về nguyên liệu T0–T1 có sẵn ở Biome 1–2 (vd `Chì + Đồng + Thủy tinh` / `Than + Nhựa cây`).

2. **🔴 Rủi ro chặn `Zero-Softlock Sa mạc` — Chi phí xây `K6` đòi `Đồng thanh`:**
   - **Bằng chứng:** `GDD.md` Bảng 1 ghi `K6 Giếng khoan nước ngầm` tốn `Sắt + Gạch + Đồng thanh`. Để có `Đồng thanh` cần `Quặng Thiếc` (mỏ cứng → cần `K4` dùng điện) + `M3 Lò cao` (cần điện). Nếu bản đồ sa mạc không có nước mặt, người chơi buộc phải bắc cầu qua `D5 Nguồn mồi thụ động` (rất thấp) để cấp điện chạy cả `K4` + `M3` (và cần có mỏ `Thiếc` gần đó) trước khi xây được `K6`.
   - **Đề xuất lên PM / Phòng 1:** Đảm bảo `data/buildings.json` hoặc cân bằng `K6` cho phép khởi động sa mạc sạch (ví dụ đổi `Đồng thanh` của `K6` thành `Đồng thỏi`, hoặc xác nhận quy trình mồi `D5 → K4/M3 → K6` là chủ ý và đảm bảo đủ công suất `D5` trong test `QA-S01`).

3. **🟡 Rủi ro Nguyên liệu ma (`Ghost IDs`) từ tên vật phẩm chưa phân tách trong `GDD.md`:**
   - **Bằng chứng:** Một số công trình ghi chi phí xây là **`Ống`** (`K5`, `K8`, `M12`) hoặc **`Ống áp suất`** (`W5`, `R5`) — đây là mã công trình (`V8`, `V13`), không nằm trong danh sách tài nguyên chế tạo; ngoài ra từ **`Sắt`**, **`Đồng`**, **`Thủy tinh`**, **`Xăng`** dùng xen kẽ giữa quặng/thỏi/tên rút gọn (`Nhiên liệu lỏng` vs `Xăng`).
   - **Đề xuất lên PM / Phòng 1:** Khóa danh sách `resource_id` duy nhất trong `contracts/DATA_SCHEMA.md` và quy đổi `Ống` / `Ống áp suất` thành tài nguyên chế tạo cụ thể (hoặc định nghĩa rõ thành phần bán thành phẩm) để tránh `FAIL` tại `QA-D04`.

4. **🟡 Rủi ro Đếm 74 mã công trình với công trình 2 kích thước:**
   - **Bằng chứng:** `D2`, `T6`, `T7`, `T10` trong `GDD.md` có 2 cỡ `1×1 / 2×2`.
   - **Đề xuất lên PM / Phòng 1:** Thống nhất quy ước schema trong `contracts/DATA_SCHEMA.md` (1 mã gốc với mảng `sizes: [1, 2]` hay 2 biến thể) để `QA-D03` không hiểu nhầm số lượng 74 công trình.
