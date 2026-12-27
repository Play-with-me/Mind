# Danh Sách Task — Sharp Studio Neo-Cyber (`SD-01` → `SD-10`)

> **Nhánh làm việc:** `feat/cyber-overhaul`  
> **Vùng đóng băng (0 dòng sửa):** `data/*`, `src/sim/*`, `src/combat/*` (`207/207 PASS`, `0 px` UI shift, `assets/ <= 45 MB`)

## Chặng 1 — Gate 0+ Sắc Nét & Chiều Sâu 2.5D (Chờ Sếp Duyệt Trước Khi Nhân Rộng)
- [x] **`SD-01` (PM + `dept-4b`):** Cài skill `godot-shaders`; cập nhật `project.godot` (`texture_mipmap_bias=-0.45`), `.gitignore`, `_cache_pbr/.gdignore`, `ENGINE_SPEC.md`; chỉnh `main.gd` (`glow_hdr_threshold=1.28`, `glow_bloom=0.04`). *(Done: `EXIT=0`)*
- [x] **`SD-02` (`dept-4a` · `src/render/*`):** `terrain_splat.gdshader` Connected Ore Field SDF (`d_n/e/s/w.g`); `renderer.gd` dual-pass sprite-silhouette drop shadow `+(3,5)/(5.5,8.5)` + bóng props + foundation pad `>=2×2` (loại trừ `K1..K8`) + 60 FPS scrolling `V*_tread.png`. *(Done: `EXIT=0`, `wood_dep_idx=12`, wrap math OK)*
- [x] **`SD-03` (`dept-5-art` · `tools/blender_forge/*`, `assets/*`):** `fetch_ambientcg.py` (CC0 1K PBR vào `_cache_pbr/`); nâng `setup_env.py`/`render_cyber.py` (`64–96` spp, `BLACKMAN_HARRIS`, `filter_width=1.0`, `blur_glossy=0.15`, `OIDN ACCURATE`, `KeySun z=6.5`, `ShadowCatcher=OFF`); 1px `#0A0F18` Anuken rim cho non-tiling sprites trong `postprocess.py`; xuất Gate 0+: 6 Hero + `V1_tread` + `player_drone` + `plains_forest` & `rocky_hills` (`4` biến thể CC0 PBR) + 4 mỏ khoáng full-bleed seamless + 3D canopy `deposit_wood` + 3 HD props (`prop_tree_a/b`, `prop_rock_a`). *(Done: 58 files, 565 KB, `76.61s` OptiX, **`0 ALPHA_FRINGE`**, max `emissive_pct = 2.46%`)*
- [x] **`SD-04` (`dept-6` + PM — CỔNG GATE 0+):** Cập nhật `validate_visuals.py` cho full-bleed mineral deposits & `V*_tread.png`; reimport mipmaps; chạy `--scope gate0_cyber` (`0 errors`, `0 ALPHA_FRINGE`); chụp 7 ảnh Vulkan thật so sánh **Trước vs Sau** + replay `trace_persona_a/b` (`0 px` UI shift) → **trình Sếp duyệt**. *(Done: **`93/93 PASS, 0 errors, 0 warnings`**, `0 ALPHA_FRINGE`, `emissive <= 3.62%`, `207/207 PASS`, `0 STDERR`, replay `10.8–11.3ms p95` — Chờ Sếp duyệt Gate 0+)*

## Chặng 2 — Nhân Rộng 100% Toàn Game (Sau Khi Sếp Duyệt Gate 0+)
- [ ] **`SD-05` (`dept-5-art`):** Nhân rộng chuẩn Sharp Cyber ra đủ **81 biến thể công trình** (`18` Hero + `63` Blueprints, `V3_tread`/`V12_tread`, `81` icon `64×64`).
- [ ] **`SD-06` (`dept-5-art`):** Xuất đủ **17 đơn vị/địch/boss**, **6 Biomes × 4 biến thể CC0 PBR**, **21 mỏ liền mạch/3D**, **7 props 3D HD**, **54 tài nguyên (`64×64` + `28×28`)** (`assets/ <= 45 MB`).
- [ ] **`SD-07` (`dept-5-audio`):** Hoàn tất đủ **58 âm thanh Electro-Mechanical Cyber** (`5` BGM `.ogg` + loops `.ogg` + short SFX `.wav`), xóa `.wav` trùng cũ, cập nhật `MANIFEST.json`, `AUDIO_SPEC.md`, `LICENSES.md`.
- [ ] **`SD-08` (`dept-4a` + `dept-4b`):** Tinh chỉnh ánh sáng `PointLight2D` & tương phản nền cho cả 6 Biomes; kiểm tra 81+54 icon HD ở `720p` & `1080p`.

## Chặng 3 — Nghiệm Thu & Bàn Giao
- [ ] **`SD-09` (`dept-6`):** `validate_visuals --scope all`, `validate_data.ps1 -RunMutationCheck`, `self_check.gd` (`29/29`), `run_tests.gd` (`>= 207 PASS`, `QA-P01 < 10ms/tick`), `build_audio.py --verify-only`, replay Vulkan `trace_persona_a/b`, bộ ảnh 6 Biomes + `qa-reports/cyber-sharp-report.md`.
- [ ] **`SD-10` (PM):** Kiểm tra `git diff` 0 chạm vùng đóng băng; cập nhật `README.md`, `.agents/PROJECT_MEMORY.md`, `tasks/`; commit sạch & push `origin/feat/cyber-overhaul`.
