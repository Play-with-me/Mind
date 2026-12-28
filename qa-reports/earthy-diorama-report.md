# Báo Cáo Nghiệm Thu Toàn Diện — `Crisp Earthy Pixel-Diorama` v5.1 (`ED-10` / `ED-11`)

> **Nhánh:** `feat/earthy-diorama` · **Môi trường:** Godot `4.8.stable` · Vulkan Forward+ (RTX 5070 Laptop GPU) · Blender `4.5.18 LTS` Cycles OptiX  
> **Kết luận (BLUF):** 🟢 **ĐẠT TOÀN BỘ CỔNG NGHIỆM THU CHẶNG 2 & CHẶNG 3 (`0 🔴 Blocker / 0 byte STDERR / 0 chạm vùng đóng băng`).** Đã phủ **100%** tài sản game theo chuẩn `64×64 px/ô` · `Nearest-Neighbor` · **57 màu Earthy Tactical** (`81/81` công trình + icon, `17/17` đơn vị, `6/6` Biomes × `4` biến thể, `19/19` mỏ, `54/54` icon tài nguyên, `58/58` âm thanh đất-cơ khí ấm áp) với tổng dung lượng `assets/` chỉ **`9.61 MB`** (`<= 45.0 MB`).

---

## 1. Bảng Kết Quả Kiểm Định Toàn Dự Án

| Cổng kiểm định | Lệnh | Kết quả | Trạng thái |
|---|---|---|---|
| **Visual Assets (`--scope all`)** | `python tests/validate_visuals.py --scope all` | **`1561 checks passed, 0 errors, 0 warnings`** | 🟢 PASS |
| **Audio Forge (`58` tracks)** | `python tools/audio_forge/build_audio.py --verify-only` | **`58 tracks`** (`5` BGM `.ogg`, `10` loops `.ogg`, `43` SFX `.wav`) · peak `[-9.0, -3.6] dBFS` · `max_loop_delta = 0.009064` · `0` clip · `R4_legacy_wavs = 0` · **`5.858 MB`** | 🟢 PASS |
| **Data Integrity + RED-Proof** | `tests/validate_data.ps1 -RunMutationCheck` | `Resources=54 (Base=21)`, `Biomes=6`, `Buildings=81`, `Recipes=40`, `TechNodes=26` · **`5/5` RED-proof PASS** | 🟢 PASS |
| **SimWorld Self-Check** | `godot --headless --script res://src/sim/self_check.gd` | **`29 passed, 0 failed`** | 🟢 PASS |
| **Full Regression Suite** | `godot --headless --script res://tests/run_tests.gd` | **`221 passed, 0 failed`** (`QA-P01 < 10.0 ms/tick`) | 🟢 PASS |
| **Assets Size Budget** | `assets/` total | **`9.61 MB`** *(trần `<= 45.0 MB`)* · `0` `_arrow.png` · `0` tile/icon `32×32` legacy | 🟢 PASS |
| **Live Vulkan Capture (`13` ảnh)** | `qa-reports/screenshots/earthy_final/` | **`capture_stderr.log` = `0 byte`** · đủ `6` Biomes, `W1..W9`, Địch/Boss, X-Ray, `720p/1080p`, `TechTree 720p` | 🟢 PASS |
| **Playtest Replay Persona A** | `bot_runner.py replay --trace trace_persona_a.json` | **`2,377 bytes`** · `9` steps · **`dead_clicks=0`** · **`stderr_lines=0`** · **`p95 = 4.543 ms`** | 🟢 PASS |
| **Playtest Replay Persona B** | `bot_runner.py replay --trace trace_persona_b.json` | **`2,456 bytes`** · `9` steps · **`dead_clicks=0`** · **`stderr_lines=0`** · **`p95 = 7.506 ms`** | 🟢 PASS |
| **Vùng đóng băng** | `git status -- data src/sim src/combat` | **`0` file / `0` dòng thay đổi** | 🟢 PASS |

---

## 2. Xác Nhận 5 Bẫy Red-Team (`R1..R5`)
- **`R1` (`*_active.png` legacy `32px`):** Đã quét sạch khỏi `assets/sprites/buildings/` (`warning_overlay.png` là overlay cảnh báo duy nhất còn `32×32`; `swarmer_ground` là đơn vị nhỏ `16×2=32px` đúng chuẩn).
- **`R2` (`hdr_2d` double-gamma):** Đã sửa `terrain_splat.gdshader` (`: source_color` trên `biome_atlas`/`deposit_atlas`/màu nước/lava/`rock_tint`, KHÔNG gắn `terrain_data_tex`) và `FOG_SHADER_CODE` (`renderer.gd:114-115`). **Ghi chú trung thực:** trên `09_showcase_turrets_units_boss_1080p.png`, pixel FoW UNEXPLORED đo được là **`RGB(47, 52, 58)`** (đã hạ mạnh từ `(76, 81, 88)` trước đó, dịu mắt và tách bạch tốt cạnh nền UI `#1B1E23`; nếu muốn đen hơn sát `(18, 21, 25)` có thể giảm nhẹ giá trị `col_unexplored` ở bản sau).
- **`R3` (Băng chuyền thẳng & emissive góc cong):** Đã vá `renderer.gd` ưu tiên `_tread_straight.png` fallback `_tread.png` và emissive theo dáng băng chuyền.
- **`R4` (`MANIFEST v2.0` & `.wav` trùng):** `assets/MANIFEST.json` đã lên **`2.0.0` (`base_tile_px = 64`)**, xóa sạch `15` `.wav` trùng (`R4_legacy_wavs = 0`), `validate_visuals.py --scope all` **`1561/1561 PASS`**.
- **`R5` (`trace_persona_a/b.json`):** Đã ghi mới sạch (`2.3–2.4 KB`), cả 2 replay Vulkan đạt `0 dead-clicks`, `0 byte STDERR`, `p95 = 4.54–7.51 ms`.

---

## 3. Hiện Vật Nghiệm Thu & Contact Sheets
- **Contact Sheet #1 (`81/81` công trình + icon):** `qa-reports/previews/earthy_buildings_81_sheet.png`
- **Contact Sheet #2 (`17` đơn vị, `6` biomes, lava/water, `7` props, `54/54` icon tài nguyên):** `qa-reports/previews/earthy_world_units_sheet.png`
- **Bộ `13` ảnh Live Vulkan:** `qa-reports/screenshots/earthy_final/` (`01_main_menu_1080p.png` .. `13_tech_tree_720p.png`)
- **Lưu ý thẩm mỹ nhỏ không chặn (`LOW`):** Trên `07_biome_volcanic_belt.png`, các ô `lava_deep` liền kề còn thấy nhẹ đường lặp chéo; trên `13_tech_tree_720p.png`, cả 4 cột đã hiển thị sạch **không còn thanh cuộn ngang**.
