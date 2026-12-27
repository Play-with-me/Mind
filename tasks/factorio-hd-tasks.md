# Danh Sách Task — Nâng Cấp Đồ Họa & Tài Nguyên Factorio HD (`HD-01` → `HD-12`)

> **Nhánh làm việc:** `feat/factorio-hd-assets` (tách từ `feat/visual-overhaul` `5bafb38`; giữ nguyên `main` `58fb7bf` & `feat/mindustry-overhaul` `1466609`)  
> **Vùng đóng băng (0 dòng sửa):** `data/*`, `src/sim/*`, `src/combat/*`  
> **Chuẩn kỹ thuật:** `contracts/ENGINE_SPEC.md` v2.0 · `DESIGN.md` v2.0 · **Blender Portable Cycles PBR (`$0`) + CC0 Textures + GPU Terrain Splat Shader + CC0 Audio (`OGG`/`WAV`)**

## Wave 0 — Nền Tảng & Gỡ Bẫy Engine
- [x] **`HD-01` (PM):** Tạo nhánh `feat/factorio-hd-assets`; cài Blender Portable (`$0`) vào `C:\Users\kyuu4\AppData\Local\Programs\Blender` (`blender.exe -b --version` Exit 0); cập nhật `contracts/ENGINE_SPEC.md` v2.0 & `project.godot` (`default_texture_filter=2`). *(Done: Blender 4.5.18 LTS Portable verified)*
- [x] **`HD-02` (`dept-4a` · `src/render/*`):** Đảo `_load_optional_texture()` ưu tiên `ResourceLoader.load()`; sửa 6 điểm `tex.get_size()` dùng `TEX_DENSITY_SCALE = 2.0`; chuyển filter sang `LINEAR_WITH_MIPMAPS` (giữ `_fog_sprite` `NEAREST`); dựng `src/render/terrain_splat.gdshader` GPU (`< 4 MB` VRAM) + bộ pool tối đa `<= 12` `PointLight2D` chọn lọc (liên kết nút `Glow`). *(Done: 7/7 `tex.get_size()` fixed, HD VRAM `256 MB -> 1.01 MB`, 12-light pool, `--check-only` EXIT=0)*
- [x] **`HD-03` (`dept-4b` · `src/ui/*`):** Vá `audio_manager.gd` ép `loop = true` theo `MANIFEST.json` cho cả `AudioStreamOggVorbis` & `AudioStreamWAV`; đảo `UITheme.load_icon()` ưu tiên `ResourceLoader.load()`; chuyển các filter icon HD trên 6 file UI sang `LINEAR_WITH_MIPMAPS`. *(Done: 7 files, `--check-only` EXIT=0, `CompressedTexture2D` + `LOOP_FORWARD` + `EXPAND_IGNORE_SIZE` verified)*

## Wave 1 — Vertical Slice & Cổng Duyệt Mắt Thật (GATE 0)
- [x] **`HD-04` (`dept-5` · `DESIGN.md`, `tools/blender_forge/*`, `assets/*`):** Cập nhật `DESIGN.md` v2.0; xây bộ script Blender Cycles PBR (`setup_env.py`, `materials.py`, `kitbash_modules.py`, `render_assets.py`); render Vertical Slice Gate 0: `6` công trình (`C1, K1, V1, M1, T1b, W1`) đủ 3 lớp (`_idle/_top/_emissive`), `PlayerDrone`, `plains_forest` (`4` biến thể tile + `3` mỏ hữu cơ + nước/bờ), và `6` icon HD mẫu (`64×64`). *(Done: 48 PNGs, 627 KB, Pass 2 40.71s OptiX RTX 5070)*
- [x] **`HD-05` (`dept-5` · `tools/audio_forge/*`, `assets/audio/*`, `assets/LICENSES.md`):** Xây pipeline âm thanh CC0/tự tổng hợp (`$0`, sạch bản quyền GitHub Public); xuất mẫu Gate 0 (`1` BGM `OGG` 60s lặp mượt + `5` SFX CC0 trụ cột: `ui_click`, `build_place`, `drill_hum_loop`, `turret_w1_fire`, `enemy_death_small`). *(Done: 6/6 PASS, 44.1 kHz, peak `-3.5..-5.5 dBFS`, `0` clip, `drill_hum_loop` Δ=`0.0`, `bgm_industrial_calm.ogg` 60s 840KB)*
- [x] **`HD-06` (`dept-6` + PM — CỔNG GATE 0):** Cập nhật `tests/validate_visuals.py` (`--scope gate0` / `--scope all`) & `tests/capture_visual_slice.gd` (chụp zoom `0.75×`, `1.0×`, `1.5×`, normal + X-Ray + combat); soi trực tiếp ảnh thật bằng `read_file` và **trình Sếp duyệt Trước/Sau trước khi mở Wave 2**. *(Done: `validate_visuals --scope gate0` **63 PASS / 0 FAIL / 32 ALPHA_FRINGE warnings**, `run_tests.gd` **207/207 PASS** (`6.690 ms/tick`), `0 STDERR`, `assets/ = 9.73 MB` — Chờ Sếp duyệt Gate 0)*

## Wave 2 — Nhân Rộng Toàn Bộ Tài Nguyên (Chỉ Chạy Sau Khi Sếp Duyệt Gate 0)
- [ ] **`HD-07` (`dept-5`):** Nhân rộng Blender kitbash ra đủ **81 biến thể công trình** (`_idle/_active`, `_top/_turret`, `_emissive`), phân biệt rõ phom dáng `K1..K9`, `V1..V14`, `M1..M16`, `D1..D8`, `T1..T11`, `W1..W9`, `R1..R6`, `C1`.
- [ ] **`HD-08` (`dept-5`):** Render trọn bộ **17 đơn vị/địch/boss**, **6 Biomes × 4 biến thể + 21 mỏ hữu cơ + props + shores**, và **54 icon tài nguyên HD**; tối ưu nén PNG/WebP (`assets/` `<= 45 MB`), cập nhật `assets/MANIFEST.json`.
- [ ] **`HD-09` (`dept-5`):** Hoàn tất trọn gói **5 BGM (`OGG`) + 8 ambience loops (`OGG`) + 49 SFX (`WAV`)** chuẩn CC0/tự tạo, peak `<= -3.0 dBFS`, cập nhật `assets/AUDIO_SPEC.md` & `assets/LICENSES.md`.
- [ ] **`HD-10` (`dept-4a`):** Tích hợp full atlas 6 Biomes vào `terrain_splat.gdshader`, cân chỉnh ánh sáng `PointLight2D` & HDR Bloom cho cả 6 Biomes (không chói ở `polar_tundra` & `desert_salt_flats`).

## Wave 3 — Nghiệm Thu Toàn Dự Án & Bàn Giao
- [ ] **`HD-11` (`dept-6`):** Chạy `validate_visuals.py --scope all`, `validate_data.ps1 -RunMutationCheck`, `self_check.gd` (`29/29`), `run_tests.gd` (`>= 207 PASS`, `QA-P01 < 10ms/tick`), replay Black-Box Vulkan Playtest (`trace_persona_a/b`, `0 STDERR`, `p95 < 16ms`), xuất `qa-reports/factorio-hd-report.md`.
- [ ] **`HD-12` (PM):** Cập nhật `README.md`, `.agents/PROJECT_MEMORY.md`, `tasks/factorio-hd-tasks.md`; kiểm tra `git diff` 0 chạm vùng đóng băng; commit sạch & push `origin/feat/factorio-hd-assets`.
