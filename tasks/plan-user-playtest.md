# Kế Hoạch Chi Tiết — AI Chơi Thử Như Người Chơi Thật (Black-Box Visual Playtesting)

> **Phiên bản:** v1.0 · **Nhánh kiểm thử:** `feat/visual-overhaul` (hiện tại `276bd5c`)  
> **Mục tiêu:** Dùng AI **chơi thật trên cửa sổ game đồ họa Vulkan (KHÔNG chạy `--headless`, KHÔNG gọi API nội bộ `SimWorld`/`MainGame` để gian lận)** — quan sát ảnh chụp màn hình thật bằng thị giác, tự quyết định thao tác chuột/bàn phím như người chơi thật, phát hiện lỗi tương tác/UX/hiển thị mà 207 bài unit-test code đã bỏ sót, sửa dứt điểm các lỗi có bằng chứng và phát lại đúng kịch bản để xác nhận.

---

## 1. Tại sao 207 Bài Test Code Trước Đây Chưa Thay Thế Được Người Chơi?

Kiểm tra trực tiếp `tests/run_tests.gd` và `tests/capture_visual_slice.gd` cho thấy toàn bộ kiểm thử trước đây gọi thẳng hàm nội bộ (`main_node.start_new_game()`, `world.execute_build_plan()`, `world.step_tick()`, thậm chí tắt `input_ctrl.set_process(false)`). Do đó **chưa từng có bài test nào kiểm chứng trải nghiệm người chơi thật**:
- Bấm nút `"Chơi Chiến Dịch"` trên `MainMenu` bằng chuột thật.
- Giữ `WASD` bay Drone lại gần mỏ, rê chuột và giữ chuột trái đào tay.
- Chọn tab trên `BuildBar`, nhấn `R`/`F`, kéo chuột vẽ băng chuyền chữ L nối về `C1 Core`.
- Mở `Inspector` bằng cú click chuột thật lên máy, bấm đổi công thức, bật `Tab` đặt ống ngầm, bấm `[⚙] → Lưu game → Về Menu → Tiếp tục`.
- Phát hiện các lỗi **chỉ mắt người chơi mới thấy** (như dead-click bấm không ăn, tooltip che mất nút, kẹt `input_blocked` khi đóng modal, camera trôi ảo, hay lỗi hạt vuông trắng nổ trên màn hình `720p`).

---

## 2. Kiến Trúc Bộ Điều Khiển Người Chơi Mù Hộp Đen (Zero-Cheat Black-Box Harness)

Để tránh 6 bẫy kỹ thuật đặc thù của **Godot 4.8 trên Windows 150% DPI (`1707×1067`)**, bộ cầu nối (`tests/player_bot_bridge.gd` + `tests/bot_runner.py`) **BẮT BUỘC** tuân thủ 5 nguyên tắc kỹ thuật sau:

1. **Cấm Gian Lận 100% (Strict Black-Box):**
   - `tests/player_bot_bridge.gd` chỉ nạp `res://src/ui/main.tscn` như một người chơi mở game bình thường.
   - **CẤM TUYỆT ĐỐI** gọi bất kỳ hàm nào của `MainGame`, `SimWorld`, `CombatSystem`, `InputController`, `BuildBar`, `GameHUD`, `Inspector`, `TechTreePanel` để tạo công trình, bơm tài nguyên, nhảy màn hay ép trạng thái.
2. **Đơn Kênh Input Chuẩn Godot 4 (`Input.parse_input_event()` DUY NHẤT):**
   - **KHÔNG** gọi đồng thời `get_root().push_input()` + `Input.parse_input_event()` (sẽ gây double-fire bật rồi tắt ngay các phím toggle `Tab`/`Space`/`M`/`V`/`Q`/`T`/`X`/`Esc`).
   - Mọi sự kiện phím `InputEventKey` **bắt buộc gán đồng thời cả `keycode` LẪN `physical_keycode`** (vì `project.godot` map action theo `physical_keycode` còn `input_controller.gd` đọc `keycode`).
   - Mọi sự kiện chuột `InputEventMouseButton` / `InputEventMouseMotion` **bắt buộc gán đúng `button_mask`** (để `camera.gd:206` kéo chuột phải/giữa và `Shift+LMB` hoạt động thật) và quy đổi tọa độ ảnh PNG sang tọa độ cửa sổ qua `get_root().get_final_transform()`.
3. **Độ Phân Giải Gốc 1:1 Chống Lệch DPI Windows:**
   - Màn hình máy đang có vùng hiển thị logic `1707×1067` (Windows scaling 150%). Chạy phiên chơi tương tác chính ở kích thước cửa sổ **`1280×720`** (lọt hoàn toàn trong màn hình, tỉ lệ pixel 1:1 không bị Windows DWM kẹp/lệch hitbox chuột).
   - Chạy thêm bài kiểm tra bố cục riêng ở `1920×1080` bằng SubViewport/window-resize check và kiểm tra mở thật qua launcher `PlayMInd.bat` / `PlayMInd.vbs`.
4. **Cơ Chế Đóng Băng Thời Gian Khi AI Đang Quan Sát Ảnh (Zero Sim-Drift):**
   - Vì `MainGame` có `PROCESS_MODE_ALWAYS`, khi AI mất 10–25 giây để xem ảnh chụp màn hình và suy nghĩ nước đi tiếp theo, `player_bot_bridge.gd` đặt **`Engine.time_scale = 0.0`** giữa các đợt lệnh (khiến `_process(delta)` nhận `delta = 0.0` mà không sửa 1 dòng code game nào!), rồi bật lại **`Engine.time_scale = 1.0`** ngay khi thực thi từng đợt hành động chuột/phím thật!
5. **Hệ Thống Giám Sát Chống Ảo Giác & Tái Lập (Telemetry Sidecar):**
   - Mỗi bước chơi tự động sinh:
     - Ảnh gốc `step_XX.png` + bản sao có lưới thước tọa độ `64px` phủ ngoài **`step_XX_ruler.png`** (AI nhìn thước đọc đúng tọa độ `(x, y)` trong 1 lần, không lãng phí lượt vì bấm trượt!).
     - **Chỉ số biến thiên điểm ảnh (Pillow RMS pixel-diff trước/sau mỗi đợt lệnh):** nếu một hành động Click/Drag có `RMS < 0.5` → tự động gắn cờ **`[SUSPECT_DEAD_CLICK]`**!
     - Log thực tế **`STDERR` / script warnings** của Godot 4.8 và **frame-time p95 (ms)**.
     - Tệp vết hành động phát lại được (**Replayable JSON Trace:** `qa-reports/playtest/traces/*.json`) để sau khi sửa lỗi, chạy lại đúng kịch bản đó xác nhận 100%!

---

## 3. Phân Công Phòng Ban (Khớp `AGENTS.md` — 1 Cửa Sổ Vulkan Tuần Tự)

> **Lưu ý quan trọng:** Chỉ chạy **1 cửa sổ Godot Vulkan tại một thời điểm** (chạy song song 2+ cửa sổ sẽ tranh OS focus và ghi đè chung `user://savegame.json`).

| Mã Worker | Phòng ban chính thức | Model | Nhiệm vụ & Quyền sở hữu |
|---|---|---|---|
| **PM** | **Ban Quản lý Dự án (Coordinator)** | `neon high` | Điều phối tuần tự 3 Wave, kiểm duyệt bằng chứng lỗi (từ chối lỗi không có PNG + trace + diff/stderr), giao đúng phòng sửa ở Wave 3, cập nhật báo cáo & push GitHub |
| **`dept-6`** | **Phòng 6 · QA & Verification** | `helium medium` | **Wave 1:** Xây & tự kiểm `tests/player_bot_bridge.gd` + `tests/bot_runner.py`.<br>**Wave 2:** Điều khiển **2 Persona Người Chơi** (chỉ quan sát PNG `+ruler` & telemetry, gom 5–10 hành động/lượt để tiết kiệm quota), xuất `qa-reports/user-playtest-report.md`.<br>**Wave 3:** Chạy phát lại JSON trace (`replay`) + `run_tests.gd` nghiệm thu sau sửa lỗi. |
| **`dept-4a` / `dept-4b` / `dept-5`** *(hoặc `dept-2/3` nếu lỗi lõi)* | **Các Phòng sở hữu mã nguồn/art tương ứng** | `helium medium` | **Chỉ kích hoạt ở Wave 3** khi Wave 2 bắt được lỗi `🔴 Blocker` hoặc `🟡 Major` có bằng chứng thuộc đúng thư mục sở hữu (`src/render/`, `src/ui/`, `assets/`...). **Cấm `dept-6` tự sửa `src/` hay `assets/`.** |

---

## 4. Hai Kịch Bản Chơi Thật (2 Personas — Tổng ~24–32 Ảnh Chụp)

### Persona A — "Người Chơi Mới Từ Title Đến Trận Thủ Sóng Đầu & Load Save" (`trace_persona_a.json`)
1. **Khởi động & Vào trận:** Chụp `MainMenu` → bấm chuột vào `"Chơi Chiến Dịch (Sinh Tồn)"` → xác nhận vào màn hình chơi thật, nhìn `C1 Core` & kho tài nguyên ban đầu.
2. **Bay Drone & Đào tay T0:** Giữ phím `WASD` bay `PlayerDrone` lại gần mỏ đá/sắt/đồng thấy bằng mắt → giữ chuột trái lên ô mỏ `2.5s` → kiểm tra số quặng trên HUD tăng thật.
3. **Xây Dây Chuyền Đầu Tiên (`K1 → V1 → C1`):** Click tab `K` → chọn `K1` → đặt lên mỏ → chọn tab `V` → chọn `V1` → kéo chuột chữ L nối từ `K1` về `C1 Core` (nhấn `R`/`F` kiểm tra hướng) → chờ 4 giây quan sát vật phẩm chạy trên băng chuyền vào Core.
4. **Chế Biến, Inspector & X-Ray Lớp 0:** Đặt `M1` → click chuột thật vào `M1` mở `Inspector` → bấm đổi công thức bằng chuột → nhấn `Tab` soi chế độ X-Ray Lớp 0 → kiểm tra ống ngầm & `M8`/đèn hiển thị có rõ không → nhấn `Tab` thoát X-Ray.
5. **Tech Tree & Core Database:** Nhấn `[T]` → quan sát panel Cây công nghệ / Cơ sở dữ liệu Lõi → thử bấm tab/tìm kiếm → đóng `[T]`.
6. **Phòng Thủ, Sóng Địch & Drone Bắn Hỗ Trợ:** Đặt tường `T1b` + tháp `W1` → bấm nút **`Gọi Sóng`** trên HUD → thử `[Q]` bật/tắt tự bắn và `Shift+LMB` / `[E]` bắn thủ công vào địch → quan sát VFX nổ, máu địch, không bị hình vuông trắng lỗi hay văng lỗi `STDERR`.
7. **Chu Trình Lưu & Tải Lại Thật:** Bấm `[⚙]` → bấm **`Lưu game`** → bấm **`Về Menu chính`** → bấm **`Tiếp Tục (Load Save)`** → đối chiếu ảnh trước và sau Load xem nhà máy, tài nguyên & sóng địch khớp 100%.

### Persona B — "Kiểm Tra Phá Giao Diện, Tactical Pause, Phá Nhà 70%, RTS & Launcher" (`trace_persona_b.json`)
1. **Tactical Pause (`Space`) & Xếp hàng xây:** Nhấn `Space` → xác nhận banner tạm dừng → kéo camera bằng chuột phải/giữa + cuộn zoom → đặt 2–3 công trình vào hàng chờ → nhấn `Space` thả chạy → xác nhận Drone bay tới xây hoàn chỉnh.
2. **Phá Công Trình (`X`) Hoàn 70%:** Nhấn `X` (hoặc bấm nút `Phá [X]`) → click phá công trình vừa xây → kiểm tra bằng mắt tài nguyên tăng lại ~70% và ô đất sạch.
3. **Spam Modal & Chống Kẹt `input_blocked`:** Mở/đóng nhanh liên tiếp `T → Esc`, `M → M` (Minimap phóng lớn), `[⚙] → Cài đặt → bật/tắt Glow & Rung → Đóng`, click chuột phải ngắn rồi rê chuột → kiểm tra camera không trôi ảo và phím `WASD` vẫn điều khiển được Drone bình thường.
4. **Chiến Đấu & Khoanh Chuột RTS (`Box-Select`):** Vào Sandbox (từ Main Menu) → xây nhanh `R1` + `R2` + `R3` (hoặc đúc Robot) → kéo chuột trái khoanh vùng chọn Robot → bấm chuột phải chỉ vị trí di chuyển/tấn công → quan sát khung chọn xanh, nhãn `Đang chọn: N` trên HUD và Robot di chuyển thật trên màn hình.
5. **Soi Hiển Thị & Launcher Windows:** Kiểm tra nhanh không vỡ bố cục ở `1280×720` và kiểm tra mở game thật qua `PlayMInd.bat` (xác nhận tiến trình Godot mở lên sạch lỗi rồi đóng gọn).

---

## 5. Giới Hạn Trung Thực Của AI Playtest (Bắt Buộc Ghi Trong Báo Cáo)

AI chơi thử bằng thị giác **PHÁT HIỆN RẤT TỐT**:
- Nút bấm không ăn (dead click), hitbox lệch, chồng lấp UI, chữ cắt mép, kẹt khóa bàn phím/camera (`input_blocked`).
- Lỗi kéo băng chuyền, xoay hướng `R/F`, chọn công thức trên `Inspector`, `Save → Menu → Continue`, lỗi vẽ hình khối/hạt xấu (`hit-flash` vuông trắng), và cảnh báo/crash runtime trong `STDERR`.

AI chơi thử **KHÔNG THỂ THAY CON NGƯỜI ĐÁNH GIÁ**:
- Độ "sướng tay" thực tế của âm thanh/SFX/BGM (vì mắt AI không nghe được loa).
- Độ giật vi mô (micro-stutter 60Hz) theo cảm nhận trực giác khi lia chuột nhanh.
- Cảm xúc "vui hay chán", độ cân bằng nhịp căng thẳng sau 20–30 phút chơi thực tế → **vẫn cần Sếp chơi thử trực tiếp 10 phút sau khi nhận báo cáo này.**
