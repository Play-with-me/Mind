# Prompt Dán Vào Phiên `/teamwork` — Nâng Cấp Toàn Diện Đồ Họa, VFX & UI/UX (`feat/visual-overhaul`)

> **Cách dùng:** Mở một phiên mới (hoặc dán thẳng vào khung chat) với lệnh `/teamwork` ở đầu. Prompt này đã tích hợp `[skip-interview]` để chạy thẳng theo kế hoạch đã chốt tại `tasks/plan-visual-overhaul.md` và `tasks/visual-overhaul-tasks.md` (bỏ `[skip-interview]` nếu bạn muốn hệ thống phỏng vấn lại trước khi chạy).

```text
/teamwork [skip-interview] Thực hiện nâng cấp toàn diện đồ họa Pixel Art đa lớp, ánh sáng HDR Bloom, hiệu ứng VFX, địa hình Auto-Tile và giao diện UI/UX cho dự án game Godot 4.8 tại `c:\MInd` trên một nhánh Git mới **`feat/visual-overhaul`** (tách từ `feat/mindustry-overhaul` `1466609`, giữ nguyên 100% nhánh `main` `58fb7bf` và `feat/mindustry-overhaul`).

### 1. TÀI LIỆU KẾ HOẠCH & DANH SÁCH TASK BẮT BUỘC ĐỌC TRƯỚC KHI CHẠY
1. `c:\MInd\tasks\plan-visual-overhaul.md` (kiến trúc 4 trụ cột, thông số kỹ thuật, Pre-Mortem)
2. `c:\MInd\tasks\visual-overhaul-tasks.md` (12 task nguyên tử `V-01` → `V-12` chia 4 Wave + Gate 0)
3. `c:\MInd\AGENTS.md`, `c:\MInd\DESIGN.md`, `c:\MInd\contracts\ENGINE_SPEC.md`, `c:\MInd\contracts\SIM_API.md`

### 2. CẤU HÌNH PHÒNG BAN TRONG TEAMWORK (KHỚP `AGENTS.md` · WORKERS DÙNG `helium medium`)
- **Ban Quản lý Dự án — PM (Coordinator, `neon high`):** Điều phối tuần tự 4 Wave, giao bài siêu chi tiết (chỉ rõ đường dẫn tệp, hàm, dòng code, thông số màu/kích thước, tiêu chí nghiệm thu) để các phòng ban `helium medium` không làm lệch yêu cầu; giữ quyền tạo nhánh, cập nhật `README.md`, `tasks/visual-overhaul-tasks.md`, `.agents/PROJECT_MEMORY.md`, commit & push GitHub.
- **4 Tổ / Phòng ban Trực chiến (chạy trên model `helium` `medium`, tách ranh giới file 100%, không sửa chéo nhau):**
  1. **`dept-5` — Phòng 5 · Mỹ thuật & Âm thanh (Art & Audio):** Sở hữu `DESIGN.md` (v1.2), `tools/art_gen/*`, `assets/*` (sprites 3 lớp `_idle`/`_top`/`_emissive`, tiles/deposits, icons, units, fonts SIL OFL `Be Vietnam Pro` + `JetBrains Mono`, `assets/MANIFEST.json`, `tasks/dept-05-art-audio.md`).
  2. **`dept-4a` — Phòng 4 · Tổ Hiển thị & Hiệu ứng (Render & VFX):** Sở hữu `src/render/*` (`renderer.gd`, `vfx_manager.gd`, `camera.gd`, `layer_overlay.gd`) và chỉ bật `rendering/viewport/hdr_2d=true` trong `project.godot`.
  3. **`dept-4b` — Phòng 4 · Tổ Giao diện & Trải nghiệm (UI/UX):** Sở hữu `src/ui/*` (`ui_theme.gd`, `hud.gd`, `build_bar.gd`, `main.gd`, `settings_modal.gd`, `main_menu.gd`, `inspector.gd`, `tech_tree_panel.gd`, `minimap_panel.gd`, `tasks/dept-04-ui-render.md`).
  4. **`dept-6` — Phòng 6 · Kiểm thử & Nghiệm thu (QA & Visual Verify):** Sở hữu `tests/validate_visuals.py`, `tests/capture_visual_slice.gd`, `tests/run_tests.gd`, `qa-reports/visual-overhaul-report.md`, `qa-reports/screenshots/*`, `tasks/dept-06-qa-verify.md`.
- **3 Phòng ban Tạm nghỉ / ĐÓNG BĂNG (100% READ-ONLY — CẤM SỬA):** `Phòng 1 (data/*)` · `Phòng 2 (src/sim/*)` · `Phòng 3 (src/combat/*)` để bảo toàn 100% logic mô phỏng & 201 bài test hiện tại.

### 3. YÊU CẦU KỸ THUẬT CỐT LÕI KHÔNG ĐƯỢC BỎ SÓT
1. **Diệt tận gốc lỗi "Programmer Art phẳng":** Dùng Python `3.12` + Pillow `13` (`tools/art_gen/pixel_forge.py`) sinh bộ Pixel Art `32×32 px/ô` `Nearest-Neighbor` có **4 bậc sáng-tối theo hướng `315°`**, vát góc chamfer, rãnh tối, đinh tán, dithering kim loại nhẹ, đạt `>= 6` sắc độ hợp lệ, chia rõ **6 phom dáng khác nhau** (bát giác pháo đài · khung giàn khoan hở 4 chân thấy mỏ · tháp/bồn trụ · xưởng vát góc có họng mở · tường/băng chuyền liền mạch · đơn vị cơ khí có cánh/xích). Xóa hoàn toàn chevron tĩnh khỏi PNG băng chuyền `V1/V3/V12`.
2. **Sửa `renderer.gd` vẽ đủ 3 lớp (`base` → `top` xoay/giật → `emissive` HDR):** Bỏ bug `return` sớm triệt tiêu chuyển động ở `renderer.gd:730-747`. Gắn `WorldEnvironment` với `hdr_2d=true` + **`glow_hdr_threshold=1.15`** (chỉ pass `EmissiveZ45` ở `HDR > 1.35` mới phát sáng Bloom — **tuyệt đối không làm nhòe chữ HUD**). Thêm auto-tiling 4 cạnh cho bờ nước/dung nham/6 Biomes, thay khối `fill_rect` vẽ mỏ bằng sprite mỏ thật + đạo cụ môi trường, thêm `vfx_manager.gd` (pool `<= 180` hạt: khói lò, tia lửa đào/hàn, chớp nòng, nổ, hit-flash `80ms`, tia hologram xây nhà) và trauma shake cho `camera.gd` (có nút tắt Glow & Shake trong `SettingsModal`).
3. **Rút gọn & Nâng cấp UI/UX:** Nhúng font tiếng Việt miễn phí SIL OFL (`Be Vietnam Pro` + `JetBrains Mono`) vào `assets/fonts/` và nạp trong `ui_theme.gd`. Rút gọn cụm nút trên `hud.gd` từ 9 nút chữ xuống 5 nút icon nhỏ gọn + popover `[⚙]` (`Lưu`, `Cài đặt`, `Âm`, `Cam`, `Menu`); xóa nút `CN [T]` bị lặp trên `build_bar.gd`; giữ nguyên mọi signal/public API để không làm gãy test cũ.
4. **CỔNG GATE 0 BẮT BUỘC (`V-06`) TRƯỚC KHI NHÂN RỘNG:** Sau Wave 1 (6 khối chủ lực `C1, K1, V1, M1, W1, T1b` + `player_drone` + địa hình `plains_forest` + VFX + HUD mới), bắt buộc chạy `tests/validate_visuals.py` + `tests/capture_visual_slice.gd` xuất ảnh chụp thật `1920×1080` & `1280×720` và **dùng `read_file` soi trực tiếp ảnh thật** kiểm chứng đẹp/sạch/không nhòe Bloom rồi mới chạy Wave 2 nhân rộng ra đủ **81 biến thể công trình, 6 Biomes, 54 tài nguyên và 17 đơn vị**.
5. **Bản quyền & Chi phí:** 100% tài sản tự tạo hoặc giấy phép miễn phí (SIL OFL/CC0), không dùng công cụ mất phí, không sao chép tài sản game khác.

### 4. KIỂM CHỨNG & BÀN GIAO CUỐI (WAVE 3)
- Chạy và đạt Exit `0` toàn bộ:
  - `python c:\MInd\tests\validate_visuals.py --scope all`
  - `powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck`
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://src/sim/self_check.gd` (`29/29 PASS`)
  - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd` (`>= 201 PASS`, `0 FAIL`, `QA-P01 < 10.0 ms/tick`)
  - Kiểm tra `--check-only` tất cả tệp `.gd` (`0` lỗi) + chụp & soi trực tiếp bộ ảnh nghiệm thu cuối (`main_menu`, `gameplay`, `xray`, `combat`, `720p`) trong `qa-reports/screenshots/`.
- Cập nhật `qa-reports/visual-overhaul-report.md`, `README.md` tiếng Việt, `tasks/visual-overhaul-tasks.md`, `.agents/PROJECT_MEMORY.md`; đảm bảo launcher Windows (`PlayMInd.bat`/`PlayMInd.vbs`/`MInd.lnk`) mở chơi trực tiếp không lỗi; commit sạch theo từng Wave và push nhánh `feat/visual-overhaul` lên `https://github.com/Play-with-me/Mind.git`.
```
