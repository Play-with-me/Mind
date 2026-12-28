# Danh Sách Task — Crisp Earthy Pixel-Diorama v5.1 (`ED-01` → `ED-11`)

> **Nhánh:** `feat/earthy-diorama` · **Art Lock:** `64×64 px/ô` · `Nearest-Neighbor` · **57 màu Earthy Tactical** · Bayer `4×4` · `0%` blur · **`UI v5.1` B-Hybrid (60-30-10)**  
> **Kế hoạch chi tiết Chặng 2–3:** `tasks/plan-earthy-stage2-full-rollout.md`  
> **Vùng đóng băng (0 dòng sửa):** `data/*`, `src/sim/*`, `src/combat/*` (`221/221 PASS`, `29/29 self_check`)

## Chặng 1 — Art Lock Slice & UI v5.1 (ĐÃ DUYỆT & KHÓA)
- [x] **`ED-01` (PM):** Tạo nhánh `feat/earthy-diorama`; khóa chuẩn `v5.0/v5.1` vào `ENGINE_SPEC.md` & `project.godot` (`default_texture_filter=0`, `texture_mipmap_bias=0.0`).
- [x] **`ED-02` (`dept-4b` · `src/ui/*`):** Thu gọn HUD 1 hàng, `BuildBar <= 100px` (`96px`), `Minimap 144×144`, tông Earthy Tactical.
- [x] **`ED-03` (`dept-4a` · `src/render/*`):** `terrain_splat.gdshader` (`filter_nearest`, vách đá Diorama giật cấp + bóng SE), `renderer.gd` (`TEX_DENSITY_SCALE=2.0`, `NEAREST`, nước ống `#3B748F`).
- [x] **`ED-04` (`dept-5-art`):** `DESIGN.md`, `earthy_palette.py` (57 màu), `postprocess_pixel.py`, `19/19` mỏ `64×64`, `plains_forest`/`rocky_hills` không bàn cờ, `C1/K1/M1/W1/PlayerDrone`, `V1/V4..V7/V8b/V9`, `T1b`/`gravel_road` `256×256` atlas.
- [x] **`ED-05` (`dept-6` + PM):** Art Lock Gate PASS `100%` (`190/190` art, `221/221` tests, `0 B STDERR`) + **UI Audit & Chặng 2 `UI v5.1` (Phương án B-Hybrid)** PASS Gate 1 & Gate 2 (`0` fail WCAG AA, sửa đủ 4 lỗi layout, `MainMenu 38/62` sa bàn nhẹ, hợp nhất `DESIGN.md v5.1`).

## Chặng 2 — Phủ 100% Toàn Game (Wave 1 & Wave 2 — ĐÃ HOÀN TẤT)
- [x] **`ED-06a` (`dept-4a` · `src/render/*`):** Vá double-gamma `hdr_2d` (`: source_color` cho `biome_atlas`/`deposit_atlas` — KHÔNG gắn `terrain_data_tex`; `uniform : source_color` cho nước/lava/`rock_tint`/FoW; cân lại bóng vách đá) + vá `renderer.gd` (`_tread_straight` & emissive băng chuyền cong). *(FoW UNEXPLORED thực đo: `(47, 52, 58)` — hạ mạnh từ `(76, 81, 88)`.)*
- [x] **`ED-06` (`dept-5-art`):** `earthy_kitbash.py`; render `V3, V12` (6 dáng + `_dock` + 6× `512×64` + `_tread.png`), `V8a, V13` (6 dáng), `V2, V10, V11, V14, W2, T8`, `6` atlas tường `4×4` (`256×256`), `T6b/T7b/T10b`, polish `gravel_road_atlas.png` + `gravel_road.png`; xóa `*_active`/`*_arrow` legacy `32px`.
- [x] **`ED-09` (`dept-5-audio`):** Tổng hợp đủ **58 âm thanh** tông cơ khí-đất ấm (`5` BGM `.ogg` + `10` machine loops `.ogg` + `43` SFX `.wav`, peak `[-9.0, -3.6] dBFS`, `max_loop_delta=0.009064`, `0` clip, **`5.858 MB`**), xuất `earthy_audio_manifest.json`, `R4_legacy_wavs = 0`.
- [x] **`ED-07a` (`dept-5-art`):** Render `K2..K9` + `D1..D8` (`16` công trình `K/D`) kèm `_top`/`_active` thật/`_emissive`; xóa legacy `32px`.
- [x] **`ED-07b` (`dept-5-art`):** Render `M2..M16` (`15` công trình `M`) phân hóa phom dáng; xóa legacy `32px`.
- [x] **`ED-07c` (`dept-5-art`):** Render `T4a, T4b, T5, T9, T11`, `W3..W9` (`+ 7 _turret`), `R1..R6`, đủ **`81/81` icon công trình** (`64×64`), `0` `_arrow.png` → `qa-reports/previews/earthy_buildings_81_sheet.png`.
- [x] **`ED-08` (`dept-5-art`):** Render **`17/17` đơn vị** (`2×`), **`6` Biomes × `4` biến thể**, `lava_deep` + `lava_shore_{n,e,s,w}`, `7` props, **`54/54` icon tài nguyên** (`64×64` + `28×28`) → `qa-reports/previews/earthy_world_units_sheet.png`; cập nhật `assets/MANIFEST.json` lên **`v2.0.0` (`base_tile_px = 64`)**, xóa `15` `.wav` trùng.

## Chặng 3 — Tinh Chỉnh Nhỏ, Kiểm Định Toàn Diện & Bàn Giao (Wave 3 — ĐÃ HOÀN TẤT)
- [x] **`ED-09b` (`dept-4b` · `src/ui/tech_tree_panel.gd`):** Loại thanh cuộn ngang `~52px` ở `1280×720` (4 cột vừa khít, `13_tech_tree_720p.png`).
- [x] **`ED-10` (`dept-6` · `tests/*`, `qa-reports/*`):** `validate_visuals --scope all` (**`1561/1561 PASS`**), `build_audio --verify-only` (**`58/58 PASS`**), `validate_data.ps1 -RunMutationCheck` (**`5/5 RED-PROOF`**), `self_check.gd` (**`29/29`**), `run_tests.gd` (**`221/221`**); live Vulkan `13` ảnh **`0 byte STDERR`**; ghi mới & replay `trace_persona_a/b.json` (`2.3–2.4 KB`, `0 dead-clicks`, `0 byte STDERR`, `p95 = 4.54–7.51 ms`); báo cáo `qa-reports/earthy-diorama-report.md`.
- [x] **`ED-11` (PM):** `git diff -- data src/sim src/combat` = **`0` dòng**; `assets/` **`9.61 MB`** (`<= 45 MB`); cập nhật `.agents/PROJECT_MEMORY.md`, `tasks/`; commit sạch & push `origin/feat/earthy-diorama`.
