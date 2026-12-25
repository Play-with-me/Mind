# Asset, License & 81-Variant Render Audit (`P3.1`)

> **Ngày kiểm toán:** 2026-12-25 · **Nhánh:** `feat/mindustry-overhaul` · **Trạng thái:** `PASS`
> **Phạm vi:** `assets/`, `assets/MANIFEST.json`, `assets/AUDIO_SPEC.md`, `data/{resources,buildings,biomes,robots,combat}.json`, `project.godot`, `src/render/renderer.gd`

---

## 1. Tổng hợp Đối chiếu Số lượng (1:1 Coverage)

| Hạng mục | `data/*.json` | `assets/MANIFEST.json` | Tệp thực tế trên đĩa | `WorldRenderer` / Godot `ResourceLoader` | Trạng thái |
|---|---:|---:|---:|---:|---|
| **Tài nguyên (`resources.json`)** | **54** (21 cơ bản + 33 chế biến) | **54** | **108 PNG** (`54× _belt.png` `12×12` + `54× .png` `24×24`) | **108/108** nạp sạch, không lỗi | `PASS` |
| **Vùng sinh thái (`biomes.json`)** | **6** | **6** | **13 PNG** (`12× biome_*_{a,b}.png` + `gravel_road.png`, `32×32`) | **13/13** nạp sạch vào chunk địa hình `Z=00` | `PASS` |
| **Công trình (`buildings.json`)** | **81** biến thể (**74** mã GDD + **7** cặp đôi) | **81** | **256 PNG** (`81× idle` + `81× active` + `81× arrow` + `1× warning_overlay` + `3× fill_gauge` + `9× turret`) | **81/81** `idle`/`active` + **8/8** nòng pháo xoay (`W1, W3..W9`) | `PASS` |
| **Đơn vị & Địch (`robots.json` + `combat.json`)** | **17** (`1` PlayerDrone + `8` Robot phe mình + `8` Địch/Boss) | **17** | **17 PNG** (`16×16` → `80×80`) | **17/17** nạp sạch trên Lớp 1 & Lớp 2 | `PASS` |
| **Âm thanh (`AUDIO_SPEC.md`)** | `—` | **58** (`53 SFX + 5 BGM`) | **58 WAV** (`53 SFX + 5 BGM`) | **58/58** tồn tại & hợp lệ qua `ResourceLoader` | `PASS` |
| **Tổng cộng** | `—` | **394 PNG + 58 WAV** | **394 PNG + 58 WAV** (0 tệp thừa, 0 tệp thiếu) | **0 missing** | `PASS` |

---

## 2. Kiểm định Nguồn gốc & Bản quyền Tài sản (Asset License & Provenance)

1. **Hình ảnh (394/394 PNG):**
   - Toàn bộ 394 tệp PNG đều ở định dạng **RGBA8 (`color_type = 6`)**, kích thước khớp 100% `assets/MANIFEST.json` (`12×12`, `16×16`, `18×18`, `20×20`, `22×22`, `24×24`, `26×26`, `32×32`, `36×36`, `40×40`, `56×56`, `64×64`, `80×80`, `96×96`, `128×128`, `160×160`).
   - Quét toàn bộ chunk PNG (`IHDR` / `IDAT` / `IEND`): **`0/394` tệp chứa `tEXt` / `iTXt` / `zTXt` metadata** của phần mềm bên thứ ba hay bộ sprite thương mại; không có tệp `.import` nào bật `mipmaps/generate=true`. `project.godot` khóa `textures/canvas_textures/default_texture_filter=0` (`Nearest-Neighbor`).
   - Toàn bộ bảng màu và silhouette tuân thủ 100% nguyên tác trong `DESIGN.md` v1.1 (không dùng sprite/tên/tài sản sao chép từ Mindustry hay trò chơi khác).
2. **Âm thanh (58/58 WAV):**
   - Toàn bộ 53 SFX và 5 BGM khớp 1:1 giữa `assets/MANIFEST.json` và `assets/AUDIO_SPEC.md` (0 ID lệch/thiếu).
   - Quét header RIFF/WAVE: **100% PCM 16-bit (`22,050 Hz`, `mono`/`stereo`)**, không chứa chunk `LIST`/`INFO` của thư viện sample ngoài, biên độ đỉnh tối đa **`0.700` (`≈ -3.1 dBFS`)**, **0 clipping**.
   - **Kết luận bản quyền:** **100% tài sản hình ảnh & âm thanh được tổng hợp nguyên bản (procedural pixel art & DSP synthesis)**, hoàn toàn sạch về mặt bản quyền, không phụ thuộc công cụ trả phí hay tài sản bên thứ ba.

---

## 3. Kiểm tra Bao phủ 7 Cặp Biến thể Đôi & 3 Lớp Hiển thị

- **7 cặp biến thể đôi (`14/14 building_id`):** `V8a/V8b`, `T1a/T1b`, `T4a/T4b`, `D2a/D2b`, `T6a/T6b`, `T7a/T7b`, `T10a/T10b` đều có cặp `idle` / `active` / `arrow` riêng biệt đúng kích thước ô (`1×1 = 32×32`, `2×2 = 64×64`), không thiếu mã nào.
- **Định hướng sprite theo từng lớp:**
  - **Lớp 0 (`V8a, V8b, V9, V13`):** Xoay đúng theo `dir * PI/2` quanh tâm ô, giữ nguyên lớp dòng chất lỏng & hiệu ứng X-Ray (`Tab`) / bóng mờ `35%` dưới Lớp 1.
  - **Lớp 1 (`V1, V3, V12, V5, V6, V7`):** Xoay đúng theo `dir * PI/2`, giữ nguyên chevron chuyển động băng chuyền & mũi tên định hướng. Các công trình `2×2..5×5` giữ hướng thẳng để bảo toàn ánh sáng giả lập `315°`.
  - **Lớp 2 (`D2a, D2b, D4` + `PlayerDrone` + Đơn vị bay):** Đã rà soát và bổ sung tải texture PNG trực tiếp cho `D2a`, `D2b`, `D4` (cùng xoay diode `D4` theo `dir`).
- **Ghi chú đối chiếu kích thước metadata đơn vị (không lỗi hiển thị):** 4 đơn vị địch có `size_px` logic trong `data/combat.json` hơi khác nhẹ so với kích thước canvas PNG trong `MANIFEST.json` (`ranger_ground`: `18` vs `20×20`, `flier_scout`: `20` vs `18×18`, `bomber_air`: `28` vs `26×26`, `boss_juggernaut`: `72` vs `80×80`). `WorldRenderer._draw_combat_actors` vẽ texture theo `t_tex.get_size()` nguyên bản tại tâm nên hình ảnh hiển thị sắc nét `1:1` pixel, không bị méo hay co giãn.

---

## 4. Lỗi Đã Phát hiện & Sửa trong `src/render/renderer.gd`

Kiểm tra từng pixel hướng mũi tên/nòng pháo trên các sprite PNG thực tế và đường đi render của `WorldRenderer` đã phát hiện và khắc phục **4 lỗi/thiếu sót**:

1. **Sửa góc xoay nòng pháo `W1, W3..W9` bị lệch `+90°` (`_draw_turret_barrel`):**
   - Toàn bộ 8 sprite `W{1,3,4,5,6,7,8,9}_turret.png` đều vẽ hướng mũi nòng về **Đông (`0 rad`)**, khớp chuẩn `aim_angle = (target - center).angle()` của `TurretManager`. Trước đây `renderer.gd` cộng thừa `+ PI * 0.5` khiến toàn bộ nòng pháo quay lệch `90°` theo chiều kim đồng hồ so với hướng bắn. Đã sửa về `angle` và dùng `draw_texture_rect(..., false)`.
2. **Bổ sung render PNG cho công trình điện Lớp 2 `D2a`, `D2b`, `D4` (`_draw_power_network`):**
   - Trước đây `_draw_power_network` chỉ vẽ hình khối thủ công và bỏ qua `D2a_{idle,active}.png`, `D2b_{idle,active}.png`, `D4_{idle,active}.png`. Đã cập nhật để nạp PNG chuẩn (xoay `D4` theo `dir * PI/2` khi ở chế độ `diode`, hiển thị chấm trạng thái `switch_on/switch_off`), giữ nguyên fallback thủ công nếu thiếu texture.
3. **Sửa thanh mức đầy đa đầu ra `M8, D6, K2` (`_draw_top_gauges_and_warnings`, `_draw_multi_gauge_bars`):**
   - `SimCrafters` (`M8`), `SimExtractors` (`K2`) và `SimGenerators` (`D6`) ghi tỷ lệ chính xác vào `ent["output_fill_ratios"]`, trong khi `renderer.gd` trước đây chia theo `output_capacity = 20.0` (không tồn tại) và tra khóa giả `"primary"`/`"secondary"` cho `K2`. Đã sửa ưu tiên đọc `output_fill_ratios` và lấy màu tài nguyên thực từ `port_filters` của `K2`.
4. **Dùng icon băng chuyền `12×12` gốc (`_belt.png`) & vẽ vòm khiên `T11` Lớp 2 (`_draw_resource_icon`, `_draw_combat_actors`):**
   - `_draw_resource_icon` ưu tiên nạp `res://assets/icons/resources/<id>_belt.png` (`12×12`) khi `size_px <= 14.0` (giúp dùng đủ 54 icon băng chuyền gốc không bị downscale `0.5x`), fallback sang `<id>.png` (`24×24`).
   - Bổ sung vẽ vòm khiên năng lượng `T11` bán trong suốt (`Z=60`) đọc từ `combat_system.defense_blocks.shields` theo đúng `DESIGN.md §6.1`.

---

## 5. Bằng chứng Kiểm chứng Sau Chỉnh sửa

| Lệnh kiểm tra | Kết quả | Chi tiết |
|---|---|---|
| `godot --headless --path c:\MInd --check-only --script res://src/render/renderer.gd` | **PASS** | Exit code `0`, 0 cảnh báo/lỗi cú pháp GDScript |
| `godot --headless --path c:\MInd --check-only --script res://src/ui/main.gd` | **PASS** | Exit code `0`, 0 cảnh báo/lỗi cú pháp GDScript |
| `powershell -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` | **PASS** | `Resources=54 (Base=21), Biomes=6, Buildings=81 (GDD=74), Recipes=40, TechNodes=26`, `5/5 RED-proof` |
| `godot --headless --path c:\MInd --script res://tests/run_tests.gd` | **PASS** | **`192 passed, 0 failed`** (bao gồm `P3 80/80 buildable + 81/81 WorldRenderer sprites + 54 resources + 6 biomes + FoW + RTS`) |
| Kiểm tra `ResourceLoader` Godot 4.8 toàn bộ `MANIFEST.json` | **PASS** | `81/81` building idle & active + `8/8` turrets + `108/108` resource PNGs + `13/13` tiles + `17/17` units + `58/58` WAVs → **`missing=0`** |
