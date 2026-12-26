# Danh Sách Task — Teamwork Test Người Dùng Thực Tế (`PT-01` → `PT-08`)

> **Kế hoạch nguồn:** `tasks/plan-user-playtest.md` · **Nhánh kiểm thử:** `feat/visual-overhaul`  
> **Quy tắc sắt:** Chơi bằng **chuột/phím thật qua `Input.parse_input_event()`** trên cửa sổ Vulkan thật (`1280×720` 1:1), **TUYỆT ĐỐI KHÔNG** gọi API nội bộ `SimWorld`/`MainGame` trong suốt Wave 1–2.

---

## Wave 1: Xây Dựng & Tự Kiểm Bộ Điều Khiển Người Chơi Mù Hộp Đen (`dept-6`)

### Task PT-01: Xây dựng `tests/player_bot_bridge.gd` (Cầu nối Input Thật + Chụp Ảnh + Telemetry)
- **Phụ trách:** **`dept-6` (Phòng 6 · QA & Verification)**
- **Mô tả:** Tạo script Godot `SceneTree` chạy trên cửa sổ Vulkan thật (KHÔNG `--headless`):
  - Nạp duy nhất `res://src/ui/main.tscn` ở độ phân giải cửa sổ `1280×720` (tỉ lệ 1:1, nằm gọn trong màn hình `1707×1067` Windows 150% DPI).
  - **Strict Black-Box:** Cấm gọi bất kỳ method nội bộ nào của `MainGame`/`SimWorld`/`CombatSystem`/`InputController`/`HUD`/`BuildBar`.
  - Đọc lệnh hàng loạt từ tệp JSON hành động (`--trace <path>` hoặc chế độ batch IPC `--session <dir>`), hỗ trợ đủ các thao tác người chơi:
    - `move(x, y)` · `click(x, y, button="left", shift=false)` · `hold_mouse(x, y, button="left", duration_s=1.0, shift=false)` · `drag(x1, y1, x2, y2, button="left", steps=12, duration_s=0.5, keys_during=[])` · `scroll(x, y, direction="up"|"down", steps=2)` · `key_tap(key)` · `key_hold(key, duration_s=1.0)` · `wait(seconds=1.0)` · `screenshot(name)`.
  - **Xử lý chuẩn 4 bẫy Godot 4.8:**
    1. Chỉ dùng **`Input.parse_input_event()`** (KHÔNG gọi kèm `push_input()`).
    2. Mọi `InputEventKey` set **cả `keycode` LẪN `physical_keycode`** (hỗ trợ đầy đủ `W,A,S,D,R,F,Q,E,T,M,V,X,C,H,Tab,Space,Escape,Shift,1..9`).
    3. Mọi `InputEventMouseButton`/`InputEventMouseMotion` set đúng **`button_mask`** & gọi `Input.warp_mouse()` đồng bộ `get_mouse_position()`, quy đổi tọa độ PNG qua `get_root().get_final_transform()`.
    4. Khi ở chế độ chờ lệnh AI giữa các đợt batch, đặt **`Engine.time_scale = 0.0`** để thế giới đóng băng hoàn toàn không bị sóng địch giết trong lúc AI xem ảnh; trả về `1.0` khi chạy lệnh.
  - Ghi log `frame_ms` (tính `p95` mỗi batch) và chụp PNG thật qua `get_root().get_texture().get_image().save_png()`.
- **Tiêu chí nghiệm thu:**
  - [x] `player_bot_bridge.gd` vượt `--check-only` 0 lỗi, 0 lời gọi API nội bộ `SimWorld`/`MainGame`.
  - [x] Xuất sạch ảnh PNG thật + file JSON telemetry `frame_ms` p95.
- **Files chạm:** `tests/player_bot_bridge.gd` · **Phạm vi:** S (1 file)

### Task PT-02: Xây dựng `tests/bot_runner.py` & Tự Kiểm Bridge (Click, Drag-L, Pan, WASD, Hotkeys)
- **Phụ trách:** **`dept-6` (Phòng 6 · QA & Verification)**
- **Mô tả:** Viết tiện ích Python `tests/bot_runner.py` (dùng Python 3.12 + Pillow 13):
  - Khởi chạy `Godot_v4.8-stable_win64_console.exe --path c:\MInd --script res://tests/player_bot_bridge.gd -- ...`, gom trọn `STDOUT` & `STDERR` của Godot ra file log.
  - Tự động vẽ bản sao ảnh có **lưới thước tọa độ mỗi `64px` (`*_ruler.png`)** lên ảnh chụp (không chạm vào game!) để AI nhìn tọa độ `(x, y)` chính xác 100% trong 1 lượt.
  - Tự động tính **RMS pixel-diff** giữa ảnh trước và sau mỗi thao tác; gắn cờ `[SUSPECT_DEAD_CLICK]` nếu `RMS < 0.5` sau lệnh Click/Drag/Key.
  - Tự kiểm (smoke test) 1 kịch bản ngắn: mở Title → click nút `"Chơi Chiến Dịch"` → giữ `D` 0.6s → kéo chuột phải pan camera → nhấn `Tab` → kiểm chứng `RMS > 2.0` ở mọi bước và `STDERR` = 0 lỗi!
- **Tiêu chí nghiệm thu:**
  - [x] Bridge smoke test chứng minh click thật vào nút UI, `WASD`, pan chuột phải, và phím toggle `Tab` đều có phản hồi hình ảnh thật (`RMS > 2.0`, 0 double-fire, 0 `STDERR`).
- **Dependencies:** PT-01
- **Files chạm:** `tests/bot_runner.py`, `qa-reports/playtest/smoke/*` · **Phạm vi:** S

---

## Wave 2: Chạy 2 Phiên AI Đóng Vai Người Chơi Thật (Tuần Tự Trên 1 Cửa Sổ Vulkan)

### Task PT-03: Playtest Persona A — Người Chơi Mới Chiến Dịch (Title → Đào Tay → Dây Chuyền → Chiến Đấu → Save/Load)
- **Phụ trách:** **`dept-6` (Phòng 6 · QA & Verification)** *(đóng vai Người chơi mới — KHÔNG đọc `src/` để đoán cách chơi, chỉ nhìn ảnh `*_ruler.png`!)*
- **Mô tả:** Thực hiện trọn 7 chặng của Persona A trong `plan-user-playtest.md §4` bằng các đợt 5–10 hành động (~12–16 ảnh chụp), lưu toàn bộ vết vào `qa-reports/playtest/traces/trace_persona_a.json`:
  1. Bấm chuột vào `"Chơi Chiến Dịch (Sinh Tồn)"` trên `MainMenu`.
  2. Bay `WASD` tới mỏ quặng gần nhất & giữ chuột trái đào tay → soi ảnh xác nhận số tài nguyên trên HUD tăng thật.
  3. Chọn `K1` đặt lên mỏ → chọn `V1` kéo đường chữ L (`R`/`F`) nối về `C1 Core` → đợi & soi ảnh thấy vật phẩm chạy vào Core.
  4. Đặt `M1` → click chuột vào `M1` mở `Inspector` → bấm chọn công thức → nhấn `Tab` kiểm tra chế độ X-Ray Lớp 0.
  5. Nhấn `[T]` mở Cây công nghệ / Cơ sở dữ liệu Lõi → thử tương tác → đóng `[T]`.
  6. Xây `T1b` + `W1` → bấm nút **`Gọi Sóng`** → dùng `[Q]`/`[E]`/`Shift+LMB` bắn hỗ trợ bằng Drone → soi ảnh giao tranh thật.
  7. Bấm `[⚙]` → **`Lưu game`** → **`Về Menu chính`** → **`Tiếp Tục (Load Save)`** → đối chiếu ảnh trước & sau Load.
- **Tiêu chí nghiệm thu:**
  - [x] Đủ 7 chặng có ảnh `*_ruler.png` đã soi trực tiếp qua `read_file`, log `STDERR`, bảng RMS pixel-diff, và tệp `trace_persona_a.json` phát lại được.
  - [x] Mọi lỗi hoặc điểm gây bối rối người chơi được ghi thành phiếu lỗi cụ thể kèm bằng chứng (`screenshot + trace step + RMS/stderr`).
- **Dependencies:** PT-02
- **Files chạm:** `qa-reports/playtest/persona_a/*`, `qa-reports/playtest/traces/trace_persona_a.json` · **Phạm vi:** M

### Task PT-04: Playtest Persona B — Phá Giao Diện, Tactical Pause, Phá Nhà 70%, RTS Box-Select & Launcher
- **Phụ trách:** **`dept-6` (Phòng 6 · QA & Verification)** *(đóng vai Người chơi phá UI/UX — chạy SAU khi PT-03 đóng cửa sổ Vulkan!)*
- **Mô tả:** Thực hiện trọn 5 chặng của Persona B trong `plan-user-playtest.md §4`, lưu vết vào `qa-reports/playtest/traces/trace_persona_b.json`:
  1. Thử **Tactical Pause (`Space`)**: tạm dừng → pan/zoom camera → xếp hàng chờ xây 2–3 khối → thả `Space` → xác nhận Drone bay xây.
  2. Thử **Phá công trình (`X`)**: phá công trình vừa xây → soi HUD xác nhận hoàn ~70% tài nguyên & ô đất trống.
  3. **Spam Modal & Input Stress:** mở/đóng liên tiếp `T → Esc`, `M → M`, `[⚙] → Cài đặt → bật/tắt Glow & Shake → Đóng`, click chuột phải ngắn rồi rê chuột → kiểm tra 0 kẹt `input_blocked`, 0 trôi camera ảo.
  4. **RTS Box-Select:** vào Sandbox từ `MainMenu` → tạo Robot → kéo khung khoanh chuột trái chọn quân + chuột phải chỉ điểm di chuyển/tấn công → soi ảnh xác nhận khung chọn, bộ đếm HUD & di chuyển thật.
  5. **Kiểm tra Launcher thật:** chạy thử `PlayMInd.bat` 4 giây, xác nhận tiến trình `Godot_v4.8-stable_win64.exe` lên sạch không crash rồi đóng gọn.
- **Tiêu chí nghiệm thu:**
  - [x] Đủ 5 chặng có ảnh chụp đã soi bằng `read_file`, log `STDERR`, bảng RMS diff và tệp `trace_persona_b.json`.
- **Dependencies:** PT-03 (chạy tuần tự trên 1 cửa sổ Vulkan)
- **Files chạm:** `qa-reports/playtest/persona_b/*`, `qa-reports/playtest/traces/trace_persona_b.json` · **Phạm vi:** M

### Task PT-05: Tổng Hợp Báo Cáo Chơi Thử Độc Lập (`qa-reports/user-playtest-report.md`) & Cổng Kiểm Duyệt Bằng Chứng
- **Phụ trách:** **`dept-6`** viết báo cáo · **PM** kiểm duyệt bằng chứng
- **Mô tả:** Tổng hợp toàn bộ phát hiện từ Persona A & Persona B thành `qa-reports/user-playtest-report.md` gồm:
  - Phân loại nghiêm ngặt: **`🔴 Blocker`** (không chơi tiếp được / dead-click / crash / mất Save) · **`🟡 Major`** (gây rối UX / che nút / lỗi hiển thị rõ như ô vuông trắng VFX / kẹt phím) · **`🟢 Polish`** (góp ý tinh chỉnh nhỏ).
  - **Luật chống nịnh:** Mọi mục (dù PASS hay FAIL) đều gắn ảnh bằng chứng + bước trong JSON trace + `RMS diff` + `frame_ms p95` + `STDERR`. Ghi rõ phần giới hạn AI không đo được (âm thanh, độ cuốn lâu dài).
- **Tiêu chí nghiệm thu:**
  - [x] 100% phiếu lỗi đều chỉ rõ đúng phòng sở hữu theo `AGENTS.md` và có bước tái hiện bằng lệnh phát lại trace.
- **Dependencies:** PT-04
- **Files chạm:** `qa-reports/user-playtest-report.md` · **Phạm vi:** S

---

## Wave 3: Sửa Dứt Điểm Lỗi Người Chơi, Phát Lại Trace Nghiệm Thu & Bàn Giao

### Task PT-06: Sửa Các Lỗi Người Chơi `🔴 Blocker` & `🟡 Major` Đã Có Bằng Chứng
- **Phụ trách:** Các phòng sở hữu đúng thư mục theo kết quả `PT-05` (**`dept-4a`** cho `src/render/`, **`dept-4b`** cho `src/ui/`, **`dept-5`** cho `assets/` — chỉ gọi phòng nào thật sự có lỗi; **cấm `dept-6` tự sửa `src/`**).
- **Mô tả:** PM giao phiếu lỗi chi tiết từ `qa-reports/user-playtest-report.md` cho đúng phòng sửa dứt điểm (bao gồm cả các lỗi hiển thị thực tế nếu Persona A/B tái hiện được như hạt vuông trắng ở `VfxManager`, icon `BuildBar` quá tối, hay dead-click / kẹt phím). Nếu Wave 2 phát hiện `0` lỗi `🔴/🟡`, đánh dấu `PT-06` là `SKIPPED (0 defects)`.
- **Tiêu chí nghiệm thu:**
  - [x] Mọi lỗi `🔴` và `🟡` trong `user-playtest-report.md` đều có bản vá sạch trong đúng thư mục sở hữu.
- **Dependencies:** PT-05
- **Files chạm:** Tùy theo phiếu lỗi được xác nhận · **Phạm vi:** S–M

### Task PT-07: Phát Lại JSON Trace (`Replay Verification`) & Chạy Lại Bộ Test Hồi Quy Toàn Dự Án
- **Phụ trách:** **`dept-6` (Phòng 6 · QA & Verification)**
- **Mô tả:**
  1. Phát lại tự động **đúng 2 tệp vết `trace_persona_a.json` & `trace_persona_b.json`** qua `tests/bot_runner.py`, chụp ảnh hậu-sửa và soi trực tiếp bằng `read_file` để chứng minh 100% lỗi `🔴/🟡` đã biến mất.
  2. Chạy lại toàn bộ cổng hồi quy: `validate_visuals.py --scope all`, `validate_data.ps1 -RunMutationCheck`, `src/sim/self_check.gd` (`29/29`), `tests/run_tests.gd` (`>= 207 PASS`, `QA-P01 < 10 ms/tick`), `--check-only`.
  3. Cập nhật kết quả Re-Playtest vào `qa-reports/user-playtest-report.md` & `tasks/dept-06-qa-verify.md`.
- **Tiêu chí nghiệm thu:**
  - [x] Cả 2 replay trace `PASS`, `0` lỗi `🔴`, `0` lỗi `🟡`, `0` lỗi `STDERR`, toàn bộ 207+ bài test hồi quy xanh 100%.
- **Dependencies:** PT-06
- **Files chạm:** `qa-reports/user-playtest-report.md`, `qa-reports/playtest/replay/*`, `tasks/dept-06-qa-verify.md` · **Phạm vi:** S

### Task PT-08: Cập Nhật Nhật Ký, `README.md`, Commit & Push `feat/visual-overhaul`
- **Phụ trách:** **PM (Ban Quản lý Dự án / Coordinator)**
- **Mô tả:** Cập nhật `tasks/user-playtest-tasks.md` (`[x]`), `.agents/PROJECT_MEMORY.md`, bổ sung mục hướng dẫn chạy bộ Playtest người chơi vào `README.md`, commit gọn các tệp test/sửa lỗi/báo cáo (tránh rác tạm), và `git push origin feat/visual-overhaul`.
- **Tiêu chí nghiệm thu:**
  - [x] `git status` sạch (`working tree clean`), đã push thành công lên `origin/feat/visual-overhaul`, giữ nguyên vẹn `main` (`58fb7bf`) và `feat/mindustry-overhaul` (`1466609`).
- **Dependencies:** PT-07
- **Files chạm:** `tasks/user-playtest-tasks.md`, `.agents/PROJECT_MEMORY.md`, `README.md` · **Phạm vi:** XS
