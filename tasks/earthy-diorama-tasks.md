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

## Chặng 2 — Phủ 100% Toàn Game (Wave 1 & Wave 2 — Đã gia cố Red-Team)
- [ ] **`ED-06a` (`dept-4a` · `src/render/*`):** Vá double-gamma `hdr_2d` (`: source_color` cho `biome_atlas`/`deposit_atlas` — KHÔNG gắn `terrain_data_tex`; `uniform : source_color` cho nước/lava/`rock_tint`/FoW; cân lại hệ số bóng vách đá tuyến tính) + vá `renderer.gd:1659` (`_tread_straight`) & `:2613` (emissive băng chuyền cong); xác nhận pixel FoW `RGB(18,21,25) ± 2`.
- [ ] **`ED-06` (`dept-5-art`):** Xây `tools/blender_forge/earthy_kitbash.py` (`--resume`); render `V3, V12` (6 dáng + `_dock` + 6× `512×64` + `_tread.png`), `V8a, V13` (6 dáng), `V2, V10, V11, V14, W2, T8`, `6` atlas tường còn lại (`T1a, T2, T3, T6a, T7a, T10a` @ `256×256`), `T6b/T7b/T10b`, polish `gravel_road_atlas.png` (`-12%` + sỏi thô) + `gravel_road.png` `64×64`; xóa `*_active.png`/`*_arrow.png` legacy `32px` của nhóm `ED-04`/`ED-06`.
- [ ] **`ED-09` (`dept-5-audio` — chạy song song Wave 1):** Tổng hợp đủ **58 âm thanh** tông cơ khí-đất ấm (`5` BGM `.ogg` + `10` machine loops `.ogg` + `43` short SFX `.wav`, peak `<= -3.0 dBFS`, `0` clip), xuất `tools/audio_forge/earthy_audio_manifest.json`, cập nhật `AUDIO_SPEC.md` & `LICENSES.md` *(chưa xóa `.wav` loop cũ cho tới bước khóa `ED-08`/`ED-10`)*.
- [ ] **`ED-07a` (`dept-5-art` — Lô 16 công trình `K` + `D`):** Render `K2..K9` (`8`) + `D1..D8` (`8`) kèm `_top`/`_active` thật/`_emissive`; xóa `*_active`/`*_arrow` legacy `32px` nhóm `K/D`.
- [ ] **`ED-07b` (`dept-5-art` — Lô 15 công trình `M`):** Render `M2..M16` (`15`) phân hóa phom dáng + `_top`/`_active` thật/`_emissive`; xóa `*_active`/`*_arrow` legacy `32px` nhóm `M`.
- [ ] **`ED-07c` (`dept-5-art` — Lô 18 công trình `T` + `W` + `R` + `7` nòng pháo + đủ `81/81` Icon):** Render `T4a, T4b, T5, T9 (_top), T11 (_active)`, `W3..W9` (`+ 7 _turret`), `R1..R6`, đủ **`69` icon công trình còn lại** (`81/81` @ `64×64`), quét sạch `0` `*_active`/`*_arrow` legacy `32px` → xuất `qa-reports/previews/earthy_buildings_81_sheet.png`.
- [ ] **`ED-08` (`dept-5-art` — 16 Đơn vị, 4 Biomes + Lava + 4 Props, 34 Icon tài nguyên & `MANIFEST.json` v2.0):** Render `16` unit/địch/boss (`2×` + `_emissive`), `4` Biomes × `4` biến thể (`< 2%` lệch sáng), `lava_deep` + `lava_shore_{n,e,s,w}`, `4` props, `34` icon tài nguyên (`64×64` + `28×28` `_belt` = `54/54`) → xuất `qa-reports/previews/earthy_world_units_sheet.png`; hợp nhất audio vào `assets/MANIFEST.json` (`v2.0.0`, `base_tile_px: 64`, bỏ `arrow` & `W2.layers.turret`), xóa `15` file `.wav` trùng.

## Chặng 3 — Tinh Chỉnh Nhỏ, Kiểm Định Toàn Diện & Bàn Giao (Wave 3)
- [ ] **`ED-09b` (`dept-4b` · `src/ui/tech_tree_panel.gd`):** Loại thanh cuộn ngang `~52px` ở `1280×720` (giữ xanh 100% `run_tests.gd`).
- [ ] **`ED-10` (`dept-6` · `tests/*`, `qa-reports/*`):** Chạy `godot --headless --import` → nâng `validate_visuals.py --scope all` cho `MANIFEST v2.0` (`64px`, 57 màu, `0` legacy `32px`, `58` audio `.ogg/.wav`, `<= 45 MB`) → chạy đủ `validate_visuals --scope all`, `build_audio --verify-only`, `validate_data.ps1 -RunMutationCheck`, `self_check.gd` (`29/29`), `run_tests.gd` (`>= 221`), `--check-only` → chụp live Vulkan **6 Biomes + Tháp pháo/Địch/Boss + 720p/1080p** (verify FoW `18,21,25 ± 2`) → ghi mới & replay `trace_persona_a/b.json` (`<50 KB`, `0 dead-clicks`, `0 B STDERR`) → viết `qa-reports/earthy-diorama-report.md`.
- [ ] **`ED-11` (PM):** Kiểm tra `git diff -- data src/sim src/combat` = `0` dòng; kiểm tra `assets/ <= 45 MB` & `PlayMInd.bat`; cập nhật `README.md`, `tasks/`, `.agents/PROJECT_MEMORY.md`; commit sạch & push `origin/feat/earthy-diorama`.
