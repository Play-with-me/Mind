# Danh Sách Task — Thiết Kế Lại Toàn Bộ Game Modern Cyber (`CY-01` → `CY-14`)

> **Nhánh làm việc:** `feat/cyber-overhaul` (kế thừa nền Wave 0 GPU Shader / ResourceLoader / Loop fix; giữ nguyên `main` `58fb7bf`, `feat/mindustry-overhaul` `1466609`, `feat/visual-overhaul` `5bafb38`)  
> **Vùng đóng băng (0 dòng sửa):** `data/*`, `src/sim/*`, `src/combat/*`  
> **Chuẩn mỹ thuật & kỹ thuật:** `contracts/ENGINE_SPEC.md` v3.0 · `DESIGN.md` v3.0 (**Tactical Neo-Cyber `80/15/5`** · `64×64` POT mipmaps · `3×` Cycles OptiX SS `192→64` · `0 ALPHA_FRINGE` · `<= 45 MB`)

## Wave 0 — Nền Tảng Kỹ Thuật & Vá Lỗi Lõi
- [x] **`CY-01` (PM):** Tạo nhánh `feat/cyber-overhaul`; đặt `.gdignore` vào `tools/blender_forge/_cache/` & `tools/audio_forge/_cache/` + dọn 36 `.import` rác; cập nhật `contracts/ENGINE_SPEC.md` v3.0. *(Done)*
- [x] **`CY-02` (`dept-4a` · `src/render/*`):** `biome_atlas` `cols=4` (`a..d`); xoay/lật nhị diện 8 thế cho mỏ & SDF bờ hồ góc chéo trong `terrain_splat.gdshader`; thay CPU hit-flash bằng `hit_flash.gdshader`; HDR tint `1.25`, X-Ray emissive `0.15`; khiên lục giác `T11`; `vfx_manager.gd` `MAX_PARTICLES=420` (khói `<=140`, streak/ring/holo-build). *(Done: VRAM `1.33 MB`, 16-node GPU flash pool, `--check-only` EXIT=0)*
- [x] **`CY-03` (`dept-4b` · `src/ui/*`):** Gắn `AudioEffectLimiter / Compressor / LowPassFilter` trong `audio_manager.gd`; cập nhật `ui_theme.gd` (WCAG AAA + 9-slice chamfered `StyleBoxTexture` giữ nguyên `content_margin_*`); nền Cyber động `main_menu.gd`; `glow_bloom = 0.10` ở `main.gd`; đồng bộ style Cyber toàn UI (**0 px lệch tọa độ `trace_persona_a/b.json`**). *(Done: 10/10 `--check-only` EXIT=0, FX 1/1/1 verified, 9-slice + backdrop + corner brackets OK)*

## Wave 1 — Gate 0 Modern Cyber (Chờ Sếp Duyệt Trước Khi Nhân Rộng)
- [x] **`CY-04` (`dept-5-art`):** `DESIGN.md` v3.0; sinh 9-slice UI Cyber `assets/ui/*.png`; nâng `postprocess.py` (RGB dilation + core-only unsharp → `0 ALPHA_FRINGE`); Warm-Session Cycles OptiX `3×` SS (`192→64`) + `cyber_materials.py` + `cyber_parts.py` (20 cụm linh kiện); render Gate 0 Cyber (`C1, K1, V1, M1, T1b, W1`, `player_drone`, `plains_forest` `a..d` + nước + 5 mỏ + 12 icon). *(Done: 57 files, 562 KB, `56.86s` OptiX, **`0 ALPHA_FRINGE`**, max `emissive_pct = 4.76%`)*
- [x] **`CY-05` (`dept-5-audio`):** Nâng `build_audio.py` sang **Electro-Mechanical Cyber**; xuất mẫu Gate 0 (`bgm_industrial_calm.ogg`, `bgm_menu_theme.ogg` + `6` SFX Cyber trụ cột). *(Done: 8/8 PASS, `0` clip, `peak <= -3.6 dBFS`, `loop Δ <= 0.0057`)*
- [x] **`CY-06` (`dept-6` + PM — CỔNG GATE 0 CYBER):** Cập nhật `validate_visuals.py` (`0 ALPHA_FRINGE`, `<= 5%` emissive area, `0` lỗi `.import` mipmaps); chụp `MainMenu Cyber` + 6 góc Vulkan đa zoom (`0.75×/1.0×/1.5×`, X-Ray, Combat, `720p`); chạy `trace_persona_a/b` xác nhận UI mới **0 dead-click**; **trình Sếp duyệt**. *(Done: **`85/85 PASS, 0 errors, 0 warnings`**, `0 ALPHA_FRINGE`, `emissive <= 3.61%`, `plains_forest L* 33.7–34.1%`, `207/207 PASS`, `0 px` UI shift, `0 STDERR` — Chờ Sếp duyệt Gate 0 Cyber)*

## Wave 2 — Nhân Rộng 100% Toàn Game (Sau Khi Sếp Duyệt Gate 0)
- [ ] **`CY-07` (`dept-5-art`):** Render đủ **81 biến thể công trình Cyber** (18 Hero + 63 Blueprints đủ 3 lớp + 81 icon `64×64`), kiểm chứng khác biệt silhouette cùng nhóm.
- [ ] **`CY-08` (`dept-5-art`):** Render đủ **17 đơn vị/địch/boss Cyber**, **6 Biomes × 4 biến thể + 21 mỏ Cyber + props + nước/dung nham/bờ**, **54 tài nguyên (`64×64` + `28×28` belt)**; tổng `assets/ <= 45 MB`; cập nhật `MANIFEST.json`.
- [ ] **`CY-09` (`dept-5-audio`):** Hoàn tất trọn gói **58 âm thanh Electro-Mechanical Cyber** (`5` BGM `.ogg` + machine loops `.ogg` + short SFX `.wav`), xóa `.wav` trùng cũ, cập nhật `AUDIO_SPEC.md`, `LICENSES.md`, `MANIFEST.json`.
- [ ] **`CY-10` (`dept-4a`):** Tích hợp full 6 Biome × 4 biến thể + props Cyber vào `terrain_splat.gdshader` & cân chỉnh ánh sáng `PointLight2D` trên cả 6 Biomes.
- [ ] **`CY-11` (`dept-4b`):** Tinh chỉnh toàn bộ màn hình Cyber với đủ 81+54 icon mới (`1280×720` & `1920×1080`, 0 tràn chữ, 0 lệch tọa độ).

## Wave 3 — Nghiệm Thu Toàn Dự Án & Bàn Giao
- [ ] **`CY-12` (`dept-6`):** `validate_visuals.py --scope all` (`0` errors, `0 ALPHA_FRINGE`), `validate_data.ps1 -RunMutationCheck` (`5/5 RED`), `self_check.gd` (`29/29`), `run_tests.gd` (`>= 207 PASS`, `QA-P01 < 10ms/tick`), `--check-only` `0` lỗi.
- [ ] **`CY-13` (`dept-6`):** Phát lại Black-Box Vulkan Playtest (`trace_persona_a/b`, `replay_verify_fixes`, `replay_verify_core_rts`) `0 STDERR`, `p95 < 16ms` + bộ ảnh 6 Biomes & `MainMenu` + `qa-reports/cyber-overhaul-report.md`.
- [ ] **`CY-14` (PM):** Kiểm tra `git diff` 0 chạm vùng đóng băng; cập nhật `README.md`, `.agents/PROJECT_MEMORY.md`, `tasks/cyber-overhaul-tasks.md`; commit sạch & push `origin/feat/cyber-overhaul`.
