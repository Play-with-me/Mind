# Prompt Dán Vào Phiên `/teamwork` — Test Người Dùng Thực Tế (AI Chơi Như Người Thật)

> **Gửi đích danh phiên:** Dán trực tiếp vào phiên **`Manager`** (hoặc mở 1 phiên mới chuyên kiểm thử) vì đợt chạy có thể cần gọi các phòng sở hữu (`dept-4a`, `dept-4b`, `dept-5`) sửa các lỗi người chơi thật phát hiện ở Wave 3. Bỏ `[skip-interview]` nếu muốn phỏng vấn lại trước khi chạy.

```text
/teamwork [skip-interview] Tổ chức đợt **Test Người Dùng Thực Tế (Black-Box Visual Playtesting)** cho dự án game Godot 4.8 tại `c:\MInd` trên nhánh hiện tại **`feat/visual-overhaul`** (giữ nguyên vẹn `main` `58fb7bf` và `feat/mindustry-overhaul` `1466609`), trong đó AI **chơi game bằng chuột & bàn phím thật trên cửa sổ đồ họa Vulkan và quan sát ảnh chụp màn hình thật như một người chơi thực thụ** (tuyệt đối KHÔNG chạy `--headless` và KHÔNG gian lận bằng cách gọi hàm nội bộ `SimWorld`/`MainGame`).

### 1. TÀI LIỆU KẾ HOẠCH & DANH SÁCH TASK BẮT BUỘC ĐỌC TRƯỚC KHI CHẠY
1. `c:\MInd\tasks\plan-user-playtest.md` (kiến trúc cầu nối mù hộp đen, 5 quy tắc chống bẫy Godot 4.8 DPI/input, 2 Persona người chơi, giới hạn trung thực)
2. `c:\MInd\tasks\user-playtest-tasks.md` (8 task nguyên tử `PT-01` → `PT-08` chia 3 Wave)
3. `c:\MInd\AGENTS.md`, `c:\MInd\contracts\ENGINE_SPEC.md`, `c:\MInd\contracts\SIM_API.md`

### 2. CẤU HÌNH PHÒNG BAN TRONG TEAMWORK (KHỚP `AGENTS.md`)
- **Ban Quản lý Dự án — PM (Coordinator, `neon high`):** Điều phối **tuần tự trên 1 cửa sổ Vulkan duy nhất** (CẤM chạy 2 cửa sổ Godot đồ họa song song gây tranh OS focus và ghi đè `user://savegame.json`); kiểm duyệt chặt bằng chứng lỗi (từ chối mọi nhận xét cảm tính không có PNG + JSON trace + RMS diff/stderr); chỉ giao phòng sở hữu sửa lỗi ở Wave 3; commit & push `feat/visual-overhaul`.
- **Phòng 6 · QA & Verification (`dept-6`, model `helium` `medium` — hoặc nâng model nhìn ảnh tốt nếu cần cho bước đọc PNG):** Sở hữu `tests/player_bot_bridge.gd`, `tests/bot_runner.py`, `qa-reports/playtest/*`, `qa-reports/user-playtest-report.md`, `tasks/dept-06-qa-verify.md`. **Cấm `dept-6` sửa `src/`, `data/`, `assets/`.**
- **Các Phòng Sửa Lỗi (chỉ gọi ở Wave 3 khi Wave 2 bắt được lỗi `🔴 Blocker` hoặc `🟡 Major` có bằng chứng thuộc đúng thư mục sở hữu — dùng `helium` `medium`):**
  - `dept-4a` (Phòng 4 · Render & VFX): `src/render/*`
  - `dept-4b` (Phòng 4 · UI/UX): `src/ui/*`
  - `dept-5` (Phòng 5 · Art & Audio): `assets/*`, `tools/art_gen/*`, `DESIGN.md`
  - `dept-1/2/3`: chỉ gọi nếu phát hiện lỗi logic/cân bằng thật có bằng chứng; mặc định đứng chờ.

### 3. RÀNG BUỘC KỸ THUẬT BẮT BUỘC CHO BỘ CHƠI THỬ NGƯỜI THẬT (`PT-01` & `PT-02`)
1. **Strict Black-Box (Không gian lận):** `tests/player_bot_bridge.gd` chỉ nạp `res://src/ui/main.tscn` và gửi thao tác chuột/phím thật. Cấm gọi bất kỳ method nội bộ nào của `MainGame`, `SimWorld`, `CombatSystem`, `InputController`, `HUD`, `BuildBar`.
2. **Tránh 4 bẫy input Godot 4.8 đã kiểm chứng:**
   - Chỉ tiêm sự kiện qua **`Input.parse_input_event()`** (CẤM gọi kèm `get_root().push_input()` gây double-fire bật-tắt phím toggle `Tab/Space/M/V/Q/T/X/Esc`).
   - Mọi `InputEventKey` **bắt buộc gán cả `keycode` LẪN `physical_keycode`**.
   - Mọi `InputEventMouseButton`/`InputEventMouseMotion` **bắt buộc gán đúng `button_mask`** + `Input.warp_mouse()` + quy đổi tọa độ PNG qua `get_root().get_final_transform()`.
   - Chạy cửa sổ tương tác chính ở kích thước **`1280×720`** (tỉ lệ 1:1 lọt trong màn hình Windows 150% DPI `1707×1067`, không bị DWM kẹp/lệch hitbox).
3. **Đóng băng thời gian giữa các lượt AI suy nghĩ (Zero Sim-Drift):** Giữa các đợt hành động, đặt **`Engine.time_scale = 0.0`** để `MainGame` (`PROCESS_MODE_ALWAYS`) không chạy mất hàng nghìn tick trong lúc AI xem ảnh; trả về `1.0` khi thực thi từng đợt lệnh.
4. **Chống bấm trượt & Chống báo cáo nịnh (`tests/bot_runner.py`):**
   - Sinh kèm bản sao ảnh có **thước tọa độ `64px` (`*_ruler.png`)** để AI đọc chính xác `(x, y)` trong 1 lượt (gom 5–10 hành động/lượt, tổng ~12–16 ảnh/Persona).
   - Tự tính **Pillow RMS pixel-diff** trước/sau mỗi đợt lệnh (tự gắn cờ `[SUSPECT_DEAD_CLICK]` nếu `RMS < 0.5`), thu trọn `STDERR` Godot, `frame_ms p95`, và lưu vết phát lại được `qa-reports/playtest/traces/*.json`.

### 4. THỰC THI 3 WAVE & KIỂM CHỨNG ĐẦU RA
- **Wave 1 (`PT-01`, `PT-02`):** Xây `player_bot_bridge.gd` + `bot_runner.py` và chạy smoke test xác nhận click UI thật, `WASD`, kéo chuột phải pan camera, và phím `Tab` đều ăn thật (`RMS > 2.0`, `0` double-fire, `0 STDERR`).
- **Wave 2 (`PT-03`, `PT-04`, `PT-05`):** Chạy tuần tự 2 Persona trên 1 cửa sổ Vulkan:
  - **Persona A (Chiến dịch từ đầu):** Bấm `"Chơi Chiến Dịch"` → `WASD` + đào tay mỏ → xây `K1 → V1` kéo chữ L (`R/F`) về Core → đặt `M1` + mở `Inspector` đổi công thức → `Tab` X-Ray → `[T]` Tech Tree → xây `T1b + W1` + bấm `Gọi Sóng` + `[Q]/[E]`/`Shift+LMB` Drone bắn → `[⚙] → Lưu game → Về Menu → Tiếp Tục (Load Save)`.
  - **Persona B (Phá UI, Pause, RTS & Launcher):** `Space` Tactical Pause + pan/zoom + xếp hàng xây → `[X]` phá nhà kiểm tra hoàn 70% → spam modal `T/M/Esc/Cài đặt` + chuột phải ngắn (kiểm tra 0 kẹt `input_blocked` / 0 trôi camera) → Sandbox khoanh chuột RTS (`Box-Select`) + ra lệnh chuột phải cho Robot → test mở thật bằng `PlayMInd.bat`.
  - Xuất `qa-reports/user-playtest-report.md` phân loại `🔴 Blocker / 🟡 Major / 🟢 Polish` có ảnh bằng chứng, JSON trace, RMS diff, `p95 frame_ms`, `STDERR` và ghi rõ giới hạn AI (âm thanh & độ cuốn thật cần người chơi tự test 10 phút).
- **Wave 3 (`PT-06`, `PT-07`, `PT-08`):** Nếu có lỗi `🔴` hoặc `🟡`, PM giao đúng phòng sở hữu sửa dứt điểm → `dept-6` phát lại **đúng 2 JSON trace** xác nhận hết lỗi + chạy lại toàn bộ cổng hồi quy (`validate_visuals.py --scope all`, `validate_data.ps1 -RunMutationCheck`, `self_check.gd`, `tests/run_tests.gd >= 207 PASS`, `--check-only`) → PM cập nhật `README.md`, `tasks/user-playtest-tasks.md`, `.agents/PROJECT_MEMORY.md`, commit & push lên `origin/feat/visual-overhaul`.
```
