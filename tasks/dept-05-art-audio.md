# Task Board — Phòng 5: Art & Audio (`DESIGN.md`, `assets/`)

- **Phạm vi sở hữu:** `DESIGN.md` và toàn bộ thư mục `assets/` (sprite, icon, tileset, VFX spec, SFX/BGM).
- **Nguồn sự thật cần đọc:** `AGENTS.md`, `GDD.md` (Mục 2 & 4), `data/resources.json` (khi Phòng 1 hoàn thành).
- **Trạng thái:** `🟢 HOÀN THÀNH TOÀN BỘ (Task 5.1 v1.1 + Task 5.2 + Task 5.3 — 100% M1→M3)`

---

## Task 5.1: Xây dựng `DESIGN.md` — Quy chuẩn Màu sắc, Hình khối & Độ dễ đọc 3 Lớp

**Description:** Thiết lập bộ nhận diện thị giác độc bản cho game trong `DESIGN.md`: bảng màu địa hình 6 Biomes (tông dịu, không tranh tương phản với công trình), 21 màu + hình dạng riêng biệt cho 21 tài nguyên cơ bản (hỗ trợ người mù màu nhờ khác cả **hình khối lẫn màu**), và quy chuẩn phân tách thị giác giữa `Lớp 0 Ống` / `Lớp 1 Băng chuyền & Máy` / `Lớp 2 Điện & Drone`.

**Acceptance criteria:**
- [x] `DESIGN.md` v1.0 đã xong & đạt WCAG AA/AAA.
- [x] **Cập nhật `DESIGN.md` v1.1 (Chốt Checkpoint 0 của Sếp):**
  - Đổi hướng chính thức sang **Godot 4 + Pixel Art chia tỉ lệ linh hoạt kiểu Mindustry** (`32×32 px/ô`, vật phẩm băng chuyền `10–14 px`, công trình `32/64/96/128/160 px`, Robot/Địch/Tháp chia tỉ lệ pixel riêng theo kích thước thực tế, `Nearest-Neighbor`).
  - Bổ sung quy chuẩn hiển thị **Sương mù chiến tranh (Fog of War)**: 3 trạng thái `UNEXPLORED / EXPLORED / VISIBLE` + đường viền mềm & quét sóng `T5 Radar`.
  - Bổ sung quy chuẩn hình dáng cho **Drone người chơi (không vũ khí, có tia đào & tia xây)**, **7 mã biến thể đôi (81 khối)** và khung **Box-Select RTS** cho Robot.
- [x] 21 tài nguyên cơ bản không trùng cặp `(Màu + Hình dáng)` — ví dụ `Thiếc` và `Chì`, `Sắt` và `Thép`, `Nước` và `Chất làm mát` phân biệt được ngay ở kích thước icon 12×12px chạy trên băng chuyền.
- [x] Định nghĩa rõ ngôn ngữ ký hiệu cổng vào/ra, vạch đầy ngăn chứa (cho máy 2–3 đầu ra như `M8`), và cách vẽ bóng mờ Lớp 0 (~35%) không bị rối mắt.

**Verification:**
- [x] Kiểm tra đối chiếu đủ 21 tài nguyên + 6 Biomes + 8 nhóm công trình trong `GDD.md`.
- [x] Trình PM & Sếp duyệt Checkpoint 0 và cập nhật v1.1 khớp 100% `contracts/ENGINE_SPEC.md` & `contracts/SIM_API.md`.

**Handoff (Task 5.1 v1.1):**
- **Files đã tạo/sửa:** `DESIGN.md` (v1.1), `tasks/dept-05-art-audio.md`
- **Lệnh kiểm chứng & kết quả:** Script PowerShell đối chiếu **55/55** mục hợp đồng (`ENGINE_SPEC.md` & `SIM_API.md`), **6/6** `biome_id` (`data/biomes.json`), **21/21** `resource_id` cơ bản (`data/resources.json`) → PASS 100% (0 thiếu).
- **Vấn đề/Phụ thuộc mới:** Không còn chờ duyệt phong cách. Đang chờ Phòng 1 hoàn thành `data/buildings.json` (Task 1.2) để triển khai `Task 5.2` (`assets/MANIFEST.json` + `assets/AUDIO_SPEC.md`).
- **Bước tiếp theo:** Ngay khi Phòng 1 bàn giao `data/buildings.json`, chạy `Task 5.2`.

**Dependencies:** None

**Files likely touched:**
- `DESIGN.md`

**Estimated scope:** Small (1 file)

---

## Task 5.2: Lập Asset Manifest & Quy chuẩn Âm thanh (M1 → M3)

**Description:** Lập danh sách chi tiết toàn bộ tài sản hình ảnh và âm thanh cần sản xuất, tách rõ gói **M1 (cần ngay)** và gói **M2–M3 (sau)** kèm quy ước đặt tên tệp đồng bộ 100% với `id` của Phòng 1 (`data/*.json`).

**Acceptance criteria:**
- [x] `assets/MANIFEST.json` liệt kê đủ toàn bộ **6 Biomes** (`plains_forest`, `rocky_hills` ở M1; 4 biome ngoài ở M2), **54 tài nguyên** (`12×12` belt + `24×24` icon UI, không trùng silhouette), **81 `building_id`** khớp 1:1 `data/buildings.json` (gồm đủ 7 cặp biến thể đôi `V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`, `layers` `idle/active/arrow/warning` + `turret` cho `W1–W9` + `fill_gauge` cho `M8/D6/K2`), **17 đơn vị** (`player_drone` `22×22` không nòng súng, drone/bot/xe tăng/tàu bay phe mình & địch M1–M3 + Boss `80×80`), và danh mục âm thanh `53 SFX + 5 BGM`.
- [x] `assets/AUDIO_SPEC.md` mô tả đầy đủ bộ SFX & BGM từ M1–M3 (xây/phá, `drone_mine_loop`/`drone_weld_loop`, hum nhà máy, 6 cảnh báo `SIM_API` + nổ `D8`, vũ khí `W1–W9`, địch/sóng, RTS/UI, Tech Tree, 5 BGM) kèm luật **Audio Pooling & Cooldown** (`Master / SFX / Ambience / UI`, `max_polyphony`, `cooldown_ms`, `distance_attenuation_px`, gom cụm nhà máy).

**Verification:**
- [x] Đối chiếu 1:1 bằng Python: **6/6** `biome_id`, **54/54** `resource_id` (54 silhouette riêng biệt), **81/81** `building_id` khớp `data/*.json`, JSON hợp lệ (`schema_version: "1.1.0"`, `base_tile_px: 32`, `texture_filter: "nearest"`), và 100% `53 SFX + 5 BGM` khớp giữa `MANIFEST.json` và `AUDIO_SPEC.md`.

**Handoff (Task 5.2):**
- **Files đã tạo/sửa:** `assets/MANIFEST.json`, `assets/AUDIO_SPEC.md`, `tasks/dept-05-art-audio.md`
- **Lệnh kiểm chứng & kết quả:** Script Python đối chiếu 1:1 `MANIFEST.json` + `AUDIO_SPEC.md` với `data/biomes.json`, `data/resources.json`, `data/buildings.json` → `ALL CHECKS PASSED: 6 biomes, 54 resources, 81 buildings, 17 units, 53 SFX, 5 BGM`.
- **Bước tiếp theo:** Sẵn sàng triển khai **Task 5.3** (xuất file `.png` & `.wav` thực tế cho gói M1 trước, sau đó M2–M3).

**Dependencies:** Task 5.1 (đối chiếu `id` với Task 1.1–1.2)

**Files likely touched:**
- `assets/MANIFEST.json`
- `assets/AUDIO_SPEC.md`

**Estimated scope:** Small (2 files)

---

## Task 5.3: Sản xuất Bộ Tài sản M1 (Sprites / Icons / SFX)

**Description:** Tạo đầy đủ bộ hình ảnh (SVG/PNG/atlas tùy Engine ở Checkpoint 0) và hiệu ứng âm thanh M1 theo đúng `DESIGN.md` và `assets/MANIFEST.json` để Phòng 4 gắn trực tiếp vào game.

**Acceptance criteria:**
- [x] 100% mục M1–M3 trong `assets/MANIFEST.json` có tệp thực tế (**394 PNG + 58 WAV**, 0 đường dẫn vỡ, đúng kích thước `1×1..5×5`, PNG RGBA `Nearest-Neighbor`).
  - `assets/tiles/`: `12` tile địa hình 6 Biomes (`a/b`) + `gravel_road.png` (`32×32 px`).
  - `assets/icons/resources/`: `54` `<id>_belt.png` (`12×12`) + `54` `<id>.png` (`24×24`), viền tối `1px` `#0E131A`, phân biệt rõ `iron_ore/iron_ingot/steel`, `tin_ore/lead_ore`, `water/coolant`, `crude_oil/liquid_fuel/lubricant`.
  - `assets/sprites/buildings/`: Đủ `81` `building_id` (`idle`, `active`, `arrow`, `warning_overlay.png` `16×16`, `turret` cho `W1–W9`, `fill_gauge` cho `M8/D6/K2`), tách biệt rõ 7 cặp biến thể đôi (`V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`).
  - `assets/sprites/units/`: Đủ `17` đơn vị (`player_drone` `22×22` không nòng súng, 8 đồng minh, 8 địch gồm `boss_juggernaut` `80×80`).
- [x] Bộ âm thanh `53 SFX` + `5 BGM` WAV PCM 16-bit (`22,050 Hz`) được tổng hợp 100% nguyên bản theo `AUDIO_SPEC.md`, biên độ chuẩn hóa `≤ 0.70` (0 clipping).

**Verification:**
- [x] Script kiểm chứng tự động khớp 100% đường dẫn, kích thước PNG `IHDR` và đỉnh sóng WAV (`≤ 0.75`) với `assets/MANIFEST.json` → `VERIFICATION PASSED: 394 unique PNG files & 58 unique WAV files verified 100%.`
- [ ] Phòng 4 xác nhận nạp lên bản đồ 3 lớp rõ nét ở mức zoom 50%–200% *(chờ bước tích hợp của Phòng 4)*.

**Handoff (Task 5.3):**
- **Files đã tạo/sửa:**
  - `assets/tiles/*.png` (`13` files)
  - `assets/icons/resources/*.png` (`108` files)
  - `assets/sprites/buildings/*.png` (`256` files)
  - `assets/sprites/units/*.png` (`17` files)
  - `assets/audio/sfx/*.wav` (`53` files) & `assets/audio/bgm/*.wav` (`5` files)
  - `tasks/dept-05-art-audio.md`
- **Kết quả kiểm tra:** `394/394` PNG hợp lệ đúng kích thước pixel + `58/58` WAV 16-bit PCM không clipping (0 thiếu).

**Dependencies:** Checkpoint 0, Task 5.2

**Files likely touched:**
- `assets/icons/*`
- `assets/sprites/*`
- `assets/audio/*`

**Estimated scope:** Medium (theo batch asset M1)

---

## Yêu cầu lên PM / Nhật ký bàn giao
- **Task 5.1 v1.1 (Hoàn thành — Đã khóa theo Checkpoint 0):** Đã nâng cấp `DESIGN.md` lên **v1.1** khớp 100% `contracts/ENGINE_SPEC.md` và `contracts/SIM_API.md` (Godot 4.8 + Pixel Art chia tỉ lệ linh hoạt `32×32 px/ô`, `Nearest-Neighbor`, Fog of War 3 trạng thái, `PlayerDrone` không vũ khí, 7 cặp biến thể đôi 81 khối, 6 warning flags, UI RTS & Tech Tree).
- **Task 5.3 (Hoàn thành — Đủ M1→M3):** Đã sản xuất toàn bộ **394 PNG** (`13` tiles, `108` resource icons `12×12` & `24×24`, `256` building sprites cho đủ 81 `building_id`, `17` unit/enemy sprites) và **58 WAV** (`53 SFX + 5 BGM`, 16-bit PCM, 0 clipping), kiểm chứng khớp 100% với `assets/MANIFEST.json`. Sẵn sàng cho Phòng 4 nạp vào Renderer & AudioManager.

---

## Visual Overhaul (`feat/visual-overhaul`) — Wave 0 (`V-01`, `V-02`)

### Task V-01: Cập nhật `DESIGN.md` lên v1.2
- [x] Giữ nguyên toàn bộ Mục 1..8, nâng tiêu đề phiên bản lên **v1.2**.
- [x] Bổ sung **Mục 9: Chuẩn Đồ Họa Đa Lớp, HDR Bloom & Giao Diện Tinh Gọn (v1.2)** (9.1 Kiến trúc Sprite 3 Lớp `_idle`/`_top`/`_emissive` & xóa chevron tĩnh trên `V1/V3/V12`; 9.2 Bảng 6 Phom Dáng Công Trình; 9.3 Thông số HDR Bloom `hdr_2d = true`, `glow_hdr_threshold = 1.15`, an toàn UI LDR; 9.4 Ma trận HUD tinh gọn 5 nút icon + popover `[⚙]`, xóa nút `CN [T]` trùng trên `build_bar.gd`).

### Task V-02: Đóng gói Font Tiếng Việt Miễn Phí (SIL OFL 1.1) vào `assets/fonts/`
- [x] Tải đầy đủ 4 font `.ttf` chính thức từ GitHub (`google/fonts` `ofl/bevietnampro` & `JetBrains/JetBrainsMono`):
  - `assets/fonts/BeVietnamPro-Regular.ttf` (`132,948` bytes, header `00 01 00 00`)
  - `assets/fonts/BeVietnamPro-SemiBold.ttf` (`136,736` bytes, header `00 01 00 00`)
  - `assets/fonts/BeVietnamPro-Bold.ttf` (`140,300` bytes, header `00 01 00 00`)
  - `assets/fonts/JetBrainsMono-Medium.ttf` (`270,316` bytes, header `00 01 00 00`)
- [x] Tạo `assets/fonts/OFL_LICENSE.txt` ghi đầy đủ tác giả, nguồn gốc và toàn văn giấy phép SIL OFL 1.1; kiểm tra đủ bảng glyph tiếng Việt (`Ă Â Đ Ê Ô Ơ Ư` + thanh điệu).
- [x] Cập nhật `assets/MANIFEST.json` lên `schema_version = "1.2.0"` (`source_of_truth` trỏ `DESIGN.md v1.2`), bổ sung mục `fonts` và giữ nguyên toàn bộ `biomes`, `resources`, `buildings`, `units`, `audio`.

---

## Visual Overhaul (`feat/visual-overhaul`) — Wave 1 (`V-03`)

### Task V-03: Bộ Sinh Pixel Art `tools/art_gen/pixel_forge.py` & Gói Core Slice
- [x] Dựng `tools/art_gen/pixel_forge.py` (Python 3.12 + Pillow 13): thư viện primitive `chamfer_rect`, `octagon`, `fill_polygon_315`, 4 bậc sáng-tối `315°` (`+22%` / Midtone Bayer 2×2 & rãnh ghép / `-22%` / `-45%`), `1px #0E131A` outline, `draw_rivets`, `draw_vents`, `draw_hazard_stripe`, `draw_ao_corner`, `draw_port_socket`.
- [x] Xuất gói Core Slice đa lớp (`_idle`, `_active`, `_top`/`_turret`, `_emissive` RGBA8 Nearest-Neighbor):
  - `C1` (`160×160`: `C1_idle`, `C1_active`, `C1_top`, `C1_emissive` — 20 hốc cổng + pháo đài bát giác + lõi cyan)
  - `K1` (`64×64`: `K1_idle`, `K1_active`, `K1_top` — khung giàn hở 4 chân nhìn xuyên mỏ + mũi khoan xoay)
  - `V1` (`32×32`: `V1_idle`, `V1_active` — rãnh tối vân ngang, **0 chevron tĩnh**)
  - `M1` (`64×64`: `M1_idle`, `M1_active`, `M1_emissive` — lò vát góc + vỉ lửa lộ thiên)
  - `W1` (`32×32` base + `20×20` turret + `_emissive` hướng Đông `+X`)
  - `T1b` (`32×32` phủ `x=1..30, y=1..30` gạch đá 3 hàng)
  - `player_drone` (`22×22` + `player_drone_emissive` hướng Đông `+X`)
- [x] Xuất địa hình, auto-tile bờ nước, 5 mỏ & 3 đạo cụ (`assets/tiles/`): `biome_plains_forest_{a,b}.png`, `water_deep.png`, `water_shore_{n,e,s,w}.png`, `deposit_{stone,iron_ore,copper_ore,coal,wood}.png`, `prop_{tree_a,tree_b,rock_a}.png`.
- [x] Xuất `assets/previews/contact_sheet_wave1.png` và chạy audit tự động (`19/19` Hero sprites đạt `>= 7` màu opaque, mảng phẳng lớn nhất `<= 35%` ở cả hai chỉ số `MAX_CC%` và `MAX_1COL%`, `V1` 0 chevron tĩnh).

---

## Visual Overhaul (`feat/visual-overhaul`) — Wave 2 (`V-07`, `V-08`)

### Task V-07: Nâng Cấp Toàn Bộ 81 Biến Thể Công Trình (`assets/sprites/buildings/`)
- [x] Mở rộng `tools/art_gen/pixel_forge.py` hỗ trợ `--scope buildings`, `--scope resources_units_biomes`, `--scope all`.
- [x] Xuất toàn bộ **81 biến thể công trình** khớp 1:1 `data/buildings.json` & `assets/MANIFEST.json` (`323` PNG công trình):
  - Tiến hóa vật liệu rõ rệt `T0 → T3` (gỗ/đá → gạch/thép → bê tông/thép đen + vạch vàng-đen → titan tối/bạc + ống cyan).
  - Giữ **0 chevron tĩnh** trong `V1_idle/active`, `V3_idle/active`, `V12_idle/active`.
  - Tách biệt rõ 7 cặp biến thể đôi (`V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`).
  - Xuất lớp `_top.png` (`C1`, `K1–K9`, `D1`, `D6`, `D8`, `T5`), 9 nòng xoay `_turret.png` (`W1–W9`, tỉ lệ `20/36/56 px` hướng Đông `+X`), và `_emissive.png` cho toàn bộ công trình phát sáng (`M1–M16` gồm `M8` 3 tháp chưng cất, `D1–D8`, `T4b/T5/T7b/T9/T10a/T10b/T11`, `W1–W9`, `R1–R6`).
- [x] Xuất `assets/previews/contact_sheet_buildings.png`.

### Task V-08: Toàn Bộ 6 Biomes, Đạo Cụ, 19 Mỏ, 108 Icon Tài Nguyên & 17 Đơn Vị
- [x] Xuất **6 Biomes** (`a/b`, `32×32 px`, seamless `<= 8%` delta) + `gravel_road.png` + `water_deep`/`water_shore_{n,e,s,w}` + `lava_deep`/`lava_shore_{n,e,s,w}` + **7 đạo cụ** (`prop_tree_{a,b}`, `prop_rock_a`, `prop_cactus_a`, `prop_swamp_moss_a`, `prop_volcanic_vent_a`, `prop_ice_crystal_a`) + **19 mỏ tài nguyên T0** (`assets/tiles/`: `49` PNG).
- [x] Xuất **108 icon tài nguyên** (`54 × 12×12 _belt` + `54 × 24×24 UI`) tách biệt hoàn toàn 4 cặp nhạy cảm.
- [x] Xuất **17 đơn vị** (`player_drone`, 8 đồng minh `R1–R6`, 8 địch gồm `boss_juggernaut` `80×80`) kèm **17 `<unit_id>_emissive.png`** (`34` PNG).
- [x] Xuất `assets/previews/contact_sheet_resources.png` & `assets/previews/contact_sheet_units_biomes.png`.
- [x] Đồng bộ `assets/MANIFEST.json` (giữ nguyên cấu trúc hợp lệ cho `validate_data.ps1`, bổ sung đường dẫn `_top`/`_emissive`).
- [x] Kiểm chứng toàn diện: `python tests/validate_visuals.py --scope all` → **`[PASS] 514 checks passed, 0 errors`**; `tests/validate_data.ps1` → **`[PASS]`**.
