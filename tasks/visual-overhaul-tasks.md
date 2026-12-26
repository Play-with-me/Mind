# Danh Sách Task Chi Tiết — Nâng Cấp Đồ Họa, VFX & UI/UX (`V-01` → `V-12`)

> **Kế hoạch nguồn:** `tasks/plan-visual-overhaul.md` · **Nhánh làm việc:** `feat/visual-overhaul` (tách từ `feat/mindustry-overhaul` `1466609`)  
> **Vùng đóng băng (CẤM SỬA):** `data/*`, `src/sim/*`, `src/combat/*`.

---

## Wave 0: Tách Nhánh, Khóa Spec v1.2 & Font Chữ

### Task V-01: Tạo nhánh `feat/visual-overhaul` & Cập nhật `DESIGN.md` v1.2
- **Phụ trách:** PM (Ban Quản lý Dự án) + **`dept-5` (Phòng 5 · Mỹ thuật & Âm thanh)** (`DESIGN.md`)
- **Mô tả:** Tạo nhánh `feat/visual-overhaul` từ `feat/mindustry-overhaul` (`1466609`). Bổ sung Mục 9 vào `DESIGN.md` (lên **v1.2**): chuẩn 3 lớp sprite (`_idle` base / `_top` animated / `_emissive` HDR), bảng 6 phom dáng công trình (cấm ô vuông + chấm tròn), thông số `WorldEnvironment` (`hdr_2d=true`, `glow_hdr_threshold=1.15`), và bố cục HUD rút gọn (`5` nút icon + `[⚙]`).
- **Tiêu chí nghiệm thu:**
  - [ ] Nhánh `main` (`58fb7bf`) và `feat/mindustry-overhaul` (`1466609`) còn nguyên vẹn; `HEAD` nằm trên `feat/visual-overhaul`.
  - [ ] `DESIGN.md` v1.2 ghi đầy đủ thông số 6 phom dáng, quy tắc màu/bevel 4 bậc, và ma trận nút HUD mới.
- **Files chạm:** `DESIGN.md` · **Phạm vi:** XS (1 file)

### Task V-02: Đóng gói Font Tiếng Việt Miễn Phí (SIL OFL) vào `assets/fonts/`
- **Phụ trách:** **`dept-5` (Phòng 5 · Mỹ thuật & Âm thanh)**
- **Mô tả:** Tải/đóng gói các tệp `.ttf` chính thức giấy phép **SIL OFL** vào `assets/fonts/`: `BeVietnamPro-Regular.ttf`, `BeVietnamPro-SemiBold.ttf`, `BeVietnamPro-Bold.ttf`, `JetBrainsMono-Medium.ttf` kèm `assets/fonts/OFL_LICENSE.txt` và cập nhật mục `fonts` trong `assets/MANIFEST.json`. (Nếu mạng chặn, tạo script tải lại + ghi rõ cấu hình fallback `SystemFont` cho `ui-ux`).
- **Tiêu chí nghiệm thu:**
  - [ ] Tồn tại đầy đủ các tệp `.ttf` hợp lệ (`> 20 KB`/file, kiểm tra header TTF/OTF) trong `assets/fonts/` và file giấy phép `OFL_LICENSE.txt`.
  - [ ] Đủ dấu tiếng Việt (`Ă Â Đ Ê Ô Ơ Ư` + thanh điệu).
- **Files chạm:** `assets/fonts/*`, `assets/MANIFEST.json` · **Phạm vi:** S (5 files)

---

## Wave 1: Bản Mẫu Kiểm Chứng 1 Màn Hình (Core Slice — 6 Hero + Render/VFX + UI)

### Task V-03: Dựng Bộ Sinh Pixel Art Đa Tầng (Python Pillow) & Xuất Gói 6 Hero Core Slice
- **Phụ trách:** **`dept-5` (Phòng 5 · Mỹ thuật & Âm thanh)**
- **Mô tả:** Viết bộ công cụ Pixel Art chuẩn công nghiệp `tools/art_gen/pixel_forge.py` (dùng Python 3.12 + Pillow 13 có sẵn) có các primitive vẽ pixel thật: vát góc chamfer, 4 mức sáng-tối `315°` (top-left highlight, bottom-right shadow, deep recess, `1px #0E131A` outline), rãnh tản nhiệt, đinh tán, dithering kim loại nhẹ, bóng AO góc, và tách xuất đồng thời `<id>_idle.png` + `<id>_top.png` + `<id>_emissive.png`. Xuất trước gói **Core Slice**:
  - **6 công trình + 1 Drone:** `C1` (pháo đài bát giác `160×160` + lõi xoay `_top` + vòng năng lượng `_emissive`), `K1` (khung giàn hở 4 chân `64×64` nhìn xuyên mỏ + đầu khoan xoay `_top`), `V1` (băng chuyền rãnh tối có 2 gờ ray kim loại, **0 chevron tĩnh**), `M1` (lò nung vát góc có vỉ lửa lộ thiên + `_emissive` cam), `W1` (đế bát giác + nòng pháo chi tiết `_turret`), `T1b` (tường đá vát 3D), `player_drone` (thân cơ khí có cánh đẩy + lõi phát sáng `_emissive`).
  - **Địa hình & Mỏ Core Slice:** `biome_plains_forest_{a,b}.png` có hạt cỏ tinh tế; bộ tile bờ nước (`water_deep`, `water_shore_*`); bộ sprite mỏ quặng thật (`deposit_stone`, `deposit_iron_ore`, `deposit_copper_ore`, `deposit_coal`, `deposit_wood`) với tinh thể phản sáng; 3 đạo cụ môi trường (`prop_tree_a/b`, `prop_rock_a`).
  - Xuất bảng xem trước `4×` (`qa-reports/screenshots/contact_sheet_wave1.png` — hoặc giao vào `assets/previews/` cho QA xem).
- **Tiêu chí nghiệm thu:**
  - [ ] Mọi sprite Hero đạt `>= 6` sắc độ không trong suốt, không có mảng phẳng đơn sắc `> 35%` diện tích, đúng chuẩn RGBA8 & kích thước MANIFEST.
  - [ ] `V1_idle.png` không chứa chevron tĩnh; `C1`, `K1`, `M1`, `player_drone` có đủ lớp `_top` / `_emissive` tách sạch alpha.
- **Dependencies:** V-01
- **Files chạm:** `tools/art_gen/pixel_forge.py`, `assets/sprites/buildings/{C1,K1,V1,M1,W1,T1b}_*.png`, `assets/sprites/units/player_drone*.png`, `assets/tiles/*` · **Phạm vi:** M

### Task V-04: Nâng Cấp `renderer.gd` Đa Lớp, Auto-Tile Địa Hình, `vfx_manager.gd` & Trauma Shake
- **Phụ trách:** **`dept-4a` (Phòng 4 · Tổ Hiển thị & Hiệu ứng)**
- **Mô tả:**
  1. Bật `rendering/viewport/hdr_2d=true` trong `project.godot`.
  2. Sửa `src/render/renderer.gd`:
     - Bỏ bug `return` sớm triệt tiêu animation (`renderer.gd:730-747`): sau khi vẽ `_idle.png` (base), **luôn vẽ tiếp** lớp `_top.png` (xoay đầu khoan `K1–K9`, quay lõi `C1`, quay tuabin `D1/D6`, giật nòng pháo `W1/W3–W9`) và thu thập vẽ lớp `_emissive.png` trên relay `EmissiveZ45` (`BLEND_MODE_ADD`, `modulate = Color(1.45, 1.45, 1.45, 1.0)`).
     - Với `V1/V3/V12`: chỉ vẽ 1 lớp vạch chuyển động sạch bên trong lòng rãnh tối (hết lỗi vẽ chồng chevron đôi).
     - Nâng `rebuild_terrain_cache()`: auto-tiling 4 cạnh (`N/E/S/W`) cho bờ sông/nước (cát bờ + sóng động), bờ dung nham phát sáng, viền chuyển dithering 2px giữa 6 Biomes; nạp sprite `assets/tiles/deposit_*.png` thay thế khối `fill_rect` cũ; vẽ đạo cụ môi trường không cản lối theo seed.
     - Vẽ tia hologram xanh khi công trình đang trong tiến trình xây đa tick (`build_queue`) & hiệu ứng hit-flash trắng `80ms` khi địch/nhà nhận sát thương.
  3. Tạo `src/render/vfx_manager.gd`: hệ thống pool tối đa `180` hạt nhẹ (0 tạo node mỗi frame): khói lò `M1/M3/D1`, tia lửa đào/hàn của `PlayerDrone`, chớp nòng + vệt đạn sáng, sóng nổ & mảnh vỡ khi phá hủy.
  4. Bổ sung `add_trauma(amount: float)` + tùy chọn `shake_enabled: bool` vào `src/render/camera.gd` (decay bằng thời gian thực độc lập pause/hit-stop).
- **Tiêu chí nghiệm thu:**
  - [ ] `src/render/*.gd` vượt `--check-only` 0 lỗi, 0 cảnh báo; không sửa bất kỳ file nào trong `src/sim/` hoặc `src/combat/`.
  - [ ] Khi chạy thực tế: thấy rõ đầu khoan `K1` xoay, lõi `C1` & lò `M1` phát sáng HDR, khói/tia lửa bay mượt, bờ nước mượt không còn ô vuông thô.
- **Dependencies:** V-03
- **Files chạm:** `project.godot`, `src/render/renderer.gd`, `src/render/vfx_manager.gd`, `src/render/camera.gd`, `src/render/layer_overlay.gd` · **Phạm vi:** M (5 files)

### Task V-05: Rút Gọn 50% Rối Rắm HUD/BuildBar, Nhúng Font Việt & Gắn HDR `WorldEnvironment`
- **Phụ trách:** **`dept-4b` (Phòng 4 · Tổ Giao diện & Trải nghiệm)**
- **Mô tả:**
  1. Cập nhật `src/ui/ui_theme.gd`: nạp font thật từ `assets/fonts/` (`BeVietnamPro` cho text UI, `JetBrainsMono` cho số liệu/badge, có `SystemFont` fallback); nâng `make_panel_style` / `make_button_style` / `make_slot_style` sang phong cách công nghiệp có viền sáng mép trên `1px` + rãnh tối `1px` + nền trong sâu gọn gàng.
  2. Rút gọn `src/ui/hud.gd`:
     - Cắt cụm nút phải từ **9 nút chữ → 5 nút icon nhỏ gọn** (`[Ống Tab]`, `[Map M]`, `[Dừng Space]`, `[CN T]`, `[⚙ Menu hệ thống]`); chuyển `Lưu`, `Cài đặt`, `Bật/Tắt Âm`, `Cam [V]`, `Về Menu [Esc]` vào popover sạch mở từ `[⚙]`.
     - Giữ nguyên toàn bộ public methods & signals hiện có để không vỡ `main.gd` và bộ test `run_tests.gd`.
  3. Nâng cấp `src/ui/build_bar.gd`: xóa nút `CN [T]` bị trùng lặp; nén thanh xây dựng gọn hơn, ưu tiên icon công trình `36×36` sắc nét, badge tầng nhỏ gọn, tooltip sạch không che khuất.
  4. Cập nhật `src/ui/main.gd` & `src/ui/settings_modal.gd`: gắn `WorldEnvironment` (`BG_CANVAS`, `glow_enabled=true`, `glow_hdr_threshold=1.15`, `glow_intensity=0.45`, `glow_bloom=0.15`), kết nối `VfxManager`, và thêm 2 tùy chọn trong `SettingsModal` (`Bật/Tắt Hiệu ứng Glow`, `Bật/Tắt Rung màn hình`).
  5. Đánh bóng `src/ui/main_menu.gd` với font mới & khung tiêu đề sắc nét.
- **Tiêu chí nghiệm thu:**
  - [ ] Toàn bộ UI dùng `Be Vietnam Pro` + `JetBrains Mono` sắc nét tiếng Việt, 0 chữ bị nhòe do Bloom.
  - [ ] Số nút chữ trên thanh HUD giảm `>= 45%`, không còn nút `CN [T]` bị lặp; kiểm tra layout sạch tại `1280×720`, `1920×1080`, `2560×1080`.
- **Dependencies:** V-02, V-04 (kết nối `VfxManager` & `camera.shake_enabled`)
- **Files chạm:** `src/ui/ui_theme.gd`, `src/ui/hud.gd`, `src/ui/build_bar.gd`, `src/ui/main.gd`, `src/ui/settings_modal.gd`, `src/ui/main_menu.gd` · **Phạm vi:** M (6 files — tách làm 2 commit nhỏ nếu cần)

### Task V-06: GATE 0 — Kiểm Định Tự Động & Soi Ảnh Chụp Thật Core Slice (`1080p` & `720p`)
- **Phụ trách:** **`dept-6` (Phòng 6 · Kiểm thử & Nghiệm thu)**
- **Mô tả:**
  1. Tạo `tests/validate_visuals.py` (Python Pillow): tự động kiểm tra mọi PNG mục tiêu đạt `RGBA8`, `>= 6` màu khác nhau (chặn art phẳng 2 màu), không có mảng đơn sắc phẳng `> 35%`, kích thước khớp `MANIFEST.json`, và `assets/fonts/` có `.ttf` hợp lệ.
  2. Tạo `tests/capture_visual_slice.gd`: khởi chạy `MainGame` trên seed 42, dựng nhanh cụm nhà máy mẫu quanh `C1` (`K1`, `V1`, `M1`, `W1`, `T1b`, `player_drone` đang đào/xây, bờ nước + mỏ), chạy 90 tick, và lưu ảnh chụp thật `qa-reports/screenshots/gate0_gameplay_1080p.png`, `gate0_gameplay_720p.png`, `gate0_menu_1080p.png`.
  3. **Dùng `read_file` soi trực tiếp các ảnh chụp thật & Contact Sheet** để kiểm chứng 6 tiêu chí thị giác Gate 0; nếu đạt mới báo Coordinator mở khóa Wave 2.
- **Tiêu chí nghiệm thu:**
  - [ ] `validate_visuals.py --scope wave1` báo `PASS`.
  - [ ] Ảnh chụp thật `1080p` & `720p` xác nhận: HUD sắc nét không bị nhòe Bloom, 0 tràn chữ/chồng lấp, 6 khối Hero có chiều sâu bevel + ánh sáng + hạt VFX rõ ràng.
  - [ ] Toàn bộ `tests/run_tests.gd` (`201+` tests) vẫn `PASS` 100%.
- **Dependencies:** V-03, V-04, V-05
- **Files chạm:** `tests/validate_visuals.py`, `tests/capture_visual_slice.gd`, `qa-reports/screenshots/*` · **Phạm vi:** S (2 scripts + screenshots)

---

## Wave 2: Nhân Rộng Toàn Bộ 81 Công Trình, 6 Biomes, 54 Tài Nguyên & 17 Đơn Vị

### Task V-07: Nâng Cấp Toàn Bộ 81 Biến Thể Công Trình Theo 6 Phom Dáng Đã Duyệt Ở Gate 0
- **Phụ trách:** **`dept-5` (Phòng 5 · Mỹ thuật & Âm thanh)**
- **Mô tả:** Mở rộng `tools/art_gen/pixel_forge.py` xuất toàn bộ **81 biến thể công trình** (`C1`, `K1–K9`, `V1–V14`, `M1–M16`, `D1–D8`, `T1a–T11`, `W1–W9`, `R1–R6`) theo đúng 6 phom dáng, tiến hóa vật liệu rõ rệt `T0 → T3` (gỗ/đá → gạch/sắt → bê tông/thép + vạch an toàn → hợp kim titan tối + ống phát sáng cyan), đủ lớp `_idle`, `_active`, `_top` (nơi có bộ phận quay/chuyển động), `_emissive` (nơi có lửa/điện/lõi), và **8 nòng pháo xoay chi tiết** (`W1, W3–W9`). Đặc biệt chăm chút các khối biểu tượng: `M8` (3 tháp chưng cất có kính màu 3 phân đoạn), `D6` (địa nhiệt), `D8` (lò lõi 4×4), `T11` (máy tạo khiên), `R6` (bệ nâng cấp 4×4).
- **Tiêu chí nghiệm thu:**
  - [ ] 100% 81 biến thể vượt `tests/validate_visuals.py --scope buildings`.
  - [ ] Xuất Contact Sheet tổng hợp theo 8 nhóm (`C..R`) để kiểm tra trực quan không bị lặp khuôn vuông.
- **Dependencies:** V-06 (Gate 0 PASS)
- **Files chạm:** `tools/art_gen/pixel_forge.py`, `assets/sprites/buildings/*`, `assets/MANIFEST.json` · **Phạm vi:** M (batch generator)

### Task V-08: Nâng Cấp Toàn Bộ 6 Biomes, 21 Mỏ, 54 Icon Tài Nguyên & 17 Đơn Vị/Địch/Boss
- **Phụ trách:** **`dept-5` (Phòng 5 · Mỹ thuật & Âm thanh)**
- **Mô tả:**
  - 6 bộ tile địa hình Biome (`plains_forest`, `rocky_hills`, `desert_salt_flats`, `swamp_wetlands`, `volcanic_belt`, `polar_tundra`) có vân địa chất mềm mượt (`≤ 8%` chênh sáng) + tile bờ/chuyển tiếp + đạo cụ môi trường theo từng biome (cây, đá, xương rồng/muối, rêu đầm lầy, khe nham, tinh thể băng).
  - 21 sprite mỏ tài nguyên sắc nét (`assets/tiles/deposit_*.png`) và **108 icon tài nguyên** (`54× 12×12 _belt` + `54× 24×24 HUD`) có vát sáng & viền tối `1px` phân biệt tuyệt đối các cặp nhạy cảm (`Sắt/Thép`, `Thiếc/Chì`, `Nước/Làm mát`, `Dầu thô/Xăng/Dầu bôi trơn`).
  - **17 sprite đơn vị** (`player_drone`, 8 Robot `R1–R6`, 8 Địch + `boss_juggernaut` `80×80`) kèm `_emissive.png` cho mắt/lõi/động cơ đẩy.
- **Tiêu chí nghiệm thu:**
  - [ ] 100% tile/icon/unit vượt `tests/validate_visuals.py --scope all`.
  - [ ] Xuất Contact Sheet cho 54 tài nguyên & 17 đơn vị để kiểm chứng độ dễ đọc ở kích thước thật.
- **Dependencies:** V-06 (Gate 0 PASS)
- **Files chạm:** `tools/art_gen/pixel_forge.py`, `assets/tiles/*`, `assets/icons/resources/*`, `assets/sprites/units/*`, `assets/MANIFEST.json` · **Phạm vi:** M

### Task V-09: Hoàn Thiện Hoạt Ảnh & Đánh Bóng UI Toàn Diện (`M2–M3`, Inspector, TechTree, Minimap)
- **Phụ trách:** **`dept-4a` (Phòng 4 · Tổ Hiển thị & Hiệu ứng)** (`src/render/`) & **`dept-4b` (Phòng 4 · Tổ Giao diện & Trải nghiệm)** (`src/ui/`) — song song, không trùng file
- **Mô tả:**
  - **`dept-4a`:** Nối toàn bộ `_top` & `_emissive` mới cho 81 công trình và 17 đơn vị trong `renderer.gd`; thêm giật lùi nòng pháo + vỏ đạn khi bắn (`W1–W9`), nhịp chớp đỏ cảnh báo quá nhiệt cho `D8`, vạch kính 3 phân đoạn đẹp cho `M8`, vòm lục giác bán trong suốt phát sáng cho `T11`, và chuyển động sóng nhẹ trên nước/dung nham.
  - **`dept-4b`:** Đánh bóng đồng bộ `inspector.gd` (thẻ thông số gọn có thanh tiến độ sắc nét + icon tài nguyên lớn), `tech_tree_panel.gd` (thẻ node có viền tầng rõ, lọc/tìm kiếm mượt), `minimap_panel.gd` (khung radar vát góc + nút mở rộng gọn).
- **Tiêu chí nghiệm thu:**
  - [ ] Toàn bộ `src/render/*.gd` & `src/ui/*.gd` sạch lỗi `--check-only`, 0 cảnh báo runtime khi chạy chế độ cửa sổ.
  - [ ] X-Ray Lớp 0 (`Tab`) vẫn hiển thị rõ `100%` ống ngầm + làm mờ Lớp 1 `40%` như `DESIGN.md`.
- **Dependencies:** V-07, V-08
- **Files chạm:** `src/render/renderer.gd`, `src/render/vfx_manager.gd`, `src/ui/inspector.gd`, `src/ui/tech_tree_panel.gd`, `src/ui/minimap_panel.gd` · **Phạm vi:** M (5 files)

---

## Wave 3: Kiểm Thử Toàn Hệ Thống, Soi Ảnh Cuối & Push GitHub

### Task V-10: Kiểm Thử Hồi Quy Toàn Dự Án & Chụp Bộ Ảnh Nghiệm Thu Cuối
- **Phụ trách:** **`dept-6` (Phòng 6 · Kiểm thử & Nghiệm thu)**
- **Mô tả:** Chạy toàn bộ cổng kiểm thử bắt buộc:
  1. `python tests/validate_visuals.py --scope all`
  2. `powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck`
  3. `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://src/sim/self_check.gd`
  4. `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd` *(đảm bảo ≥ 201 PASS, `0` FAIL, `QA-P01 < 10.0 ms/tick`)*
  5. `--check-only` toàn bộ tệp `.gd` (`0` lỗi).
  6. Chụp bộ ảnh nghiệm thu cuối (`main_menu_1080p`, `gameplay_base_1080p`, `gameplay_xray_1080p`, `gameplay_combat_1080p`, `gameplay_720p`) bằng `tests/capture_visual_slice.gd`.
- **Tiêu chí nghiệm thu:**
  - [ ] 100% lệnh kiểm thử trả Exit `0`, `0` regression trên lõi mô phỏng & chiến đấu.
- **Dependencies:** V-09
- **Files chạm:** `tests/run_tests.gd`, `tests/capture_visual_slice.gd`, `qa-reports/screenshots/*` · **Phạm vi:** S

### Task V-11: Nghiệm Thu Thị Giác Thực Tế & Xuất `qa-reports/visual-overhaul-report.md`
- **Phụ trách:** **`dept-6` (Phòng 6 · Kiểm thử & Nghiệm thu)**
- **Mô tả:** Dùng `read_file` kiểm tra trực tiếp toàn bộ bộ ảnh chụp cuối + Contact Sheet, kiểm tra `1280×720` và `1920×1080` không tràn/chồng lấp/nhòe Bloom, tổng hợp báo cáo Trước/Sau kèm bảng kết quả kiểm thử vào `qa-reports/visual-overhaul-report.md`. Nếu còn lỗi thị giác `🔴`, hoàn trả đúng luồng (`art-lead`/`render-vfx`/`ui-ux`) sửa dứt điểm trước khi ký PASS.
- **Tiêu chí nghiệm thu:**
  - [ ] `0` lỗi `🔴 Blocker` và `0` lỗi `🟡 Major` trong `qa-reports/visual-overhaul-report.md`.
- **Dependencies:** V-10
- **Files chạm:** `qa-reports/visual-overhaul-report.md`, `tasks/dept-06-qa-verify.md` · **Phạm vi:** S

### Task V-12: Cập Nhật `README.md`, `PROJECT_MEMORY.md`, Commit Theo Wave & Push `feat/visual-overhaul`
- **Phụ trách:** **PM (Ban Quản lý Dự án / Coordinator)**
- **Mô tả:** Cập nhật `README.md` tiếng Việt (mô tả nhánh `feat/visual-overhaul`, tính năng đồ họa/HDR Glow/VFX/UI mới, cách mở bằng `PlayMInd.vbs`/`PlayMInd.bat`/`MInd.lnk`), cập nhật `.agents/PROJECT_MEMORY.md` & đánh dấu `[x]` toàn bộ `tasks/visual-overhaul-tasks.md`, kiểm tra launcher Windows chạy sạch, commit gọn và `git push -u origin feat/visual-overhaul` lên `https://github.com/Play-with-me/Mind.git`.
- **Tiêu chí nghiệm thu:**
  - [ ] `git status` sạch (`working tree clean`), `main` (`58fb7bf`) & `feat/mindustry-overhaul` (`1466609`) không bị thay đổi, `origin/feat/visual-overhaul` đã push thành công.
- **Dependencies:** V-11
- **Files chạm:** `README.md`, `.agents/PROJECT_MEMORY.md`, `tasks/visual-overhaul-tasks.md` · **Phạm vi:** XS
