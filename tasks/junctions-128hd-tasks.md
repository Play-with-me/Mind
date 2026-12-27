# Danh Sách Task — Chuẩn Hóa Giao Lộ / Khúc Cua & Ultra-HD `128×128 px/ô` (`JX-01` → `JX-12`)

> **Nhánh:** `feat/cyber-overhaul` · **Vùng đóng băng (0 dòng sửa):** `data/*`, `src/sim/*`, `src/combat/*`  
> **Chuẩn:** `contracts/ENGINE_SPEC.md` v4.0 (`128×128 px/ô` · `4×` POT · `assets/ <= 45.0 MB` · `0 ALPHA_FRINGE`)

## Chặng 1 — Gate 0++ Giao Lộ & `128×128 px/ô` (Chờ Sếp Duyệt Trước Khi Chạy Chặng 2)
- [x] **`JX-01` (PM + `dept-4b`):** Cập nhật `ENGINE_SPEC.md` v4.0, `project.godot` (`mipmap_bias=-0.35`, `allow_hidpi=true`), dời `assets/previews/` → `qa-reports/previews/`; `main.gd` tự bung `WINDOW_MODE_MAXIMIZED` ngoài `--script`/`--headless`; sửa `input_controller.gd` xoay tại chỗ `path_tiles[0]` (`size >= 1`) + sync `belts.slots`/`fluids.pipes` (đóng `PA-P01`). *(Done: `EXIT=0`)*
- [x] **`JX-02` (`dept-4a` · `src/render/*`):** Tạo `src/render/topology_resolver.gd`; nâng `renderer.gd` (`TEX_DENSITY_SCALE=4.0`, terrain `128px` pad `8px`, `_get_logical_draw_size` đa mật độ, 6 dáng belt + dải 8 khung con lăn + dock collar, 6 dáng ống + khóa đỏ xung đột, atlas `4×4` tường/đường sỏi, `V5/V7/W2` badge, tia cầu `V6`, diode `D4`). *(Done: `21/21` sanity test PASS, `EXIT=0`)*
- [x] **`JX-03` (`dept-4a` · `src/render/layer_overlay.gd`):** Hiển thị bóng mờ xem trước trực tiếp khúc cua cong, ngã gộp, `V4` cầu vượt, tia cầu `V6` & cổng tương thích khi kéo chữ L. *(Done: `EXIT=0`)*
- [x] **`JX-04` (`dept-5-art` · `DESIGN.md`, `tools/blender_forge/*`, `assets/*`):** `DESIGN.md` v4.0; `network_kits.py`; render **Gate 0++ `128×128 px/ô`**: `C1 (640)`, `K1 (256)`, `M1 (256)`, `W1`, `V1` (6 dáng + 6× 8-frame slat strips + `V1_dock`), `V4, V5, V6, V7`, `V8b` (6 dáng) + `V9`, `T1b_atlas` + `gravel_road_atlas` (`512×512`), `player_drone (88)`, `plains_forest` & `rocky_hills` (`4` biến thể `128`), `5` deposits & `3` props (`128`), preview → `qa-reports/previews/gate0_jx128_sheet.png`. *(Done: `118s` OptiX, **`0 ALPHA_FRINGE`**, max `emissive = 4.79%`, **`assets/ = 11.64 MB`**)*
- [x] **`JX-05` (`dept-6` + PM — CỔNG GATE 0++):** Cập nhật `validate_visuals.py` & sa bàn giao lộ `capture_visual_slice.gd`; chụp `1.0× / 1.5× / 2.25× / X-Ray`; thêm unit test `topology_resolver` & rotate `PA-P01`; replay `trace_persona_a/b` (`0 STDERR`, `0 px` UI shift) → **trình Sếp duyệt**. *(Done: **`136/136 PASS, 0 warn`**, `524/524 all`, **`221/221 PASS`** `4.12 ms/tick`, replay **`4.54–5.56 ms p95`**, `0 STDERR` — Chờ Sếp duyệt Gate 0++)*

## Chặng 2 — Phủ 100% Toàn Game (Sau Khi Sếp Duyệt Gate 0++)
- [ ] **`JX-06` (`dept-5-art`):** `V3, V12` (6 dáng + dải 8 khung), `V8a, V13` (6 dáng), `V2, V10, V11, V14, W2, T8`, `6` atlas tường còn lại + `T6b/T7b/T10b`.
- [ ] **`JX-07` (`dept-5-art`):** Toàn bộ công trình khai thác, chế biến, điện lực, tháp pháo & robot còn lại (**81/81** + **81** icon `64×64`).
- [ ] **`JX-08` (`dept-5-art`):** **17** đơn vị/địch/boss `4×`, **4 Biomes** còn lại × `4` biến thể `128`, **16 mỏ** còn lại `128`, **4 props** còn lại `128`, **54 tài nguyên** (`64×64` + `48×48` belt), cập nhật `MANIFEST.json`.
- [ ] **`JX-09` (`dept-5-audio`):** **58 âm thanh Electro-Mechanical Cyber** (`5` BGM `.ogg` + loops `.ogg` + short SFX `.wav`), xóa `.wav` trùng cũ, cập nhật `MANIFEST.json`, `AUDIO_SPEC.md`, `LICENSES.md`.
- [ ] **`JX-10` (`dept-4a` + `dept-4b`):** Cân chỉnh toàn bộ 6 Biomes & UI trên `1280×720 / 1920×1080 / 2560×1600`.

## Chặng 3 — Nghiệm Thu & Bàn Giao
- [ ] **`JX-11` (`dept-6`):** `validate_visuals --scope all`, `validate_data.ps1 -RunMutationCheck`, `self_check.gd`, `run_tests.gd`, `build_audio.py --verify-only`, replay Vulkan `trace_persona_a/b`, báo cáo `qa-reports/junctions-128hd-report.md`.
- [ ] **`JX-12` (PM):** Xác nhận `git diff` 0 chạm vùng đóng băng; cập nhật `README.md`, `.agents/PROJECT_MEMORY.md`, `tasks/`; commit sạch & push `origin/feat/cyber-overhaul`.
