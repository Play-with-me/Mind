# Kế Hoạch Chi Tiết Chặng 2–3 — Phủ 100% `Crisp Earthy Pixel-Diorama` v5.1 & Nghiệm Thu Toàn Game (`ED-06a` → `ED-11`)

> **Nhánh:** `feat/earthy-diorama` (giữ nguyên 100% `main` `58fb7bf`, `feat/mindustry-overhaul` `1466609`, `feat/visual-overhaul` `5bafb38`)  
> **Chuẩn đã khóa (`ART LOCK` + `UI v5.1`):** `64×64 px/ô` · `Nearest-Neighbor` · Bảng **57 màu Earthy Tactical** (`earthy_palette.py`) · Bayer `4×4` subtle dither · Anuken 1px outline · `0 ALPHA_FRINGE` · Emissive `<= 5.0%` · `assets/ <= 45.0 MB`  
> **Vùng đóng băng (0 dòng sửa):** `data/*`, `src/sim/*`, `src/combat/*` (`221/221 PASS`, `29/29 self_check`)

---

## 1. 5 Bẫy Nghiêm Trọng Đã Phát Hiện Qua Red-Team (`/ultrathinking-pro`) — Bắt Buộc Xử Lý Trong Kế Hoạch

| # | Lỗi gốc đã xác minh (`file:line`) | Hậu quả nếu làm theo bản cũ | Cách khóa triệt để trong Kế hoạch này |
|---|---|---|---|
| **R1** | **Legacy `32px` `*_active.png` đè sprite `64px` lúc chạy** (`src/render/renderer.gd:3455-3460`) | `81/81` công trình (kể cả `11/12` công trình Chặng 1) vẫn còn file `*_active.png` neon `32px` cũ trên đĩa → hễ máy chạy hoặc ống có nước sẽ **bật ngược về đồ họa neon `32px`!** | **`ED-06` & `ED-07`:** Xóa sạch toàn bộ `*_active.png` legacy `32px` & `*_arrow.png` thừa; chỉ xuất `*_active.png` Earthy thật cho các máy có trạng thái lửa/cơ khí thật (`M1, M3, M5, M7, M8, M12, M15, D1, D5, D6, D7, D8`, ...). |
| **R2** | **Double-Gamma `hdr_2d = true` trên địa hình, nước, lava & FoW** (`terrain_splat.gdshader:11-12, 25-31, 447`, `renderer.gd:123-141`) | FoW `#121519` (`18,21,25`) hiển thị sáng gấp 4× thành `(76,81,88)`; cỏ `(80,94,67)` bạc thành `(157,168,145)`; nước & bóng vách đá bị nhạt | **`ED-06a` (`dept-4a`):** Thêm `: source_color` cho `biome_atlas` & `deposit_atlas` (**CẤM** gắn `terrain_data_tex`!), đổi `COL_WATER_*`/`COL_LAVA_*`/`rock_tint`/FoW sang `uniform ... : source_color`, cân lại hệ số bóng vách đá tuyến tính (`~0.36–0.42`) & test pixel 1 khung Vulkan (`FoW == 18,21,25 ± 2`). |
| **R3** | **Băng chuyền thẳng & Emissive góc cong** (`renderer.gd:1659-1667, 2613`) | Băng chuyền thẳng chỉ load `%s_tread.png` (bỏ qua `_tread_straight.png` → `V3/V12` đứng im nếu thiếu `_tread.png`); `_draw_emissive_layer` chỉ load `%s_emissive.png` thẳng, bỏ qua `_bend_l/_t_l/_cross_emissive.png` | **`ED-06a` (`dept-4a`):** Sửa `renderer.gd:1659` ưu tiên `_tread_straight.png` fallback `_tread.png`, sửa `:2613` load emissive theo `belt_shape`; đồng thời `dept-5-art` vẫn xuất đủ cả `_tread.png` & `_tread_straight.png` cho `V3/V12`. |
| **R4** | **Xung đột `.wav` & `MANIFEST` `2×` trong `validate_visuals.py`** (`validate_visuals.py:90,237,629,764-780,804-840,1354-1425`) | Xóa `.wav` loop sớm làm gãy `drill_hum_loop.wav`; đổi `MANIFEST` lên `64px` bị validator nhân `* 2` lần nữa; kiểm `.import` trước `godot --import` sẽ báo fail | **Đồng bộ khóa bước:** `dept-5-audio` chỉ xóa `.wav` trùng SAU/CÙNG nhịp cập nhật `MANIFEST.json` v2.0 & `validate_visuals.py`; bỏ `arrow` & `W2.layers.turret` thừa khỏi `MANIFEST`; luôn chạy `godot --headless --import` TRƯỚC `validate_visuals.py --scope all`. |
| **R5** | **`trace_persona_a.json` (`2.41 MB`) rác 18.474 dòng & lệch tọa độ `UI v5.1`** | Không thể vá tọa độ thủ công trên file 2.41 MB; cả 2 trace cũ click `(640,314)` vào khoảng trống trên `MainMenu 38/62` (`720p`) | **`ED-10` (`dept-6`):** Ghi mới sạch `<50 KB` cho cả `trace_persona_a.json` & `trace_persona_b.json` trên `1280×720` `UI v5.1`, replay xác nhận `0 dead-clicks, 0 STDERR`. |

*(Đã kiểm chứng AN TOÀN: đơn vị `2×` không bị phóng to sai vì `renderer.gd:3016..3467` khóa theo `size_px` trong `data/`; dung lượng dự kiến toàn game `~12–14 MB`, rất an toàn dưới trần `45.0 MB`.)*

---

## 2. Phân Công Phòng Ban, Ranh Giới Sở Hữu & Kỹ Năng Chuyên Trách

| Worker / Phòng | Thư mục sở hữu ĐỘC QUYỀN | Kỹ năng bắt buộc nạp | Nhiệm vụ chính |
|---|---|---|---|
| **PM (Coordinator)** | `tasks/*`, `contracts/*`, `README.md`, `.agents/PROJECT_MEMORY.md`, Git | `strict-architect-coder`, `honest-advisor` | Điều phối tuần tự 3 Wave, kiểm tra ranh giới file, nghiệm thu Contact Sheets & Vulkan screenshots, `ED-11` commit & push |
| **`dept-4a` (Render & Shaders)** | `src/render/*` | `godot-shaders`, `shader-programming`, `create-game-vfx` | **`ED-06a`:** Vá double-gamma `hdr_2d` (`terrain_splat.gdshader` + `FOG_SHADER_CODE`), vá `renderer.gd` (`_tread_straight` + emissive góc cong) |
| **`dept-5-art` (3D Pixel Art)** | `tools/blender_forge/*`, `assets/sprites/*`, `assets/tiles/*`, `assets/icons/*`, `assets/MANIFEST.json`, `DESIGN.md` | `create-game-assets` | **`ED-06` → `ED-07a` → `ED-07b` → `ED-07c` → `ED-08`:** Xây `earthy_kitbash.py`, phủ 100% **81/81 công trình + 81 icon**, **17/17 đơn vị**, **6/6 Biomes + lava + 7 props**, **54/54 tài nguyên**, xóa `*_active`/`*_arrow` legacy, xuất `MANIFEST.json` v2.0 |
| **`dept-5-audio` (Audio Forge)** | `tools/audio_forge/*`, `assets/audio/*`, `assets/AUDIO_SPEC.md`, `assets/LICENSES.md` | `game-audio`, `build-game-audio-feedback` | **`ED-09` (chạy song song Wave 1):** Tổng hợp đủ **58 âm thanh** tông cơ khí-đất ấm áp (`5` BGM `.ogg` + `10` machine loops `.ogg` + `43` short SFX `.wav`), xuất `tools/audio_forge/earthy_audio_manifest.json` |
| **`dept-4b` (UI Micro-Polish)** | `src/ui/*` | `game-ui-ux`, `ui-ux-design-master` | **`ED-09b` (nhẹ, Wave 3):** Loại thanh cuộn ngang `~52px` của `TechTreePanel` ở `720p` (giữ 100% test xanh) |
| **`dept-6` (QA & Playtest)** | `tests/*`, `qa-reports/*` | `autonomous-task-verifier`, `test-engineer` | **`ED-10`:** Nâng `validate_visuals.py --scope all` cho chuẩn v5.1 (`64px`, 57 màu, `.ogg` loops), chạy `godot --import`, chụp **6-Biome + Army/Boss + 720p/1080p Vulkan**, ghi mới & replay `trace_persona_a/b.json`, chạy toàn bộ cổng kiểm định |

---

## 3. Lộ Trình 3 Wave Chi Tiết (`ED-06a` → `ED-11`)

### Wave 1 — Nền Shader `sRGB`, Mạng Kết Nối & Toàn Bộ 58 Âm Thanh *(Chạy song song 3 phòng — 0 đụng file)*
1. **`ED-06a` (`dept-4a` · `src/render/*`):**
   - `terrain_splat.gdshader`: thêm `: source_color` vào `biome_atlas` & `deposit_atlas` (giữ nguyên `terrain_data_tex` không `: source_color`!); chuyển `COL_WATER_*`, `COL_LAVA_*` (`:25-31`) và `rock_tint` (`:447`) sang `uniform vec3 ... : source_color`; cân lại độ sâu bóng đổ tuyến tính (`~0.36–0.42`) để vách đá Diorama và bờ hồ nổi khối tự nhiên.
   - `renderer.gd`: chuyển màu FoW (`FOG_SHADER_CODE` `:123, 134, 141`) sang `uniform vec4 ... : source_color` (`#121519` 100% và `#1B2026` 54%); sửa `:1659-1667` ưu tiên `%s_tread_straight.png` fallback `%s_tread.png`; sửa `:2613` load emissive theo dáng băng chuyền (`%s_%s_emissive.png` fallback `%s_emissive.png`).
   - Kiểm chứng: `--check-only` + chụp 1 ảnh Vulkan kiểm tra pixel FoW UNEXPLORED đúng `RGB(18, 21, 25) ± 2`.
2. **`ED-06` (`dept-5-art` · `tools/blender_forge/*`, `assets/sprites/buildings/*`, `assets/tiles/gravel_road*`):**
   - Tạo thư viện hình khối tái sử dụng `tools/blender_forge/earthy_kitbash.py` (6 phom kiến trúc rõ rệt + tiến hóa chất liệu `T0` gỗ/đá → `T1` gạch/sắt → `T2` thép/đồng thau → `T3` gốm-titan/đồng đánh bóng; hỗ trợ `--resume` bỏ qua asset đã có trong cache).
   - Render mạng kết nối & tường (`64×64 px/ô`, 57 màu Earthy, `0 ALPHA_FRINGE`, emissive `<= 5%`):
     - **Băng chuyền `V3` (T1 thép-đồng) & `V12` (T2 cơ-điện cao tốc):** mỗi loại 6 dáng + `_dock` + **6× dải 8 khung (`512×64`)** + `_tread.png` + `_emissive`.
     - **Ống `V8a` (T1 thép gỉ) & `V13` (T2 áp suất cao gia cố):** mỗi loại 6 dáng (`idle, bend_l, bend_r, t_l, t_r, cross`) + `_emissive`.
     - **Hậu cần & Hỗ trợ (`6` công trình):** `V2 (2×2)`, `V10 (2×2)`, `V11 (1×1)`, `V14 (3×3)`, `W2 (1×1 — KHÔNG cần _turret)`, `T8 (1×1)`.
     - **Tường & Atlas `4×4` (`256×256`, 16 mask):** `6` atlas còn lại trong `WALL_ATLAS_BUILDINGS` (`T1a, T2, T3, T6a, T7a, T10a`) + `_idle/_emissive`; các tường `2×2` (`T6b, T7b, T10b` @ `128×128`).
     - **Polish đường sỏi:** hạ độ sáng `gravel_road_atlas.png` `-12%` và thêm hạt sỏi thô rõ hơn + cập nhật `gravel_road.png` `64×64`.
   - **Dọn legacy:** Xóa `*_active.png` legacy `32px` & `*_arrow.png` của toàn bộ công trình thuộc `ED-04` & `ED-06` (chỉ giữ `M1_active.png` Earthy thật).
3. **`ED-09` (`dept-5-audio` · `tools/audio_forge/*`, `assets/audio/*`, `assets/AUDIO_SPEC.md`, `assets/LICENSES.md`):**
   - Nâng cấp `tools/audio_forge/build_audio.py` hỗ trợ `--scope earthy_all` và `--verify-only`, phong cách **Warm Earthy Electro-Mechanical** (gỗ-đá-thép-hơi nước-đồng thau trầm ấm, bỏ laser sawtooth gắt).
   - Tổng hợp đủ **58 tracks**:
     - **`5` BGM `.ogg`** (`60–90s`, stereo `44.1 kHz`, ~`112–128 kbps`, seamless loop delta `<= 0.015`, peak `<= -3.0 dBFS`): `bgm_menu_theme`, `bgm_industrial_calm`, `bgm_expansion_frontier`, `bgm_combat_wave`, `bgm_boss_siege`.
     - **`10` SFX machine loops `.ogg`** (`2.5–4.0s`, mono `44.1 kHz`, seamless loop delta `<= 0.01`, peak `<= -5.0 dBFS`): `drone_mine_loop`, `drone_weld_loop`, `belt_hum_loop`, `pipe_flow_loop`, `drill_hum_loop`, `crafter_kiln_loop`, `crafter_heavy_loop`, `generator_steam_loop`, `generator_turbine_loop`, `reactor_core_loop`.
     - **`43` SFX oneshots `.wav`** (`pcm_s16le`, mono `44.1 kHz`, peak `<= -3.5 dBFS`, `0` clipping).
   - Xuất `tools/audio_forge/earthy_audio_manifest.json`, cập nhật `assets/AUDIO_SPEC.md` (v3.0) & `assets/LICENSES.md`. *(Giữ lại `.wav` loop cũ thêm 1 bước cho đến khi `ED-08`/`ED-10` đồng bộ `MANIFEST.json` + `validate_visuals.py` rồi mới xóa `.wav` trùng, tránh làm gãy test giữa chừng!)*

### Wave 2 — Phủ 100% 81 Công Trình, 17 Đơn Vị, 6 Biomes & 54 Tài Nguyên *(Chạy tuần tự 4 lô nhỏ chống tụt chất lượng)*
4. **`ED-07a` (`dept-5-art` — Lô 16 công trình `K` + `D`):**
   - **Khai thác (`8`):** `K2, K3, K4, K5, K6, K7 (128×128)`, `K8, K9 (192×192)` — khung giàn khoan hở 4 chân thấy mỏ (riêng `K5` nhà kính thủy tinh khung gỗ-đồng, `K6` bơm nước guồng/pít-tông, `K7/K8` giàn bơm dầu/khí ống áp suất). Xuất `_idle`, `_top` (mũi khoan/guồng xoay), `_emissive`.
   - **Điện năng (`8`):** `D1, D2b, D3, D5 (128×128)`, `D2a, D4 (64×64)`, `D6, D7 (192×192)`, `D8 (256×256)` — lò hơi `D1`, cột dây `D2a/b`, ắc quy `D3`, pin mặt trời gốm-lam trầm `D4`, máy phát xăng dầu `D5`, tuabin `D6/D7` (có `_top` roto xoay), lò hạt nhân `D8` (có `_active` lõi phát sáng dịu).
   - Xóa `*_active.png`/`*_arrow.png` legacy của nhóm `K/D` (giữ `_active` Earthy thật của `D1, D5, D6, D7, D8`).
5. **`ED-07b` (`dept-5-art` — Lô 15 công trình `M` Chế biến):**
   - `M2, M3, M5, M6, M7, M9, M10, M11, M12 (128×128)` và `M4, M8, M13, M14, M15, M16 (192×192)`.
   - Phân hóa rõ hình khối theo công năng: máy nghiền con lăn (`M2/M4`), lò luyện kim có họng lửa (`M3/M7/M14` có `_active` thật), máy dệt/kéo sợi (`M5/M6`), tháp chưng cất 3 ống xả (`M8`), bồn hóa chất có ống kính (`M9/M10`), xưởng lắp ráp mạch/đạn (`M11/M13/M15/M16`), tháp giải nhiệt (`M12` có `_top` quạt xoay).
   - Xóa `*_active.png`/`*_arrow.png` legacy của nhóm `M`.
6. **`ED-07c` (`dept-5-art` — Lô 18 công trình `T` + `W` + `R` + `7` nòng pháo + đủ `81/81` Icon):**
   - **Phòng thủ còn lại (`5`):** `T4a (64)`, `T4b (64)`, `T5 (128)`, `T9 (128)` (có `_top` đĩa radar xoay!), `T11 (192)` (máy phát khiên có lõi `_active`).
   - **Tháp pháo (`7` đế + `7` nòng `_turret`):** `W3..W8` (đế `128×128` + `_turret` `72×72`), `W9` (đế `192×192` + `_turret` `112×112`). Phom dáng vũ khí phân biệt rõ: nòng đôi liên thanh `W3`, cao xạ 4 nòng `W4`, bình phun lửa `W5`, lựu pháo nặng `W6`, thấu kính hồ quang `W7`, giàn tên lửa `W8`, siêu pháo `W9`.
   - **Xưởng Robot (`6`):** `R1, R2, R5 (128×128)`, `R3, R4 (192×192)`, `R6 (256×256)` — sàn đáp/nhà xưởng mở thấy khung robot đang lắp.
   - **Đủ `81/81` Icon công trình (`64×64`):** Render `69` icon còn thiếu góc 3/4 trên nền trong suốt, 57 màu Earthy, `0 ALPHA_FRINGE`.
   - Xóa toàn bộ `*_active.png` (`32px` legacy) & `*_arrow.png` còn sót trên đĩa → xuất **Contact Sheet #1: `qa-reports/previews/earthy_buildings_81_sheet.png`** + chạy `verify_pixel_art()` (0 lỗi).
7. **`ED-08` (`dept-5-art` — 16 Đơn Vị, 4 Biomes + Lava + 4 Props, 34 Icon Tài Nguyên & `MANIFEST.json` v2.0):**
   - **`16` Đơn vị còn lại (`2×` kích thước chuẩn + `_emissive`):**
     - Đồng minh (tông đá-đồng thau-lam dịu): `drone_miner (36)`, `drone_builder (36)`, `drone_cargo (48)`, `drone_fighter (40)`, `bot_vanguard (40)`, `bot_gunner (40)`, `tank_t2 (80)`, `gunship_t3 (80)`.
     - Địch & Boss (tông chitin than-đỏ oxit `#8C3426/#C95B4E` tách biệt ngay lập tức): `swarmer_ground (32)`, `ranger_ground (40)`, `bruiser_ground (44)`, `artillery_ground (52)`, `heavy_tank_ground (64)`, `flier_scout (36)`, `bomber_air (52)`, `boss_juggernaut (160)`.
   - **`4` Biomes còn lại (`a, b, c, d` = `16` tiles `64×64`, lệch sáng giữa `a..d < 2%` chống bàn cờ, `>= 6` màu/tile):** `desert_salt_flats`, `swamp_wetlands`, `volcanic_belt`, `polar_tundra`.
   - **Dung nham & `4` Props (`64×64`):** `lava_deep`, `lava_shore_{n,e,s,w}`, `prop_cactus_a`, `prop_swamp_moss_a`, `prop_volcanic_vent_a`, `prop_ice_crystal_a`.
   - **`34` Icon tài nguyên còn lại (`64×64` UI + `28×28` `_belt` = đủ `54/54`):** `water, lava, gravel, brick, glass, cement, copper_ingot, tin_ingot, lead_ingot, charcoal, copper_wire, fabric, natural_rubber, biomass, bronze, steel, concrete, coolant, acid, electrolyte, battery, silicon, liquid_fuel, lubricant, plastic, synthetic_rubber, composite, circuit_board, gunpowder, explosive, microchip, super_frame, power_core, heavy_ammo`.
   - Xuất **Contact Sheet #2: `qa-reports/previews/earthy_world_units_sheet.png`**.
   - Hợp nhất `tools/audio_forge/earthy_audio_manifest.json` vào **`assets/MANIFEST.json` (`schema_version: 2.0.0`, `base_tile_px: 64`, `source_of_truth: DESIGN.md v5.1`)**, gỡ bỏ khóa `arrow` và `W2.layers.turret` thừa, đối chiếu khớp 4 kích thước unit giữa `combat.json` & `MANIFEST.json`. Sau đó xóa **15 file `.wav` trùng** (5 BGM + 10 loops đã có `.ogg`).

### Wave 3 — Tinh Chỉnh Nhỏ UI, Kiểm Định Toàn Diện & Bàn Giao (`ED-09b` → `ED-11`)
8. **`ED-09b` (`dept-4b` · `src/ui/tech_tree_panel.gd` — nhẹ):**
   - Thu gọn nhẹ chiều rộng cột/padding trong `TechTreePanel` ở `1280×720` để bỏ thanh cuộn ngang `~52px`, giữ xanh 100% `run_tests.gd`.
9. **`ED-10` (`dept-6` · `tests/*`, `qa-reports/*`):**
   - Chạy `godot --headless --path c:\MInd --import` **trước tiên** để nhập 100% PNG/OGG mới (0 `.import` thiếu, 0 `.import` trong `_cache*`).
   - Cập nhật `tests/validate_visuals.py` cho chuẩn `MANIFEST v2.0` (`base_tile_px = 64` không nhân `* 2` lần hai, kiểm đủ `81/81` công trình + `81/81` icon + `54/54` tài nguyên + `17/17` đơn vị + `6` biomes × `4` + `19/19` mỏ + `58/58` audio `.ogg/.wav` + `0 ALPHA_FRINGE` + `<= 5.0%` emissive + `100%` 57 màu Earthy + `assets/ <= 45.0 MB` + `0` file `32×32` legacy còn sót!).
   - Chạy tuần tự **tất cả cổng tự động** (mục tiêu Exit `0` toàn bộ):
     - `python c:\MInd\tests\validate_visuals.py --scope all`
     - `python c:\MInd\tools\audio_forge\build_audio.py --verify-only`
     - `powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck`
     - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://src/sim/self_check.gd` (`29/29 PASS`)
     - `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd` (`>= 221 PASS`, `0 FAIL`, `QA-P01 < 10.0 ms/tick`)
     - Kiểm tra `--check-only` tất cả file `.gd` (`0` lỗi).
   - **Live Vulkan Capture (`qa-reports/screenshots/earthy_final/`, 1 cửa sổ duy nhất):**
     - Chụp **đủ 6 Biomes** (`plains_forest`, `rocky_hills`, `desert_salt_flats`, `swamp_wetlands`, `volcanic_belt`, `polar_tundra`), **Showcase toàn bộ tháp pháo `W1..W9` + Robot/Địch/Boss + Mạng `V1/V3/V12/V8a/V8b/V13`**, `X-Ray`, `MainMenu`, `720p`, `1080p`.
     - Xác minh pixel FoW UNEXPLORED = `RGB(18, 21, 25) ± 2` (khẳng định lỗi double-gamma đã hết hoàn toàn!).
   - **Ghi mới & Replay `trace_persona_a.json` và `trace_persona_b.json`** (sạch `<50 KB`, tọa độ khớp `UI v5.1` @ `1280×720`) qua `tests/bot_runner.py` (`0 dead-clicks`, `0 byte STDERR`, `p95 < 16.6 ms`).
   - Soi trực tiếp bằng `read_file` (`high`) toàn bộ ảnh `earthy_final/` & Contact Sheets → xuất báo cáo **`qa-reports/earthy-diorama-report.md`**.
10. **`ED-11` (PM — Nghiệm Thu Cuối & Bàn Giao):**
    - Kiểm tra `git diff -- data src/sim src/combat` = **0 dòng**.
    - Kiểm tra tổng dung lượng `assets/` `<= 45.0 MB` và launcher Windows (`PlayMInd.bat` / `PlayMInd.vbs`).
    - Cập nhật `README.md` (tiếng Việt, ảnh showcase mới), `tasks/earthy-diorama-tasks.md`, `.agents/PROJECT_MEMORY.md`.
    - Commit sạch theo từng Wave/Chặng và push lên `origin/feat/earthy-diorama` (`https://github.com/Play-with-me/Mind.git`).
