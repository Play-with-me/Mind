# DESIGN.md — Quy Chuẩn Mỹ Thuật, UI/UX & Độ Dễ Đọc 3 Lớp (`v6.0`)

> **Phiên bản chính thức hiện hành:** **v6.0 (`NORDIC SLATE & COPPER CLOCKWORK` · `64×64 px/ô` · `0% Bayer` · `Hẻm Núi Đá 3B`)** · **Sở hữu:** Phòng 5 (Art & Audio)  
> **Engine chuẩn:** **Godot 4.8 Stable** (`Typed GDScript`, `Nearest-Neighbor`, `default_texture_filter = 0`, **`64×64 px/ô`**, `TEX_DENSITY_SCALE = 2.0`, `texture_mipmap_bias = 0.0`, `SIM_TPS = 60`)  
> **Định hướng thẩm mỹ:** *Nordic Slate & Copper Clockwork* — đá phiến Bắc Âu xanh-xám mát (`4` bậc sáng tách rõ `>= 36 L`), đồng đỏ chải (`#C87654`), xanh gỉ đồng patina (`#4E8E87`), nền địa hình phẳng êm sáng thoáng (`GroundEdge <= 18`), vách núi đá thật (`is_rock_wall` + `wall_darkness 0..3`), `6` phom kiến trúc cơ khí đồng hồ độc bản, **0% Bayer dithering, 0% blur, 0 ALPHA_FRINGE, 0% trùng Serpulo**.  
> **Nguồn sự thật:** `GDD.md v1.1` · `contracts/ENGINE_SPEC.md v6.0` · `contracts/SIM_API.md` · `tasks/plan-v6-nordic-canyon.md`.  
> **Đối tượng sử dụng:** Phòng 4 (`src/render/`, `src/ui/`), Phòng 5 (`assets/`, `tools/blender_forge/`), Phòng 6 (`tests/validate_visuals.py`).

---

## 0. CHUẨN `v6.0` — Nordic Slate & Copper Clockwork (`NC-04` → `NC-09`)

### 0.1. Tham số Kỹ thuật Bất biến (`0% Bayer · 0% Blur · 0 ALPHA_FRINGE`)
| Tham số | Giá trị khóa `v6.0` | Ghi chú |
|---|---|---|
| **Mật độ & Lọc ảnh** | **`64×64 px/ô`** (`TEX_DENSITY_SCALE = 2.0`) · **`Nearest-Neighbor`** | Bảo toàn `TILE_SIZE = 32.0` world units; `default_texture_filter = 0`; cấm `LINEAR` blur |
| **Pipeline Blender → Pixel** | Cycles OptiX **Zero-AA Multi-Pass (`ID + Height + Normal`)** | Ánh sáng NW `315°` sắc nét, lượng tử hóa trực tiếp vào 4 bậc sáng + màu chức năng (**`0% Bayer`**) |
| **Dithering** | **`0% Bayer dithering`** (cấm tuyệt đối trên địa hình, máy, icon, shader, UI) | Thay thế bằng cụm pixel phẳng sắc nét & chuyển bậc rõ ràng |
| **Viền & Vát sáng Pixel** | **`1px` outline `#1A2129`** (CẤM `#000000`) + **`1px` NW rim bevel `#E2ECF2`** | **BẬT:** công trình rời, tháp pháo, unit, props, icon · **TẮT:** `V1`, `V1_tread_*`, `V8b`, tường atlas `4×4`, `gravel_road_atlas`, `biome_*`, `water_*`, `lava_*` |
| **4 Bậc Sáng Thân Máy (`>= 36 L`)** | **`#27303A`** → **`#4E5B69`** → **`#82919E`** → **`#C8D4DC`** | Độ bão hòa thân máy `< 18%`, cách nhau tối thiểu `36 L`, nổi bật trên mọi Biome |
| **Alpha & Phát sáng** | **Binary alpha (`a < 128 → 0`, `>= 128 → 255`)** · Emissive **`<= 5.0%`** | Bảo đảm **`0 ALPHA_FRINGE`** & `assets/ <= 45.0 MB` |
| **Canyon Rock Wall vs FoW** | Núi `is_rock_wall`: `#5D6E7C/#99A9B5/#C8D4DC` (`d=1`) → `#2C3A47` (`d=2`) → **`#1E2A34`** (`d=3`, sọc `#263440`) | Tách biệt rõ với **FoW `UNEXPLORED` `#0C1015`**; bóng đổ SE `#151D24` |
| **HDR Bloom An Toàn** | `hdr_2d = true`, **`glow_hdr_threshold = 1.32`**, **`glow_intensity = 0.22`**, **`glow_bloom = 0.03`** | Emissive tint `1.12`; giữ toàn bộ UI LDR (`<= 1.0`) sắc nét |
| **Kích thước Sprite** | `1×1=64` · `2×2=128` · `3×3=192` · `4×4=256` · `5×5=320` (`C1`) | `W1_turret = 40×40` · `player_drone = 44×44` · UI icon = `64×64` · Belt icon = `32×32` (`16.0` world px = `2:1`) · HUD icon = `20×20` |
| **Pipeline & Kiểm định** | `tools/blender_forge/{nordic_palette,pixel_shaper_v6,terrain_v6,gen_nordic_ui}.py` | `python tests/validate_visuals.py --scope v6_gate_b --check-kpi-v6` |

### 0.2. Bảng Màu Nordic Slate & Copper (`tools/blender_forge/nordic_palette.py`)
| Dải màu (Ramp) | Hex chuẩn (Tối → Sáng) | Vai trò chính & Quy tắc Anti-Clone |
|---|---|---|
| **Nordic Slate (4 bậc + viền)** | `#1A2129` `#27303A` `#4E5B69` `#82919E` `#C8D4DC` `#E2ECF2` | Thân máy 4 bậc sáng `>= 36 L` (`Sat < 18%`), outline `#1A2129`, bevel NW `#E2ECF2` |
| **Brushed Copper (Đồng Đỏ)** | `#8A4C34` `#C87654` `#E8A080` | Core `C1`, mạng điện, cáp nối Trụ↔Trụ, nòng pháo `W*`, L-notch UI |
| **Aged Patina (Xanh Gỉ Đồng)** | `#2D5954` `#4E8E87` `#83C2BA` | Điểm nhấn độc bản của MInd cho máy bậc cao, mái vòm, ống/van & trạng thái `OK` |
| **Furnace Amber (Hổ Phách Lò)** | `#B86A24` `#EB9C49` `#FAD987` | Lửa lò `M*`, nhiệt điện, quặng đồng/hổ phách, dung nham nóng *(CẤM `#FFD37F`)* |
| **North Sea Blue (Xanh Biển Bắc)** | `#2B5B75` `#4A8CAD` `#86C3DE` | Nước, ống Lớp 0, cửa sổ kính `V8b`, chất làm mát *(CẤM `#00FFFF`)* |
| **Arctic Mineral (Tím Bắc Cực)** | `#4E5580` `#7E87BA` `#B0B8E3` | Khí đốt tự nhiên, hóa chất, tinh lọc *(CẤM `#BF92F9`)* |
| **Canyon Rock & FoW** | `#0C1015` `#151D24` `#1E2A34` `#263440` `#2C3A47` `#5D6E7C` `#99A9B5` | FoW `#0C1015`; bóng đổ SE `#151D24`; lõi núi `#1E2A34` + `#263440` → `#2C3A47` → rìa `#5D6E7C/#99A9B5/#C8D4DC` |
| **UI Slate & WCAG Text** | `#121820` `#171E26` `#222B34` `#2D3844` `#384757` `#4C5E70` `#E8EEF2` `#B8C5CE` `#8EA0AD` | Khung UI Nordic & chữ đạt WCAG 2.1 AA/AAA (`5.32:1` → `12.26:1`) |

### 0.3. Bảng 9-Slice UI Nordic Slate & Copper (`assets/ui/*.png` — `64×64 RGBA8`, `NINE_SLICE_MARGIN = 6.0`)
- **Quy tắc hình học bất biến:** Lõi co giãn `[6..57]×[6..57]` phẳng tuyệt đối (`0% Bayer`), đường vát và L-notch nằm gọn trong `0..5px` và `58..63px` (`NINE_SLICE_MARGIN = 6.0`). Tách riêng **viền Đồng Đỏ `#C87654`** cho border/selected và **chữ `#E8A88A` (`7.11:1` AAA)** cho text. Kèm **5 icon HUD `20×20`**: `icon_hud_tech.png`, `icon_hud_xray.png`, `icon_hud_map.png`, `icon_hud_pause.png`, `icon_hud_menu.png`.

| Tên tệp (`assets/ui/`) | Vai trò | Lõi `[6..57]` | Viền & Điểm nhấn góc (`<= 5px`) | Đồng Đỏ `#C87654` |
|---|---|---|---|---|
| `panel_cyber.png` | Panel nền chính (`HUD`, `BuildBar`, `Minimap`, `MainMenu`) | `#171E26` | Viền ngoài `#0C1015`, viền đá `#384757` / `#222B34`, lót trong `#121820` | **0%** |
| `panel_cyber_elevated.png` | Modal nổi, `Tooltip`, `Popover` | `#222B34` | Viền đá `#4C5E70` / `#384757`, **L-notch góc `<= 5px`** `#C87654` / `#E8A88A` | Chỉ L-notch góc |
| `card_cyber.png` | Ô slot chìm (`BuildBar`, kho, hộp con) | `#121820` | Viền đá mảnh `#222B34` / `#384757` / `#171E26` | **0%** |
| `card_cyber_selected.png` | Thẻ công trình đang chọn | `#222B34` | Viền đồng đỏ `#8A4C34` / `#C87654` / `#E8A88A` + góc `#FAD987` | Sáng (chỉ thẻ chọn) |
| `btn_cyber_normal.png` | Nút bấm mặc định | `#222B34` | Viền đá `#0C1015` / `#4C5E70` / `#384757` / `#171E26` | **0%** |
| `btn_cyber_hover.png` | Nút khi rê chuột | `#2D3844` | Viền sáng `#5D6E7C` / `#4C5E70` + góc `<= 5px` `#C87654` | Chỉ góc `<= 5px` |
| `btn_cyber_active.png` | Nút đang bật / nhấn | `#3D2920` *(>8:1 AAA với `#E8EEF2`)* | Viền đồng đỏ `#E8A080` / `#C87654`, lót trong `#271C17`, góc `#FAD987` | Toàn viền + lõi đồng tối |

### 0.4. 5 KPI Định lượng & 3 Test Chống Clone (`v6.0`)
- **KPI 1 (Độ êm mặt đất):** `GroundEdge <= 22.0` (mục tiêu `< 18.0` trên `v6_terrain_only.png`).
- **KPI 2 (Tách nền Tiền/Hậu cảnh):** `MachEdge / GroundEdge >= 2.5×`.
- **KPI 3 (Cân bằng Trung tính Sáng):** `L_mean = 115–138` và `Bright >= 175 >= 8%` trên vùng chơi sáng tự nhiên (KHÔNG dùng glow giả `1.35×`).
- **KPI 4 (Kiểm soát Bão hòa):** `Neutral (Sat < 20%) >= 35%` và `HighSat (Sat > 50%) <= 5%`.
- **KPI 5 (Cáp điện thoáng):** `Power Wire Coverage <= 6%` (`DEFAULT` chỉ vẽ Trụ↔Trụ dạng dây chùng catenary).
- **3 Test Chống Clone:** (1) Alpha silhouette fill ratio `0.42..0.92` (`6` phom độc bản); (2) `0` màu trong phạm vi Euclidean RGB `< 18` của `#FFD37F`, `#BF92F9`, `#00FFFF` và `0% Bayer`; (3) Blur `8px`: `L_blur8_mach - L_blur8_ground >= 20.0`.

> **Ghi chú lưu trữ phiên bản cũ:** Các chuẩn `v3.0`, `v4.0`, `v5.1 Earthy` đã được đóng lưu trữ và thay thế hoàn toàn bởi `v6.0 Nordic Slate & Copper Clockwork`. Mọi mã nguồn, asset và QA đều tuân thủ `v6.0`.

---

## 1. Khung Kỹ thuật & Kích thước Pixel Art (`64×64 px/ô`)

### 1.1. Thiết lập Engine (`project.godot`)
- `rendering/textures/canvas_textures/default_texture_filter = 0` (**Nearest-Neighbor**, không blur).
- `rendering/viewport/hdr_2d = true` kết hợp `glow_hdr_threshold = 1.32`, `glow_intensity = 0.22`, `glow_bloom = 0.03`.
- `window/size/viewport_width = 1920`, `window/size/viewport_height = 1080`, `window/stretch/mode = "canvas_items"`, `window/stretch/aspect = "expand"`.
- Ô lưới logic bất biến: `TILE_SIZE = 32.0` world units; mật độ hiển thị `TEX_DENSITY_SCALE = 2.0` (`64×64 px/ô`); tốc độ mô phỏng cố định `SIM_TPS = 60`.

### 1.2. Bảng Kích thước Canvas Pixel Art Chuẩn (`v5.1`, PNG RGBA8)

| Nhóm thực thể | Kích thước canvas (`px`) | Quy tắc neo (Pivot) & Ghi chú |
|---|---|---|
| **Tile địa hình (6 Biomes) & Mỏ (`19/19`)** | **`64×64 px`** | Lặp liền mạch (seamless) cho 12 mỏ nền; 7 mỏ hữu cơ/lỏng tách nền trong suốt |
| **Vật phẩm trên băng chuyền (`_belt.png`)** | **`32×32 px`** | Tâm giữa (`16, 16`), lõi `24×24`, viền `#1A2129` `1px`, vẽ ở `16.0` world px (`2:1` integer) |
| **Công trình `1×1`** (`V1, V3–V9, V11–V13, D2a, D4, T1a/b, T2–T4a/b, T6a, T7a, T8, T10a, W1, W2`) | **`64×64 px`** | Tâm giữa (`32, 32`); tường `T*` phủ ~`96%` ô để ghép liền mạch |
| **Công trình `2×2`** (`K1–K7, V2, V10, M1–M3, M5–M7, M9–M12, D1, D2b, D3, D5, T5, T6b, T7b, T9, T10b, W3–W8, R1, R2, R5`) | **`128×128 px`** | Tâm giữa (`64, 64`); tối đa 4 cổng `≤50%` cạnh |
| **Công trình `3×3`** (`K8, K9, V14, M4, M8, M13–M16, D6, D7, T11, W9, R3, R4`) | **`192×192 px`** | Tâm giữa (`96, 96`); `5–6` cổng hoặc `2–3` đầu ra |
| **Công trình `4×4`** (`D8, R6`) | **`256×256 px`** | Tâm giữa (`128, 128`); `6–8` cổng |
| **Công trình `5×5`** (`C1 Core`) | **`320×320 px`** | Tâm giữa (`160, 160`); `10–20` cổng (ghép `V14` mở rộng kho) |
| **Nòng pháo xoay (`W1–W9`)** | `40×40` (`W1`) · `72×72` (`W3–W8`) · `112×112` (`W9`) | Tách lớp `_turret.png` riêng trên đế bát giác, pivot tại trục xoay tâm |
| **Drone người chơi (`PlayerDrone`)** | **`44×44 px`** | Bay Lớp 2; dáng thoi bo tròn + 2 càng tia đào/xây + pháo xung nhẹ (`CAN_ATTACK = true`) |
| **Drone nhỏ (`R1` Đào/Xây · `R4` Bay/Chở)** | **`36×36 px`** (Chở hàng: **`48×48 px`**) | Bay Lớp 2; cánh quạt/động cơ đẩy góc rõ ràng |
| **Robot bộ binh (`R3` Súng/Giáp Bậc 1)** | **`40×40 px`** | Đi Lớp 1; chân/xích + súng/khiên mặt trước |
| **Xe tăng / Tàu bay nâng cấp (`R6` Bậc 2–3)** | **`80×80 px`** | Bậc 2–3 to gấp đôi Bậc 1 để nhận diện sức mạnh tức thì |
| **Địch thường & Boss (M1 → M3)** | **`32×32 → 64×64`** (Boss: **`128×128 → 192×192`**) | Tông chitin tối + cảnh báo đỏ/hổ phách nổi rõ trên mọi Biome |
| **Icon UI (`assets/icons/{buildings,resources}/*.png`)** | **`64×64 px`** | Nền trong suốt, sắc nét ở scale `1×`/`2×`, `0 ALPHA_FRINGE` |

### 1.3. Hệ trục Kỹ thuật Bất biến
- **Góc nhìn:** Top-Down trực giao (`90°`), độ dày giả nhẹ hướng Tây-Bắc → Đông-Nam (`+1px X, +2px Y`).
- **Hướng sáng:** Key light cố định từ **trên-trái (`315°`, `#FFF0D4`)**, không xoay hướng sáng khi xoay công trình (`R`).
- **Độ dày viền (`1px #1B1E23`, cấm `#000000`):** Địa hình & băng chuyền/ống nối: `0px` ngoài biên ô; Công trình rời, vật phẩm, drone, địch: `1px`.
- **Hệ tọa độ (`SIM_API.md`):** Ô `Vector2i(x, y)` ↔ Thế giới `Vector2(x * 32.0, y * 32.0)` · Hướng: `0=EAST`, `1=SOUTH`, `2=WEST`, `3=NORTH`.

---

## 2. Hệ thống UI, Token Màu Nordic Slate & Copper `v6.0` & Hybrid StyleBox

### 2.1. Bảng Token Màu `v6.0` (sRGB chuẩn WCAG 2.1 AA/AAA)

| Token (`ui_theme.gd`) | Hex / RGBA | Vai trò hiển thị | Tương phản trên `S1 (#171E26)` / `S2 (#222B34)` |
|---|---|---|---:|
| `COL_BG_BACKDROP` | `#0C1015` | Nền phủ sâu nhất khi mở Modal / Pause / FoW | — |
| `COL_BG_SLOT` (`S0`) | `#121820` | Lõi thẻ `BuildBar`, ô nhập liệu, hộp con không viền sáng | `15.4:1` (với `#E8EEF2`) |
| `COL_BG_PANEL` (`S1`) | `Color("#171E26", 0.95)` | Nền chính HUD, BuildBar, Inspector, Minimap, Menu | `14.1:1` (với `#E8EEF2`) |
| `COL_BG_ELEVATED` (`S2`) | `#222B34` | Card nổi, nút mặc định, Tooltip, Popover | `12.26:1` (với `#E8EEF2`) |
| `COL_BG_HOVER` (`S3`) | `#2D3844` | Hover nút & hàng danh sách | `9.8:1` (với `#E8EEF2`) |
| `COL_BORDER` | `#384757` | **Viền đá phiến mặc định (`1px`)** | — |
| `COL_BORDER_TECH` | `#4C5E70` | Đường kẻ chia vùng `1px` | — |
| `COL_FOCUS` | `#C87654` | **Đồng Đỏ chải** (CHỈ dùng cho border/selected/active — KHÔNG dùng cho chữ nhỏ) | `4.7:1` (border/large) |
| `COL_FOCUS_LIGHT` | `#E8A88A` | Chữ Đồng sáng (`tooltip_meta`, tiêu đề `MInd`) | **`7.11:1` trên `S2`** (AAA) |
| `COL_TEXT_PRIMARY` | `#E8EEF2` | Băng sương sáng — chữ chính | **`12.26:1` trên `S2`** (AAA) |
| `COL_TEXT_SECONDARY` | `#B8C5CE` | Đá phiến sáng — chữ phụ | **`8.14:1` trên `S2`** (AAA) |
| `COL_TEXT_MUTED` | `#8EA0AD` | Đá xám dịu — phím tắt, meta, hàng `= 0`, disabled | **`5.32:1` trên `S2`** (AA) |
| `COL_OK` / `COL_OK_TEXT` | `#4E8E87` / `#7CB898` | Xanh Patina (`COL_OK`) & chữ đạt chuẩn (`COL_OK_TEXT`) | **`6.26:1` trên `S2`** (AA+) |
| `COL_WARN` | `#E0A458` | Cảnh báo `SỤT ÁP`, `Hướng`, node đã hé lộ | **`6.7:1` trên `S2`** (AA+) |
| `COL_ERR` / `COL_ERR_TEXT` | `#C85E54` / `#EE9287` | Viền/icon lỗi (`COL_ERR`) & chữ lỗi (`COL_ERR_TEXT`) | **`5.8:1` trên `S2`** (AA) |
| `COL_FLUID` / `COL_FLUID_TEXT` | `#4A8CAD` / `#7FB8D6` | Thanh/viền Ống & Pause (`COL_FLUID`); chữ `Quân` & `TẠM DỪNG` (`#7FB8D6`) | **`6.65:1` trên `S2`** (AA+) |
| `COL_POWER` | `#E8B878` | Điện năng, đồng hồ `kW` | **`8.2:1` trên `S2`** (AAA) |

### 2.2. Quy tắc Dùng Viền Đồng Đỏ & Hybrid `StyleBoxFlat` vs `StyleBoxTexture`

| Đối tượng UI | Cơ chế StyleBox (`v6.0` Hybrid) | Quy tắc viền `#C87654` |
|---|---|---|
| **Khung lớn `>= 28px`** (`MainMenu`, `HUD` clusters, `BuildBar`, `Minimap`, `Inspector`, `Modals`, `Tooltip`) | `StyleBoxTexture` (`assets/ui/*.png`, **`NINE_SLICE_MARGIN = 6.0`**, lõi phẳng `[6..57]`) | **KHÔNG** vẽ `#C87654` trên `HUD`, `BuildBar`, `Minimap` thu gọn (chỉ viền đá `#384757 1px`). Chỉ vẽ L-notch `<= 5px` trên Modal nổi (`panel_cyber_elevated.png`). |
| **Widget `< 28px` & Control đặc biệt** (`BuildBar` tabs `22px`, `HUD` nút `26px`, nút `22×22`, `HSlider`, `CheckBox`, `ScrollBar`, `ProgressBar`) | **BẮT BUỘC `StyleBoxFlat` pixel-crisp** (`anti_aliasing = false`, viền `1–2px`) | Chỉ dùng `#C87654` cho Primary CTA, gạch chân `2px` tab đang chọn, hoặc Hover/Selected. |
| **Thẻ công trình `BuildBar` (`64×60`)** | `card_cyber.png` (nền `S0 #121820` phẳng, 0 đồng đỏ); `card_cyber_selected.png` cho ô chọn | **DUY NHẤT** thẻ đang chọn để đặt (`selected_building_id`) lên viền `#C87654` `2px`; thẻ thiếu tài nguyên dùng badge `!` + chữ `#EE9287`. |
| **5 Nút góc phải HUD (`_right_grid == 5`, `_btn_sys_menu x≈1251`)** | 5 icon pixel **`20×20`** (`icon_hud_tech`, `icon_hud_xray`, `icon_hud_map`, `icon_hud_pause`, `icon_hud_menu`) | **KHÔNG** ghi đè `.text` làm giãn chiều rộng cụm nút; dùng tint icon + `tooltip_text`. |

### 2.3. Typography, Anti-Overflow & Tương tác
- **Font đóng gói (`assets/fonts/`, SIL OFL 1.1):** `BeVietnamPro-{Regular,SemiBold,Bold}.ttf` (nhãn tiếng Việt) và `JetBrainsMono-Medium.ttf` kèm `tabular-nums` cho số liệu (`kW`, `/s`, đếm ngược). Kèm `assets/fonts/OFL_LICENSE.txt`.
- **Thang chữ chuẩn:** Tiêu đề lớn `20px (700)` · Tiêu đề Panel `14px (600)` · Nội dung & Tooltip `13px (400)` · Nhãn nhỏ/Phím tắt **`>= 11px (600)`** (**cấm mọi `font_size < 11`**).
- **Ngôn ngữ & Ký hiệu:** 100% tiếng Việt sạch, **cấm emoji hệ điều hành (`⚡`, `⚔`, `⚙`) trên HUD/Inspector** (dùng icon vector/pixel hoặc nhãn chữ ngắn) và **cấm chữ debug kiểu `// SURVEY ACTIVE`, `COMMAND_CORE :: READY` trên `MainMenu`**.
- **Anti-Overflow & Chuyển động:** `min-h-0` / `min-w-0`, Tooltip `BuildBar` đặt `top_level = true`, `HUD_SystemPopover` không đè `Minimap`, `TechTreePanel` có backdrop mờ tối và gọn ở `1280×720`; motion `120–200ms` (tắt khi `prefers-reduced-motion`).
- **Tactical Pause (`Space`):** Viền màn hình `2px` màu `COL_FLUID` (`#4B93B5`, alpha `60%`) + huy hiệu **`TẠM DỪNG CHIẾN THUẬT`** chữ `#8ED0EE` (`> 8:1` AAA).

---

## 3. Bảng màu Địa hình 6 Vùng sinh thái (Biomes) & Vách Núi Đá (`3B`)

Nguyên tắc: Địa hình dùng tông phẳng êm sáng thoáng (`GroundEdge <= 18`, `0% Bayer`, `0%` khe ô đen, `L_mean 115–138`) để công trình `4` bậc sáng Bắc Âu và vật phẩm nhỏ luôn nổi bật tức thì (`MachEdge / GroundEdge >= 2.5×`).

| STT | Mã `id` (`data/biomes.json`) | Vùng sinh thái (GDD §2.2) | Milestone | Nền chính (Tile A/B) | Phụ / Bờ / Khe | Điểm nhấn Tài nguyên / Môi trường | Lưu ý Độ dễ đọc |
|---:|---|---|---|---|---|---|---|
| 1 | `plains_forest` | **Đồng bằng & Rừng** | M1 | `#60766D` ↔ `#7A9188` | Rừng thông `#4B6359` · Sông `#2B5B75` | Rêu thông sáng Bắc Âu thoáng | Làm nổi thân máy đá phiến + đồng đỏ |
| 2 | `rocky_hills` | **Đồi đá & Mỏ sâu** | M1 | `#6D7882` ↔ `#828E99` | Sườn đá `#5D6E7C` · Khe `#4E5B69` | Vân đá phiến nhẹ | Tách khỏi công trình nhờ outline `#1A2129` + bevel NW |
| 3 | `desert_salt_flats` | **Sa mạc & Hồ muối** | M2 | `#B9B8AC` ↔ `#CDCBC0` | Hồ muối khô `#D8D6CC` | Gợn cát nhạt · Vũng dầu `#27303A` | Cát muối sáng dịu — không chói trắng |
| 4 | `swamp_wetlands` | **Đầm lầy & Bờ ẩm** | M2 | `#4B6769` ↔ `#5E7D7F` | Nước đầm `#2B5B75` · Bùn `#424E4F` | Cụm rêu xanh-lam dịu | Nổi ống nước & đồng đỏ `#C87654` |
| 5 | `volcanic_belt` | **Vành đai Núi lửa** | M2 | `#524B4D` ↔ `#665E60` | Vỏ bazan `#3C3638` · Viền dung nham `#1E2A34` | Dung nham `2πk/64` `#C85E54` → `#FAD987` | Bazan ấm tách khỏi cảnh báo & vách núi |
| 6 | `polar_tundra` | **Vùng Cực lạnh** | M2 | `#A4B4BE` ↔ `#BAC9D2` | Khe băng `#4A8CAD` | Tuyết đá xanh mát (cấm `#FFFFFF`) | Giữ tương phản cho Băng, Thiếc và Cáp đồng |

- **Vách Núi Đá Hẻm Núi (`is_rock_wall`, `wall_darkness 0..3`):** Rìa (`d=1`) đá phiến chạm vát sáng `#5D6E7C / #99A9B5 / #C8D4DC` + rim NW `1px` `#E2ECF2` → bậc sâu (`d=2`) `#2C3A47` → lõi sâu (`d=3`) **`#1E2A34`** kèm sọc vỉa `#263440`, bóng đổ SE `#151D24` xuống nền đất; tách biệt hoàn toàn với **FoW `UNEXPLORED` `#0C1015`**.
- **Đường rải Sỏi (`gravel_road_atlas.png` + `gravel_road.png`, `+25%` tốc độ Robot):** Atlas `4×4` (`256×256 px`) sỏi đá phiến Bắc Âu (`#5D6E7C` / `#82919E` / `#4E5B69`), viền đá gọn, `0% Bayer`, không nhầm với băng chuyền `V1`.

---

## 4. Quy chuẩn 21 Tài nguyên Cơ bản & 54 Tài nguyên (Màu + Silhouette)

**Luật bất biến cho người mù màu & kích thước nhỏ (`32×32 px` belt / `64×64 px` UI):** Mọi tài nguyên đều có **viền tối `1px` (`#1A2129`)** khi nằm trên băng chuyền, và **không 2 tài nguyên nào trùng cặp `(Tông màu + Hình dáng Silhouette)`**.

### 4.1. Danh mục Đầy đủ 21 Tài nguyên Cơ bản (Khớp 100% GDD §2.1)

| STT | Mã `id` (`data/resources.json`) | Nhóm | Tài nguyên cơ bản | Lớp | Màu chính | Màu nhấn | Hình dáng Silhouette | Hoa văn trong Ống (Chỉ Lớp 0) |
|---:|---|---|---|---|---|---|---|---|
| 1 | `stone` | Khoáng | **Đá (Stone)** | L1 | `#9BA2A8` | `#5E666E` | Tảng ngũ giác thô gồ ghề (1 khối lớn) | — |
| 2 | `clay` | Khoáng | **Đất sét (Clay)** | L1 | `#AD6B4B` | `#8A4E38` | Ụ đất bo tròn mềm, có 2 gờ ngang | — |
| 3 | `sand` | Khoáng | **Cát (Sand)** | L1 | `#DEB86E` | `#B09F83` | Đống hạt tam giác đáy cong + 3 chấm đỉnh | — |
| 4 | `limestone` | Khoáng | **Đá vôi (Limestone)** | L1 | `#CFC2A8` | `#8F7E64` | 2 phiến đá dẹt xếp lớp nằm ngang | — |
| 5 | `coal` | Khoáng | **Than đá (Coal)** | L1 | `#262A30` | `#5E666E` | Khối thoi sắc cạnh, có vết vát phản sáng rõ trên nền tối | — |
| 6 | `iron_ore` | Khoáng | **Quặng Sắt (Iron Ore)** | L1 | `#AD6B4B` | `#7B838A` | Cụm 2 mảnh quặng hình chữ V sắc, vân gỉ sắt | — |
| 7 | `copper_ore` | Khoáng | **Quặng Đồng (Copper Ore)** | L1 | `#C88A65` | `#6B9E68` | Tinh thể phân nhánh chữ Y + đốm đồng xanh | — |
| 8 | `tin_ore` | Khoáng | **Quặng Thiếc (Tin Ore)** | L1 | `#BABDBB` | `#91B3BE` | **Cụm 3 viên sỏi tròn sáng** chụm chặt | — |
| 9 | `lead_ore` | Khoáng | **Quặng Chì (Lead Ore)** | L1 | `#365569` | `#6B94A6` | **1 khối lập phương dày, nặng**, vát góc phải dưới | — |
| 10 | `salt` | Khoáng | **Muối (Salt)** | L1 | `#EAE5DA` | `#91B3BE` | **2 tinh thể hình thoi nghiêng** | — |
| 11 | `sulfur` | Khoáng | **Lưu huỳnh (Sulfur)** | L1 | `#C4B84D` | `#94913B` | **Vương miện 3 gai nhọn** chỉa chéo lên phải | — |
| 12 | `wood` | Hữu cơ | **Gỗ (Wood)** | L1 | `#7D5E43` | `#BA9A76` | **Khúc gỗ trụ ngang**, lộ vòng tuổi tròn 1 đầu | — |
| 13 | `plant_fiber` | Hữu cơ | **Cỏ / Sợi cây (Plant Fiber)** | L1 | `#6B9E68` | `#4D6644` | **Bó 3 lá cỏ bó eo giữa** (hình quạt X) | — |
| 14 | `resin` | Hữu cơ | **Nhựa cây (Resin)** | L1 | `#E68B3A` | `#F0C05A` | **Giọt nhựa dẹt đáy**, ánh hổ phách + bọt sáng | — |
| 15 | `seeds` | Hữu cơ | **Hạt giống (Seeds)** | L1 | `#94A07E` | `#5D6B4E` | **2 hạt bầu dục nghiêng đôi**, đầu có mầm xanh | — |
| 16 | `algae` | Hữu cơ | **Rêu / Nấm / Tảo (Algae)** | L1 | `#6B9E68` | `#324234` | **Chùm 3 thùy hữu cơ uốn lượn** (tán nấm/tảo) | — |
| 17 | `water` | Lỏng/Khí | **Nước (Water)** | L0 | `#4B758A` | `#91B3BE` | **Giọt nước trơn cổ điển** (1 giọt đơn) | Sóng song song mềm (`≈≈`) |
| 18 | `ice` | Lỏng/Khí | **Băng / Tuyết (Ice)** | L1 | `#91B3BE` | `#EAE5DA` | **Lăng trụ lục giác sắc**, sọc phản sáng chéo | — *(Rắn trên Lớp 1)* |
| 19 | `crude_oil` | Lỏng/Khí | **Dầu thô (Crude Oil)** | L0 | `#1B1E23` | `#6F624E` | **Khối giọt nặng bẹt đáy đôi** | Giọt đặc chậm (`● ● ●`) |
| 20 | `natural_gas` | Lỏng/Khí | **Khí tự nhiên (Natural Gas)** | L0 | `#6B94A6` | `#EAE5DA` | **3 dải khói chữ S bay lên** | Chấm bọt nổi (`° ° °`) |
| 21 | `lava` | Lỏng/Khí | **Dung nham (Lava)** | L0 | `#C95B4E` | `#F0C05A` | **Sóng dung nham sôi + 2 tia lửa bay lên** | Nhịp sáng rực viền `#1B1E23` |

### 4.2. Kiểm chứng Chống Nhầm lẫn cho 4 Cặp/Nhóm Nhạy cảm Nhất

| Nhóm dễ nhầm | Thành phần | Tách biệt Màu sắc (Hue + Luma) | Tách biệt Silhouette | Tách biệt Lớp / Hoa văn Ống |
|---|---|---|---|---|
| **Sắt vs Thép** | `Quặng Sắt` · `Sắt thỏi` · `Thép` | Gỉ nâu `#AD6B4B` · Bạc sáng `#BABDBB` · Xanh thép tối `#464E56` | Cụm V thô · **Thỏi hình thang dẹt** · **Dầm chữ I / chữ H** | Cả 3 đều L1 — nhìn hình chữ I biết ngay `Thép` kể cả khi chuyển ảnh đen trắng |
| **Thiếc vs Chì** | `Quặng Thiếc/Thỏi` vs `Quặng Chì/Thỏi` | Bạc sáng `#BABDBB` vs Xanh chì tối `#365569` | **3 viên tròn nhỏ / thanh đôi mảnh** vs **1 khối vuông dày nặng / gạch khía** | Khác cả độ sáng, sắc độ lẫn hình khối — miễn nhiễm mù màu |
| **Nước vs Làm mát** | `Nước` vs `Chất làm mát` | Xanh đá `#4B758A` vs Xanh băng sáng `#91B3BE` | **Giọt nước trơn** vs **Bông tuyết 6 cánh / lục giác lạnh** | Ống Nước chạy sóng (`≈≈`); ống Làm mát chạy mũi tên băng (`>>>`) |
| **Bộ 3 Hóa dầu** | `Dầu thô` · `Nhiên liệu lỏng` · `Dầu bôi trơn` | Than `#1B1E23` · Cam cháy `#E68B3A` · Ô-liu vàng `#94913B` | **Giọt nặng đáy đôi** · **Giọt hình ngọn lửa** · **Giọt trong vòng bánh răng** | Dầu thô: chấm đặc (`●`); Nhiên liệu: vệt nhanh (`—`); Bôi trơn: sọc bóng chéo (`///`) |

### 4.3. Chuẩn Silhouette Nhóm Vật phẩm Chế biến Chính (33 vật phẩm T1–T3, tổng đủ 54 tài nguyên)
- **Vật liệu xây dựng & Luyện kim:** `Sỏi` (`#7B838A`, 4 hạt đa giác nhỏ) · `Gạch` (`#8A4E38`, viên gạch chữ nhật có lỗ) · `Thủy tinh` (`#91B3BE`, tấm kính vuông có 2 vạch chéo sáng) · `Xi măng` (`#9BA2A8`, bao/túi vuông buộc miệng) · `Than củi` (`#281E17`, thanh trụ cháy có tia cam) · `Đồng thỏi` (`#C88A65`, thỏi thang đồng) · `Dây đồng` (`#D9AA88`, cuộn dây tròn rỗng giữa) · `Bê tông` (`#7B838A`, khối chữ nhật vát cạnh có 2 thanh cốt thép) · `Đồng thanh` (`#C69B53`, bánh răng/thỏi vàng đồng) · `Silicon` (`#4B758A`, đĩa wafer tròn ánh xanh đá).
- **Hóa chất & Hữu cơ:** `Nhựa` (`#CFC2A8`, 3 hạt pellet nhựa bo tròn sáng) · `Axit` (`#C4B84D`, tam giác nhỏ giọt ăn mòn) · `Hóa chất điện phân` (`#D9AA88`, hình thoi ion có dấu `+`) · `Ắc quy` (`#6B9E68` + cực `#F0C05A`, khối pin đứng 2 cực) · `Cao su tự nhiên/tổng hợp` (`#363B42`, vòng đai tròn dày) · `Sinh khối` (`#4D6644`, khối kiện ép vuông có dây buộc) · `Vải sợi` (`#CFC2A8`, cuộn vải đan chéo) · `Composite nhẹ` (`#4B758A`, tấm lục giác vân caro chéo) · `Bảng mạch` (`#34422C` + mạch `#DEB86E`, bảng vuông có chân đồng) · `Thuốc súng/nổ` (`#C95B4E`, thỏi trụ đỏ bọc đai than).
- **4 Sản phẩm Hội tụ T3:**
  1. `Vi mạch điều khiển`: `#6B94A6` lõi `#EAE5DA` — chip vuông có 8 chân đồng.
  2. `Khung siêu bền`: `#5E666E` lõi `#91B3BE` — khung chữ X gia cường 4 góc.
  3. `Lõi năng lượng`: `#F0C05A` lõi `#EAE5DA` — quả cầu năng lượng bọc vòng tròn than.
  4. `Đạn / Vũ khí hạng nặng`: `#C95B4E` mũi `#DEB86E` — đầu đạn tên lửa chéo góc `45°`.

---

## 5. Ngôn ngữ Hình khối 8 Nhóm Công trình, 4 Tầng & 7 Cặp Biến thể Đôi (81 Khối)

### 5.1. Tiến hóa Vật liệu theo Tầng (`T0 → T3`)
- **T0 (Thô sơ — Không cần điện):** Gỗ ván `#5E4532` + Đá ghép `#5E666E` + đai sắt tán đinh.
- **T1 (Công nghiệp cơ bản):** Gạch nung `#8A4E38` + Thép xám `#464E56` + ống đồng `#AD6B4B`.
- **T2 (Công nghiệp nặng):** Bê tông cốt thép `#7B838A` + Thép than `#2F343A` + vạch an toàn vàng/than + đồng hồ kính.
- **T3 (Công nghệ cao):** Hợp kim titan tối `#223C4D` + Giáp bạc sáng `#BABDBB` + ống làm mát `#91B3BE` + đồng thau `#C69B53`.

### 5.2. Đặc trưng Hình dáng của 8 Nhóm (`C, K, V, M, D, T, W, R`)

| Nhóm | Mã GDD | Màu nhấn nhóm | Đặc trưng Silhouette từ trên xuống | Yêu cầu Hoạt ảnh |
|---|---|---|---|---|
| **Trung tâm** | `C1` (`5×5`) | `#C69B53` / `#6B94A6` | Pháo đài bát giác lớn, lõi năng lượng nhấp nháy ở tâm, 20 khe nhận hàng rõ trên 4 vách | Nhịp sáng lõi chậm (`2s`) |
| **Khai thác** | `K1–K9` (`2×2..3×3`) | `#DEB86E` | Khung 4 chân mở góc (nhìn xuyên xuống thấy mỏ khoáng) + đầu khoan/pít-tông/cánh gặt ở tâm | Xoay đầu khoan / giật pít-tông theo tốc độ thực |
| **Vận chuyển** | `V1–V14` (`1×1..3×3`) | `#7B838A` | Profile thấp nhất Lớp 1; Băng chuyền có dải 8 khung con lăn; Ống có thân tròn bóng kính | Con lăn & dòng chảy ống chạy theo đúng tốc độ |
| **Chế biến** | `M1–M16` (`2×2..3×3`) | `#E68B3A` | Thân hộp cơ khí kín có **tâm chức năng lộ thiên** (vỉ lửa lò, thùng trộn, tháp chưng cất 3 tầng `M8`, bể kính `M5`) | Ánh lửa lò / bọt hóa chất / cuộn làm mát bật khi `active` |
| **Điện lực** | `D1–D8` (`1×1..4×4`) | `#F0C05A` | Cuộn dây đồng lộ rõ, cánh tuabin, sứ cách điện, vòng phát sáng vàng đồng; `D8` có vòng lõi lớn | Tuabin quay; `D8` đổi vòng `Xanh đá → Vàng → Đỏ chớp` khi quá nhiệt |
| **Tường & Thủ** | `T1–T11` (`1×1..3×3`) | `#9BA2A8` | Khối đặc vát mép phủ `96%` ô để ghép tường liền mạch không hở khe; `T8` có vòm hầm luồn ống/băng | `T3` mở trượt; `T5` quét radar; `T11` vòm lục giác bán trong suốt |
| **Tháp pháo** | `W1–W9` (`1×1..3×3`) | `#C95B4E` | Đế bát giác cố định + **nòng pháo/ụ xoay `360°` tách riêng lớp trên (`_turret`)** | Xoay nòng mượt + giật lùi `2px` + tia chớp nòng khi bắn |
| **Robot** | `R1–R6` (`2×2..4×4`) | `#4B758A` + `#DEB86E` | Sàn chế tạo có vạch sọc vàng-than + bản vẽ xanh; `R6` (`4×4`) có cửa mở 1 hướng cho Robot đi vào | Tia hàn quét khi đúc Robot; mũi tên cửa sáng trên `R6` |

### 5.3. Phân biệt Thị giác 7 Cặp Biến thể Đôi (`74 mã GDD → 81 building_id` theo `SIM_API.md`)

| Mã GDD | `building_id` A | Đặc trưng Thị giác A (`px` & Màu) | `building_id` B | Đặc trưng Thị giác B (`px` & Màu) |
|---|---|---|---|---|
| **`V8`** | **`V8a`** (Ống gốm — `1×1`, `64×64`) | Thân **đất nung mờ `#8A4E38`**, đai khớp đá xám, không lộ dòng trong; **ăn mòn bởi Axit** | **`V8b`** (Ống thủy tinh — `1×1`, `64×64`) | Thân **ống kính `#4B758A` / `#91B3BE`** viền thép mảnh, **thấy rõ màu + hoa văn chất lỏng chảy xuyên bên trong** |
| **`T1`** | **`T1a`** (Tường Gỗ — `1×1`, `64×64`) | Ván gỗ nâu **`#7D5E43` ghép dọc**, đai chéo chữ X; dễ cháy | **`T1b`** (Tường Đá — `1×1`, `64×64`) | Khối đá xám **`#5E666E` ghép so le 3 hàng**, vát cạnh góc; không cháy |
| **`T4`** | **`T4a`** (Bẫy nhựa — `1×1`, `64×64`) | Lưới sắt thấp phủ **hồ nhựa hổ phách `#E68B3A`**; làm chậm địch | **`T4b`** (Mìn nổ — `1×1`, `64×64`) | Đĩa thép tối tròn **`#2F343A`** có **lõi đèn đỏ chớp chậm `#C95B4E`** & 4 ngòi kích góc |
| **`D2`** | **`D2a`** (Cột điện — `1×1`, `64×64`) | Cột đơn **1 trụ gỗ/thép nhỏ + 2 sứ vàng `#F0C05A`** | **`D2b`** (Tháp truyền xa — `2×2`, `128×128`) | Tháp **giàn thép chữ X 4 chân + 4 sứ lớn + vòng phát sáng vàng** |
| **`T6`** | **`T6a`** (Bê tông — `1×1`, `64×64`) | Khối bê tông **`#7B838A` đúc 1 tấm**, 4 chấm bu-lông góc | **`T6b`** (Bê tông — `2×2`, `128×128`) | Khối bê tông **gia cường gân chữ thập + 4 góc thép vát lớn** |
| **`T7`** | **`T7a`** (Thép chống sét — `1×1`, `64×64`) | Giáp thép tối **`#365569` + 1 mũi kim đồng mảnh `#D9AA88`** giữa tâm | **`T7b`** (Thép chống sét — `2×2`, `128×128`) | Giáp thép **đan sọc chữ V + 4 cọc thu lôi đồng tỏa tia sáng xanh nhạt** |
| **`T10`** | **`T10a`** (Khung siêu bền — `1×1`, `64×64`) | Hợp kim titan **`#223C4D` viền bạc `#BABDBB`**, **1 lõi `#91B3BE`** | **`T10b`** (Khung siêu bền — `2×2`, `128×128`) | Pháo đài titan **gia cố 4 cánh chéo + thanh năng lượng `#91B3BE` chạy quanh tâm** |

### 5.4. Phân biệt Drone Người chơi (`PlayerDrone`) vs Drone Công nghiệp (`R1` / `R4`)

| Đặc điểm | **`PlayerDrone` (Điều khiển tay)** | **Drone `R1` (Đào/Xây tự động)** | **Drone `R4` (Bay/Chở hàng)** |
|---|---|---|---|
| **Kích thước** | **`44×44 px`** | `36×36 px` | `40×40 px` (Chở hàng: `48×48 px`) |
| **Silhouette** | **Thân thoi bo tròn** kiểu tàu trinh sát + **2 càng kẹp phía trước** + đèn lõi **`#8ED0EE` / `#6B94A6`** + vòng định vị mảnh | **Khối vuông công nghiệp nhỏ**, sọc vàng-than (`#D69F4C`) | **Cánh tam giác / 4 cánh quạt rộng** (`R4` chiến đấu có **nòng súng đỏ `#C95B4E`**; chở hàng có khoang thùng vuông sau lưng) |
| **Vũ khí & Tia hiệu ứng** | Pháo xung nhẹ phía mũi (`CAN_ATTACK = true`, tự động nhắm địch `VISIBLE` hoặc bắn theo con trỏ) bắn **đạn xung `#8ED0EE`**, kết hợp **tia đào khoáng (`#F0C05A`)** và **tia hàn xây/phá (`#8ED0EE` / `#E58577`)** | Tia hàn xanh nhạt hoặc tia khai thác vàng | Đạn năng lượng / laser hoặc hộp hàng gắn bụng |

---

## 6. Quy chuẩn Phân tách Thị giác 3 Lớp & Sương mù Chiến tranh (Fog of War)

### 6.1. Thứ tự Chiều sâu Bắt buộc (Render Z-Order)

```text
Z=00  Địa hình 6 Biomes + Mỏ tài nguyên + Đường rải Sỏi
Z=10  LỚP 0 (LAYER_FLUID): Ống dẫn lỏng/khí (V8a, V8b, V9, V13) & Hầm chui ống (V6-L0)
Z=20  Bóng đổ mặt đất của Lớp 1 (+1px X, +2px Y, rgba(18,21,25,0.38))
Z=30  LỚP 1 (LAYER_GROUND): Băng chuyền (V1, V3, V12), Giao cắt/Chia (V4–V7), Thân công trình, Tường, Đế tháp
Z=35  Vật phẩm chạy trên băng chuyền + Nòng tháp pháo xoay + Robot & Địch đi bộ + Vòng chọn RTS
Z=40  Chỉ báo trực quan trên nóc máy (Vạch mức đầy M8/D6/K2, Icon công thức, Huy hiệu cảnh báo)
Z=45  LỚP EMISSIVE HDR (`_emissive.png`, additive, tint `1.12`, ngưỡng glow `1.32`)
Z=50  Bóng đổ trên cao của Lớp 2 (+4px X, +7px Y, rgba(18,21,25,0.22))
Z=60  LỚP 2 (LAYER_AIR): Dây điện (D2a/b, D4), PlayerDrone, Drone bay (R1, R4), Địch bay, Đạn bay, Vòm khiên (T11)
Z=65  LỚP SƯƠNG MÙ (FOG OF WAR): Đọc từ get_fog_grid() — che địch/đạn ngoài tầm nhìn, giữ địa hình đã khám phá
Z=70  Bóng Preview đặt công trình + Khung RTS Box-Select + Cờ lệnh RTS + Đường quét T5 Radar
Z=80  Cảnh báo không gian (Đếm ngược nổ D8, Mũi tên hướng sóng địch từ Radar T5)
```

### 6.2. Quy chuẩn Sương mù Chiến tranh (Fog of War — BẬT)

Đọc trực tiếp mảng byte `get_fog_grid() -> PackedByteArray` từ `SimWorld` (`contracts/SIM_API.md` §1 & §3.3):

| Trạng thái (`FogState`) | Màu & Alpha lớp phủ (`Z=65`) | Địa hình & Mỏ | Công trình phe mình | Địch & Đạn địch | Chuyển biên |
|---|---|---|---|---|---|
| **`UNEXPLORED = 0`** (Chưa khám phá) | Đêm sâu **`#0C1015` (`alpha 100%`)** — tách biệt với lõi núi đá `#1E2A34` | Ẩn hoàn toàn | Không có | Ẩn hoàn toàn | Biên chuyển mịn **`0%` Bayer** |
| **`EXPLORED = 1`** (Đã từng qua) | Tối mờ lạnh **`#121A24` (`alpha 58%`)** | Hiện mờ để lập kế hoạch kéo mỏ | Hiện bóng tĩnh | **Ẩn hoàn toàn** (không lộ vị trí địch di chuyển) | Mềm 1 tile sang `VISIBLE` |
| **`VISIBLE = 2`** (Trong tầm nhìn sống) | Trong suốt **`alpha 0%`** | Sáng `100%` | Sáng `100%` | Sáng `100%` | — |

- **Hiệu ứng quét của `T5 Radar` (`2×2`):** Vòng tròn nét đứt mảnh **`#84B880` (`alpha 45%`)** khi đặt/chọn; tia quét xoay tròn mượt `360°` mỗi `3.0s` quét `alpha 18%` bên trong tầm nhìn Radar.

### 6.3. Ma trận Độ rõ (Alpha) cho 3 Chế độ Nhìn (Khớp `tasks/dept-04-ui-render.md`)

| Thành phần | Chế độ 1: Mặc định | Chế độ 2: Cầm Ống hoặc nhấn/giữ `Tab` (X-Ray Lớp 0) | Chế độ 3: Cầm Cột điện (`D2a`/`D2b`/`D4`) |
|---|---|---|---|
| **Địa hình (Z=00)** | `100%` | Giảm sáng (`60%`, phủ màn tối `#121519` 30%) | `85%` |
| **Lớp 0 — Ống lộ thiên** | `90%` (thấy màu chất lỏng êm) | **`100%` + viền sáng `1px` + mũi tên chảy + icon chất lỏng** | `35%` |
| **Lớp 0 — Ống nằm dưới Lớp 1** | **Bóng mờ `~34%` + cửa sổ kính tròn viền đồng `100%`** thấy rõ màu chất lỏng *(KHÔNG vẽ mũi tên)* | **`100%` sắc nét hoàn toàn** *(nổi lên trên Lớp 1 mờ)* | `20%` |
| **Lớp 1 — Băng chuyền & Máy** | `100%` | **Giảm mờ theo `X-Ray dim = 0.15`..`0.40`** để soi ống xuyên nhà máy | `75%` |
| **Lớp 2 — Dây điện** | `<= 6%` diện tích màn hình — **CHỈ vẽ cáp đồng chùng (catenary `#C87654/#E8A080`, `alpha 0.36`) nối Trụ ↔ Trụ** | `20%` | **`100%` + nhánh nối vào từng máy + vòng vùng phủ + mũi tên Diode `D4`** |
| **Lớp 2 — Drone & Đạn** | `100%` | `60%` | `100%` |

---

## 7. Ngôn ngữ Ký hiệu Cổng, Vạch Đầy Ngăn & Cảnh báo Trực quan

### 7.1. Ký hiệu Cổng Vào/Ra (`Strict Omni-In + Directional-Out` & `≤50%` cạnh)
- **Đầu ra có hướng (Directional-Out):**
  - Mũi tên tam giác đặc hướng ra ngoài (`▶`) đặt trong hốc cổng: màu **Vàng cam (`#D69F4C`)** cho cổng Rắn (Lớp 1), màu **Xanh đá sáng (`#8ED0EE`) hoặc đúng màu chất lỏng** cho cổng Lỏng/Khí (Lớp 0).
  - Với máy đa đầu ra (**`M8`**, **`D6`**, **`K2`**): Mỗi hốc đầu ra gắn thêm **mini-icon tài nguyên** ngay phía sau mũi tên; hỗ trợ preview xoay (`R`) và lật gương (`F`).
- **Đầu vào tự do có lọc (Strict Omni-In):** Chỉ hiện **khấc lõm hướng vào (`▸`)** khi đang kéo băng chuyền/ống tới gần hoặc đặt máy: xanh `#84B880` nếu khớp loại, đỏ gạch chéo `✕ #E58577` nếu sai loại hoặc xung đột 2 chất lỏng khác nhau (`#C95B4E`).

### 7.2. Vạch Báo Đầy Ngăn Chứa trên Nóc Máy Đa Đầu Ra (`M8`, `D6`, `K2`)
- Vẽ ở `Z=40` bằng khung tối `#121519` viền `1px`, thanh dày `4px`:
  - **`M8` (`3×3`):** 3 thanh dọc song song: **Nhiên liệu `#E68B3A`** | **Dầu bôi trơn `#94913B`** | **Nhựa `#CFC2A8`**.
  - **`D6` (`3×3`):** 1 thanh ngang màu Đá (`#9BA2A8`).
  - **`K2` (`2×2`):** 2 thanh nhỏ song song ứng với cặp tài nguyên của Biome.
- **Ngưỡng màu:** `<85%` giữ màu tài nguyên · `85–99%` chớp nhẹ viền vàng (`#D69F4C`) · `100%` chớp đỏ (`#C95B4E`) kèm huy hiệu **`FULL`** nhắc gắn `V5 Overflow` hoặc `V11 Van xả`.

### 7.3. 6 Huy hiệu Cảnh báo Nóc Máy & Biểu tượng Công thức (`get_building_warnings`)
- Kích thước `14×14 px` – `16×16 px` nền `#121519`, viền `1px–2px`:
  1. **`NO_POWER`:** Ký hiệu điện viền `#C95B4E` (mất hẳn) hoặc `#D69F4C` (Brownout).
  2. **`NO_WATER`:** Ký hiệu giọt nước gạch chéo viền `#C95B4E`.
  3. **`NO_FUEL`:** Ký hiệu lửa viền `#E68B3A`.
  4. **`OUTPUT_FULL`:** Ký hiệu kho đầy viền `#D69F4C` → `#C95B4E`.
  5. **`OVERHEAT`:** Nhiệt kế đỏ chớp `#C95B4E`; riêng `D8` hiện đếm ngược **`9s…1s`** + vòng sóng lan rộng.
  6. **`ACID_DAMAGE`:** Giọt axit `#C4B84D` chớp viền đỏ `#C95B4E` nhắc nâng lên `V8b` / `V13`.
- **Huy hiệu Khóa Công thức (`M1, M2, M3, M5, M9`):** Nóc máy hiện icon sản phẩm đang chọn hoặc dấu `?` màu `#D69F4C` nếu chưa chọn công thức.

### 7.4. Bóng Preview Đặt Công trình (Zero Blind Actions)
- Tô lưới ô chiếm dụng: xanh `#6B9E68` (`25%` nền + `90%` viền) nếu hợp lệ; đỏ `#C95B4E` (`30%` nền + gạch chéo) nếu vướng vật cản hoặc sai loại đất/nước.
- Hiện sẵn **mũi tên đầu ra** xoay tức thì theo `R` / lật `F` và vòng tròn phạm vi (`#F0C05A` điện, `#C95B4E` pháo, `#8ED0EE` sửa/khiên, `#84B880` radar).

### 7.5. UI Điều khiển RTS & Cây Công nghệ (Tech Tree)
- **RTS (`CombatSystem.select_units_in_rect` & `issue_rts_command`):**
  - Khung khoanh chuột: viền `#8ED0EE` `1.5px`, nền `rgba(142, 208, 238, 0.14)`.
  - Vòng chọn Robot: elip `#84B880` + thanh máu `2px`; cờ lệnh `move` (`#8ED0EE`), `attack_move` (`#D69F4C`), `attack_target` (`#E58577`), `hold` (`#EAE5DA`), `rally_default` (`#84B880`).
- **3 Trạng thái Node Cây Công nghệ (`tech_node_revealed` & `tech_node_unlocked`):**
  - Nền bảng `#1B1E23` (`COL_BG_PANEL`), đường nối `2px` (`#3A414A` khóa → `#C69B53` hé lộ → `#6B9E68` đã mở).

| Trạng thái Node | Nền & Viền | Nội dung Hiển thị | Độ tương tác |
|---|---|---|---|
| **1. Ẩn (`HIDDEN`)** | `#15191E` · viền đứt `#3A414A` | Silhouette mờ + `?` (`#9A9486`, đạt AA `>= 4.75:1`) | Khóa; tooltip *"Chưa khám phá tài nguyên yêu cầu"* |
| **2. Đã hé lộ (`REVEALED`)** | `#252A31` · viền **`#D69F4C`** (đủ đồ: **`#C69B53`**) | Icon màu thật + tên + chi phí tại `C1 Core` (`#E58577` thiếu / `#84B880` đủ) | 1 click mở khóa (`unlock_tech_node`) |
| **3. Đã mở khóa (`UNLOCKED`)** | `#242E20` · viền **`#6B9E68`** (`2px`) | Icon sáng `100%` + dấu tick `✓` | Sẵn sàng xây trên BuildBar |

---

## 8. Quy ước Bàn giao Tài sản (`assets/`) & Lộ trình `v6.0` (Gate B → Gate C)

- **Đặt tên tệp tài sản (`assets/`):** Bám sát `1:1` mã `id` trong `data/resources.json` (`54` tài nguyên) và `data/buildings.json` (`81` `building_id`, gồm 7 cặp biến thể đôi `V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`), lưu danh mục tại `assets/MANIFEST.json` (`schema_version = "3.1.0"`) và `assets/AUDIO_SPEC.md`:
  - `assets/icons/resources/<resource_id>.png` (`64×64 px`) & `<resource_id>_belt.png` (`32×32 px`)
  - `assets/icons/buildings/<building_id>.png` (`64×64 px`)
  - `assets/sprites/buildings/<building_id>_{idle,active,top,turret,emissive}.png` (`64/128/192/256/320 px`)
  - `assets/sprites/units/<unit_id>.png` (`17` units: `player_drone`, `R1..R6`, địch M1–M3, Boss)
  - `assets/tiles/{biome_*,deposit_*,water_*,lava_*,prop_*,gravel_road*}.png` (`64×64 px` / `256×256 px`, `3` props/biome)
  - `assets/ui/*.png` (`7` texture 9-slice `64×64 RGBA8`, `NINE_SLICE_MARGIN = 6.0` + `5` icon HUD `20×20`: `icon_hud_{tech,xray,map,pause,menu}.png`)
  - `assets/audio/{bgm/*.ogg,sfx/*.wav}` (đóng băng `58/58`, tổng `assets/ <= 45.0 MB`)
- **Lộ trình `v6.0`:**
  - **Gate B (`NC-04`):** Lát cắt dọc `Nordic Slate & Copper`: `6` Biomes (`×4`), nước/dung nham tuần hoàn `2πk/64`, `gravel_road` + atlas, `4` mỏ cốt lõi + `8` icon tài nguyên khởi đầu, `20` công trình M1 chủ lực (`C1, K1, K2, K3, K6, V1, V4, V5, V6, V8b, V9, M1, M2, D1, D2a, T1b, T2, W1, W3, R2`) + icon, `player_drone`, `3` prop khởi đầu, `7` 9-slice + `5` icon HUD `20×20`.
  - **Gate C (`NC-08a` → `NC-09`):** Mở rộng đủ `81/81` công trình + `81/81` icon, `17/17` đơn vị, `19/19` mỏ, `18` props (`3`/Biome), `54×2` icon tài nguyên, cập nhật `MANIFEST.json v3.1.0`.

---

## 9. Chuẩn Đồ Họa Đa Lớp, HDR Bloom & Giao Diện Tinh Gọn (`v6.0`)

### 9.1. Kiến trúc Sprite 3 Lớp (Base / Animated Top / Emissive HDR)

| Lớp Sprite | Quy ước đặt tên | Nội dung & Chuẩn Pixel Art bắt buộc | Cách `renderer.gd` hiển thị |
|---|---|---|---|
| **Lớp 1: Base Hull** | `<id>_idle.png` | Thân công trình chuẩn `64×64 px/ô` với **4 bậc sáng `>= 36 L`** (`#27303A`, `#4E5B69`, `#82919E`, `#C8D4DC`), vát sáng NW `1px #E2ECF2`, viền `#1A2129` `1px`, **`0% Bayer dithering`**. | Vẽ cố định tại `Z=30` (Lớp 1); không `return` sớm để luôn vẽ tiếp `_top` và `_emissive`. |
| **Lớp 2: Animated Top / Turret** | `<id>_top.png` *(pháo `W1–W9` dùng `<id>_turret.png`)* | Bộ phận chuyển động tách rời hoàn toàn trên nền trong suốt (`K1–K9` đầu khoan, `D1/D6` tuabin, `C1/D8` nắp lõi, `W1–W9` nòng pháo đồng đỏ xoay `360°`). | Xoay/giật lùi mượt theo trạng thái `active` và tốc độ sản xuất thực. |
| **Lớp 3: HDR Glow Mask** | `<id>_emissive.png` | Nền trong suốt `100%`, diện tích phát sáng **`<= 5.0%`** (lõi `C1`, lửa lò `M1`, đèn `W1`, mắt/động cơ `player_drone`). | Vẽ tại pass `EmissiveZ45` với `BLEND_MODE_ADD` và tint `1.12`. |

- **Luật riêng cho Băng chuyền (`V1`, `V3`, `V12`):** Cấm vẽ chevron tĩnh vào `_idle.png`; dùng 6 dáng kết nối + dải 8 khung con lăn (`512×64 px`) để chạy hoạt ảnh hướng chuyển động sạch.

### 9.2. Bảng 6 Phom Kiến Trúc Cơ Khí Đồng Hồ Độc Bản (Clockwork Silhouettes — Chống Clone)

| STT | Phom dáng (Silhouette) | Nhóm áp dụng | Đặc điểm hình khối & Cắt gọt kiến trúc (`0.42..0.92` fill ratio) |
|---:|---|---|---|
| 1 | **Pháo đài bát giác + 4 cổng nhô** | `C1` (`5×5`) | Thân bát giác vát 45° + **4 cổng nhận hàng nhô ra ngoài viền**, giếng lõi kính + vòng đồng đỏ `#C87654` + điểm nhấn patina `#4E8E87` |
| 2 | **Giàn khoan 4 chân hở (`Open Derrick`)** | `K1–K5, K7–K9` (`2×2..3×3`) | Khung 4 chân dầm chéo khoét rỗng lòng giữa nhìn xuyên xuống mỏ khoáng, đầu khoan/cánh gặt quay ở tâm |
| 3 | **Xưởng cánh L + ống khói lệch / Bồn trụ đai đồng** | `M1–M16` (`2×2..3×3`), `K6`, `V10` | `M*` thân chữ L bất đối xứng + ống khói tròn lệch góc + họng lửa/bể lộ thiên; `K6/M8/V10` bồn trụ tròn đai đồng đỏ + nắp kính |
| 4 | **Trụ / Cuộn dây thắt eo chữ H (`H-Waist`)** | `D1–D8` (`1×1..4×4`) | Thân thắt eo hình chữ H đặc trưng với cuộn đồng đỏ lộ thiên, sứ cách điện & tuabin |
| 5 | **Lũy đá phiến vát cạnh mô-đun & Mạng nối** | `T1a–T11`, `V1–V14` | Tường vát cạnh đá phiến Bắc Âu (`4×4` atlas); `V1/V3/V12` rãnh sạch `0` chevron tĩnh; `V8b` kính trong suốt viền đồng đỏ thấy rõ lòng ống |
| 6 | **Ụ pháo nòng đồng đôi / lệch & Đơn vị cơ khí** | `W1–W9` (`1×1..3×3`), `17` units | Đế bát giác đá phiến vát cạnh + ụ xoay nòng đồng đỏ `#C87654` đôi/lệch; `player_drone` 2 càng kẹp + pháo xung nhẹ (`44×44`) |

### 9.3. Thông số HDR Bloom An Toàn Cho UI (`project.godot` + `main.gd`)

| Tham số | Nơi cấu hình | Giá trị chuẩn `v6.0` | Tác dụng |
|---|---|---|---|
| `rendering/viewport/hdr_2d` | `project.godot` | **`true`** | Bật buffer HDR cho viewport 2D *(QA script chụp PNG phải gọi `linear_to_srgb()` trước `save_png()`)*. |
| `background_mode` | `WorldEnvironment` (`main.gd`) | **`BG_CANVAS`** | Giữ nền canvas 2D trực giao không bị skybox che. |
| `glow_enabled` | `WorldEnvironment` (`main.gd`) | **`true`** | Bật hậu kỳ Bloom dịu mắt (có nút tắt nhanh trong `SettingsModal`). |
| `glow_hdr_threshold` | `WorldEnvironment` (`main.gd`) | **`1.32`** | **Khóa an toàn:** Toàn bộ UI LDR (`<= 1.0`) không bị Bloom làm nhòe. |
| `glow_intensity` | `WorldEnvironment` (`main.gd`) | **`0.22`** | Quầng sáng vừa đủ sắc nét quanh lõi/lò/đèn tín hiệu. |
| `glow_bloom` | `WorldEnvironment` (`main.gd`) | **`0.03`** | Độ lan quầng sáng gọn, giữ tương phản pixel-diorama. |
| `glow_blend_mode` | `WorldEnvironment` (`main.gd`) | **`GLOW_BLEND_MODE_ADDITIVE`** | Cộng sáng sạch trên vùng `_emissive` (tint `1.12`). |

### 9.4. Ma trận HUD Tinh Gọn (5 Icon `20×20` Cụm Phải · 0 Emoji · Cố định `x≈1251`)
- Cụm phải `hud.gd` giữ đúng **5 nút vuông** gọn (`StyleBoxFlat` sắc nét, không ghi đè `.text` để cố định tọa độ nút `Hệ` tại `x≈1251`):

| Vị trí | Icon `20×20` (`assets/ui/`) | Phím tắt | Vai trò & Quy tắc |
|---:|---|---|---|
| 1 | **`icon_hud_tech.png`** | `T` | Mở Cây Công nghệ (**duy nhất tại HUD — cấm lặp nút `CN` trên `build_bar.gd`**) |
| 2 | **`icon_hud_xray.png`** | `Tab` | Bật/tắt chế độ X-Ray soi ống Lớp 0 |
| 3 | **`icon_hud_map.png`** | `M` | Mở/đóng bản đồ lớn toàn khu vực |
| 4 | **`icon_hud_pause.png`** | `Space` | Bật/tắt Tạm dừng Chiến thuật |
| 5 | **`icon_hud_menu.png`** *(cấm emoji `⚙`)* | — | Mở popover Hệ thống (dịch trái khỏi `Minimap`): **`Lưu`**, **`Cài đặt`**, **`Âm`**, **`Cam [V]`**, **`Menu [Esc]`** |

---

## 10. CHUẨN `v8.0` — Gloss PBR 2D & Metallic-Glass UI Spec

> **Phạm vi nâng cấp:** Lớp bóng PBR 2D thế giới thực (trên nền pixel `64×64 px/ô` `Nearest-Neighbor`, `0% Bayer`), khung UI đá phiến phay xước + đồng đỏ vát cạnh `6px` (`assets/ui/*.png`), và 12 từ khóa ánh xạ trực quan cho **2D Pixel Art + Quả cầu 3D (`MainMenu`)**.

### 10.1. Bảng Bậc Độ Nhám / Kim Loại (Material Roughness & Metallic Tiers)

| Nhóm vật liệu | Roughness | Metallic | Đặc trưng phản sáng |
|---|---:|---:|---|
| **Kính / Nước / Băng** *(Glass, Water, Ice, `V8b`, lõi kính)* | **`0.14–0.25`** | `0.00–0.10` | Phản quang NW sắc gọn, vệt bóng mảnh trượt theo chu kỳ mặt nước/lăng kính |
| **Đồng Đỏ / Thép gia công** *(Copper, Steel, `C1`, `W*`, `D*`, khung UI)* | **`0.22–0.35`** | `0.70–0.90` | Specular nhuộm màu kim loại (`#E8A080` đồng / `#C8D4DC` thép), gờ vát NW sắc nét |
| **Đá / Gỗ / Đất nền** *(Stone, Wood, Soil, `T1a/b`, 6 Biomes)* | **`0.80–0.90`** | `0.00–0.05` | Tán xạ lì, giữ `GroundEdge <= 18` để máy và vật phẩm luôn nổi bật |

### 10.2. Luật Specular NW `315°` & Trần HDR `<= 1.12`
- **World-space NW `315°`:** Toàn bộ điểm lóe sáng cạnh trên-trái (`NW rim`) khóa cứng theo **tọa độ thế giới** (`315°`), **không xoay theo góc đặt công trình (`R`)** hay nòng pháo.
- **Khóa trần HDR an toàn:** Mọi lớp specular bóng & `_emissive.png` bị kẹp cứng tại **`<= 1.12`**, nằm **dưới ngưỡng Bloom (`1.20`)** của `v8.0` để tạo độ bóng kim loại/kính rõ khối mà không làm nhòe pixel hoặc cháy sáng chữ UI LDR (`<= 1.0`).

### 10.3. Token UI Đá Phiến Phay Xước + Vát Đồng Đỏ (`tools/blender_forge/gen_nordic_ui.py`)
- **Bảo toàn hình học 9-slice (`NINE_SLICE_MARGIN = 6.0`):** Lõi co giãn `[6..57]×[6..57]` phẳng tuyệt đối `1` màu; `4` cạnh thẳng `[6..57]` đồng nhất theo từng vòng `d=0..5` (không giãn méo trên `BuildBar` ngang hay `Inspector` cao); mọi L-notch và đinh tán đồng gói gọn trong `4` góc `6×6`.
- **Cấu trúc viền `6px` (`d=0..5`):** `d=0` viền silhouette `#0C1015`/`#5E3323` → `d=1` rim specular NW / bóng SE → `d=2` mặt vát nghiêng (`face_nw/se`) → `d=3` rãnh chìm tối (`groove_nw` tối + `groove_se` nảy sáng) → `d=4` gờ trong (`flange`) → `d=5` micro-AO bước êm vào lõi phẳng. `card_cyber.png` đảo ngược hướng sáng để đọc rõ như hốc cắm chìm.
- **Phân tách đồng đỏ & 5 icon HUD `20×20`:** `panel_cyber`, `card_cyber`, `btn_cyber_normal` giữ **0% đồng đỏ**; `panel_cyber_elevated` & `btn_cyber_hover` dùng L-notch góc `<= 5px`; `card_cyber_selected` & `btn_cyber_active` dùng viền đồng sáng `#F2BFA6`/`#E8A080`/`#F5C270`. Cả 5 icon `20×20` (`tech`, `xray`, `map`, `pause`, `menu`) dùng highlight NW `#E8EEF2`/`#F2BFA6`/`#86C3DE` + drop-shade `#222B34`/`#5D6E7C`, **binary alpha (`0 ALPHA_FRINGE`)**.
- **Lớp kính & chiều sâu UI runtime (dành cho Phòng 4):**
  - *Bóng đổ panel:* `rgba(12, 16, 21, 0.55)`, lệch `(0, 4px)` mềm cho modal/tooltip.
  - *Top-edge glass sheen:* dải highlight mỏng `1px` sáng `rgba(232, 238, 242, 0.14–0.22)` dọc cạnh trên nội bộ panel/nút.
  - *Thanh tiến độ bóng (Glossy Progress Bars):* nền rãnh `#121820` + thân thanh màu trạng thái + dải lóe kính nửa trên `rgba(232, 238, 242, 0.24)`.

### 10.4. Ánh Xạ 12 Từ Khóa Visual (Thích Nghi Cho 2D Pixel Art + Quả Cầu 3D)

| # | Từ khóa hiệu ứng | Cách triển khai trong 2D Pixel Art (`c:\MInd`) | Cách triển khai trên Quả cầu 3D (`MainMenu`) |
|---:|---|---|---|
| 1 | **Glossy PBR / Specular** | Highlight cạnh NW `315°` theo 3 bậc roughness (`0.14–0.90`), kẹp `<= 1.12` | `StandardMaterial3D` `roughness` tách lớp nước/mây/đá |
| 2 | **Metallic Bevel** | Viền `6px` machined slate + đồng đỏ (`d=0..5`) trong `assets/ui/*.png` | Vòng quỹ đạo / kim loại đồng thau bắt sáng theo `DirectionalLight3D` |
| 3 | **Glass Sheen** | Dải bóng kính mảnh `1px` trên đỉnh UI panel, ống `V8b`, lõi kính `C1` | Fresnel rim sáng mảnh quanh khí quyển quả cầu |
| 4 | **Recessed Groove** | Rãnh tối `d=3` tách khung khỏi lõi trên panel/nút & `card_cyber` đảo sáng | Rãnh lục địa / khe mây nhẹ tách nền đại dương |
| 5 | **Contact Shadow / AO** | Vòng micro-AO `d=5` trên UI + bóng tiếp xúc SE `#151D24` dưới chân máy | Ambient occlusion mềm chân mây/vách núi 3D |
| 6 | **Rim Light (NW `315°`)** | Viền vát sáng `#E2ECF2` cố định hướng thế giới trên sprite & icon | Đèn viền xanh băng lạnh tách quả cầu khỏi nền sao `#0C1015` |
| 7 | **Controlled Bloom (`1.20`)** | Emissive `<= 5%` diện tích, kẹp `<= 1.12` để UI LDR sắc nét tuyệt đối | Quầng khí quyển dịu ngưỡng `>= 1.20`, không chói chữ tiêu đề |
| 8 | **Parallax Depth** | Phân tầng Z-Order `Z=00..80` + X-Ray Lớp 0 dưới Lớp 1 | Nhiều tầng bầu trời, mây xoay lệch tốc độ & bề mặt hành tinh |
| 9 | **Micro-Motion / Polish** | Băng chuyền 8 khung, mặt nước `2πk/64`, pháo giật lùi `2px`, UI `120–200ms` | Quả cầu tự xoay chậm đều, nhịp sáng thành phố/tín hiệu |
| 10 | **Value Hierarchy** | Địa hình phẳng êm `GroundEdge <= 18` → máy 4 bậc sáng `>= 36 L` → VFX | Nền vũ trụ tối sâu → quả cầu nổi bật → nút CTA đồng đỏ sáng nhất |
| 11 | **Glossy Progress Bar** | Thanh tài nguyên / nhiệt độ / tải có dải bóng kính nửa trên | Thanh tải (nếu có) đồng bộ style rãnh `#121820` + sheen kính |
| 12 | **Pixel-Crisp Discipline** | `Nearest-Neighbor`, `0% Bayer`, `0 ALPHA_FRINGE`, binary alpha toàn bộ UI | Giữ text/UI overlay sắc nét `1:1` phía trên nền 3D tách lớp |
