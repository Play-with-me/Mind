# Báo Cáo Chơi Thử Độc Lập Như Người Chơi Thật (Black-Box Visual Playtest)

> **Dự án:** `MInd` (Godot 4.8 Stable · Nhánh `feat/visual-overhaul`)  
> **Phạm vi thực hiện:** Wave 1–3 (`PT-01` → `PT-07`) · Cửa sổ đồ họa Vulkan thật `1280×720` (tỉ lệ `1:1`), **không `--headless`**, **không gọi API nội bộ** (`Input.parse_input_event()` đơn kênh).  
> **Người thực hiện:** Phòng 6 · QA & Verification (`dept-6`)
> **Trạng thái cuối (Wave 3 `PT-07`):** **`🟢 PASS — 0 🔴 Blocker, 0 🟡 Major, 0 STDERR`** *(đã xác nhận qua `replay_a`, `replay_b`, `replay_verify_fixes`, `replay_verify_core_rts` và 100% cổng hồi quy)*

---

## 1. Tóm Tắt Tổng Quan (BLUF)

- **Kết luận cổng Wave 2:** **`🔴 NO-GO`** — Chưa đạt chuẩn phát hành cho tới khi sửa dứt điểm **`3 🔴 Blocker` + `2 🟡 Major`** được phát hiện trực tiếp qua thao tác chuột/phím người chơi thật (cùng `3 🟢 Polish`).
- **Vì sao unit test trước đây bỏ sót:** 207 bài unit test code và `capture_visual_slice.gd` gọi thẳng API nội bộ (`start_new_game()`, `execute_build_plan()`, `step_tick()`), nên chưa từng phát hiện lỗi runtime khi click thật lên công trình (`Inspector` chết hoàn toàn), rê chuột vào thẻ mép trái `BuildBar` (`Stack overflow` 9,225 dòng/lần), hay click popover `[⚙]` đè xuyên xuống Minimap.
- **Tổng hợp kết quả 2 Persona:**
  - **Persona A (`trace_persona_a.json`, 25 bước / 31 ảnh):** `4/7` chặng đạt sạch (`MainMenu`, đào tay, dây chuyền `K1→V1→C1`, Tech Tree & Core DB, chiến đấu Drone + Save/Load qua `[Esc]`), **`3` chặng vướng lỗi `🔴/🟡`** (`Inspector` không mở được, `BuildBar` tooltip tràn stack, popover `[⚙]` chết & xuyên xuống Minimap, `C1 Core` chớp vuông trắng, bảng `Kho Trung Tâm` cắt chữ cuối).
  - **Persona B (`trace_persona_b.json`, 13 bước / 17 ảnh + `PlayMInd.bat`):** **`5/5` chặng đạt chức năng** (`Space` Tactical Pause + zoom/pan + hàng chờ xây, phá công trình `X` hoàn đúng `70%`, spam modal `T/M/Cài Đặt` + stress RMB/WASD không kẹt `input_blocked`, RTS Box-Select + di chuyển Robot, Launcher `PlayMInd.bat` mở/đóng sạch `0 STDERR`), nhưng tái xác nhận lỗi popover `[⚙]` (`PA-B03`) và thêm `1 🟢 Polish` (`PB-P01`).

---

## 2. Bảng Bằng Chứng Chi Tiết — Persona A (`trace_persona_a.json`)

- **Lệnh tái lập toàn bộ kịch bản:**
  ```powershell
  python c:\MInd\tests\bot_runner.py replay --trace c:\MInd\qa-reports\playtest\traces\trace_persona_a.json --out c:\MInd\qa-reports\playtest\replay_a
  ```
- **Thư mục ảnh gốc:** `c:\MInd\qa-reports\playtest\persona_a\`

| Chặng | Step | Thao tác thực | Kết quả | RMS diff | frame_ms p95 | STDERR | Ảnh bằng chứng (`*_ruler.png`) |
|---|---:|---|---|---:|---:|---:|---|
| 1. Khởi động | `0` | Mở `MainMenu` `1280×720` | `PASS` | — | — | `0` | `step_00_ruler.png` |
| 1. Vào trận | `1` | Click `"Chơi Chiến Dịch (Sinh Tồn)"` `(640, 314)` | `PASS` | `30.6873` | `4.345` | `0` | `step_01_ruler.png` |
| 2. Bay Drone | `2` | Giữ `A` `1.1s` + `W` `0.45s` tới cụm mỏ | `PASS` | `18.3495` | `4.400` | `0` | `step_02_ruler.png` |
| 2. Đào tay T0 | `3` | Giữ LMB `(384, 264)` `2.6s` (đất sét `+6`) | `FAIL (STDERR)` | `4.2526` | `4.846` | **`+6`** | `step_03_ruler.png` |
| 2. Kiểm `Kho [+]` | `4` | Mở `Kho [+]` (`step_04_kho`), giữ LMB `(352, 168)` `2.6s` | `FAIL (UI/STDERR)` | `14.8235` | `5.272` | **`+6`** | `step_04_kho_ruler.png`, `step_04_ruler.png` |
| 3. Chọn & xoay `K1` | `5` | Chọn `K1` `(45, 650)`, `R` xoay `Nam`, preview `(496, 144)` | `PASS` | `5.7227` | `17.659` | `0` | `step_05_ruler.png` |
| 3. Đặt `K1`, chọn `V1` | `6` | Đặt `K1`, tab `V·Vận` → chọn `V1` `(45, 650)` | `FAIL (CRASH/LAG)` | `7.8480` | **`281.935`** | **`+9225`** | `step_06_ruler.png` |
| 3. Kéo băng chuyền L | `7` | Kéo `V1` xuống `(496, 304)`, `F`×2, `R`×3, kéo sang `(560, 304)`, chờ `4.5s` | `PASS (Polish)` | `8.2886` | `6.616` | `0` | `step_07_ruler.png` |
| 4. Thử `M1` | `8` | Tab `M·Chế`, click `M1` (thiếu đồ), `Esc`, click `(400, 352)` | `FAIL (STDERR)` | `11.7075` | `5.810` | **`+6`** | `step_08_ruler.png` |
| 4. `M2` + `Inspector` + `Tab` | `9` | Đặt `M2` `(432, 352)`, `Esc`, click `M2` (`step_09_inspector_attempt`), `Tab` | `FAIL (BLOCKER)` | `19.2600` | `6.868` | **`+6`** | `step_09_inspector_attempt_ruler.png`, `step_09_ruler.png` |
| 5. Tắt X-Ray, mở `T` | `10` | `Tab` tắt X-Ray, `T` mở `Cây Công Nghệ` | `PASS` | `25.0131` | `32.028` | `0` | `step_10_ruler.png` |
| 5. Click mép dưới tab | `11` | Click `y=62` (trượt 2px dưới mép nút `y=30..60`) | `NOTE (miss)` | `0.0684` | `43.047` | `0` | `step_11_ruler.png` |
| 5. `Core DB` & đóng | `12` | Click `"Cơ Sở Dữ Liệu Lõi"` `(290, 46)`, đóng `(1120, 46)` | `PASS (Slow)` | `31.7925` | **`195.989`** | `0` | `step_12_coredb_ruler.png`, `step_12_ruler.png` |
| 6. Đặt `T1b`, thử `W1`, `Gọi Sóng` | `13` | Đặt `T1b`, chọn `W1` `(45, 650)`, `Esc`, bấm `"Gọi Sóng"` `(676, 82)` | `FAIL (STDERR)` | `13.3661` | `7.898` | **`+9225`** | `step_13_ruler.png` |
| 6. Bật/tắt `Q` & bắn | `14–18` | Bay Bắc, `Q` Tắt/Bật, `V` Freecam + pan Bắc, `Shift+LMB` + `E` | `PASS` | `12.2454–21.6568` | `4.412–4.702` | `0` | `step_14_q_off_ruler.png`..`step_18_ruler.png` |
| 6. Giao tranh quanh `Core` | `19–20` | `Core [C]`, `V`, `S`, bắn `Shift+LMB` + `E` vào 3 địch gần Core | `PASS` | `19.3057–19.9608` | `4.645–4.829` | `0` | `step_19_ruler.png`, `step_20_ruler.png` |
| 7. Mở `[⚙]` & `hit-flash` | `21` | Bấm `[⚙]` `(1252, 26)` → Core trúng đạn chớp trắng 160×160 | `FAIL (MAJOR)` | `38.0213` | `5.572` | `0` | `step_21_ruler.png` |
| 7. Click `[⚙]` Lưu/Menu | `22–23` | Click `"Lưu Game"` `(1160, 128)` & `"Về Menu Chính [Esc]"` `(1160, 255)` | `FAIL (BLOCKER)` | `6.5776–44.3155` | `4.458–4.571` | `0` | `step_22_ruler.png`, `step_23_ruler.png` |
| 7. Save/Load qua `[Esc]` | `24–25` | `Esc` → `"Lưu Game"` `(640, 329)` → `"Về Menu Chính"` `(640, 473)` → `"Tiếp Tục"` `(640, 416)` | `PASS (UI treo)` | `20.3795–27.8256` | `4.429–4.495` | `0` | `step_24_ruler.png`, `step_25_saved_ruler.png`, `step_25_ruler.png` |

---

## 3. Bảng Bằng Chứng Chi Tiết — Persona B (`trace_persona_b.json`) + Launcher

- **Lệnh tái lập toàn bộ kịch bản:**
  ```powershell
  python c:\MInd\tests\bot_runner.py replay --trace c:\MInd\qa-reports\playtest\traces\trace_persona_b.json --out c:\MInd\qa-reports\playtest\replay_b
  ```
- **Thư mục ảnh gốc:** `c:\MInd\qa-reports\playtest\persona_b\`

| Chặng | Step | Thao tác thực | Kết quả | RMS diff | frame_ms p95 | STDERR | Ảnh bằng chứng (`*_ruler.png`) |
|---|---:|---|---|---:|---:|---:|---|
| 1. Tactical Pause & Hàng chờ | `0–2` | Vào Chiến Dịch → `Space` → `scroll` zoom + `drag` RMB pan → xếp 3× `T1b` → `Space` thả chạy `2.8s` (`Đá: 60 → 45`) | `PASS` | `13.8987–35.1335` | `4.400–5.548` | `0` | `step_00_ruler.png`..`step_02_ruler.png` |
| 2. Phá nhà `X` hoàn 70% | `3` | `X` phá 3× `T1b` → nền sạch, đá hoàn `45 → 54` (`+9 = 3 × floor(5×0.70)`) | `PASS` | `6.8555` | `4.457` | `0` | `step_03_ruler.png` |
| 3. Spam Modal & `[⚙]` | `4` | `T → Esc`, `M → M` (`step_04_map_big`), bấm `[⚙]` → `"Cài Đặt"` `(1160, 159)` (xuyên Minimap) | `FAIL (BLOCKER)` | `22.4412` | `31.755` | `0` | `step_04_map_big_ruler.png`, `step_04_ruler.png` |
| 3. `Esc → Cài Đặt` & Input Stress | `5–6` | `Esc → Cài Đặt`, tắt/bật `Shake` & `Glow` (`step_06_settings_off`), `Lưu & Đóng`, `Core [C]`, RMB ngắn + `move` + `D` `0.6s` | `PASS (Polish)` | `26.5332–34.0357` | `4.878–6.214` | `0` | `step_05_ruler.png`, `step_06_settings_off_ruler.png`, `step_06_ruler.png` |
| 4. Vào Sandbox & `R·Bot` | `7–12` | `Esc → Menu Chính → Chơi Sandbox` (popover `[⚙]` vẫn treo), đặt `R2`, `R1`, `D5`×2, `D2b` → `91/73 kW (100%)`, **`Quân: 1/10`** | `PASS` | `11.6005–27.2884` | `4.419–5.146` | `0` | `step_07_ruler.png`..`step_12_ruler.png` |
| 4. RTS Box-Select & Di chuyển | `13` | `Esc` + `drag` LMB khoanh vùng (`Đang chọn: 1`, vòng xanh) → RMB `(800, 180)` → Robot đi tới `(804, 210)` | `PASS` | `10.8712` | `4.448` | `0` | `step_13_box_selected_ruler.png`, `step_13_ruler.png` |
| 5. Launcher `PlayMInd.bat` | — | Chạy `c:\MInd\PlayMInd.bat` 4s | `PASS` | — | — | `0` | `Godot_v4.8-stable_win64` (`PID 28644`, `MInd (DEBUG)`, `Responding=True`) |

---

## 4. Danh Sách Lỗi & Đề Xuất Tinh Chỉnh (Phân Loại Theo Mức Độ)

### `🔴 Blocker` (Chặn phát hành — phải sửa trước Wave 3)

1. **`🔴 PA-B01` · Không thể click chuột vào bất kỳ công trình nào để mở `Inspector`**
   - **Phòng phụ trách:** `dept-4b` (`src/ui/input_controller.gd`)
   - **Bằng chứng & Tái hiện:** Persona A `step_03`, `step_04`, `step_08`, `step_09` (`step_09_inspector_attempt_ruler.png`). Khi đã đặt `M2` tại `(432, 352)` và bấm `Esc` thoát ghost rồi click LMB vào `M2` (hoặc click lên mỏ quặng ở `step_03`/`step_04`), `Inspector` không mở và `STDERR` xuất hiện:
     ```text
     SCRIPT ERROR: Trying to assign an array of type "Array" to a variable of type "Array[int]".
        at: InputController._pick_entity_at_tile (res://src/ui/input_controller.gd:821)
        GDScript backtrace (most recent call first):
            [0] _pick_entity_at_tile (res://src/ui/input_controller.gd:821)
            [1] _on_lmb_released (res://src/ui/input_controller.gd:472)
            [2] _unhandled_input (res://src/ui/input_controller.gd:206)
     ```
   - **Tái lập:** `python c:\MInd\tests\bot_runner.py replay --trace c:\MInd\qa-reports\playtest\traces\trace_persona_a.json --out c:\MInd\qa-reports\playtest\replay_a` (hoặc click LMB lên bất kỳ ô đất/nhà máy khi không chọn ghost).

2. **`🔴 PA-B02` · Stack Overflow đệ quy vô tận khi di chuột vào thẻ slot đầu (mép trái) trên `BuildBar`**
   - **Phòng phụ trách:** `dept-4b` (`src/ui/build_bar.gd`)
   - **Bằng chứng & Tái hiện:** Persona A `step_06` (`frame_ms_p95 = 281.935 ms`, `+9225` dòng `STDERR`) và `step_13` (`+9225` dòng `STDERR`). Khi rê/click vào slot `1` (`V1` ở tab `V·Vận` hoặc `W1` ở tab `W·Pháo`) tại `(45, 650)`, `BuildBar._clamp_tooltip_to_viewport (res://src/ui/build_bar.gd:560..572)` gọi đệ quy vô hạn chính nó (`568 ↔ 572`), sinh hàng nghìn dòng `SCRIPT ERROR: Stack overflow` + `ERROR: Stack underflow! (Engine Bug)` và gây tụt FPS nặng (`281.9 ms`).
   - **Tái lập:** Qua `trace_persona_a.json` (`step 6`, `step 13`) hoặc rê chuột vào ô số `1` của `BuildBar`.

3. **`🔴 PA-B03` · Popover nút `[⚙]` dead-click, xuyên chuột xuống Minimap phía dưới, và treo mở xuyên chuyển màn**
   - **Phòng phụ trách:** `dept-4b` (`src/ui/game_hud.gd`)
   - **Bằng chứng & Tái hiện:**
     - Persona A `step_21` (`step_21_ruler.png`), `step_23` (`step_23_saved_ruler.png`, `step_23_ruler.png`): Bấm đúng giữa `"Lưu Game"` `(1160, 128)` không lưu & không hiện thông báo; bấm đúng giữa `"Về Menu Chính [Esc]"` `(1160, 255)` không thoát ra Menu mà click xuyên xuống `BẢN ĐỒ [M]` bên dưới, tự bật `Cam: Tự do [V]` và nhảy camera ra rìa bản đồ.
     - Persona B `step_04` (`step_04_ruler.png`): Bấm đúng giữa `"Cài Đặt"` `(1160, 159)` cũng không mở `Cài Đặt` mà xuyên xuống Minimap, bật `Cam: Tự do [V]` và nhảy camera vào vùng tối.
     - Persona A `step_25_ruler.png` & Persona B `step_07_ruler.png`: Popover `[⚙]` tiếp tục treo mở sau khi quay về Menu chính rồi Load Save hoặc vào Sandbox.
   - **Tái lập:** Qua `trace_persona_a.json` (`step 21–25`) hoặc `trace_persona_b.json` (`step 4, 7`).

---

### `🟡 Major` (Lỗi hiển thị / UX rõ ràng — cần sửa trong Wave 3)

4. **`🟡 PA-M01` · Hiệu ứng `hit-flash` biến toàn bộ `C1 Core` (5×5 = 160×160 px) thành khối vuông trắng đặc**
   - **Phòng phụ trách:** `dept-4a` (`src/render/renderer.gd`)
   - **Bằng chứng & Tái hiện:** Persona A `step_21_ruler.png` & `step_22_saved_ruler.png` (`RMS = 38.0213`). Khi địch Wave 1 bắn trúng `C1 Core`, toàn bộ vùng `160×160 px` (`x=560..720, y=288..448`) bị tô trắng đặc chói mắt, che mất toàn bộ chi tiết sprite và lõi năng lượng Core.
   - **Tái lập:** Qua `trace_persona_a.json` (`step 21–22`).

5. **`🟡 PA-M02` · Bảng `Kho Trung Tâm (C1 Core · 54 Tài nguyên)` bị cắt nửa chữ hàng cuối ở `1280×720` & thiếu cuộn**
   - **Phòng phụ trách:** `dept-4b` (`src/ui/game_hud.gd`)
   - **Bằng chứng & Tái hiện:** Persona A `step_04_kho_ruler.png`. Khi mở `Kho [+]` tại `(280, 42)`, hàng tài nguyên cuối cùng tại `y=520..532` (`"Cát / Bột..."`, `"Nhựa: 0"`, `"Lõi..."`) bị cắt ngang ở đáy khung và không có thanh cuộn dọc.
   - **Tái lập:** Qua `trace_persona_a.json` (`step 4` / `step_04_kho`).

---

### `🟢 Polish` (Góp ý tinh chỉnh UX / hiệu năng nhỏ)

6. **`🟢 PA-P01` · Kéo băng chuyền `V1` ngang từ ô `V1` dọc sẵn có không tự xoay ô góc (`dept-4b` / `dept-2`)**
   - **Bằng chứng:** Persona A `step_07_ruler.png` tại `(496, 304)` — ô góc giữ hướng `v` thay vì xoay sang `>` theo nét kéo ngang mới.

7. **`🟢 PA-P02` · Mở tab `Cơ Sở Dữ Liệu Lõi` lần đầu gây khựng `195.989 ms` (`dept-4b`)**
   - **Bằng chứng:** Persona A `step_12` (`frame_ms_p95 = 195.989 ms`, so với mức nền bình thường `4.3–7.9 ms`).

8. **`🟢 PB-P01` · Ô checkbox trạng thái tắt trong `CÀI ĐẶT HỆ THỐNG` quá tối/mất viền (`dept-4b` · `src/ui/settings_modal.gd`)**
   - **Bằng chứng:** Persona B `step_06_settings_off_ruler.png` — khi bỏ tick `Rung màn hình...` và `Hiệu ứng Phát sáng HDR...`, khung vuông checkbox gần như tàng hình trên nền tối của bảng cài đặt.

---

## 5. Giới Hạn Trung Thực Của AI Playtest

Theo nguyên tắc chống nịnh (`plan-user-playtest.md §5`), AI chơi thử qua ảnh chụp màn hình **không thể thay con người đánh giá** các khía cạnh sau:
1. **Âm thanh thực tế (SFX/BGM/Mixing):** AI không nghe được loa ngoài nên chưa đánh giá được độ đã tai khi bắn pháo/nổ, âm lượng cân bằng hay có rè/cắt tiếng khi combat dày hay không.
2. **Độ mượt cảm nhận 60Hz (Micro-stutter):** Ảnh chụp rời rạc kết hợp `frame_ms p95` đo được spike lớn (`196–282 ms`), nhưng cảm giác lia chuột liên tục 60Hz không thể thay thế mắt/tay người thật.
3. **Độ cuốn và nhịp cân bằng dài hạn:** AI chỉ chơi mẫu ~15–25 bước kịch bản; nhịp độ hồi hộp, độ khó kinh tế T1→T3 và cảm giác thú vị sau 20–30 phút chơi thực tế vẫn **cần Sếp chơi thử trực tiếp ~10 phút sau khi Wave 3 sửa xong toàn bộ lỗi trên**.

---

## 6. Kết Quả Re-Playtest Wave 3 (`PT-07`)

### 6.1. Phát Lại JSON Trace (`replay_a`, `replay_b`) & Xác Minh Hậu-Sửa

| Đợt Replay | Số bước | `overall_frame_ms_p95` | `STDERR` | Ghi chú kiểm chứng |
|---|---:|---:|---:|---|
| `replay_a` (`trace_persona_a.json`) | `25` | **`5.613 ms`** | **`0`** *(giảm từ 18,474)* | `dead_clicks=2` đến từ nhánh đã thay đổi hành vi hợp lệ (`step 11` click mép `y=62` ngoài nút; `step 22` mở `[⚙] → Về Menu Chính [Esc]` đã đóng popover & mở `Menu Tạm Dừng` khiến `step 23` click ngoài vùng) |
| `replay_b` (`trace_persona_b.json`) | `13` | **`4.439 ms`** | **`0`** | `dead_clicks=0`; tại `step 04` `[⚙] → Cài Đặt` mở trực tiếp `Cài Đặt Hệ Thống` khiến các bước sau vào nhánh Menu thay vì Minimap |
| `replay_verify_fixes` (`PA-B03` & Load Save) | `6` | **`4.429 ms`** | **`0`** | Xác nhận trực tiếp `[⚙] → Lưu Game` (`"Đã lưu game thành công!"`) → `[⚙] → Về Menu Chính [Esc]` → `Về Menu Chính` → `Tiếp Tục (Load Save)` (`"Đã tải bản lưu thành công!"`, 0 treo popover) |
| `replay_verify_core_rts` (`PA-M01` & RTS) | `4` | **`4.407 ms`** | **`0`** | Xác nhận `PlayerDrone` giao tranh Wave 1 sát `C1 Core` (0 khối vuông trắng `160×160`); Sandbox `Quân: 2/4`, khoanh chuột chọn `Đang chọn: 2`, RMB hành quân qua Core |

### 6.2. Trạng Thái Đóng Lỗi Chi Tiết (Đã Soi Trực Tiếp Ảnh Hậu-Sửa)

| Mã lỗi | Mức độ | Trạng thái | Bằng chứng hậu-sửa (`*_ruler.png`, `STDERR`, `frame_ms p95`) |
|---|---|---|---|
| `PA-B01` | `🔴 Blocker` | **`CLOSED`** | `replay_a/step_09_inspector_attempt_ruler.png`: click vào `M2` mở sạch `Inspector` (`Xưởng nghiền & Sơ chế [M2] · 200/200 HP`), `STDERR = 0` (`replay_b/step_07_ruler.png` cũng mở `Nhà chính [C1]` sạch). |
| `PA-B02` | `🔴 Blocker` | **`CLOSED`** | `replay_a/step_06_ruler.png` (`frame_ms_p95 = 27.504 ms`, `STDERR = 0`) & `replay_a/step_13_ruler.png` (`frame_ms_p95 = 7.052 ms`, `STDERR = 0`): hết hoàn toàn Stack Overflow (`18,450 → 0` dòng). |
| `PA-B03` | `🔴 Blocker` | **`CLOSED`** | `replay_verify_fixes/step_01_ruler.png` (`[⚙] → Lưu Game` lưu & tự đóng popover), `replay_b/step_04_ruler.png` (`[⚙] → Cài Đặt` mở Cài Đặt, 0 xuyên Minimap), `replay_verify_fixes/loaded_clean_ruler.png` (Load Save sạch 0 treo popover). |
| `PA-M01` | `🟡 Major` | **`CLOSED`** | `replay_verify_core_rts/core_combat_1..5_ruler.png` & `replay_a/step_21_ruler.png`: không còn hiện tượng tô trắng đặc `160×160 px` che mất `C1 Core`. |
| `PA-M02` | `🟡 Major` | **`CLOSED`** | `replay_a/step_04_kho_ruler.png`: bảng `Kho Trung Tâm (54 Tài nguyên)` có thanh cuộn dọc rõ và không cắt nửa chữ hàng cuối ở `1280×720`. |
| `PB-P01` | `🟢 Polish` | **`CLOSED`** | `replay_b/step_04_ruler.png`: các checkbox trạng thái tắt trong `Cài Đặt Hệ Thống` đã có khung viền rõ nét trên nền tối. |
| `PA-P02` | `🟢 Polish` | **`IMPROVED`** | `replay_a/step_12_coredb_ruler.png`: `frame_ms_p95` giảm mạnh từ `195.989 ms → 61.223 ms`. |
| `PA-P01` | `🟢 Polish` | **`OPEN (Minor UX)`** | `replay_a/step_07_ruler.png`: ô góc `(496, 304)` giữ hướng `v` khi kéo ngang từ ô dọc có sẵn (không chặn chơi; ghi nhận giữ lại để cải thiện sau nếu cần). |

### 6.3. Kết Quả Bộ Kiểm Thử Hồi Quy Toàn Dự Án

| Cổng kiểm thử | Lệnh thực thi | Kết quả |
|---|---|---|
| Visual Assets | `python c:\MInd\tests\validate_visuals.py --scope all` | **Exit 0 (`514 checks passed, 0 errors`)** |
| Data Integrity + Mutation | `powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` | **Exit 0 (`PASS`, 5/5 mutation RED-proof)** |
| Sim Headless Self-Check | `godot --headless --path c:\MInd --script res://src/sim/self_check.gd` | **Exit 0 (`29 passed, 0 failed`)** |
| Full Acceptance & Integration | `godot --headless --path c:\MInd --script res://tests/run_tests.gd` | **Exit 0 (`207 passed, 0 failed`, `QA-P01 = 6.060 ms/tick < 10.0 ms`)** |
| Boot & GDScript Syntax | `godot --headless --quit` + `--check-only` (`player_bot_bridge.gd`, `run_tests.gd`, `capture_visual_slice.gd`) | **Exit 0 (`0` lỗi)** |

**Kết luận cuối Gate Playtest Wave 3:** **`🟢 GO`** — Toàn bộ `3 🔴 Blocker` và `2 🟡 Major` đã đóng sạch với `0 STDERR`; sẵn sàng PM chốt **PT-08** và mời Sếp chơi thử trực tiếp 10 phút.
