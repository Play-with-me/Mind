# DESIGN.md — Quy Chuẩn Mỹ Thuật, UI/UX & Độ Dễ Đọc 3 Lớp (`v5.1`)

> **Phiên bản chính thức hiện hành:** **v5.1 (`ART LOCK` — Crisp Earthy Pixel-Diorama · `64×64 px/ô` · `Nearest-Neighbor`)** · **Sở hữu:** Phòng 5 (Art & Audio)  
> **Engine chuẩn:** **Godot 4.8 Stable** (`Typed GDScript`, `Nearest-Neighbor`, `default_texture_filter = 0`, **`64×64 px/ô`**, `TEX_DENSITY_SCALE = 2.0`, `texture_mipmap_bias = 0.0`, `SIM_TPS = 60`)  
> **Định hướng thẩm mỹ:** *16-bit Isometric/3-4 Top-Down Tactical RPG Miniature Diorama* — cụm pixel sắc nét, đổ bóng định hướng ấm, bảng màu Earthy Tactical `57` màu / `10` dải giá trị (`earthy_palette.py`), đồng thau tiết chế làm nẹp điểm nhấn, **0% blur, 0 ALPHA_FRINGE, 0 neon slop**.  
> **Nguồn sự thật:** `GDD.md v1.1` (1 Hành tinh · 6 Biomes · 21 Tài nguyên cơ bản / 54 Tài nguyên · 8 nhóm / 74 mã GDD / **81 biến thể thực tế** · 3 Lớp vận chuyển + Fog of War · `PlayerDrone` hỗ trợ chiến đấu `CAN_ATTACK = true`) · `contracts/ENGINE_SPEC.md` · `qa-reports/ui-audit-vs-references.md` §5.  
> **Đối tượng sử dụng:** Phòng 4 (`src/render/`, `src/ui/`), Phòng 5 (`assets/`, `tools/blender_forge/`), Phòng 6 (kiểm thử hiển thị).

---

## 0. CHUẨN `ART LOCK` v5.1 — Crisp Earthy Pixel-Diorama (`ED-04` → Chặng 2)

### 0.1. Tham số Kỹ thuật Bất biến (`0% Blur · 0 ALPHA_FRINGE`)
| Tham số | Giá trị khóa `v5.1` | Ghi chú |
|---|---|---|
| **Mật độ & Lọc ảnh** | **`64×64 px/ô`** (`TEX_DENSITY_SCALE = 2.0`) · **`Nearest-Neighbor`** | Bảo toàn `TILE_SIZE = 32.0` world units; `default_texture_filter = 0`; cấm `LINEAR` blur |
| **Supersample Blender → Pixel** | Cycles OptiX **`192 px/ô` (`3×`)** → **`BOX` downsample** → **Snap core** | Ánh sáng ấm tự nhiên (Sun vàng kem `#FFF0D4` NW `315°`, Sky fill `#8DA4BA`, Bounce `#D9C7A3`) |
| **Dithering** | **Bayer `4×4` có trật tự (chỉ cho world sprites/terrain)** | Địa hình/mỏ nền `0.18–0.22`, công trình `0.10–0.14`, icon/belt `0.06–0.10`; **CẤM Bayer trong vùng co giãn 9-slice UI** |
| **Viền Pixel (Anuken style)** | **`1px` color-matched dark outline** (kéo về `#1B1E23`, **CẤM `#000000` tinh**) | **BẬT:** `C1, K1, M1, W1, player_drone, V4..V7, V9, props, 7 cluster deposits, icons` · **TẮT:** `V1`, `V1_tread_*`, `V8b`, `T1b_atlas`, `gravel_road_atlas`, `biome_*`, `water_*`, `12 full-bleed beds` |
| **Alpha & Phát sáng** | **Binary alpha (`a < 128 → 0`, `>= 128 → 255`)** · Emissive **`<= 5.0%`** | Bảo đảm tuyệt đối **`0 ALPHA_FRINGE`** & `assets/ <= 45.0 MB` |
| **HDR Bloom An Toàn** | `hdr_2d = true`, **`glow_hdr_threshold = 1.32`**, **`glow_intensity = 0.22`**, **`glow_bloom = 0.03`** | Emissive tint `1.12`; giữ toàn bộ UI LDR (`<= 1.0`) sắc nét; QA screenshot phải qua `linear_to_srgb()` khi `hdr_2d = true` |
| **Kích thước Sprite** | `1×1=64` · `2×2=128` · `3×3=192` · `4×4=256` · `5×5=320` (`C1`) | `W1_turret = 40×40` · `player_drone = 44×44` · UI icon = `64×64` · Belt icon = `28×28` |
| **Mỏ Tài nguyên (`19/19`)** | **100% `64×64` crisp pixel-clusters** | 12 nền khoáng liền mạch (`stone, iron_ore, copper_ore, coal, clay, sand, salt, sulfur, lead_ore, tin_ore, limestone, ice`) + 7 cụm 3D trong suốt (`wood, plant_fiber, resin, seeds, algae, crude_oil, natural_gas`) |
| **Mạng nối & Atlas** | `V1` 6 dáng + `V1_dock` + **6× 8f (`512×64`)** · `V8b` 6 dáng + `V9` | `T1b_atlas.png` & `gravel_road_atlas.png`: **`256×256`** (16 ô `64×64` bitmask `0..15`) |
| **Pipeline & Kiểm định** | `tools/blender_forge/{earthy_palette,earthy_materials,earthy_deposits,postprocess_pixel,gen_earthy_ui,render_earthy}.py` | `python tests/validate_visuals.py --scope art_lock_earthy` + Preview `qa-reports/previews/` |

### 0.2. Bảng Màu Earthy Tactical (`57` Màu Duy Nhất / `10` Dải Giá trị — `earthy_palette.py`)
| Dải màu (Ramp) | Hex sáng dần (Tối → Sáng) | Vai trò chính |
|---|---|---|
| **Mossy Olive** | `#242E20` `#34422C` `#4A583E` `#5D6B4E` `#788565` `#94A07E` | `plains_forest`, cây `wood`, tán lá, tường/rêu |
| **Stone Gray** | `#1D2126` `#2F343A` `#464E56` `#5E666E` `#7B838A` `#9BA2A8` `#BABDBB` | `rocky_hills`, `stone`, `T1b`, nền/viền UI đá, `K1/W1` giáp |
| **Terracotta / Copper** | `#3B231B` `#5C3427` `#8A4E38` `#AD6B4B` `#C88A65` `#D9AA88` | Lò `M1`, `clay`, `copper_ore`, gỉ `iron_ore` |
| **Warm Timber** | `#281E17` `#423024` `#5E4532` `#7D5E43` `#9C7B5A` `#BA9A76` | Băng chuyền `V1` khung gỗ-đồng, thân cây, kết cấu `T0`, nền nhấn tối |
| **Deep Slate Blue** | `#121A24` `#1E2E3E` `#223C4D` `#365569` `#4B758A` `#6B94A6` `#91B3BE` | Nước, bờ hồ, ống kính `V8b`, `ice`, `lead_ore`, `natural_gas` |
| **Burnished Brass** | `#423217` `#6D5224` `#9B7534` `#C69B53` `#DEB86E` `#EBD296` | Điểm nhấn UI chọn/modal/active, `K1`, `V9` van đồng thau, bu-lông, `C1` |
| **Parchment / Sand** | `#6F624E` `#8F7E64` `#B09F83` `#CFC2A8` `#EAE5DA` | `sand`, `salt`, `limestone`, đá đẽo `C1`, chữ UI chính |
| **Ember / Hazard** | `#5C221A` `#8C3426` `#C95B4E` `#E68B3A` `#F0C05A` | Lửa lò `M1`, `W1` oxide crimson, `resin`, cảnh báo |
| **Charcoal / Coal** | `#121519` `#1B1E23` `#262A30` `#363B42` | Nền UI tối, `coal`, `crude_oil`, sắt rèn, viền pixel ấm (KHÔNG `#000000`) |
| **Muted Bio / Sulfur** | `#324234` `#4D6644` `#6B9E68` `#94913B` `#C4B84D` | `plant_fiber`, `algae`, `seeds`, `sulfur` |

### 0.3. Bảng 9-Slice UI Đá & Đồng Thau (`assets/ui/*.png` — `64×64 RGBA8`, `NINE_SLICE_MARGIN = 6.0`)
- **Quy tắc hình học bất biến:** Lõi co giãn `[6..57]×[6..57]` là màu phẳng đơn sắc (**xóa sạch dải Bayer & chấm `y=3`**), toàn bộ đường vát góc và L-notch nằm gọn trong `0..5px` và `58..63px` để kéo giãn không méo với **`NINE_SLICE_MARGIN = 6.0`**. `100%` pixel thuộc `earthy_palette.py`, `0 ALPHA_FRINGE`, mỗi tệp `>= 4` màu.
- **Phân tầng rõ viền đá vs đồng thau (hết Box Soup):**

| Tên tệp (`assets/ui/`) | Vai trò | Lõi `[6..57]` | Viền & Điểm nhấn góc (`<= 5px`) | Đồng thau |
|---|---|---|---|---|
| `panel_cyber.png` | Panel nền chính (`HUD`, `BuildBar`, `Minimap`, `MainMenu`) | `#1B1E23` | Viền ngoài `#121519`, vát trên-trái `#363B42`, dưới-phải `#262A30`, lót trong `#1D2126` | **0%** |
| `panel_cyber_elevated.png` | Modal nổi, `Tooltip`, `Popover` | `#262A30` | Viền đá `#464E56` / `#2F343A` / `#1D2126`, chỉ thêm **L-notch góc `<= 5px`** | Trầm `#9B7534` / `#C69B53` |
| `card_cyber.png` | Ô slot chìm (`BuildBar`, kho, hộp con) | `#121519` | Viền đá mảnh `#262A30` / `#1D2126` / `#1B1E23` | **0%, 0 đinh tán** |
| `card_cyber_selected.png` | Thẻ công trình đang chọn | `#262A30` | Viền đồng thau `#6D5224` / `#C69B53` / `#DEB86E` + góc `#EBD296` | Sáng (chỉ thẻ chọn) |
| `btn_cyber_normal.png` | Nút bấm mặc định | `#262A30` | Viền đá `#121519` / `#464E56` / `#363B42` / `#1D2126` | **0%** |
| `btn_cyber_hover.png` | Nút khi rê chuột | `#2F343A` | Viền đá sáng `#5E666E` / `#464E56` + góc `<= 5px` `#C69B53` | Chỉ góc `<= 5px` |
| `btn_cyber_active.png` | Nút đang bật / nhấn | `#423217` *(>8:1 AAA với `#EAE5DA`)* | Viền đồng thau `#DEB86E` / `#C69B53`, lót trong `#281E17`, góc `#EBD296` | Toàn viền + lõi đồng tối |

> **Ghi chú lưu trữ phiên bản cũ (ĐÃ THAY THẾ BỞI `v5.1`):** Các chuẩn `v3.0 Tactical Neo-Cyber` (`LINEAR_WITH_MIPMAPS`, `80/15/5`, token `#121821`/`#56CCF2`, `glow 1.15/0.45`) và `v4.0 Ultra-HD` (`128×128 px/ô`, `4×` POT) đã được đóng lưu trữ và thay thế hoàn toàn bởi `v5.1 Crisp Earthy Pixel-Diorama` (`64×64 px/ô`, `Nearest-Neighbor`, `57` màu). Mọi mã nguồn, asset và QA đều tuân thủ `v5.1`.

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
| **Vật phẩm trên băng chuyền (`_belt.png`)** | **`28×28 px`** | Tâm giữa (`14, 14`), gọn trong lòng rãnh `V1`, viền `#1B1E23` `1px` |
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

## 2. Hệ thống UI, Token Màu Earthy Tactical `v5.1` & Hybrid StyleBox

### 2.1. Bảng Token Màu `v5.1` (sRGB chuẩn WCAG 2.1 AA/AAA)

| Token (`ui_theme.gd`) | Hex / RGBA | Vai trò hiển thị | Tương phản trên `S1 (#1B1E23)` / `S2 (#252A31)` |
|---|---|---|---:|
| `COL_BG_BACKDROP` | `#121519` | Nền phủ sâu nhất khi mở Modal / Pause | — |
| `COL_BG_SLOT` (`S0`) | `#15191E` | Lõi thẻ `BuildBar`, ô nhập liệu, hộp con không viền sáng | `14.1:1` (với `#EAE5DA`) |
| `COL_BG_PANEL` (`S1`) | `Color("#1B1E23", 0.95)` | Nền chính HUD, BuildBar, Inspector, Minimap, Menu | `13.1:1` (với `#EAE5DA`) |
| `COL_BG_ELEVATED` (`S2`) | `#252A31` | Card nổi, nút mặc định, Tooltip, Popover | `11.1:1` (với `#EAE5DA`) |
| `COL_BG_HOVER` (`S3`) | `#313740` | Hover nút & hàng danh sách | `9.2:1` (với `#EAE5DA`) |
| `COL_BORDER` | `#3A414A` | **Viền đá xám mặc định (`1px`)** — thay thế viền đồng thau đại trà | — |
| `COL_BORDER_TECH` | `#4D5560` | Đường kẻ chia vùng `1px` | — |
| `COL_FOCUS` | `#C69B53` | **Đồng thau đánh bóng** (chỉ cho viền chọn / modal / active) | `5.7:1` trên `S1` (large/border) |
| `COL_FOCUS_LIGHT` | `#DEB86E` | Chữ nhấn đồng thau sáng (`tooltip_meta`, tiêu đề `MInd`) | **`7.6:1` trên `S2`** (AAA) |
| `COL_TEXT_PRIMARY` | `#EAE5DA` | Giấy da sáng — chữ chính | `11.1–14.1:1` (AAA) |
| `COL_TEXT_SECONDARY` | `#C2BCB0` | Đá ấm sáng — chữ phụ | `8.5:1` trên `S1` (AAA) |
| `COL_TEXT_MUTED` | `#9A9486` | Vải lanh trầm — phím tắt, meta, hàng `= 0`, disabled | **`4.75:1` trên `S2`** (AA) |
| `COL_OK` / `COL_OK_TEXT` | `#6B9E68` / `#84B880` | Viền/nền Primary CTA (`#354C32`) & chữ xanh đạt AA | **`6.5:1` trên `S2`** (AA+) |
| `COL_WARN` | `#D69F4C` | Cảnh báo `SỤT ÁP`, `Hướng`, node đã hé lộ | `6.8:1` trên `S2` (AA+) |
| `COL_ERR` / `COL_ERR_TEXT` | `#C95B4E` / `#E58577` | Viền/icon lỗi (`COL_ERR`) & chữ lỗi (`COL_ERR_TEXT`) | **`5.4:1` trên `S2`** (AA) |
| `COL_FLUID` / `COL_FLUID_TEXT` | `#4B93B5` / `#8ED0EE` | Thanh/viền Ống & Pause (`COL_FLUID`); chữ `Quân` & `TẠM DỪNG` (`#8ED0EE`) | **`8.9:1` trên `S0/S1`** (AAA) |

### 2.2. Quy tắc Dùng Viền Đồng Thau & Hybrid `StyleBoxFlat` vs `StyleBoxTexture`

| Đối tượng UI | Cơ chế StyleBox (`v5.1` Hybrid) | Quy tắc viền `#C69B53` |
|---|---|---|
| **Khung lớn `>= 28px`** (`MainMenu`, `HUD` clusters, `BuildBar`, `Minimap`, `Inspector`, `Modals`, `Tooltip`) | `StyleBoxTexture` (`assets/ui/*.png` mới, **`NINE_SLICE_MARGIN = 6.0`**, lõi phẳng `[6..57]`) | **KHÔNG** vẽ `#C69B53` trên `HUD`, `BuildBar`, `Minimap` thu gọn (chỉ viền đá `#3A414A 1px`). Chỉ vẽ điểm nhấn góc `<= 5px` trên Modal nổi (`panel_cyber_elevated.png`). |
| **Widget `< 28px` & Control đặc biệt** (`BuildBar` tabs `22px`, `HUD` nút `26px`, nút `22×22`, `HSlider`, `CheckBox`, `ScrollBar`, `ProgressBar`) | **BẮT BUỘC `StyleBoxFlat` pixel-crisp** (`anti_aliasing = false`, viền `1–2px`) — **cấm** dùng 9-slice margin `6–10px` | Chỉ dùng `#C69B53` cho Primary CTA, gạch chân `2px` tab đang chọn, hoặc Hover/Selected. |
| **Thẻ công trình `BuildBar` (`64×60`)** | `card_cyber.png` (nền `S0 #121519` phẳng, 0 đồng thau); `card_cyber_selected.png` cho ô chọn | **DUY NHẤT** thẻ đang chọn để đặt (`selected_building_id`) lên viền `#C69B53` `2px`; thẻ thiếu tài nguyên dùng badge `!` + chữ `#E58577`. |

### 2.3. Typography, Anti-Overflow & Tương tác
- **Font đóng gói (`assets/fonts/`, SIL OFL 1.1):** `BeVietnamPro-{Regular,SemiBold,Bold}.ttf` (nhãn tiếng Việt) và `JetBrainsMono-Medium.ttf` kèm `tabular-nums` cho số liệu (`kW`, `/s`, đếm ngược). Kèm `assets/fonts/OFL_LICENSE.txt`.
- **Thang chữ chuẩn:** Tiêu đề lớn `20px (700)` · Tiêu đề Panel `14px (600)` · Nội dung & Tooltip `13px (400)` · Nhãn nhỏ/Phím tắt **`>= 11px (600)`** (**cấm mọi `font_size < 11`**).
- **Ngôn ngữ & Ký hiệu:** 100% tiếng Việt sạch, **cấm emoji hệ điều hành (`⚡`, `⚔`, `⚙`) trên HUD/Inspector** (dùng icon vector/pixel hoặc nhãn chữ ngắn) và **cấm chữ debug kiểu `// SURVEY ACTIVE`, `COMMAND_CORE :: READY` trên `MainMenu`**.
- **Anti-Overflow & Chuyển động:** `min-h-0` / `min-w-0`, Tooltip `BuildBar` đặt `top_level = true`, `HUD_SystemPopover` không đè `Minimap`, `TechTreePanel` có backdrop mờ tối và gọn ở `1280×720`; motion `120–200ms` (tắt khi `prefers-reduced-motion`).
- **Tactical Pause (`Space`):** Viền màn hình `2px` màu `COL_FLUID` (`#4B93B5`, alpha `60%`) + huy hiệu **`TẠM DỪNG CHIẾN THUẬT`** chữ `#8ED0EE` (`> 8:1` AAA).

---

## 3. Bảng màu Địa hình 6 Vùng sinh thái (Biomes)

Nguyên tắc: Địa hình dùng tông trầm, độ tương phản nội bộ thấp (chênh lệch giữa 2 ô kề nhau `≤ 8%` sáng) để công trình và vật phẩm nhỏ luôn nổi bật tức thì.

| STT | Mã `id` (`data/biomes.json`) | Vùng sinh thái (GDD §2.2) | Milestone | Nền chính (Tile A/B) | Phụ / Bờ / Khe | Điểm nhấn Tài nguyên / Môi trường | Lưu ý Độ dễ đọc |
|---:|---|---|---|---|---|---|---|
| 1 | `plains_forest` | **Đồng bằng & Rừng** | M1 | `#4A583E` / `#5D6B4E` | Rừng `#34422C` · Sông `#223C4D` | Tán cây mềm `#34422C`, bờ sông `#6F624E` | Xanh rêu trầm — làm nổi Sắt/Đồng/Gỗ sáng |
| 2 | `rocky_hills` | **Đồi đá & Mỏ sâu** | M1 | `#464E56` / `#5E666E` | Sườn đá `#2F343A` · Khe `#1D2126` | Vân đá vôi/quặng ẩn nhẹ `#7B838A` | Xám đá vừa — tách khỏi công trình nhờ viền `#1B1E23` |
| 3 | `desert_salt_flats` | **Sa mạc & Hồ muối** | M2 | `#7D6B52` / `#8F7E64` | Hồ muối khô `#B09F83` | Gợn cát mềm `#6F624E` · Vũng dầu `#262A30` | Vàng cát trầm, muối nền màu ghi kem để Muối/Cát trên băng chuyền vẫn bật |
| 4 | `swamp_wetlands` | **Đầm lầy & Bờ ẩm** | M2 | `#324234` / `#4A583E` | Nước đầm `#1E2E3E` · Bùn `#423024` | Cụm tảo/rêu dịu `#4D6644` | Xanh rêu tối — làm nổi ống Nước & Băng chuyền gỗ/sắt |
| 5 | `volcanic_belt` | **Vành đai Núi lửa** | M2 | `#262A30` / `#3B231B` | Vỏ bazan `#423024` · Viền dung nham `#121519` | Hồ Dung nham `#C95B4E` → lõi `#F0C05A` | Bắt buộc viền bazan tối `3px` (`#121519`) tách khỏi cảnh báo đỏ |
| 6 | `polar_tundra` | **Vùng Cực lạnh** | M2 | `#4B758A` / `#6B94A6` | Khe băng sâu `#223C4D` | Tuyết nén `#91B3BE` (cấm `#FFFFFF` chói) | Giữ tương phản cho Băng, Thiếc, Muối và dây điện vàng |

- **Đường rải Sỏi (`gravel_road_atlas.png`, `+25%` tốc độ Robot):** Atlas `4×4` (`256×256 px`) sắc độ xám-cát trầm (`#5E666E` / `#6F624E`), hạt sỏi pixel thô gọn trong tâm ô, viền `0px` để không nhầm với băng chuyền `V1`.

---

## 4. Quy chuẩn 21 Tài nguyên Cơ bản & 54 Tài nguyên (Màu + Silhouette)

**Luật bất biến cho người mù màu & kích thước nhỏ (`28×28 px` belt / `64×64 px` UI):** Mọi tài nguyên đều có **viền tối `1px` (`#1B1E23`)** khi nằm trên băng chuyền, và **không 2 tài nguyên nào trùng cặp `(Tông màu + Hình dáng Silhouette)`**.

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
| **`UNEXPLORED = 0`** (Chưa khám phá) | Than sâu **`#121519` (`alpha 100%`)** + lưới trắc địa rất mờ | Ẩn hoàn toàn | Không có | Ẩn hoàn toàn | Viền chuyển bậc pixel dithered 1–2 tile |
| **`EXPLORED = 1`** (Đã từng qua) | Tối mờ lạnh **`#121A24` (`alpha 58%`)** | Hiện mờ để lập kế hoạch kéo mỏ | Hiện bóng tĩnh | **Ẩn hoàn toàn** (không lộ vị trí địch di chuyển) | Mềm 1 tile sang `VISIBLE` |
| **`VISIBLE = 2`** (Trong tầm nhìn sống) | Trong suốt **`alpha 0%`** | Sáng `100%` | Sáng `100%` | Sáng `100%` | — |

- **Hiệu ứng quét của `T5 Radar` (`2×2`):** Vòng tròn nét đứt mảnh **`#84B880` (`alpha 45%`)** khi đặt/chọn; tia quét xoay tròn mượt `360°` mỗi `3.0s` quét `alpha 18%` bên trong tầm nhìn Radar.

### 6.3. Ma trận Độ rõ (Alpha) cho 3 Chế độ Nhìn (Khớp `tasks/dept-04-ui-render.md`)

| Thành phần | Chế độ 1: Mặc định | Chế độ 2: Cầm Ống hoặc nhấn/giữ `Tab` (X-Ray Lớp 0) | Chế độ 3: Cầm Cột điện (`D2a`/`D2b`/`D4`) |
|---|---|---|---|
| **Địa hình (Z=00)** | `100%` | Giảm sáng (`60%`, phủ màn tối `#121519` 30%) | `85%` |
| **Lớp 0 — Ống lộ thiên** | `90%` (thấy màu chất lỏng êm) | **`100%` + viền sáng `1px` + mũi tên chảy + icon chất lỏng** | `35%` |
| **Lớp 0 — Ống nằm dưới Lớp 1** | **Bóng mờ `35%`** *(KHÔNG vẽ mũi tên để tránh rối mắt)* | **`100%` sắc nét hoàn toàn** *(nổi lên trên Lớp 1 mờ)* | `20%` |
| **Lớp 1 — Băng chuyền & Máy** | `100%` | **Giảm mờ theo `X-Ray dim = 0.15`..`0.40`** để soi ống xuyên nhà máy | `75%` |
| **Lớp 2 — Dây điện** | `65%` (`1px–1.5px` vàng `#F0C05A`, không che máy) | `20%` | **`100%` (`2px`) + vòng vùng phủ + mũi tên Diode `D4`** |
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

## 8. Quy ước Bàn giao Tài sản (`assets/`) & Phạm vi `ED-07`

- **Đặt tên tệp tài sản (`assets/`):** Bám sát `1:1` mã `id` trong `data/resources.json` (`54` tài nguyên) và `data/buildings.json` (`81` `building_id`, gồm 7 cặp biến thể đôi `V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`), lưu danh mục tại `assets/MANIFEST.json` và `assets/AUDIO_SPEC.md`:
  - `assets/icons/resources/<resource_id>.png` (`64×64 px`) & `<resource_id>_belt.png` (`28×28 px`)
  - `assets/icons/buildings/<building_id>.png` (`64×64 px`)
  - `assets/sprites/buildings/<building_id>_{idle,active,arrow,top,turret,emissive}.png` (`64/128/192/256/320 px`)
  - `assets/sprites/units/<unit_id>.png` (`17` units: `player_drone`, `R1..R6`, địch M1–M3, Boss)
  - `assets/tiles/{biome_*,deposit_*,water_*,prop_*,gravel_road_atlas}.png` (`64×64 px` / `256×256 px`)
  - `assets/ui/*.png` (`7` texture 9-slice `64×64 RGBA8`, `NINE_SLICE_MARGIN = 6.0`)
  - `assets/audio/{bgm/*.ogg,sfx/*.wav}` (nguồn CC0/tự tổng hợp tại `assets/LICENSES.md`, tổng `assets/ <= 45.0 MB`)
- **Trạng thái hiện tại (Chặng 2 `v5.1`):**
  - Đã hoàn tất chuẩn `ART LOCK v5.1` cho `19/19` mỏ `64×64`, các công trình/mạng nối Gate 0 (`C1, K1, M1, W1, V1, V4..V7, V8b, V9, T1b`, `player_drone`), `20` bộ icon tài nguyên + `12` icon công trình Earthy, và **7 texture 9-slice UI Chặng 2 sạch dải Bayer / phân tầng Đá vs Đồng thau**.
  - **Ticket `ED-07` độc lập:** Nâng cấp `69` icon công trình + `34` icon tài nguyên còn lại (bao gồm tăng tương phản `coal.png`) sang chuẩn `64×64` Earthy Tactical.

---

## 9. Chuẩn Đồ Họa Đa Lớp, HDR Bloom & Giao Diện Tinh Gọn (`v5.1`)

### 9.1. Kiến trúc Sprite 3 Lớp (Base / Animated Top / Emissive HDR)

| Lớp Sprite | Quy ước đặt tên | Nội dung & Chuẩn Pixel Art bắt buộc | Cách `renderer.gd` hiển thị |
|---|---|---|---|
| **Lớp 1: Base Hull** | `<id>_idle.png` | Thân công trình chuẩn `64×64 px/ô` với 4 mức sáng–tối theo hướng sáng `315°`, viền `#1B1E23` `1px` (với khối không nối liền), dither Bayer `4×4` tinh tế trên palette `57` màu. | Vẽ cố định tại `Z=30` (Lớp 1); không `return` sớm để luôn vẽ tiếp `_top` và `_emissive`. |
| **Lớp 2: Animated Top / Turret** | `<id>_top.png` *(pháo `W1–W9` dùng `<id>_turret.png`)* | Bộ phận chuyển động tách rời hoàn toàn trên nền trong suốt (`K1–K9` đầu khoan, `D1/D6` tuabin, `C1/D8` nắp lõi, `W1–W9` nòng pháo xoay `360°`). | Xoay/giật lùi mượt theo trạng thái `active` và tốc độ sản xuất thực. |
| **Lớp 3: HDR Glow Mask** | `<id>_emissive.png` | Nền trong suốt `100%`, diện tích phát sáng **`<= 5.0%`** (lõi `C1`, lửa lò `M1`, đèn `W1`, mắt/động cơ `player_drone`). | Vẽ tại pass `EmissiveZ45` với `BLEND_MODE_ADD` và tint `1.12`. |

- **Luật riêng cho Băng chuyền (`V1`, `V3`, `V12`):** Cấm vẽ chevron tĩnh vào `_idle.png`; dùng 6 dáng kết nối + dải 8 khung con lăn (`512×64 px`) để chạy hoạt ảnh hướng chuyển động sạch.

### 9.2. Bảng 6 Phom Dáng Công Trình (Silhouette-First)

| STT | Phom dáng (Silhouette) | Nhóm áp dụng | Đặc điểm hình khối & Đọc nhanh từ trên xuống |
|---:|---|---|---|
| 1 | **Pháo đài bát giác vát sâu** | `C1` (`5×5`), `W1–W9` (`1×1..3×3`) | 8 cạnh giáp tầng vát mép `45°`, hốc tròn chìm đặt lõi/ụ xoay ở tâm, 4 trụ gia cố góc |
| 2 | **Khung giàn hở 4 chân** | `K1–K9` (`2×2..3×3`) | Khung thép 4 chân neo góc nhìn xuyên thấy mỏ khoáng bên dưới, cụm `_top` xoay ở tâm |
| 3 | **Bồn trụ / Tháp tròn có cầu ống** | `M8` (`3×3`), `V10`, `D1`, `D7` | Thân trụ chuyển sáng theo chiều ngang, đai thép, cầu ống nối và kính đo mức lỏng |
| 4 | **Xưởng hộp vát góc lộ họng lửa/bể** | `M1–M16` (`2×2..3×3`) | Thân hộp vát góc, rãnh tản nhiệt, họng lửa (`M1/M3`) hoặc bể kính (`M5/M9`) lộ thiên |
| 5 | **Tường vát liền mạch & Băng chuyền rãnh sâu** | `T1a–T11`, `V1–V14` | Tường tự nối theo bitmask `4×4` (`256×256`); băng chuyền & ống có khớp nối khít cạnh |
| 6 | **Đơn vị cơ khí có cánh / xích / bóng đổ** | **17 units** (`player_drone`, `R1–R6`, Địch, Boss) | Tách rõ thân giáp, cánh quạt/xích/động cơ `_emissive` và bóng đổ tách lớp |

### 9.3. Thông số HDR Bloom An Toàn Cho UI (`project.godot` + `main.gd`)

| Tham số | Nơi cấu hình | Giá trị chuẩn `v5.1` | Tác dụng |
|---|---|---|---|
| `rendering/viewport/hdr_2d` | `project.godot` | **`true`** | Bật buffer HDR cho viewport 2D *(QA script chụp PNG phải gọi `linear_to_srgb()` trước `save_png()`)*. |
| `background_mode` | `WorldEnvironment` (`main.gd`) | **`BG_CANVAS`** | Giữ nền canvas 2D trực giao không bị skybox che. |
| `glow_enabled` | `WorldEnvironment` (`main.gd`) | **`true`** | Bật hậu kỳ Bloom dịu mắt (có nút tắt nhanh trong `SettingsModal`). |
| `glow_hdr_threshold` | `WorldEnvironment` (`main.gd`) | **`1.32`** | **Khóa an toàn:** Toàn bộ UI LDR (`<= 1.0`) không bị Bloom làm nhòe. |
| `glow_intensity` | `WorldEnvironment` (`main.gd`) | **`0.22`** | Quầng sáng vừa đủ sắc nét quanh lõi/lò/đèn tín hiệu. |
| `glow_bloom` | `WorldEnvironment` (`main.gd`) | **`0.03`** | Độ lan quầng sáng gọn, giữ tương phản pixel-diorama. |
| `glow_blend_mode` | `WorldEnvironment` (`main.gd`) | **`GLOW_BLEND_MODE_ADDITIVE`** | Cộng sáng sạch trên vùng `_emissive` (tint `1.12`). |

### 9.4. Ma trận HUD Tinh Gọn (5 Nút Cụm Phải · 0 Emoji)
- Cụm phải `hud.gd` giữ đúng **5 nút vuông** gọn (`26×26 px` dùng `StyleBoxFlat` sắc nét, `font_size >= 11`):

| Vị trí | Nhãn nút trên HUD | Phím tắt | Vai trò & Quy tắc |
|---:|---|---|---|
| 1 | **`CN`** | `T` | Mở Cây Công nghệ (**duy nhất tại HUD — cấm lặp nút `CN` trên `build_bar.gd`**) |
| 2 | **`Ống`** | `Tab` | Bật/tắt chế độ X-Ray soi ống Lớp 0 |
| 3 | **`Map`** | `M` | Mở/đóng bản đồ lớn toàn khu vực |
| 4 | **`||` / `▶`** | `Space` | Bật/tắt Tạm dừng Chiến thuật |
| 5 | **`Hệ`** *(cấm emoji `⚙`)* | — | Mở popover Hệ thống (dịch trái khỏi `Minimap`): **`Lưu`**, **`Cài đặt`**, **`Âm`**, **`Cam [V]`**, **`Menu [Esc]`** |
