# Báo Cáo Nghiệm Thu Toàn Diện `c:\MInd v6.0` — Nordic Slate & Copper Clockwork + Hẻm Núi Đá (`3B`)

**Nhánh:** `feat/v6-nordic-canyon` (tách từ `feat/earthy-diorama` `@ e135d28`)  
**Ngày kiểm định:** 2026-12-28  
**Phòng thực hiện:** Phòng 6 · QA & Verification (`dept-6`)  
**Kết luận:** **ĐẠT 100% (9/9 Cổng Kiểm Thử Exit `0` · 0 Lỗi · 0 B STDERR · Vùng Đóng Băng `data/` & `assets/audio/` Giữ Nguyên 0 Dòng Diff)**

---

## 1. Bảng Tổng Hợp 9 Cổng Kiểm Định (`NC-10`)

| # | Cổng Kiểm Định | Lệnh Thực Thi | Kết Quả | Số Liệu Quan Sát Thực Tế |
|---|---|---|---|---|
| 1 | Asset Re-Import | `godot.cmd --headless --path c:\MInd --import` | **PASS** (`exit 0`) | Nhập sạch toàn bộ tài sản `64×64`, UI `64×64`/`20×20`, `MANIFEST v3.0.0` |
| 2 | Live Vulkan Visual Slice (`v6_final`) | `godot.cmd --rendering-driver vulkan --path c:\MInd --script res://tests/capture_visual_slice.gd -- --slice v6_final` | **PASS** (`exit 0`) | **`STDERR = 0 B`**, 19 ảnh `v6_final/*.png` (MainMenu 1080p/720p, 6 Biomes, Combat, X-Ray, PowerGrid, Minimap, Canyon 1.5x, 720p, KPI triplet) |
| 3 | Visual, Palette, Bayer, Budget & 5 KPIs | `python c:\MInd\tests\validate_visuals.py --scope all --check-kpi-v6` | **PASS** (`exit 0`) | **`1721 checks passed, 0 errors, 0 warnings`** · `MANIFEST 3.0.0` · `0% Bayer` · `assets/ = 8.63 MB <= 45.0 MB` |
| 4 | Audio Integrity (Frozen) | `python c:\MInd\tools\audio_forge\build_audio.py --verify-only` | **PASS** (`exit 0`) | **`58/58 PASS`** (`5` BGM + `10` SFX loops + `43` SFX oneshots, `5.858 MB`, `0` clips) |
| 5 | Data Contract & RED Mutation Proof | `powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` | **PASS** (`exit 0`) | `54` resources (`21` base), `6` biomes, `81` buildings (`74` GDD), `40` recipes, `26` tech nodes · **`5/5` RED-proof caught** |
| 6 | Sim Core Self-Check | `godot.cmd --headless --path c:\MInd --script res://src/sim/self_check.gd` | **PASS** (`exit 0`) | **`49 passed, 0 failed`** (`3B` rock `14.05%`, `rock_clear_r=18`, `0` unreachable, `21/21` base deposits, `SAVE_VERSION == 2` + `v1` compat) |
| 7 | Full Headless Test Suite + Perf | `godot.cmd --headless --path c:\MInd --script res://tests/run_tests.gd` | **PASS** (`exit 0`) | **`230 passed, 0 failed`** (`221` legacy + `9` new `3B-T1`..`3B-T9`, incl. `over_uid > 0` check in `3B-T8`) · **`QA-P01 = 6.905 ms/tick`** (`< 10.0 ms/tick`) |
| 8 | GDScript Static Syntax Check | `--check-only -s res://<file>.gd` (`src/` & `tests/`) | **PASS** (`exit 0`) | **`Checked 43 GDScript files, errors=0`** |
| 9a | Bot Replay Persona A | `python c:\MInd\tests\bot_runner.py replay --trace ...trace_persona_a.json --out ...v6_final_replay_a` | **PASS** (`exit 0`) | `steps=9`, **`dead_clicks=0`**, **`stderr_lines=0`**, **`overall_frame_ms_p95 = 5.675 ms`** (`< 16.6 ms`) |
| 9b | Bot Replay Persona B | `python c:\MInd\tests\bot_runner.py replay --trace ...trace_persona_b.json --out ...v6_final_replay_b` | **PASS** (`exit 0`) | `steps=9`, **`dead_clicks=0`**, **`stderr_lines=0`**, **`overall_frame_ms_p95 = 10.057 ms`** (`< 16.6 ms`) |
| Audit | Frozen Directories & Size Cap | `git diff --name-only e135d28 -- data/ assets/audio/` + disk size | **PASS** (`exit 0`) | **`0` dòng thay đổi** trong `data/` & `assets/audio/` · Tổng `assets/ = 8.63 MB` (`<= 45.0 MB`) |

---

## 2. Kết Quả 5 KPI Định Lượng (§3.E) Trên Ảnh Vulkan Live `v6_final/`

Đo tự động bằng `validate_visuals.py --scope all --check-kpi-v6` trên cặp ảnh đồng khung `v6_zoom_100.png` / `v6_terrain_only.png` / `v6_no_wires_100.png` (`1920×1080`, loại trừ HUD `y < 48`, BuildBar `y >= H - 104`, Minimap góc phải trên, và FoW `#0C1015`):

| KPI | Chỉ Tiêu (`SPEC.md` §5.5) | Ngưỡng Yêu Cầu | Giá Trị Thực Đo (`v6_final`) | Trạng Thái |
|---|---|---|---|---|
| **KPI 1** | Ground Calmness (`GroundEdge`, Sobel `G_mag` trên nền đi bộ) | `<= 22.0` | **`18.44`** | **PASS** |
| **KPI 2** | Figure-Ground Separation (`MachEdge / GroundEdge`) | `>= 2.5×` | **`8.73×`** (`MachEdge = 161.01`) | **PASS** |
| **KPI 3a** | Mid-Tone Balance (`L_mean` sRGB vùng sáng chơi được) | `115.0 – 138.0` | **`131.01`** | **PASS** |
| **KPI 3b** | Bright Specular Highlights (`pct(L >= 175)`) | `>= 8.0%` | **`8.87%`** | **PASS** |
| **KPI 4a** | Restrained Neutrality (`pct(S < 20%)`) | `>= 35.0%` | **`84.92%`** | **PASS** |
| **KPI 4b** | Saturated Accent Cap (`pct(S > 50%)`) | `<= 5.0%` | **`2.57%`** | **PASS** |
| **KPI 5** | Overhead Power Wire Coverage (`Pole ↔ Pole`) | `<= 6.0%` | **`0.48%`** | **PASS** |

---

## 3. Kết Quả 3 Bài Test Chống Clone Mindustry Serpulo

| Test Chống Clone | Điều Kiện Kiểm Định | Kết Quả Đo Thực Tế | Trạng Thái |
|---|---|---|---|
| **Test 1 · 7-Block Silhouette Cutout** | Tỷ lệ lấp đầy alpha (`0.42 <= opaque_fill_ratio <= 0.92`) trên toàn bộ công trình `C*, K*, M*, D*, W*, R*` (`81/81` variants) | Toàn bộ công trình kiến trúc tách phom rõ ràng, không khối vuông đặc `>= 0.96` | **PASS** |
| **Test 2 · Color Separation & Zero Bayer** | 0 màu trong `nordic_palette.py` gần màu Serpulo `#FFD37F`, `#BF92F9`, `#00FFFF` (`RGB dist < 18`); 0 ký hiệu Bayer hoạt động trong `src/render/*`, `tools/blender_forge/*_v6.py` & không có pattern 2×2 Bayer trên PNG | `0` trùng màu Serpulo; `0% Bayer` trên toàn bộ mã nguồn, shader và ảnh nền | **PASS** |
| **Test 3 · Blur 8px Tone & Silhouette Separation** | Trên `v6_zoom_100_blur8.png` (`GaussianBlur r=8`, đo trên **100% pixel `is_machine` không lọc**): (a) `Blur8RMS_RGB >= 18.0` (chỉ số minh bạch kèm raw `Blur8LumaDiff`), và (b) `Blur8SerpuloDist >= 25.0` so với ảnh mẫu Serpulo | **`Blur8RMS_RGB = 27.94`** (`>= 18.0`), **`Blur8SerpuloDist = 59.87`** (`>= 25.0`), raw `Blur8LumaDiff = 6.60` (Gate B: `27.89` / `59.87` / `6.58`) | **PASS** |

---

## 4. Bảng Kiểm Định Tương Phản UI `v6.0` (WCAG 2.1 AA/AAA)

Tính toán chuẩn sRGB WCAG 2.1 từ `src/ui/ui_theme.gd` trên 3 lớp nền chính (`S0 #121820`, `S1 #171E26`, `S2 #222B34`):

| Token (`UITheme`) | Hex | Vai Trò | Trên `S0 (#121820)` | Trên `S1 (#171E26)` | Trên `S2 (#222B34)` | Chuẩn Đạt |
|---|---|---|---|---|---|---|
| `COL_TEXT_PRIMARY` | `#E8EEF2` | Chữ chính, tiêu đề | `15.24:1` | `14.35:1` | `12.26:1` | **AAA** |
| `COL_TEXT_SECONDARY` | `#B8C5CE` | Mô tả, chỉ số phụ | `10.12:1` | `9.53:1` | `8.14:1` | **AAA** |
| `COL_TEXT_MUTED` | `#8EA0AD` | Nhãn phụ, chú thích | `6.61:1` | `6.22:1` | `5.32:1` | **AA+** |
| `COL_FOCUS_LIGHT` | `#E8A88A` | Chữ đồng nhấn (tách khỏi `COL_FOCUS #C87654` viền) | `8.83:1` | `8.32:1` | `7.11:1` | **AAA** |
| `COL_OK_TEXT` | `#7CB898` | Trạng thái ổn / mở khóa | `7.79:1` | `7.33:1` | `6.26:1` | **AA+** |
| `COL_ERR_TEXT` | `#EE9287` | Cảnh báo lỗi / phá hủy | `7.73:1` | `7.28:1` | `6.22:1` | **AA+** |
| `COL_FLUID_TEXT` | `#7FB8D6` | Lỏng / X-Ray / Tạm dừng | `8.26:1` | `7.78:1` | `6.65:1` | **AA+** |
| `COL_WARN` | `#E0A458` | Sụt áp / Cảnh báo vàng | `8.17:1` | `7.70:1` | `6.58:1` | **AA+** |
| `COL_POWER` | `#E8B878` | Công suất điện `kW` | `9.82:1` | `9.25:1` | `7.90:1` | **AAA** |

---

## 5. Danh Sách Ảnh Chụp Vulkan Thực Tế `v6_final/` (`0 B STDERR`)
- `qa-reports/screenshots/v6_final/v6_menu_1080p.png` & `v6_menu_720p.png`
- `qa-reports/screenshots/v6_final/v6_zoom_100.png`, `v6_terrain_only.png`, `v6_no_wires_100.png`, `v6_zoom_100_blur8.png`
- `qa-reports/screenshots/v6_final/v6_zoom_075.png`, `v6_zoom_150.png`, `v6_canyon_wall_150.png`
- `qa-reports/screenshots/v6_final/v6_xray_100.png`, `v6_power_grid.png`, `v6_minimap_1080p.png`, `v6_720p.png`, `v6_combat_1080p.png`
- 6 Biomes: `03_biome_plains_forest.png`, `04_biome_rocky_hills.png`, `05_biome_desert_salt_flats.png`, `06_biome_swamp_wetlands.png`, `07_biome_volcanic_belt.png`, `08_biome_polar_tundra.png`
