# ENGINE_SPEC.md — Giao ước Kỹ thuật Engine (Checkpoint 0 — ĐÃ KHÓA)

> **Trạng thái:** ĐÃ KHÓA bởi Sếp & PM · **Chủ sở hữu:** PM (`contracts/`)

## 1. Engine & Ngôn ngữ Chuẩn
- **Engine:** **Godot 4.8 Stable** (`4.8.stable.official.6b1d9928d`, đã cài & kiểm chứng trên máy)
- **Ngôn ngữ:** **GDScript (Typed GDScript)** — sử dụng khai báo kiểu tường minh (`var x: int`, `func step(dt: float) -> void`) để bắt lỗi sớm và chạy nhẹ, không cần .NET SDK.
- **Đường dẫn thực thi đã kết nối:**
  - Lệnh ngắn (sau khi mở terminal/ứng dụng mới): `godot`
  - Đường dẫn trực tiếp (dùng được ngay trong mọi phiên AI đang mở, gắn sẵn bản `_console.exe` để in stdout/stderr đầy đủ): `C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd`
  - Mở Godot Editor cho dự án: `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd -e`

## 2. Cấu trúc Thư mục Dự án (Godot `res://` ↔ Ranh giới 6 Phòng)

```text
c:\MInd\
├── project.godot          # (PM / Phòng 2 khởi tạo khung rỗng, cấu hình pixel-crisp & input map)
├── data/                  # Phòng 1 (Design & Data) — JSON dữ liệu 100% data-driven
├── contracts/             # PM — ENGINE_SPEC.md, SIM_API.md
├── src/
│   ├── sim/               # Phòng 2 (Core Simulation) — Headless 100%, kế thừa RefCounted/Object, CẤM Node hiển thị
│   ├── combat/            # Phòng 3 (Combat & AI) — Headless logic chiến đấu, Flow-field, RTS Robot
│   ├── render/            # Phòng 4 (Renderer) — Node2D, TileMapLayer, Camera2D, Fog of War, 3-Layer X-Ray
│   └── ui/                # Phòng 4 (UI/UX) — Control scenes, Screen Stack, Build Bar, Tech Tree, HUD
├── assets/                # Phòng 5 (Art & Audio) — Pixel Art PNG, Atlas, SFX/BGM
├── tests/                 # Phòng 6 (QA & Verification) — Headless SceneTree test scripts
└── qa-reports/            # Phòng 6 — Báo cáo nghiệm thu
```

## 3. Quy chuẩn Đồ họa `Crisp Earthy Pixel-Diorama` (`v5.1 — ART LOCK + UI v5.1`, `$0` Stack)
- **Đơn vị ô lưới logic (BẤT BIẾN):** `1 ô logic = 32.0 world units` (`TILE_SIZE = 32.0`) — bảo toàn 100% hitbox, sim coordinate và Fog of War.
- **Chất liệu & Độ phân giải (`2×` Crisp Pixel Art — 0% Blur):**
  - Xuất chuẩn thế giới **`64×64 px/ô` (`TEX_DENSITY_SCALE = 2.0`)**, lọc **`Nearest-Neighbor` (`default_texture_filter = 0`, `texture_mipmap_bias = 0.0`)** — tuyệt đối không mờ nhòe kiểu tranh vẽ số.
  - Dựng khối 3D bằng **Blender 4.5.18 Cycles OptiX** → hậu kỳ **`postprocess_pixel.py`** lượng tử hóa về **bảng màu 57 màu Earthy Tactical duy nhất (`earthy_palette.py`)** + **Bayer `4×4` subtle dithering** + **viền pixel tối đậm theo màu gốc (Anuken style, `0 ALPHA_FRINGE`, cấm `#000000` tinh)**.
  - **Bảng màu Đất/Rêu/Đồng thau dịu mắt:** rêu ô-liu (`#4A583E–#5D6B4E`), đá xám (`#464E56–#686E74`), đất nung phong hóa (`#8A4E38–#AD6B4B`), gỗ nâu ấm (`#5E4532–#9C7B5A`), xanh đá sâu (`#223C4D–#4B758A`), đồng thau đánh bóng (`#C69B53`), giấy da sáng (`#EAE5DA`).
  - Công trình (`_idle`, `_active` chỉ khi máy có trạng thái cơ khí/lửa thật — xóa sạch `*_active.png` legacy `32px`, `_top`/`_turret`, `_emissive <= 5.0%`): `1×1 = 64` · `2×2 = 128` · `3×3 = 192` · `4×4 = 256` · `5×5 = 320` (`C1`). Đơn vị/nòng pháo `2×` world (`PlayerDrone 44×44`, `W1_turret 40×40`; draw rect bám `size_px` trong `data/`). **Tất cả `19/19` mỏ:** `64×64` crisp pixel-clustered. Icon UI: `64×64`; vật phẩm băng chuyền: `28×28`.
  - `_get_logical_draw_size()` độc lập mật độ (`base_world_size`).
- **Hệ thống Giao lộ & Kết nối Trung thực (`src/render/topology_resolver.gd`):**
  - **Băng chuyền (`V1/V3/V12`):** 6 dáng (`_idle` thẳng + `_{bend_l,bend_r,t_l,t_r,cross}`) + dải **8 khung con lăn (`512×64 px`)** cho cả 6 dáng + `_tread.png` + `_dock.png`.
  - **Ống ngầm Lớp 0 (`V8a/V8b/V13`):** 6 dáng mặt bích nối khít; **`V9`** van 1 chiều; vòng khóa đỏ `#C95B4E` khi xung đột `fluid_id` / axit.
  - **Tường & Đường sỏi:** Atlas `4×4` (`256×256`, `16` ô `64×64` bitmask `0..15`) cho đủ `7` tường `WALL_ATLAS_BUILDINGS` (`T1a, T1b, T2, T3, T6a, T7a, T10a`) và `gravel_road_atlas.png`.
  - **Diorama Cliffs & `hdr_2d` sRGB Safety (`terrain_splat.gdshader` + `FOG_SHADER_CODE`):** Bắt buộc gắn `: source_color` cho `biome_atlas`, `deposit_atlas` (CẤM gắn lên `terrain_data_tex`!) và mọi `uniform vec3/vec4` màu sắc (`COL_WATER_*`, `COL_LAVA_*`, `rock_tint`, FoW `#121519` / `#1B2026`) để tránh lỗi double-gamma làm bạc màu nền & FoW trên `hdr_2d = true`.
- **Ánh sáng & Giao diện `UI v5.1` (Phương án B-Hybrid — 60-30-10):**
  - `hdr_2d = true`, `glow_hdr_threshold = 1.32`, `glow_intensity = 0.22`, `glow_bloom = 0.03`, emissive tint `1.12`, X-Ray dim `0.15`.
  - **Hệ viền 60-30-10:** `60%` nền than ấm (`#15191E` / `#1B1E23`, độ đục `>= 0.92`) · `30%` viền đá xám mặc định (`#3A414A`) · `10%` đồng thau `#C69B53` **chỉ cho mục đang chọn / focus / khung modal**.
  - **Hybrid StyleBox:** `StyleBoxFlat` cho widget `<28px`, `HSlider`, `CheckBox`, `ScrollBar`, `ProgressBar`; `StyleBoxTexture` (`NINE_SLICE_MARGIN = 6.0`, `assets/ui/*.png` không Bayer giữa vùng kéo giãn) cho khung lớn.
  - **Layout siêu gọn & WCAG 2.1 AA (`>= 4.5:1` mọi trạng thái trên sRGB):** Top HUD 1 hàng (`~34–42px`), `BuildBar <= 100px` (`96px`, Tooltip `top_level = true`), `Minimap 144×144`, Popover tách trái Minimap `10px`, `MainMenu` bất đối xứng `38/62` (`42/58` @ `720p`) kèm sa bàn ghép sprite nhẹ (`world == null`).
  - Preview lưu tại `qa-reports/previews/`; `assets/ <= 45.0 MB`.
- **Âm thanh (Earthy Electro-Mechanical, Public-Repo Safe — 58 tracks khớp `MANIFEST.json`):**
  - `5` BGM (`60–90s`) & `10` SFX loops (`drone_mine/weld_loop`, `belt_hum_loop`, `pipe_flow_loop`, `drill_hum_loop`, `crafter_*`, `generator_*`, `reactor_core_loop`): **OGG Vorbis** (`44.1 kHz`, ~`112–128 kbps`, `loop = true` ép từ `MANIFEST.json`, `loop_boundary_delta <= 0.015`; xóa `.wav` trùng sau khi cập nhật `MANIFEST.json` & `validate_visuals.py`).
  - `43` SFX ngắn (oneshots): **WAV 16-bit mono 44.1 kHz** (peak `<= -3.0 dBFS`, `0` clip).
  - `AudioManager` bắt buộc gắn đủ: `Master` `AudioEffectLimiter` (`-1.0 dB`), `SFX` `AudioEffectCompressor` (`3:1`), `Ambience` `AudioEffectLowPassFilter` (`6500 Hz` khi Pause).
  - 100% nguồn **CC0 / tự tổng hợp**, ghi nhận tại `assets/LICENSES.md`.

## 4. Vòng lặp Mô phỏng & Lệnh Kiểm thử Chuẩn
- **Fixed Timestep (Headless):** `SIM_TPS = 60` (`dt = 1.0 / 60.0` giây/tick). Toàn bộ `src/sim/` và `src/combat/` chạy deterministic qua `world.step_tick()`, không phụ thuộc `_process()` hay FPS render.
- **Lệnh chạy bộ Test Headless (Phòng 2, 3, 6):**
  ```powershell
  & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd
  ```
  *(Hoặc ngắn gọn `godot --headless --path c:\MInd --script res://tests/run_tests.gd` sau khi mở terminal mới)*
- **Lệnh kiểm tra toàn vẹn JSON (không cần Godot, chạy ngay bằng PowerShell):**
  ```powershell
  powershell -File c:\MInd\tests\validate_data.ps1
  ```
- **Chế độ Tạm dừng Chiến thuật (`Space`):** Đóng băng `step_tick()` mô phỏng nhưng vẫn cho phép camera di chuyển, soi lớp ống `Tab`, chọn công thức và xếp hàng chờ xây dựng (HUD & input dùng `PROCESS_MODE_ALWAYS`).
