# GATE 0 HD Verification Report (`Task HD-06` · Phòng 6 QA)

> **Nhánh:** `feat/factorio-hd-assets` · **Engine:** Godot 4.8 Stable (Vulkan 1.4.357 Forward+, RTX 5070 Laptop GPU)  
> **Kết luận thẳng:** **`🟡 CONDITIONAL PASS / SỬA NHANH TRƯỚC WAVE 2`** — Hình ảnh live Vulkan đạt chuẩn **Factorio HD**, đúng tỉ lệ hitbox `1×`, `0 STDERR`, `207/207 PASS` (`6.690 ms/tick`), tổng dung lượng `assets/ = 9.73 MB` (`≤ 45 MB`). Tuy nhiên **`validate_visuals.py --scope gate0` FAIL đúng `9` lỗi `.import` thiếu `mipmaps/generate=true`** và phát hiện **`32` cảnh báo viền trắng mờ (`ALPHA_FRINGE`)** do Lanczos/straight-alpha ở mép trong suốt.

## 1. Bảng Kết quả Cổng Kiểm thử (`HD-06`)

| Hạng mục | Lệnh / Phạm vi | Kết quả | Chi tiết chính |
|---|---|---|---|
| **Visual Gate 0** | `python tests/validate_visuals.py --scope gate0` | 🔴 FAIL (`Exit 1`) | `63` checks: **9 lỗi `MIPMAP_DISABLED`**, **32 cảnh báo `ALPHA_FRINGE`**; RGBA8, kích thước HD 2×, màu PBR (`≥24`), `LICENSES.md`, `assets/ = 9.73 MB`, `bgm_industrial_calm.ogg` (`OggS`), 5 SFX WAV PCM 16-bit 44.1 kHz đều PASS |
| **Visual All (Wave 2 Ready)** | `python tests/validate_visuals.py --scope all` | 🔴 FAIL (`Exit 1`) | `517` checks: **1 lỗi `MIPMAP_DISABLED`** (`K1_emissive.png.import`); toàn bộ asset legacy vẫn PASS bình thường |
| **Capture Syntax** | `godot --headless --check-only --script res://tests/capture_visual_slice.gd` | 🟢 PASS (`Exit 0`) | 0 lỗi cú pháp/kiểu GDScript |
| **Live Vulkan Capture** | `godot --path c:\MInd --script res://tests/capture_visual_slice.gd` | 🟢 PASS (`Exit 0`) | Xuất đủ **6 PNG** vào `qa-reports/screenshots/gate0_hd/`, **`STDERR = 0`** |
| **Headless Regression** | `godot --headless --path c:\MInd --script res://tests/run_tests.gd` | 🟢 PASS (`Exit 0`) | **`207 passed, 0 failed`**, **`QA-P01 = 6.690 ms/tick`** (`< 10.0 ms/tick`) |

## 2. Danh sách 6 Ảnh Live Vulkan Đã Soi Trực tiếp (`read_file`)

1. `c:\MInd\qa-reports\screenshots\gate0_hd\hd_gate0_zoom_075.png` (`1920×1080`, zoom `0.75×`)
2. `c:\MInd\qa-reports\screenshots\gate0_hd\hd_gate0_zoom_100.png` (`1920×1080`, zoom `1.0×`)
3. `c:\MInd\qa-reports\screenshots\gate0_hd\hd_gate0_zoom_150.png` (`1920×1080`, zoom `1.5×`)
4. `c:\MInd\qa-reports\screenshots\gate0_hd\hd_gate0_xray_100.png` (`1920×1080`, `Tab` X-Ray)
5. `c:\MInd\qa-reports\screenshots\gate0_hd\hd_gate0_combat_100.png` (`1920×1080`, Wave 1 combat)
6. `c:\MInd\qa-reports\screenshots\gate0_hd\hd_gate0_720p.png` (`1280×720`, zoom `1.0×`)

### Đánh giá 4 tiêu chí trọng tâm
- **Tỉ lệ hitbox `1×` (`player_drone`, `W1_turret`):** 🟢 PASS — `player_drone` (`44×44` → `22×22` world) nhỏ gọn đúng tỉ lệ khi đào `copper_ore`; `W1_turret` (`40×40` → `20×20` world) nằm gọn giữa bệ `W1_idle` `1×1`. Không bị phóng to 2×.
- **Chất lượng 6 công trình Hero (`C1, K1, V1, M1, T1b, W1`):** 🟢 PASS — Nâng cấp rõ rệt so với pixel art cũ: `C1` sắc nét + vòng năng lượng xoay, `K1` giàn hở thấy mỏ dưới chân, `M1` vỉ lò rực cam, `T1b` gạch thép vát 3D khít nhau, `V1` con lăn thép + băng chuyền chạy mượt + quặng sắt rõ, `W1` viền đỏ tách biệt rõ với tường `T1b`.
- **Terrain Shader / Nước / Ánh sáng / Bloom / FoW:** 🟢 PASS — Chuyển tiếp `plains_forest` ↔ `rocky_hills` mượt, không vết nối/mipmap bleed ở `0.75×/1.0×/1.5×`. Nước và bờ auto-tile sạch. `PointLight2D` & HDR Bloom cân bằng (không trắng lóa), biên FoW sắc `NEAREST`. X-Ray `Tab` hiện ống xanh/đỏ dưới băng chuyền rõ ràng.
- **BuildBar HD icons (`C1, K1, T1b`...):** 🟢 PASS (với lưu ý) — Trên `hd_gate0_720p.png` tab `K` đang mở nên `K1·2x2` nổi bật, sáng và tách hẳn khỏi icon legacy `K2..K9`, không cắt đáy chữ. Đã soi trực tiếp cả 6 tệp `assets/icons/buildings/{C1,K1,V1,M1,T1b,W1}.png`: cả 6 đều rất rõ, sáng, phân biệt ngay.

## 3. Lỗi & Cảnh báo Thật (Cần Xử lý)

| Mã | Mức độ | Phòng | Mô tả & Tái hiện |
|---|---|---|---|
| `QA-HD-01` | 🔴 Blocker (Gate 0 Validator) | `dept-5` / PM | **9 tệp `.import` mới thiếu `mipmaps/generate=true`:** `assets/sprites/buildings/K1_emissive.png.import`, `assets/tiles/biome_plains_forest_{c,d}.png.import`, và `assets/icons/buildings/{C1,K1,V1,M1,T1b,W1}.png.import`. Do Godot tạo `.import` mặc định sau lần patch bulk 514 file trước đó. **Sửa:** bật `mipmaps/generate=true` rồi chạy lại `godot --headless --import`. |
| `QA-HD-02` | 🟡 Major | `dept-5` | **32 PNG Gate 0 có viền trắng mờ (`(255,255,255, 1..24)`):** ví dụ `C1_idle` (`489 px`, `0.48%`), `M1_idle` (`184 px`, `1.18%`), `W1_idle` (`64 px`, `1.70%`), `deposit_iron_ore` (`68 px`, `3.85%`), icon `W1` (`115 px`, `3.48%`), `wood_belt` (`10 px`, `2.92%`). Đã thấy ánh viền sáng nhẹ quanh mỏ quặng và `player_drone` ở `1.5×`. **Sửa:** thêm bước premultiply-aware downsample / RGB edge dilation (alpha-bleed) trong `tools/blender_forge/`. |
| `QA-HD-03` | 🟡 Minor | `dept-5` | **Cỏ `plains_forest` khá đều màu & mỏ quặng lặp lưới:** Ở `0.75×–1.0×`, nền cỏ hơi phẳng so với công trình tương phản cao; các mỏ `stone`/`wood`/`copper_ore` lặp cùng 1 sprite theo ô lưới cứng. Có thể bổ sung biến thể xoay/lệch hoặc micro-detail ở Wave 2. |
| `QA-HD-04` | 🟢 Minor | `dept-4a` | **X-Ray `Tab` chưa hạ sáng emissive `M1`:** Ở `hd_gate0_xray_100.png`, lưới lửa cam `M1` vẫn sáng gắt qua lớp phủ X-Ray (vẫn dễ nhìn ống gần đó, nhưng nên cân nhắc dim nhẹ `_emissive_node` khi bật X-Ray). |
| `QA-HD-05` | 🟢 Minor (Fixed in QA) | `dept-6` | Đã sửa **false positive** trong `_check_belt_no_static_chevron()` ở `tests/validate_visuals.py`: con lăn thép xám PBR trên `V1_idle.png` (`64×64`, `max_lum=155.5`) không phải chevron tĩnh màu; với belt HD (`w >= 64`) nay kiểm tra pixel sáng + bão hòa màu (`lum > 90 && sat > 0.35`). |
| `QA-HD-06` | 🟢 Info | `dept-5` | `assets/audio/bgm/bgm_industrial_calm.wav` cũ vẫn còn cạnh `.ogg` để tương thích ngược (PM dọn/chuyển trong `MANIFEST.json` sau khi nghiệm thu Gate 0); địch Wave 1 trong `hd_gate0_combat_100.png` vẫn là pixel art 1× (đúng kế hoạch trước Wave 2 `HD-08`). |
