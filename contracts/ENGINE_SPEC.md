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

## 3. Quy chuẩn Đồ họa `Nordic Slate & Copper Clockwork` (`v6.0` + Hẻm Núi Đá `3B`)
- **Đơn vị ô lưới logic (BẤT BIẾN):** `1 ô logic = 32.0 world units` (`TILE_SIZE = 32.0`) — bảo toàn 100% hitbox, sim coordinate và Fog of War.
- **Chất liệu & Độ phân giải (`2×` Hi-Bit Pixel Art — `0% Bayer`, `0% Blur`):**
  - Xuất chuẩn thế giới **`64×64 px/ô` (`TEX_DENSITY_SCALE = 2.0`)**, lọc **`Nearest-Neighbor` (`default_texture_filter = 0`, `texture_mipmap_bias = 0.0`)**.
  - Pipeline **`tools/blender_forge/pixel_shaper_v6.py`** (Blender Zero-AA Multi-Pass `ID + Height + Normal` → **`nordic_palette.py`**): **4 bậc sáng thân máy (`>= 36 L`, `Sat < 18%`: `#27303A`, `#4E5B69`, `#82919E`, `#C8D4DC`)**, **`1px` viền màu sâu `#1A2129`** (cấm `#000000` tinh), **`1px` rim vát NW `#E2ECF2`**, **0% Bayer dithering** (cả sprite, shader lẫn Fog of War), **0 ALPHA_FRINGE**, và **6 phom kiến trúc đồng hồ cơ khí độc bản** (`C1` bát giác 4 cổng nhô, `K` 4 chân hở, `M` cánh chữ L / `K6/M8` bồn trụ đai đồng, `D` thắt eo chữ H, `T` lũy đá mô-đun, `W` pháo 2 nòng đồng).
  - **Bảng màu Nordic Slate & Copper + Patina:** Đá phiến Bắc Âu (`#27303A → #C8D4DC`), Đồng Đỏ Chải (`#C87654 / #E8A080`), Xanh Patina Đồng Cổ (`#4E8E87 / #83C2BA`), Hổ Phách Lò (`#EB9C49 / #FAD987`), Xanh Biển Bắc (`#4A8CAD / #86C3DE`), Tím Khoáng Bắc Cực (`#7E87BA / #B0B8E3`), cùng 6 Biomes phẳng êm sáng thoáng (`#60766D/#7A9188`, `#6D7882/#828E99`, `#B9B8AC/#CDCBC0`, `#4B6769/#5E7D7F`, `#524B4D/#665E60`, `#A4B4BE/#BAC9D2`).
  - Công trình (`_idle`, `_active` chỉ khi máy có trạng thái cơ khí/lửa thật, `_top`/`_turret`, `_emissive <= 5.0%`): `1×1 = 64` · `2×2 = 128` · `3×3 = 192` · `4×4 = 256` · `5×5 = 320` (`C1`). Đơn vị/nòng pháo `2×` world (`PlayerDrone 44×44`, `W1_turret 40×40`). **Tất cả `19/19` mỏ:** `64×64`; `18` props (`3`/Biome); Icon UI: `64×64`; vật phẩm băng chuyền: `28×28`.
  - `_get_logical_draw_size()` độc lập mật độ (`base_world_size`).
- **Hệ thống Giao lộ, Địa hình Hẻm Núi `3B` & `terrain_data_tex.a` (`src/render/topology_resolver.gd`, `terrain_splat.gdshader`):**
  - **Kênh `terrain_data_tex.a` (`0..255`):** `bit 0` = `gravel_road`, **`bit 1` = `is_rock_wall`**, **`bits 2..3` = `wall_darkness` (`0..3`)**.
  - **Hẻm núi đá thật (`3B`, Low Canyon Ridges):** Rìa (`d=1`) `#5D6E7C/#99A9B5/#C8D4DC` + NW bevel `#E2ECF2` → bậc (`d=2`) `#2C3A47` → lõi (`d=3`) `#1E2A34` (sọc vỉa `#263440`, tách rõ FoW `#0C1015`) + bóng đổ mềm `#151D24` SE. Đã **xóa 100% `bayer2()`** và **vách giả `biome_elevation()`**; bỏ `_terrain_props` trên `is_rock_wall`.
  - **Băng chuyền (`V1/V3/V12`):** 6 dáng (`_idle` thẳng + `_{bend_l,bend_r,t_l,t_r,cross}`) + dải **8 khung con lăn (`512×64 px`)** + `_tread.png` + `_dock.png`.
  - **Ống ngầm Lớp 0 (`V8a/V8b/V13`):** Chế độ `DEFAULT` vẽ mờ **`~34%`** kèm **cửa sổ kính tròn viền đồng `100%`** lộ màu chất lỏng; sáng **`100%`** khi bấm `Tab` (X-Ray); **`V9`** van 1 chiều; cầu `V6` bị chặn khi gặp `is_rock_wall`.
  - **Cáp điện Lớp 2 (`D2a/D2b/D4`):** Chế độ `DEFAULT` chỉ vẽ cáp đồng chùng (catenary curve, `alpha ~0.36`, `<= 6%` diện tích) nối **Trụ ↔ Trụ**; hiện nhánh vào máy ở `POWER_GRID` hoặc khi chọn trụ điện.
  - **Tường & Đường sỏi:** Atlas `4×4` (`256×256`) cho đủ `7` tường `WALL_ATLAS_BUILDINGS` (`T1a, T1b, T2, T3, T6a, T7a, T10a`) và `gravel_road_atlas.png`.
  - **`hdr_2d` sRGB Safety:** Gắn `: source_color` cho `biome_atlas`, `deposit_atlas` (CẤM gắn lên `terrain_data_tex`!) và mọi `uniform vec3/vec4` màu sắc; **`PointLight2D.range_layer_max = 0`** chặn lọt sáng lên UI Layer 10; `FOG_SHADER_CODE` `col_unexplored = #0C1015` (0% Bayer).
- **5 KPI Đồ họa (`§3.E`) & 3 Test Chống Clone (`validate_visuals.py --check-kpi-v6`):**
  - `GroundEdge <= 22.0` · `Mach/Ground Edge Ratio >= 2.5×` · `L_mean = 115–138` (`Bright>=175 >= 8%`) · `Neutral(Sat<20%) >= 35%` & `HighSat(Sat>50%) <= 5%` · `Power Wire Coverage <= 6%`, cùng 7-block Silhouette Check, Zero Serpulo Palette Overlap, và Blur `8px` (`L_blur8_mach - L_blur8_ground >= 20.0`).
- **Ánh sáng & Giao diện `UI v6.0` (Nordic Slate & Copper — WCAG 2.1 AA/AAA):**
  - `hdr_2d = true`, `glow_hdr_threshold = 1.32`, `glow_intensity = 0.22`, `glow_bloom = 0.03`, emissive tint `1.12`, X-Ray dim `0.15`.
  - **Tách riêng viền vs chữ:** `COL_FOCUS = #C87654` (chỉ viền/selected/active) vs `COL_FOCUS_LIGHT = #E8A88A` (`7.11:1` AAA), `COL_TEXT_PRIMARY = #E8EEF2` (`12.26:1`), `COL_TEXT_MUTED = #8EA0AD` (`5.32:1`), `COL_FLUID_TEXT = #7FB8D6` (`6.65:1`).
  - **7 texture 9-slice `assets/ui/*.png` (`64×64`, `NINE_SLICE_MARGIN = 6.0`)** + **`5` icon HUD `20×20` (`assets/ui/icon_hud_{tech,xray,map,pause,menu}.png`)**, giữ nguyên hình học & tọa độ `_card`, `_right_grid == 5`, `_btn_sys_menu` (`x≈1251` @ `720p`), `BuildBar` (`96px`), `Minimap` (`is_rock_wall` `#3A4B5C`), `MainMenu` full-bleed pixel diorama (`world == null`).
  - Preview lưu tại `qa-reports/previews/`; `assets/ <= 45.0 MB`; `SAVE_VERSION = 2`.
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

---

## 5. Phụ lục Mở rộng `v7.0` — Hành Tinh Trái Đất `192×128` (`feat/v7-earth-planet`)
- **Bản đồ & Địa lý:** Mặc định `192×128` (tương thích `128×128` trong test cũ), sinh bằng **3D-Sphere Climate Projection** (vĩ độ Bắc→Nam, độ cao, độ ẩm, sông, `coastal_shallows`, `deep_ocean`, `C1 Core` ở `y≈35%` Đới Ôn hòa Bắc, `3–5` Ổ địch đất liền + `1–2` Ổ địch ven đảo phá hủy được).
- **Quy mô Dữ liệu (`schema_version: 2.0.0`):** `12` Biomes (`biome_atlas_cells = (4, 12)`), `27` mỏ gốc (`deposit_atlas_cells = (6, 5)`), `70` tài nguyên, `90` biến thể công trình (`+K10, V15, M17–M21, R7, W10`), `58` công thức, `34` Tech Nodes, `10` tháp, `11` địch (gồm `raider_boat`, `dreadnought_ship`, `enemy_portal`), `10` đơn vị (gồm `ship_patrol`, `ship_destroyer`, nâng cấp `R4` chở rắn+lỏng 2 chiều), `20` Waves.
- **Lưu trữ & Chiến thắng:** `SimSaveLoad.SAVE_VERSION = 3` (tương thích ngược `v1/v2`); thắng khi **sống hết 20 sóng HOẶC phá sạch 100% Ổ địch (`enemy_portal`)**.
- **Ảnh hưởng môi trường mức Vừa:** `ground_movement_modifier` cho bộ binh (bù bởi đường sỏi), `k6_yield_mult` & `k5_yield_mult` theo độ ẩm/nhiệt độ, `richness_multiplier` cho máy khoan; `V5` hỗ trợ chia nhánh ống lỏng Lớp 0; `D6` & `M19` nhận `lava` từ `K7 → V13`.
