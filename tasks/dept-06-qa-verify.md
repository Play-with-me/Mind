# Task Board — Phòng 6: QA & Verification (`tests/`, `qa-reports/`)

- **Phạm vi sở hữu:** Toàn bộ tệp trong `tests/` và `qa-reports/`. **Không sửa mã nguồn sản phẩm (`src/`, `data/`, `assets/`)** — khi phát hiện lỗi phải lập phiếu lỗi rõ tái hiện để PM giao đúng phòng sửa.
- **Nguồn sự thật cần đọc:** `AGENTS.md`, `GDD.md` (đặc biệt Mục 5 Pre-Mortem Guardrails), `contracts/*`.
- **Trạng thái:** `🟢 CỔNG NGHIỆM THU CHẶNG 2 (UI v5.1) PASS / GO — 221/221 run_tests PASS (5.045 ms/tick), 190/190 validate_visuals PASS, 43/43 syntax PASS, 12/12 ui_audit_v5_after PASS (0 overlap, 0 clip, 100% WCAG AA, STDERR = 0)`

---

## Task 6.1: Bộ Kiểm tra Tự động Toàn vẹn Dữ liệu & Luật GDD

**Description:** Viết bộ test tự động kiểm tra toàn bộ `data/*.json` ngay khi Phòng 1 bàn giao, đảm bảo không còn lỗi nguyên liệu ma, nguyên liệu cụt đường, vi phạm tỷ lệ cổng ≤50%, hay khóa chết tiến trình T0→T3.

**Acceptance criteria:**
- [x] Tự động kiểm tra đủ 21 tài nguyên cơ bản + 74 mã công trình duy nhất (và 81 biến thể tách rõ 7 cặp đôi `V8/T1/T4/D2/T6/T7/T10 a/b`).
- [x] Tự động kiểm tra đồ thị phụ thuộc công thức: mọi nguyên liệu đầu vào đều đạt được từ 21 tài nguyên gốc theo thứ tự tầng `T0 → T1 → T2 → T3` (phát hiện ngay nếu có vòng lặp phụ thuộc chéo tầng).
- [x] Tự động kiểm tra mọi công trình `2×2` dùng ≤4 cổng, `3×3` dùng ≤6 cổng (`ports_used <= (size * 4) / 2` trừ `size == 1` vận chuyển & `C1`).

**Verification:**
- [x] Chạy test trên dữ liệu thật báo `PASS`, và thử cố tình làm hỏng 1 công thức để chắc chắn test bắt được lỗi (`RED`) qua `-RunMutationCheck` (5/5 đột biến in-memory bắt đúng `RED`, không sửa đĩa).

**Dependencies:** Task 1.2, Task 1.3

**Files likely touched:**
- `tests/validate_data.ps1`
- `tests/run_tests.gd`

**Estimated scope:** Small (1–2 files)

---

## Task 6.2: Bộ Test Tích hợp Lõi Mô phỏng & Chống Phá Game (Pre-Mortem M1)

**Description:** Viết các kịch bản kiểm thử headless cho `src/sim/` và `src/combat/` đánh thẳng vào 5 rủi ro chí mạng trong Mục 5 `GDD.md`.

**Acceptance criteria:**
- [x] **Test Zero-Softlock Sa mạc:** Khởi đầu không có sông/hồ → xây `K6` chạy gỗ/than → cấp nước `D1` → tạo điện thành công (`PASS`).
- [x] **Test Chống Power Death Spiral:** Tạo nhánh tiêu thụ quá tải 300% sau `D4 Diode` → nhánh phát điện `D1+K4` vẫn chạy 100%, không chết dây chuyền (`PASS`).
- [x] **Test 3 Lớp & Chống trộn chất:** Xếp ống Nước + ống Axit + băng chuyền cắt nhau (`V4`, `V6`, `V5`, `V11`, `V8b`, `V8a`) → 0 trộn chất lỏng, 0 rơi đồ sang băng chuyền kế bên (`PASS`).
- [x] **Test Sóng địch M1:** Mô phỏng Flow-Field, `T3`, `T4a`, `T4b`, `T5`, `W1`, `W2`, `W4`, `R1/R2`, RTS + điều kiện Thắng/Thua khi vỡ Core (`111 PASS / 0 FAIL`).

**Verification:**
- [x] Toàn bộ test chạy tự động trong <10 giây và xuất báo cáo rõ ràng (`111 PASS / 0 FAIL` trong `tests/run_tests.gd`, `28 PASS / 0 FAIL` trong `src/sim/self_check.gd`).

**Dependencies:** Task 2.4, Task 3.3

**Files likely touched:**
- `tests/sim_pre_mortem.test.*`
- `tests/combat_m1.test.*`

**Estimated scope:** Medium (2–3 files)

---

## Task 6.3: Nghiệm thu Chơi thử Toàn luồng M1 & Báo cáo Checkpoint 1

**Description:** Chạy kiểm thử end-to-end bản dựng M1 (kết nối đủ Data + Sim + Combat + UI/Render + Art/Audio), đo FPS, kiểm tra độ dễ đọc của chế độ Lớp 0 (`Tab`), và xuất báo cáo nghiệm thu chuẩn cho PM & Sếp.

**Acceptance criteria:**
- [x] Kiểm thử đủ luồng tích hợp Data + Sim + Combat + UI/Render (`main.tscn` 9 subsystem) + Save/Load + Art/Audio (`81/81` PNGs).
- [x] Đo hiệu năng: benchmark 300 công trình + 50 địch x 60 ticks (`4.941 ms/tick`, đạt ngưỡng `< 10.0 ms/tick`).
- [x] Xuất `qa-reports/m1-report.md` phân loại lỗi rõ `🔴 Chặn phát hành / 🟡 Cần sửa sớm / 🟢 Nhỏ` kèm bước tái hiện và xác nhận đóng toàn bộ lỗi ở Re-Gate.

**Verification:**
- [x] Báo cáo hoàn chỉnh không còn lỗi `🔴` hay `🟡` (`0 Blocker / 0 Major`), sẵn sàng PM đề xuất Sếp duyệt Checkpoint 1.

**Dependencies:** Task 4.2, Task 5.3, Task 6.2

**Files likely touched:**
- `qa-reports/m1-report.md`

**Estimated scope:** Small (1 file)

---

## Yêu cầu lên PM / Nhật ký bàn giao

### Bàn giao `UI Audit v5.1 · Chặng 2 · Cổng Nghiệm Thu Toàn Diện (Gate 1)` (`🟢 PASS / GO — 0 🔴 Blocker / 0 🟡 Major / 0 STDERR`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `UI v5.1 — Chặng 2 Gate` (`feat/earthy-diorama`)
- **Files đã tạo/sửa (đúng phạm vi `tests/*`, `qa-reports/*`, `tasks/dept-06-qa-verify.md`):**
  - `c:\MInd\tests\capture_visual_slice.gd` (bổ sung `linear_to_srgb()` khi `hdr_2d == true` + `-- --slice ui_audit_v5_after`).
  - `c:\MInd\qa-reports\screenshots\ui_audit_v5_after\01..09*.png` (`12` ảnh PNG sRGB chuẩn) + `ui_metrics.json`.
  - `c:\MInd\qa-reports\ui-audit-v5-1-after-report.md` (báo cáo đối chiếu Trước/Sau `Rect2`, `%` che màn hình, WCAG 2.1 pixel thật).
  - `C:\Users\kyuu4\.gemini\antigravity\scratch\teamwork\8d791859-1b1a-48a8-a97c-80cff179f0b9\.agents\teamwork\orchestrator_r1\GATE_RESULT.md` (Gate 1 chính thức).
- **Kết quả toàn bộ cổng kiểm tra:**
  - `godot --headless --path c:\MInd --import` → **Exit `0`**
  - `python c:\MInd\tests\validate_visuals.py --scope art_lock_earthy` → **Exit `0` (`190/190 PASS, 0 errors, 0 warnings`)**
  - `powershell -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` → **Exit `0` (`54/21/6/81/40/26`, `5/5` RED-proof)**
  - `godot --headless --path c:\MInd --script res://src/sim/self_check.gd` → **Exit `0` (`29/29 PASS`)**
  - `godot --headless --path c:\MInd --script res://tests/run_tests.gd` → **Exit `0` (`221 passed, 0 failed`, `QA-P01 = 5.045 ms/tick`)**
  - `--check-only` (`43` file `.gd` trong `src/` + `tests/`) → **`SYNTAX_CHECKED=43 SYNTAX_FAIL=0`**
  - `--slice ui_audit_v5_after` → **Exit `0`**, `12/12` PNG + `ui_metrics.json`, **`STDERR = 0 bytes`**.
- **Xác nhận soi 12/12 ảnh (`MediaResolution="high"`) & WCAG 2.1:**
  - `0` tràn đáy `BuildBar` (`96.0 px`, `y+h=1074 <= 1080` & `714 <= 720`), `0%` chồng `SystemPopover ↔ Minimap` (`10px` khe), `TechTree` có `Backdrop` & `0` đụng Top HUD ở `720p`, `Kho` `640px` 2 cột `0` cắt chữ, `MainMenu` B-Hybrid `38/62` (`42/58` @ `720p`), `Settings` `HSlider`/`CheckBox` sạch, `Inspector` có thanh tiến độ + công thức chọn rõ, **`0` mẫu fail WCAG AA (`4.85–14.05:1`)**.

### Bàn giao `UI Audit v5 · Chặng 1 · Kiểm Định Bố Cục, Pixel/WCAG 2.1 & Đối Chiếu Chuẩn Ngành` (`🟢 HOÀN TẤT CHẶNG 1 — Chờ Sếp/PM chốt Chặng 2`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `UI Audit v5 — Chặng 1` (`feat/earthy-diorama`)
- **Files đã tạo/sửa (đúng phạm vi `tests/*`, `qa-reports/*`, `tasks/dept-06-qa-verify.md`):**
  - `c:\MInd\tests\capture_visual_slice.gd` (bổ sung `-- --slice ui_audit_v5` chụp tuần tự 12 ảnh Vulkan thật + xuất `ui_metrics.json`, giữ nguyên 100% các slice cũ).
  - `c:\MInd\qa-reports\screenshots\ui_audit_v5\01..09*.png` (`12` ảnh PNG thật `1920×1080` & `1280×720`) + `ui_metrics.json`.
  - `c:\MInd\qa-reports\screenshots\ui_audit_v5\mockup_v5_1_proposal.png` (bảng so sánh trực quan `1920×1080` đề xuất `MainMenu B-Hybrid` + `Gameplay 1280×720 v5.1` dùng sprite thật & bảng màu WCAG AA/AAA).
  - `c:\MInd\qa-reports\ui-audit-vs-references.md` (báo cáo chốt Chặng 1 tổng hợp số liệu từ `dept-6`, `dept-4b`, `dept-5-art` + kế hoạch Chặng 2 & ma trận bảo toàn `tests/run_tests.gd`).
  - `C:\Users\kyuu4\.gemini\antigravity\scratch\teamwork\8d791859-1b1a-48a8-a97c-80cff179f0b9\.agents\teamwork\orchestrator_r1\messages\dept6_measurements.md` (số đo chi tiết `Rect2`, `%` che màn hình, WCAG 2.1 raw & sRGB).
- **Tóm tắt kiểm chứng:**
  - Lệnh Vulkan `--slice ui_audit_v5`: `ExitCode = 0`, `STDOUT = 1476 bytes`, **`STDERR = 0 bytes`**.
  - Kiểm chứng toán học `viewport/hdr_2d = true` (`#363B42 → #090B0E`, `#C69B53 → #905416`); ngay cả trong sRGB thật vẫn rớt WCAG AA trên `panel_cyber`/`btn_cyber_active` (`3.11–4.41:1`).
  - Chốt **Phương án B-Hybrid** (tránh tạo `SimWorld` lúc boot để giữ 100% bất biến `world == null` của test `P2/G2`, tách `103` icon cũ sang ticket `ED-07`) + `7` lỗi `🔴 High` sẵn sàng triển khai Chặng 2.

### Bàn giao `Task JX-05 · CỔNG GATE 0++ Ultra-HD 128×128 px/ô + Junctions Showcase QA` (`🟢 GO — 0 lỗi cứng / 0 warn / 0 STDERR`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `JX-05` (`feat/cyber-overhaul`)
- **Files đã tạo/sửa (đúng phạm vi độc quyền):**
  - `c:\MInd\tests\validate_visuals.py` (thêm `--scope gate0_jx128` strict `4× POT`, `ALPHA_FRINGE == 0`, emissive `<= 5.0%`, `mipmaps=true`, `0` cache `.import`, `assets/ <= 45.0 MB`; cập nhật `--scope all` tương thích `{1×, 2×, 4×}`).
  - `c:\MInd\tests\capture_visual_slice.gd` (thêm & đặt mặc định `-- --slice gate0_jx128`, dựng showcase `V1` 6 dáng + `V1_dock`, `V4`, `V5` filter, `V6` bridge 3 ô, `V7` unloader, `V8b` cong + `V9` + xung đột `water`/`crude_oil` `#F43F5E`, `T1b` `4×4`, `gravel_road_atlas`, `D4`; sửa `_target_zoom = 2.25` chụp đúng zoom `2.25×` thật).
  - `c:\MInd\tests\run_tests.gd` (bổ sung `_run_jx128_topology_tests()` với `14` assertions kiểm chứng `TopologyResolver` & `PA-P01` xoay tại chỗ đồng bộ `belts.slots`/`fluids.pipes`).
  - `c:\MInd\qa-reports\screenshots\gate0_jx128\jx128_{zoom_100,zoom_150,zoom_225,xray_150,720p}.png`
  - `c:\MInd\qa-reports\playtest\jx_replay_a\*` & `jx_replay_b\*`
  - `c:\MInd\qa-reports\gate0-jx128-report.md`
  - `c:\MInd\tasks\dept-06-qa-verify.md`
- **Kết quả kiểm thử:**
  - `python c:\MInd\tests\validate_visuals.py --scope gate0_jx128` → **Exit 0 (`136 checks passed, 0 errors, 0 warnings`)**.
  - `python c:\MInd\tests\validate_visuals.py --scope all` → **Exit 0 (`524 checks passed, 0 errors, 0 warnings`)**.
  - `godot --path c:\MInd --script res://tests/capture_visual_slice.gd` → **Exit 0 (`STDERR = 0`, 5/5 PNG live Vulkan)**.
  - `godot --headless --path c:\MInd --script res://tests/run_tests.gd` → **Exit 0 (`221 passed, 0 failed`, `QA-P01 = 4.116 ms/tick`)**.
  - `bot_runner.py replay` (tuần tự) → **A:** `p95 = 5.557 ms`, `dead_clicks = 1` (bước 11 lịch sử), `STDERR = 0` · **B:** `p95 = 4.539 ms`, `dead_clicks = 0`, `STDERR = 0`.
- **Góp ý nhỏ trước Wave 2:**
  1. `🟡 JX-QA-01` (`dept-5`): Gọt gọn 2 nét viền sáng góc vuông mờ ngoài đường cong của `V1_bend_r`/`V1_bend_l` (thấy rõ ở `jx128_zoom_225.png`).
  2. `🟡 JX-QA-02` (`dept-4b`): Tồn đọng `QA-SD-03` — `BuildBar` (`K2..K9`) vẫn dùng sprite `*_idle.png` tối thay vì icon UI `assets/icons/buildings/*.png`.
  3. `🟢 JX-QA-03` (`dept-4a`/`dept-5`): Huy hiệu lọc `V5` hơi nhỏ ở `1.0×` (đọc tốt từ `1.5×` trở lên).

### Bàn giao `Task SD-04 · CỔNG GATE 0+ Sharp Studio Neo-Cyber Verification` (`🟡 CONDITIONAL — 1 lỗi emissive V1 + góp ý Voronoi mỏ/UI`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `SD-04` (`feat/cyber-overhaul`)
- **Files đã tạo/sửa (đúng phạm vi độc quyền):**
  - `c:\MInd\tests\validate_visuals.py` (thêm `--scope gate0_sharp`: emissive `<= 5.0%`, `ALPHA_FRINGE == 0`, kiểm tra `V1_tread.png`, `biome_rocky_hills_{a..d}.png`, `prop_tree_{a,b}.png`, `prop_rock_a.png`, cho phép 4 vỉa quặng full-bleed opaque `0.0%` alpha, bắt buộc `deposit_wood.png` có nền alpha).
  - `c:\MInd\tests\capture_visual_slice.gd` (thêm & đặt mặc định `-- --slice gate0_sharp`, tái sử dụng helper để chụp 7 ảnh live Vulkan vào `qa-reports/screenshots/gate0_sharp/`).
  - `c:\MInd\qa-reports\screenshots\gate0_sharp\sharp_gate0_{menu_1080p,zoom_075,zoom_100,zoom_150,xray_100,combat_100,720p}.png`
  - `c:\MInd\qa-reports\playtest\sharp_replay_a\*` & `sharp_replay_b\*`
  - `c:\MInd\qa-reports\gate0-sharp-report.md`
  - `c:\MInd\tasks\dept-06-qa-verify.md`
- **Kết quả kiểm thử:**
  - `python c:\MInd\tests\validate_visuals.py --scope gate0_sharp` → **Exit 1** (`93` checks: **1 lỗi `EMISSIVE_BUDGET`** `V1_emissive.png` `316/4096 = 7.71% > 5.0%`; **`0 ALPHA_FRINGE`**, `player_drone_emissive` `3.62%` PASS, `assets/ = 13.14 MB / 45.0 MB`, `0` cache `.import`).
  - `godot --path c:\MInd --script res://tests/capture_visual_slice.gd` → **Exit 0**, **`STDERR = 0`**, xuất đủ 7 PNG live Vulkan.
  - `godot --headless --path c:\MInd --script res://tests/run_tests.gd` → **Exit 0 (`207 passed, 0 failed`, `QA-P01 = 6.654 ms/tick`)**.
  - `bot_runner.py replay` (tuần tự) → **A:** `p95 = 10.765 ms`, `dead_clicks = 1` (bước 11 lịch sử), `STDERR = 0` · **B:** `p95 = 11.267 ms`, `dead_clicks = 0`, `STDERR = 0`.
- **Yêu cầu lên PM:**
  1. `🔴 QA-SD-01` (`dept-5`): Giảm `V1_emissive.png` từ `7.71%` xuống `<= 4.5–5.0%`.
  2. `🟡 QA-SD-02` (`dept-5`): Làm dịu vân nứt Voronoi gắt trên `deposit_stone` (mạng trắng chói), `deposit_coal` (tổ ong đen), `deposit_iron_ore` (hơi rối gần `K1`), và làm mềm rìa ô giáp cỏ.
  3. `🟡 QA-SD-03` (`dept-4b`): Tồn đọng `QA-CY-04` — `BuildBar` (`K2..K9`) vẫn dùng sprite `*_idle.png` tối thay vì icon UI `assets/icons/buildings/*.png`.
  4. `🟢 QA-SD-04` (`dept-5` / `dept-4a`): `plains_forest` `L* = 20.4–21.1%` hơi dưới cận dưới `26%` spec; theo dõi thêm chi phí render `p95 ~11 ms` (so với `4.4–5.6 ms` Wave 3) khi mở rộng Wave 2.

### Bàn giao `Task CY-06 · GATE 0 Modern Cyber QA, Live Vulkan Captures & Playtest Trace Check` (`🟡 CONDITIONAL — 9 lỗi gate0_cyber + 4 góp ý UI/nền`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `CY-06` (`feat/cyber-overhaul`)
- **Files đã tạo/sửa (đúng phạm vi độc quyền):**
  - `c:\MInd\tests\validate_visuals.py` (thêm `--scope gate0_cyber` strict: `ALPHA_FRINGE == 0` lỗi cứng, `emissive_pct <= 5.5%` cho 7 `*_emissive.png`, 7 file 9-slice `assets/ui/*.png`, `bgm_menu_theme.ogg` + `bgm_industrial_calm.ogg`, 6 Cyber SFX WAVs, kiểm tra `0` `.import` trong `tools/*/_cache*`, sửa false positive `V1_idle.png` thanh ray song song cho cả `gate0_cyber` và `buildings`/`all`).
  - `c:\MInd\tests\capture_visual_slice.gd` (thêm và đặt mặc định `-- --slice gate0_cyber`, chụp 7 góc Vulkan thật vào `qa-reports/screenshots/gate0_cyber/`).
  - `c:\MInd\tests\run_tests.gd` (cập nhật assertion `V10` `VfxManager.MAX_PARTICLES <= 420` đúng `ENGINE_SPEC.md` v3.0).
  - `c:\MInd\qa-reports\screenshots\gate0_cyber\cyber_gate0_{menu_1080p,zoom_075,zoom_100,zoom_150,xray_100,combat_100,720p}.png`
  - `c:\MInd\qa-reports\playtest\cyber_gate0_replay_a\*` & `cyber_gate0_replay_b\*`
  - `c:\MInd\qa-reports\gate0-cyber-report.md`
  - `c:\MInd\tasks\dept-06-qa-verify.md`
- **Kết quả kiểm thử:**
  - `python c:\MInd\tests\validate_visuals.py --scope gate0_cyber` → **Exit 1** (`85` checks: **9 lỗi cứng** — 7 `ALPHA_FRINGE` ở `assets/ui/*.png`, `V1_emissive` `6.05%`, `player_drone_emissive` `6.66%`).
  - `python c:\MInd\tests\validate_visuals.py --scope all` → **Exit 0 (`519 checks passed, 0 errors, 0 warnings`)**.
  - `godot --path c:\MInd --script res://tests/capture_visual_slice.gd` → **Exit 0**, **`STDERR = 0`**, xuất đủ 7 PNG.
  - `bot_runner.py replay` (`trace_persona_a` / `trace_persona_b`) → **Exit 0**, **`STDERR = 0`**, `dead_clicks = 1` (A: cú click lịch sử `step 11`) / `0` (B), `frame_ms_p95 = 10.347 / 10.793 ms` (chạy song song 2 GPU process), **`0 px` UI shift**.
  - `godot --headless --path c:\MInd --script res://tests/run_tests.gd` → **Exit 0 (`207 passed, 0 failed`, `QA-P01 = 5.472 ms/tick`)**.
- **Yêu cầu lên PM trước khi chốt Wave 2:**
  1. `🔴 QA-CY-01` (`dept-5`): Xóa `4–20 px` `ALPHA_FRINGE` trên 7 texture `assets/ui/*.png`.
  2. `🔴 QA-CY-02` (`dept-5`): Hạ `V1_emissive.png` (`6.05%`) và `player_drone_emissive.png` (`6.66%`) xuống `<= 5.0–5.5%`.
  3. `🟡 QA-CY-03` (`dept-5`): Hạ sáng nền `biome_plains_forest_{a..d}.png` (đo được `L* = 50.7–51.1%` vs spec `26–42%`).
  4. `🟡 QA-CY-04` (`dept-4b`): `BuildBar` đang nạp `*_idle.png` tối thay vì `assets/icons/buildings/*.png`; giảm sáng viền 9-slice trên thẻ khóa `TechTree`/`CoreDB` và tăng tương phản chữ phụ.

### Bàn giao `Task HD-06 · GATE 0 Factorio HD Verification & Multi-Zoom Live Capture` (`🟡 CONDITIONAL — 9 MIPMAP_DISABLED + 32 ALPHA_FRINGE warnings`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `HD-06` (`feat/factorio-hd-assets`)
- **Files đã tạo/sửa (đúng phạm vi độc quyền):**
  - `c:\MInd\tests\validate_visuals.py` (thêm `--scope gate0`, kiểm tra HD PBR `>= 24` màu không áp `max_flat_ratio=0.35`, kiểm tra `ALPHA_FRINGE`, `LICENSES.md`, `assets/ <= 45 MB`, `.import` `mipmaps/generate=true`, OGG Vorbis `OggS` + 5 SFX WAV PCM 16-bit mono 44.1 kHz, chuẩn bị sẵn ngưỡng kép cho `--scope all` Wave 2, sửa false positive con lăn thép trên `V1_idle.png`).
  - `c:\MInd\tests\capture_visual_slice.gd` (chuyển mặc định sang chuỗi `gate0_hd` chụp 6 góc Vulkan thật vào `qa-reports/screenshots/gate0_hd/` gồm `0.75×`, `1.0×`, `1.5×`, `X-Ray`, `Combat`, `720p`; giữ nguyên `-- --slice final`).
  - `c:\MInd\qa-reports\screenshots\gate0_hd\hd_gate0_{zoom_075,zoom_100,zoom_150,xray_100,combat_100,720p}.png`
  - `c:\MInd\qa-reports\gate0-hd-report.md`
  - `c:\MInd\tasks\dept-06-qa-verify.md`
- **Kết quả kiểm thử:**
  - `python c:\MInd\tests\validate_visuals.py --scope gate0` → **Exit 1** (`63` checks: **9 lỗi `MIPMAP_DISABLED`**, **32 cảnh báo `ALPHA_FRINGE`**).
  - `python c:\MInd\tests\validate_visuals.py --scope all` → **Exit 1** (`517` checks: **1 lỗi `MIPMAP_DISABLED`** tại `K1_emissive.png.import`).
  - `godot --headless --check-only --script res://tests/capture_visual_slice.gd` → **Exit 0**.
  - `godot --path c:\MInd --script res://tests/capture_visual_slice.gd` → **Exit 0**, **`STDERR = 0`**, xuất đủ 6 PNG live Vulkan.
  - `godot --headless --path c:\MInd --script res://tests/run_tests.gd` → **Exit 0 (`207 passed, 0 failed`, `QA-P01 = 6.690 ms/tick`)**.
- **Yêu cầu lên PM trước khi chốt Wave 2:**
  1. `🔴 QA-HD-01` (`dept-5` / PM): Bật `mipmaps/generate=true` cho 9 `.import` mới (`K1_emissive.png.import`, `biome_plains_forest_{c,d}.png.import`, `assets/icons/buildings/{C1,K1,V1,M1,T1b,W1}.png.import`) và re-import để `validate_visuals.py --scope gate0` đạt Exit `0`.
  2. `🟡 QA-HD-02` (`dept-5`): Khắc phục viền trắng mờ `(255,255,255, 1..24)` trên 32 PNG Gate 0 (premultiply-aware downsample / alpha-bleed trong `tools/blender_forge/`).
  3. `🟡 QA-HD-03` (`dept-5`) & `🟢 QA-HD-04` (`dept-4a`): Ghi nhận cỏ `plains_forest` hơi đều / mỏ lặp lưới và emissive `M1` vẫn sáng gắt khi bật X-Ray `Tab`.

### Bàn giao `Task PT-07 · Wave 3 Replay Verification & Full Regression` (`🟢 GO — 0 Blocker / 0 Major / 0 STDERR`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `PT-07` (`feat/visual-overhaul`)
- **Files đã tạo/cập nhật:**
  - `c:\MInd\qa-reports\playtest\replay_a\*` (`25` bước, `overall_frame_ms_p95 = 5.613 ms`, `STDERR = 0`)
  - `c:\MInd\qa-reports\playtest\replay_b\*` (`13` bước, `overall_frame_ms_p95 = 4.439 ms`, `STDERR = 0`)
  - `c:\MInd\qa-reports\playtest\replay_verify_fixes\*` (`6` bước, `overall_frame_ms_p95 = 4.429 ms`, `STDERR = 0`)
  - `c:\MInd\qa-reports\playtest\replay_verify_core_rts\*` (`4` bước, `overall_frame_ms_p95 = 4.407 ms`, `STDERR = 0`)
  - `c:\MInd\qa-reports\user-playtest-report.md` (cập nhật mục 6 Re-Playtest Wave 3 + bảng đóng toàn bộ lỗi `PA-B01..03`, `PA-M01..02`, `PB-P01`)
  - `c:\MInd\tasks\dept-06-qa-verify.md` (cập nhật trạng thái & nhật ký Wave 3)
- **Kết quả kiểm thử toàn hệ thống:**
  - `python c:\MInd\tests\validate_visuals.py --scope all` → **Exit 0 (`514 checks passed, 0 errors`)**
  - `powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` → **Exit 0 (`PASS`, 5/5 mutation RED-proof)**
  - `godot --headless --path c:\MInd --script res://src/sim/self_check.gd` → **Exit 0 (`29 passed, 0 failed`)**
  - `godot --headless --path c:\MInd --script res://tests/run_tests.gd` → **Exit 0 (`207 passed, 0 failed`, `QA-P01 = 6.060 ms/tick`)**
  - `godot --headless --path c:\MInd --quit` + `--check-only` (`player_bot_bridge.gd`, `run_tests.gd`, `capture_visual_slice.gd`) → **Exit 0**
- **Trạng thái mở khóa tiếp:** **`🟢 GO`** — Sẵn sàng PM chốt **`PT-08`** (nhật ký, `README.md`, commit & push `feat/visual-overhaul`).

### Bàn giao `Task PT-03, PT-04 & PT-05 · Wave 2 Black-Box Playtest (Persona A & B)` (`🔴 NO-GO — 3 Blocker, 2 Major, 3 Polish`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `PT-03`, `PT-04`, `PT-05` (`feat/visual-overhaul`)
- **Files đã tạo/sửa:**
  - `c:\MInd\qa-reports\playtest\persona_a\*` (`25` bước / `31` ảnh `*_ruler.png`, `godot_stdout.log`, `godot_stderr.log`)
  - `c:\MInd\qa-reports\playtest\traces\trace_persona_a.json`
  - `c:\MInd\qa-reports\playtest\persona_b\*` (`13` bước / `17` ảnh `*_ruler.png`, `godot_stdout.log`, `godot_stderr.log`)
  - `c:\MInd\qa-reports\playtest\traces\trace_persona_b.json`
  - `c:\MInd\qa-reports\user-playtest-report.md` (báo cáo độc lập chống nịnh đầy đủ bằng chứng + lệnh tái lập replay + giới hạn trung thực AI)
  - `c:\MInd\tasks\dept-06-qa-verify.md` (cập nhật trạng thái & nhật ký Wave 2)
- **Tóm tắt kết quả Wave 2:**
  - **Persona A:** `4/7` chặng sạch, **`3` chặng lỗi `🔴/🟡`** (`18,474` dòng `STDERR`: `_pick_entity_at_tile` `Array` vs `Array[int]`, `BuildBar._clamp_tooltip_to_viewport` Stack Overflow `281.9 ms`, popover `[⚙]` dead-click & xuyên xuống Minimap, `C1 Core` hit-flash vuông trắng 160×160, `Kho Trung Tâm` cắt đáy ở 720p).
  - **Persona B:** `5/5` chặng + `PlayMInd.bat` hoạt động đúng (`0 STDERR`), tái xác nhận lỗi popover `[⚙]` (`PA-B03`) và thêm `PB-P01`.
- **Phân công đề xuất Wave 3 (`PT-06`):** `dept-4b` (`PA-B01`, `PA-B02`, `PA-B03`, `PA-M02`, `PB-P01`, `PA-P01/P02`) và `dept-4a` (`PA-M01`).

### Bàn giao `Task PT-01 & PT-02 · Wave 1 Bộ Điều Khiển Người Chơi Mù Hộp Đen` (`🟢 PASS — Sẵn sàng Wave 2`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `PT-01` & `PT-02` (nhánh `feat/visual-overhaul`)
- **Files đã tạo/sửa:**
  - `c:\MInd\tests\player_bot_bridge.gd` (`SceneTree` hộp đen 100% chỉ nạp `res://src/ui/main.tscn`, cửa sổ Vulkan 1:1 `1280×720`, đơn kênh `Input.parse_input_event()`, đủ `keycode` + `physical_keycode` + `unicode`, `button_mask` + `Input.warp_mouse()` + `get_final_transform()`, đóng băng `Engine.time_scale = 0.0` giữa lượt, hỗ trợ `--session` & `--trace/--out`, đủ 10 action + `frame_ms_p95` + PNG capture).
  - `c:\MInd\tests\bot_runner.py` (Python 3.12 + Pillow 13: `host`, `step`, `stop`, `replay`, log `godot_stdout.log` & `godot_stderr.log`, lưới thước `64px` `*_ruler.png`, Pillow RMS pixel-diff, cờ `[SUSPECT_DEAD_CLICK]`, `trace.json` phát lại được).
  - `c:\MInd\qa-reports\playtest\smoke\*` (`step_00..04.png`, `step_00..04_ruler.png`, `smoke_trace.json`, `godot_stdout.log`, `godot_stderr.log`).
  - `c:\MInd\qa-reports\playtest\smoke_replay\*` (`step_00..04.png`, `step_00..04_ruler.png`, `replay_results.json`, `replay_summary.json`).
  - `c:\MInd\tasks\dept-06-qa-verify.md` (cập nhật trạng thái & nhật ký Wave 1).
- **Kết quả kiểm tra cú pháp (`--check-only` & `py_compile`):**
  - `python -m py_compile c:\MInd\tests\bot_runner.py` → **Exit 0**
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --check-only --script res://tests/player_bot_bridge.gd` → **Exit 0 (0 lỗi)**
- **Bảng kết quả Smoke Test (`c:\MInd\qa-reports\playtest\smoke\`):**
  - `step 0` (`MainMenu` 1280×720): `step_00_ruler.png` — đọc tọa độ thật nút `"Chơi Chiến Dịch (Sinh Tồn)"` tại `(640, 314)`
  - `step 1` (`click(640, 314)` + `wait(0.4)`): `RMS = 30.6797`, `frame_ms_p95 = 4.407 ms`, `STDERR = 0` (`step_01_ruler.png` vào trận Chiến dịch thật)
  - `step 2` (`key_hold("D", 0.6)`): `RMS = 16.5162`, `frame_ms_p95 = 4.517 ms`, `STDERR = 0` (`step_02_ruler.png` Drone bay sang phải rõ rệt)
  - `step 3` (`drag(700, 360 -> 500, 360, "right")`): `RMS = 17.2012`, `frame_ms_p95 = 4.812 ms`, `STDERR = 0` (`step_03_ruler.png` camera pan)
  - `step 4` (`key_tap("Tab")`): `RMS = 17.6060`, `frame_ms_p95 = 19.549 ms`, `STDERR = 0` (`step_04_ruler.png` nút `Ống` sáng xanh + X-Ray Lớp 0 BẬT đúng 1 lần, không double-fire)
  - `replay` (`smoke_trace.json` → `smoke_replay\`): `4/4` bước tái lập chính xác (`RMS = 30.6971 / 16.5083 / 17.2140 / 17.6152`), `overall_frame_ms_p95 = 4.613 ms`, `dead_clicks = 0`, `STDERR = 0`, tiến trình Godot đóng gọn (`process_alive = False`).
- **Trạng thái mở khóa tiếp:** Sẵn sàng PM giao **Wave 2 (`PT-03` Persona A & `PT-04` Persona B)**.

### Bàn giao `Task V-10 & V-11 · Wave 3 Nghiệm thu Toàn hệ thống` (`🟢 PASS — 0 Blocker / 0 Major`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `Task V-10` & `Task V-11` (`feat/visual-overhaul` Wave 3)
- **Files đã tạo/sửa:**
  - `c:\MInd\tests\run_tests.gd` (bổ sung suite `_run_visual_overhaul_tests()` với 6 assertion kiểm tra `hdr_2d == true`, `FontFile` thật, `WorldEnvironment` `glow_hdr_threshold >= 1.1`, `VfxManager.MAX_PARTICLES <= 180`, `GameHUD._right_grid` 5 nút + `_system_popover`, `BuildBar` không lặp `CN[T]`, `SettingsModal` có `_chk_glow`/`_chk_shake`).
  - `c:\MInd\tests\capture_visual_slice.gd` (mở rộng luồng `-- --slice final` dựng khu nhà máy đa tầng `C1/K1/K4/V1/V3/V12/M1/M8/D1/D2a/D2b/D5/D6/T5/T11/R1/W1/W3/W4`, ao nước + hồ dung nham auto-tile, mạng ống Lớp 0 `V8a/V8b/V9/V13`, và sóng địch + `boss_juggernaut`).
  - `c:\MInd\qa-reports\screenshots\main_menu_1080p.png` (`1920×1080`)
  - `c:\MInd\qa-reports\screenshots\gameplay_base_1080p.png` (`1920×1080`)
  - `c:\MInd\qa-reports\screenshots\gameplay_xray_1080p.png` (`1920×1080`)
  - `c:\MInd\qa-reports\screenshots\gameplay_combat_1080p.png` (`1920×1080`)
  - `c:\MInd\qa-reports\screenshots\gameplay_720p.png` (`1280×720`)
  - `c:\MInd\qa-reports\visual-overhaul-report.md` (báo cáo nghiệm thu Trước/Sau + bảng kết quả toàn bộ cổng kiểm thử)
  - `c:\MInd\tasks\dept-06-qa-verify.md` (cập nhật trạng thái & nhật ký Wave 3)
- **Lệnh kiểm chứng & kết quả thực tế:**
  - `python c:\MInd\tests\validate_visuals.py --scope all` → **Exit 0 (`514 checks passed, 0 errors`)**
  - `powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` → **Exit 0 (`PASS`, 5/5 mutation RED-proof)**
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://src/sim/self_check.gd` → **Exit 0 (`29 passed, 0 failed`)**
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd` → **Exit 0 (`207 passed, 0 failed`, `QA-P01`: `313.78 ms / 60 ticks = 5.230 ms/tick`)**
  - `--check-only` trên `self_check.gd`, `run_tests.gd`, `capture_visual_slice.gd` + `godot --headless --quit` toàn dự án (`41` `.gd` files) → **Exit 0 (`0` lỗi)**
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd --script res://tests/capture_visual_slice.gd -- --slice final` → **Exit 0** (xuất 5 ảnh thật `1080p`/`720p`)
- **Kết quả soi trực tiếp 5 ảnh cuối & 4 Contact Sheets (`read_file`):** `0 🔴 Blocker`, `0 🟡 Major`, sẵn sàng PM chốt **Task V-12** (cập nhật `README.md`, `PROJECT_MEMORY.md`, commit & push GitHub).

### Bàn giao `Task V-06 · Re-Gate 0 Core Slice` (`🟢 PASS — Đạt 6/6 tiêu chí, Mở khóa Wave 2`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `Task V-06` (Re-Gate 0 `feat/visual-overhaul`)
- **Files đã cập nhật/kiểm chứng:**
  - `c:\MInd\qa-reports\screenshots\gate0_menu_1080p.png` (`1920×1080`, ghi đè sau reimport & fix)
  - `c:\MInd\qa-reports\screenshots\gate0_gameplay_1080p.png` (`1920×1080`, ghi đè sau reimport & fix)
  - `c:\MInd\qa-reports\screenshots\gate0_gameplay_720p.png` (`1280×720`, ghi đè sau reimport & fix)
  - `c:\MInd\tests\validate_visuals.py`, `c:\MInd\tests\capture_visual_slice.gd`
  - `c:\MInd\tasks\dept-06-qa-verify.md`
- **Lệnh kiểm chứng & kết quả thực tế:**
  - `python c:\MInd\tests\validate_visuals.py --scope wave1` → **Exit 0 (`PASS`, 52 checks, 0 errors)**
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd --script res://tests/capture_visual_slice.gd` → **Exit 0** (`1920×1080` & `1280×720`)
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd` → **Exit 0 (`201 passed, 0 failed`)**
- **Kết quả soi trực tiếp 3 ảnh Re-Gate 0 (`read_file`) theo 6 tiêu chí Gate 0:**
  1. 🟢 **Chữ HUD & Menu sắc nét, 0 nhòe Bloom:** `Be Vietnam Pro` + `JetBrains Mono` sắc nét tuyệt đối trên Menu, HUD, Minimap, BuildBar; 0 quầng nhòe Bloom.
  2. 🟢 **0 tràn chữ / chồng lấp UI (`1080p` & `720p`):** Cụm phải gọn 5 nút (`CN[T]`, `Ống`, `Map`, `⏸`, `⚙`), không lặp `CN [T]` trên `BuildBar`, **đã hết lỗi cắt đáy thẻ** (hiện đầy đủ `K1·2x2`..`K9·3x3`, icon `K8/K9` vừa khung `36×36`).
  3. 🟢 **6 khối Hero + `PlayerDrone`:** `C1` bát giác + `C1_top` xoay, `K1` giàn hở 4 chân thấy rõ mỏ `iron_ore` bên dưới + `K1_top` xoay, `V1` lòng tối sạch không bết chevron đôi, `M1` vỉ lửa rực sáng, `W1` + `_turret`, `T1b` vát gạch 3D, `PlayerDrone` chi tiết sắc nét.
  4. 🟢 **Bờ nước auto-tile & mỏ quặng/đạo cụ:** `water_deep` + `water_shore_n/e/s/w` sạch mượt; 5 mỏ `iron_ore/copper_ore/coal/stone/wood` + `prop_tree_a/b` & `prop_rock_a` tự nhiên.
  5. 🟢 **HDR Glow & VFX:** Thấy rõ HDR Glow cộng tính trên lõi & 4 tia chéo `C1`, lửa lò `M1`, lõi `W1`, lõi `PlayerDrone`; thấy rõ tia lửa đào vàng tại `copper_ore` và khói bốc từ `M1`.
  6. 🟢 **Regression Suite:** `run_tests.gd` xanh `201 PASS / 0 FAIL`.
- **Phụ thuộc mở khóa:** `🟢 GO` — Sẵn sàng PM mở khóa **Wave 2** (`V-07`, `V-08`, `V-09`).

### Bàn giao `Task V-06 · Gate 0 Core Slice` (`🔴 NO-GO Wave 2 — Cần sửa 1 🔴 Blocker + 1 🟡 Major`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `Task V-06` (`feat/visual-overhaul` Gate 0)
- **Files đã tạo/sửa:**
  - `c:\MInd\tests\validate_visuals.py` (Validator Python 3.12 + Pillow 13: hỗ trợ `--scope wave1|buildings|all`, kiểm tra 4 font `.ttf` > 20KB + header TTF/OTF + `OFL_LICENSE.txt`, đối chiếu `assets/MANIFEST.json`, kiểm tra `RGBA8`, `>= 6` màu opaque [`>= 4` cho `12×12 _belt`], mảng phẳng liên thông lớn nhất `<= 35%` [`<= 40%` cho `12×12 _belt`], và chặn chevron tĩnh trong lòng băng chuyền `y=10..21`).
  - `c:\MInd\tests\capture_visual_slice.gd` (`SceneTree` chạy rasterizer thật không `--headless`, chụp `gate0_menu_1080p.png`, dựng cụm nhà máy mẫu quanh `C1` [`K1` trên `iron_ore` → `V1` → `M1` đang nung → `V1` → `C1`, ao nước auto-tile, 5 mỏ Wave 1, `T1b`, `2× W1`, `PlayerDrone` đang đào `copper_ore`], chạy 90 ticks + 8 frames, chụp `gate0_gameplay_1080p.png` và resize `1280×720` chụp `gate0_gameplay_720p.png`; hỗ trợ sẵn `-- --slice final` cho V-10).
  - `c:\MInd\qa-reports\screenshots\gate0_menu_1080p.png` (`1920×1080`)
  - `c:\MInd\qa-reports\screenshots\gate0_gameplay_1080p.png` (`1920×1080`)
  - `c:\MInd\qa-reports\screenshots\gate0_gameplay_720p.png` (`1280×720`)
  - `c:\MInd\tasks\dept-06-qa-verify.md` (cập nhật trạng thái và nhật ký Gate 0).
- **Lệnh kiểm chứng & kết quả thực tế:**
  - `python c:\MInd\tests\validate_visuals.py --scope wave1` → **Exit 0 (`PASS`, 52 checks, 0 errors)**
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd --script res://tests/capture_visual_slice.gd` → **Exit 0** (xuất đủ 3 ảnh thật `1920×1080` & `1280×720`)
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd` → **Exit 0 (`201 passed, 0 failed`)**
- **Kết quả soi trực tiếp 3 ảnh thật (`read_file`) theo 6 tiêu chí Gate 0:**
  1. Chữ HUD & Menu sắc nét, 0 nhòe Bloom: **PASS** (`Be Vietnam Pro` + `JetBrains Mono` rõ nét, không nhòe).
  2. Layout HUD/BuildBar `1080p` & `720p`: **🟡 MAJOR** — Cụm trên HUD & Minimap sạch, 0 chồng lấp, cụm phải đúng 5 nút + `[⚙]`, không lặp `CN [T]`; nhưng hàng thẻ công trình ở `BuildBar` (`src/ui/build_bar.gd`) bị cắt mất dòng nhãn mã dưới đáy (`K1·2x2`...) ở cả `1080p` và `720p`.
  3. 6 khối Hero (`C1, K1, V1, M1, W1, T1b`) + `PlayerDrone`: **🔴 BLOCKER** — Trên màn hình thật vẫn hiển thị sprite **M1 cũ** (từ cache `.godot/imported/` chưa reimport; `V1` vẫn còn chevron tĩnh cũ bị vẽ chồng), chưa thấy các lớp `_top` (`C1_top`, `K1_top`).
  4. Bờ nước auto-tile, mỏ quặng & đạo cụ: **🔴 BLOCKER** — `water_deep.png`, `water_shore_*`, `deposit_*.png`, `prop_*.png` không nạp được qua `ResourceLoader.exists()` vì thiếu file `.import`, rơi về fallback hình chữ nhật thô cũ.
  5. HDR Glow & VFX: **🔴 BLOCKER (Glow)** — `VfxManager` có tia đào/hạt khói, nhưng tất cả `*_emissive.png` (`C1/M1/W1/player_drone`) chưa nạp được do thiếu `.import`, nên không có quầng sáng HDR Glow.
  6. `run_tests.gd`: **PASS** (`201 passed, 0 failed`).
- **Nguyên nhân gốc & Khuyến nghị PM điều phối trước khi mở Wave 2:**
  1. **Re-import Godot & cơ chế load PNG trực tiếp (`dept-4a` + `dept-4b` + PM):** Chạy `godot --headless --import` để cập nhật `.import`/`.godot/imported/` cho `assets/*`, ĐỒNG THỜI bổ sung fallback `Image.load_from_file(path)` → `ImageTexture.create_from_image(img)` trong `WorldRenderer._load_optional_texture()` (`src/render/renderer.gd`) và `UITheme.load_icon()` (`src/ui/ui_theme.gd`) (hoặc ưu tiên file PNG trên đĩa khi chạy dev) để không bao giờ bị cache `.ctex` cũ làm sai ảnh.
  2. **Sửa cắt đáy thẻ `BuildBar` (`dept-4b` · `src/ui/build_bar.gd`):** Tăng nhẹ chiều cao `BuildBar` (`~134–138px`) hoặc thu gọn padding dọc trong `slot_btn` (`card_vb`) để hiện đầy đủ dòng mã `K1·2x2` dưới mỗi thẻ ở cả `1080p` và `720p`.

### Bàn giao `Gate 1 Re-Gate Final` (`Task 6.2` & `Task 6.3` — `🟢 PASS`)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `Task 6.2` & `Task 6.3` (Gate 1 Re-Gate)
- **Files đã tạo/sửa:**
  - `c:\MInd\tests\run_tests.gd` (cô lập sub-test `W4 AA` bằng `destroy_entity(w1_eid)`, `destroy_entity(w2_eid)`, `projectile_manager.reset()`; bổ sung 2 assertion kiểm chứng `QA-B03` cho `MainGame.save_current_game()` và `MainGame.continue_saved_game()` dùng `seed_val`).
  - `c:\MInd\qa-reports\m1-report.md` (cập nhật kết quả Re-Gate `🟢 PASS`, đóng `QA-B01`, `QA-B02`, `QA-B03`, `QA-M01`).
  - `c:\MInd\tasks\dept-06-qa-verify.md` (cập nhật trạng thái, tick `[x]` và nhật ký).
- **Lệnh kiểm chứng & kết quả thực tế:**
  - `powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` → **Exit 0 (`PASS`, 5/5 mutation RED-proof)**
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://src/sim/self_check.gd` → **Exit 0 (`28 passed, 0 failed`)**
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd` → **Exit 0 (`111 passed, 0 failed`, `QA-P01`: `total=296.47 ms, avg=4.941 ms/tick`)**
  - Syntax check `--check-only` toàn bộ `.gd` trong `src/` và `tests/` → **`SYNTAX_CHECKED=35 SYNTAX_FAIL=0`**
- **Trạng thái lỗi:** `0 🔴 Blocker`, `0 🟡 Major`, sẵn sàng PM đề xuất Sếp duyệt **Checkpoint 1**.

### Bàn giao `Gate 1` (`Task 6.2` & `Task 6.3` — Whole-Project Integration Verification)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `Task 6.2` & `Task 6.3` (Gate 1)
- **Files đã tạo/sửa:**
  - `c:\MInd\tests\run_tests.gd` (mở rộng đầy đủ 3 suite `_run_transport_tests`, `_run_production_tests`, `_run_combat_tests`, `MainGame` UI scene instantiation, Save/Load round-trip, và benchmark `QA-P01`).
  - `c:\MInd\qa-reports\m1-report.md` (báo cáo nghiệm thu chi tiết, phân loại `🔴/🟡/🟢` + bước tái hiện + phòng phụ trách).
  - `C:\Users\kyuu4\.gemini\antigravity\scratch\teamwork\f5f6de8b-ae3e-4414-a1d8-21d141cc03a4\.agents\teamwork\orchestrator_1\GATE_RESULT.md` (kết quả Gate 1 chính thức).
  - `c:\MInd\tasks\dept-06-qa-verify.md` (cập nhật ticks & nhật ký).
- **Lệnh kiểm chứng & kết quả:**
  - `validate_data.ps1 -RunMutationCheck` → **Exit 0 (`PASS`, 5/5 mutation RED-proof)**
  - `godot --headless --path c:\MInd --script res://tests/run_tests.gd` → **Exit 1 (`FAIL`: `105 PASS / 4 FAIL`)**
- **Lỗi `🔴 Blocker` & `🟡 Major` yêu cầu PM điều phối sửa ngay:**
  1. `🔴 QA-B01` (`dept-3` · `src/combat/turrets.gd:340`): `target_layers.has(layer_val)` luôn `false` vì JSON parse số thành `float` (`[1.0].has(1) == false`). Toàn bộ tháp `W1–W9` không bắn địch.
  2. `🔴 QA-B02` (`dept-3` · `src/combat/robots.gd:651`): `target_layers.has(int(...))` luôn `false` cùng nguyên nhân trên. Toàn bộ robot chiến đấu không bắn địch.
  3. `🔴 QA-B03` (`dept-4` · `src/ui/main.gd:124,147`): `bool(world.call("save_game", ...))` và `bool(world.call("load_game", ...))` hiểu nhầm `Error.OK (0)` là `false` → UI Save báo lỗi giả và Load Save hủy bản lưu để tạo màn mới.
  4. `🟡 QA-M01` (`dept-2` · `src/sim/sim_world.gd:791`): `QA-P01` đo được `11.585 ms/tick` (`> 10.0 ms/tick`) do `_refresh_fog()` vẽ lại 300+ công trình tĩnh mỗi tick (60 Hz).

### Bàn giao `Task 6.1` (Data Integrity Validator + Headless Test Runner)
- **Phòng ban & Task:** Phòng 6 (`dept-6`) · `Task 6.1`
- **Files đã tạo/sửa:**
  - `c:\MInd\tests\validate_data.ps1` (Validator PowerShell 5.1 kiểm tra `resources.json` [54 tài nguyên, 21 gốc `tier==0`, `tin_ore`/`lead_ore` tách riêng], `biomes.json` [6 biomes, phủ đủ 21 gốc], `buildings.json` [74 `gdd_code`, 81 `building_id`, 7 cặp tách `a/b`, cổng ≤50% cạnh, `K3`/`K6` `requires_power == false` & `ratio_vs_k3 == 0.35`, chống ghost IDs], `recipes.json` [40 công thức, 0 dead-end, BFS DAG T0→T3], `tech_tree.json` [26 node, map 1-1 81 công trình], kiểm tra tùy chọn `combat/robots/waves/MANIFEST` khi tồn tại, và `-RunMutationCheck` in-memory không sửa đĩa).
  - `c:\MInd\tests\run_tests.gd` (Runner `SceneTree` headless Godot 4.8 kiểm tra nạp `res://data` 54/6/81/40/26, `init_world(42, 128x128)` đủ 6 biomes + `C1` 5×5 tại `plains_forest`, `core_try_insert` trả `0` khi đầy, `deconstruct` hoàn đúng `floor(cost * 0.70)`, xếp chồng 3 lớp `L0+L1+L2`, `PlayerDrone.CAN_ATTACK == false`, `FogOfWar` `0 -> 2 -> 1`, cùng 3 hook `_run_transport_tests`, `_run_production_tests`, `_run_combat_tests` cho `Task 6.2`).
  - `c:\MInd\tasks\dept-06-qa-verify.md` (cập nhật tick `[x]` Task 6.1 và nhật ký bàn giao).
- **Lệnh kiểm chứng & kết quả:**
  - `powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` → **Exit 0 (`PASS`)**: Dữ liệu thật đạt `Resources=54 (Base=21), Biomes=6, Buildings=81 (GDD=74), Recipes=40, TechNodes=26`; 5/5 đột biến in-memory bắt đúng `RED` (`QA-D01`, `QA-D04`, `QA-D07`, `QA-D06`, `QA-D08`).
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --check-only --script res://tests/run_tests.gd` → **Exit 0** (sạch cú pháp & kiểu GDScript 4.8; chờ `dept-2` hoàn tất đồng bộ parser JSON Task 2.2 để chạy gate tích hợp).
- **Phụ thuộc mở khóa tiếp:** Sẵn sàng chạy `tests/run_tests.gd` sau khi `dept-2` xong Task 2.2, và mở rộng `Task 6.2` khi `dept-2` (Task 2.4) & `dept-3` (Task 3.3) hoàn tất.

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
