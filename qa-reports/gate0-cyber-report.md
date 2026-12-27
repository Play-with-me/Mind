# GATE 0 Modern Cyber Verification Report (`Task CY-06` · Phòng 6 QA)

> **Nhánh:** `feat/cyber-overhaul` · **Engine:** Godot 4.8 Stable (Vulkan 1.4.357 Forward+, RTX 5070 Laptop GPU)  
> **Kết luận thẳng (BLUF):** **`🟡 CONDITIONAL / CHƯA ĐẠT GATE STRICT — SỬA NHANH 9 LỖI VALIDATOR & 4 LỖI HIỂN THỊ TRƯỚC WAVE 2`**  
> Toàn bộ 7 ảnh live Vulkan (`0 STDERR`), `0 px` coord shift trên replay Persona A/B (`0 STDERR`), `validate_visuals --scope all` (`519/519 PASS`), và `run_tests.gd` (**`207/207 PASS`**, `QA-P01 = 5.472 ms/tick`) đều đạt sạch. Tuy nhiên **`--scope gate0_cyber` FAIL `9` lỗi cứng** (`ALPHA_FRINGE` trên 7 file `assets/ui/*.png` + `V1_emissive` `6.05%` + `player_drone_emissive` `6.66%` vượt trần `5.5%`), cộng thêm **4 lỗi thẩm mỹ/tương phản thực tế** nhìn thấy trực tiếp trên screenshot.

## 1. Bảng Kết quả Cổng Kiểm thử (`CY-06`)

| Hạng mục | Lệnh / Phạm vi | Kết quả | Chỉ số / Chi tiết chính |
|---|---|---|---|
| **Visual Cyber Gate 0** | `python tests/validate_visuals.py --scope gate0_cyber` | 🔴 FAIL (`Exit 1`) | `85` checks: **9 lỗi cứng** (`7` `ALPHA_FRINGE` UI 9-slice, `V1_emissive` `6.05%`, `player_drone_emissive` `6.66%`). Toàn bộ building/tile/deposit/icon `0 ALPHA_FRINGE`, mipmaps đủ, `0` `.import` rác trong `_cache*`, `bgm_menu_theme.ogg` + `bgm_industrial_calm.ogg` (`OggS`), 6 Cyber SFX WAV PCM 16-bit mono 44.1 kHz, `assets/ = 11.78 MB` (`<= 45 MB`). |
| **Visual All (Wave 2 Ready)** | `python tests/validate_visuals.py --scope all` | 🟢 PASS (`Exit 0`) | `519 checks passed, 0 errors (0 warnings)` (đã cho phép thanh ray song song `V1_idle.png` không báo nhầm chevron). |
| **Live Vulkan Capture** | `godot --path c:\MInd --script res://tests/capture_visual_slice.gd` | 🟢 PASS (`Exit 0`) | Xuất đủ **7 PNG** vào `qa-reports/screenshots/gate0_cyber/`, **`STDERR = 0`**. |
| **Replay Persona A** | `bot_runner.py replay --trace trace_persona_a.json` | 🟢 PASS (`Exit 0`) | `25` bước, **`STDERR = 0`**, `dead_clicks = 1` (giảm từ `2` ở `replay_a` cũ — `step 11` là cú click lệch lịch sử `(290, 62)` đã biết), `frame_ms_p95 = 10.347 ms` *(chạy song song 2 GPU process với Persona B)*. **Khớp `0 px` UI.** |
| **Replay Persona B** | `bot_runner.py replay --trace trace_persona_b.json` | 🟢 PASS (`Exit 0`) | `13` bước, **`STDERR = 0`**, **`dead_clicks = 0`**, `frame_ms_p95 = 10.793 ms` *(chạy song song với Persona A)*. **Khớp `0 px` UI.** |
| **Headless Regression** | `godot --headless --path c:\MInd --script res://tests/run_tests.gd` | 🟢 PASS (`Exit 0`) | **`207 passed, 0 failed`**, **`QA-P01 = 5.472 ms/tick`** (`< 10.0 ms/tick`). *(Đã cập nhật assertion `V10` từ `MAX_PARTICLES <= 180` lên `<= 420` theo `ENGINE_SPEC.md` v3.0).* |
| **Audio DSP Spec Check** | `src/ui/audio_manager.gd` | 🟢 PASS | Gắn đủ `AudioEffectLimiter` (`ceiling_db = -1.0`), `AudioEffectCompressor` (`ratio = 3.0`), `AudioEffectLowPassFilter` (`LPF_PAUSED_HZ` tween). |

## 2. Danh sách 7 Ảnh Live Vulkan Đã Soi Trực tiếp (`read_file`)

1. `c:\MInd\qa-reports\screenshots\gate0_cyber\cyber_gate0_menu_1080p.png` (`1920×1080`, MainMenu 9-slice Cyber)
2. `c:\MInd\qa-reports\screenshots\gate0_cyber\cyber_gate0_zoom_075.png` (`1920×1080`, zoom `0.75×`)
3. `c:\MInd\qa-reports\screenshots\gate0_cyber\cyber_gate0_zoom_100.png` (`1920×1080`, zoom `1.0×`)
4. `c:\MInd\qa-reports\screenshots\gate0_cyber\cyber_gate0_zoom_150.png` (`1920×1080`, zoom `1.5×`)
5. `c:\MInd\qa-reports\screenshots\gate0_cyber\cyber_gate0_xray_100.png` (`1920×1080`, `Tab` X-Ray)
6. `c:\MInd\qa-reports\screenshots\gate0_cyber\cyber_gate0_combat_100.png` (`1920×1080`, Wave 1 combat + Cyber VFX)
7. `c:\MInd\qa-reports\screenshots\gate0_cyber\cyber_gate0_720p.png` (`1280×720`, BuildBar 9-slice + HUD)

*(Ngoài ra đã soi trực tiếp ảnh replay: `cyber_gate0_replay_a/step_{10,11,11_coredb,12_coredb}.png` và `cyber_gate0_replay_b/step_{04,13}_ruler.png`.)*

### Đánh giá Thẳng Từng Hạng mục Hình ảnh
- **MainMenu (`cyber_gate0_menu_1080p.png`):** 🟢 Đẹp, sắc nét, bố cục sạch, không lỗi 9-slice; **lưu ý nhỏ** là chữ gợi ý phím tắt dưới đáy và 4 nhãn micro ở 4 góc hơi tối trên nền đen (tương phản thấp).
- **Hero Base `C1, K1, V1, M1, T1b, W1` & `player_drone`:** 🟢 Rất sắc nét, đúng tỉ lệ hitbox `1×` (`player_drone` `44×44`→`22×22`, `W1_turret` `40×40`→`20×20`), `V1` hết hẳn chevron giả (chỉ còn 2 ray mag-lev song song sạch). Tuy nhiên **`T1b`** có tâm trắng hình thoi quá sáng khi xếp thành dãy tường dài, gây nhiễu mắt hơn viền thép tối.
- **X-Ray `Tab` (`cyber_gate0_xray_100.png`):** 🟢 **Xuất sắc (Đóng hẳn `QA-HD-04`)** — `0.15` emissive dimming hạ sáng toàn bộ `C1/M1/K1/T1b/W1`, làm ống Lớp 0 `V8a/V8b` xanh/đỏ nổi bật rõ rệt dưới băng chuyền.
- **SDF Rounded Lake & Dihedral Deposits:** 🟢 Hồ nước bo góc tròn SDF mượt, sạch hẳn răng cưa. Mỏ `wood`/`copper_ore` xoay 8 hướng tự nhiên hơn; `iron_ore` cụm trắng và vùng biên `rocky_hills` (legacy checkerboard `a/b`) vẫn còn cảm giác lặp lưới.
- **Combat VFX (`cyber_gate0_combat_100.png`):** 🟡 Crop cận cảnh cho thấy có tia lửa xanh/vàng kéo vệt mảnh, vòng muzzle-flash trên `W1` và `T1b`, cùng đạn đỏ/cam; nhưng ở zoom `1.0×` toàn màn hình hiệu ứng hơi nhỏ và kẻ địch `1×` legacy tối màu chìm nhẹ vào nền.
- **BuildBar / TechTree / CoreDB (`720p`, `replay_a`, `replay_b`):** 🟡 Bố cục `0 px` shift, không tràn chữ, không cắt đáy thẻ ở `720p`. **Nhưng:** (a) **`BuildBar` đang nạp `*_idle.png` tối (`src/ui/build_bar.gd:415`)** thay vì `assets/icons/buildings/*.png` sáng rõ; (b) **các thẻ khóa trong `TechTreePanel` (`step_10_ruler.png`) và các dòng `CoreDB` (`step_12_coredb.png`)** dùng viền 9-slice bạc/xanh quá sáng (`_border_tint` trả `Color.WHITE`), lấn át thẻ đã mở `T0`; (c) nhãn phụ xám tối (`#4E5D70`-ish) trong `TechTree`/`Inspector` thấp tương phản hơn chuẩn WCAG AAA `#EEF4FA`.

## 3. Bảng Lỗi & Đề xuất Sửa Thật (Không Tô Hồng)

| Mã | Mức độ | Phòng | Bằng chứng & Cách sửa |
|---|---|---|---|
| `QA-CY-01` | 🔴 Blocker (Gate Validator) | `dept-5` | **`7` file `assets/ui/*.png` còn `4–20 px` `ALPHA_FRINGE` (`0<a<=24, RGB>=245`) ở góc vát:** `btn_cyber_normal` (`4`), `btn_cyber_hover` (`12`), `btn_cyber_active` (`12`), `card_cyber` (`8`), `card_cyber_selected` (`20`), `panel_cyber` (`8`), `panel_cyber_elevated` (`20`). **Sửa:** RGB edge-dilation / tắt viền trắng anti-alias góc trên `assets/ui/*.png`. |
| `QA-CY-02` | 🔴 Blocker (Gate Validator) | `dept-5` | **2 file emissive vượt trần `5.5%` (spec v3.0 `<= 5.0%`):** `V1_emissive.png` = `248/4096` (**`6.05%`**) và `player_drone_emissive.png` = `129/1936` (**`6.66%`**). **Sửa:** thu mảnh 2 dải teal trên `V1_emissive` (từ `2 px` xuống `1 px` hoặc giảm alpha/độ sáng mép) và thu gọn lõi phát sáng trên `player_drone_emissive`. |
| `QA-CY-03` | 🟡 Major (Spec Mismatch) | `dept-5` | **Nền `biome_plains_forest_{a..d}.png` quá sáng so với `ENGINE_SPEC.md` v3.0 (`L* = 26–42%`):** Đo thực tế lần lượt **`L* = 50.7% / 50.8% / 50.7% / 51.1%`** (`avg RGB ≈ 101, 124, 138`). Khiến mặt đất nhìn nhạt như bê tông xám-xanh và làm chìm tia laser vàng / mỏ sắt trắng. **Sửa:** hạ độ sáng nền về `L* 30–38%` ở Wave 2 / trước khi khóa style. |
| `QA-CY-04` | 🟡 Major (Visual Contrast) | `dept-4b` | **Icon `BuildBar` tối (`build_bar.gd:415`) & viền thẻ khóa quá chói (`ui_theme.gd:136`):** `BuildBar` nạp `*_idle.png` tối thay vì `assets/icons/buildings/*.png`; `_border_tint` trả `Color.WHITE` cho viền `COL_BORDER`/alpha thấp làm 15 thẻ khóa trong `TechTreePanel` và danh sách `CoreDB` sáng gắt hơn thẻ active. **Sửa:** ưu tiên `assets/icons/buildings/%s.png`, giảm alpha/modulate viền 9-slice cho node khóa và nâng sáng chữ phụ (hint `MainMenu`, subtitle `Inspector`/`TechTree`). |
| `QA-CY-05` | 🟢 Minor | `dept-5` | **Tâm trắng `T1b_emissive.png` hơi gắt trên dãy tường dài** (`3.52%`, hình thoi trắng tinh) — nên giảm cường độ hoặc đổi sang cyan mờ nhẹ để bớt rối mắt. |
| `QA-CY-06` | 🟢 Info | `dept-6` | **`replay_a`/`replay_b` chạy song song GPU** khiến `overall_frame_ms_p95` đo `10.35 / 10.79 ms` (chưa phản ánh tốc độ đơn luồng; nên chạy lại tuần tự nếu muốn chốt SLA `< 6 ms` ở Wave 2). Cũ `QA-CY-V10`: đã cập nhật `tests/run_tests.gd` `VfxManager.MAX_PARTICLES <= 420` đúng `ENGINE_SPEC.md` v3.0. |

## 4. Điểm Đã Đóng so với `gate0-hd-report.md`
- **`QA-HD-01` (9 `.import` thiếu mipmaps):** 🟢 **ĐÓNG** (`0` lỗi `MIPMAP_DISABLED` trên cả `gate0_cyber` lẫn `all`).
- **`QA-HD-02` (`32` cảnh báo `ALPHA_FRINGE` trên sprites/tiles/icons):** 🟢 **ĐÓNG** (`0` `ALPHA_FRINGE` trên toàn bộ building, overlay, unit, tile, deposit, icon — chỉ còn sót ở 7 file `assets/ui/*.png` mới).
- **`QA-HD-04` (X-Ray chưa dim emissive `M1`):** 🟢 **ĐÓNG** (`0.15` dimming hiển thị rất sạch ở `cyber_gate0_xray_100.png`).
