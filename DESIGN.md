# DESIGN.md — Quy Chuẩn Mỹ Thuật, Màu Sắc & Độ Dễ Đọc 3 Lớp

> **Phiên bản:** **v1.2** (Cập nhật Visual Overhaul trên nền Checkpoint 0 `GDD.md v1.1`, `contracts/ENGINE_SPEC.md` & `contracts/SIM_API.md`) · **Sở hữu:** Phòng 5 (Art & Audio)  
> **Engine chuẩn:** **Godot 4.8 Stable** (`Typed GDScript`, `Nearest-Neighbor`, `32×32 px/ô`)  
> **Nguồn sự thật:** `GDD.md v1.1` (1 Hành tinh · 6 Biomes · 21 Tài nguyên cơ bản · 74 mã GDD / **81 biến thể thực tế** · 3 Lớp vận chuyển + Fog of War)  
> **Đối tượng sử dụng:** Phòng 4 (`src/render/`, `src/ui/`), Phòng 5 (`assets/`), Phòng 6 (kiểm thử hiển thị).

---

## 1. Bản sắc Thị giác Độc bản & Khung Kỹ thuật (Godot 4 + Pixel Art)

### 1.1. Định hướng Phong cách Chính thức (ĐÃ KHÓA Checkpoint 0)
- **Phong cách chính thức:** **2D Top-Down Tactical Industrial Pixel Art — Chia tỉ lệ linh hoạt kiểu Mindustry**.
  - Cụm pixel sắc nét (hard pixel clusters), bề mặt có chia mảng sáng–tối rõ ràng (tối đa 3–4 dải màu/vật liệu, cấm dither nhiễu hạt nặng gây rối mắt khi zoom), viền tối `1px` (`#0E131A`) tách hình khối dứt khoát trên mọi địa hình.
  - **100% độc bản:** Thiết kế cơ khí nặng kết hợp mã màu cảnh báo công nghiệp thực tế; không sao chép sprite, palette hay bố cục của game khác.
  - **Chống mờ pixel bắt buộc (`project.godot`):**
    - `rendering/textures/canvas_textures/default_texture_filter = 0` (**Nearest-Neighbor**, tắt mipmap & lọc tuyến tính).
    - `window/size/viewport_width = 1920`, `window/size/viewport_height = 1080`.
    - `window/stretch/mode = "canvas_items"`, `window/stretch/aspect = "expand"` (HUD sắc nét từ `1280×720` đến `2560×1080`).
    - Camera2D dùng bước zoom mượt hoặc bậc sạch, tránh rung giật pixel khi pan; mô phỏng chạy cố định **`SIM_TPS = 60` (`dt = 1.0 / 60.0`)**.

### 1.2. Bảng Kích thước Pixel Art Linh hoạt (Theo Nhóm Thực thể)

Không ép mọi thực thể vào chung 1 khung pixel cố định — mọi tài sản chia tỉ lệ đúng hình khối thực tế quanh đơn vị ô lưới cơ sở **`1 ô = 32×32 px`**:

| Nhóm thực thể | Kích thước canvas pixel (PNG RGBA) | Quy tắc neo (Pivot) & Ghi chú |
|---|---|---|
| **Tile địa hình (6 Biomes)** | **`32×32 px`** | Lặp liền mạch (seamless), kiểm thử ghép 3×3 không hở đường nối |
| **Vật phẩm trên băng chuyền** | **`10×10 px` → `14×14 px`** | Tâm giữa (`center`), vừa gọn trong lòng băng chuyền `32px`, viền tối `1px` |
| **Công trình `1×1`** (`V1, V3–V9, V11–V13, D2a, D4, T1a/b, T2–T4a/b, T6a, T7a, T8, T10a, W1, W2`) | **`32×32 px`** | Tâm giữa (`16, 16`); tường phủ ~`96%` ô để ghép liền mạch |
| **Công trình `2×2`** (`K1–K7, V2, V10, M1–M3, M5–M7, M9–M12, D1, D2b, D3, D5, T5, T6b, T7b, T9, T10b, W3–W8, R1, R2, R5`) | **`64×64 px`** | Tâm giữa (`32, 32`); tối đa 4 cổng `≤50%` cạnh |
| **Công trình `3×3`** (`K8, K9, V14, M4, M8, M13–M16, D6, D7, T11, W9, R3, R4`) | **`96×96 px`** | Tâm giữa (`48, 48`); `5–6` cổng hoặc `2–3` đầu ra |
| **Công trình `4×4`** (`D8, R6`) | **`128×128 px`** | Tâm giữa (`64, 64`); `6–8` cổng |
| **Công trình `5×5`** (`C1 Core`) | **`160×160 px`** | Tâm giữa (`80, 80`); `10–20` cổng (ghép `V14` mở rộng kho) |
| **Nòng pháo xoay (`W1–W9`)** | `20×20` (`W1`) · `36×36` (`W3–W8`) · `56×56` (`W9`) | Tách lớp riêng trên đế bát giác, pivot tại trục xoay tâm |
| **Drone người chơi (`PlayerDrone`)** | **`22×22 px`** | Bay Lớp 2; dáng thoi bo tròn + 2 càng tia đào/xây + nòng pháo xung nhẹ phía mũi |
| **Drone nhỏ (`R1` Đào/Xây · `R4` Bay/Chở)** | **`18×18 px`** (Chở hàng: **`24×24 px`**) | Bay Lớp 2; cánh quạt/động cơ đẩy góc rõ ràng |
| **Robot bộ binh (`R3` Súng/Giáp Bậc 1)** | **`20×20 px`** | Đi Lớp 1; chân/xích + 1 súng/khiên mặt trước |
| **Xe tăng / Tàu bay nâng cấp (`R6` Bậc 2–3)** | **`40×40 px`** | Bậc 2–3 to gấp đôi Bậc 1 để nhìn ra sức mạnh tức thì |
| **Địch thường (M1 → M3)** | **`16×16 px` → `32×32 px`** | Tông màu cảnh báo riêng (Đỏ thẫm `#C0392B` + Chitin tối `#2B1B24`) |
| **Boss cuối (M3)** | **`64×64 px` → `96×96 px`** | Giáp phân mảnh, lõi phát sáng cam-đỏ rõ trên nền mọi Biome |
| **Icon UI (HUD / Build Bar / Tech Tree)** | **`24×24 px` / `32×32 px`** | Xuất sạch trên nền trong suốt, sắc nét ở scale `1x`/`2x` |

### 1.3. Hệ trục Kỹ thuật Bất biến (Art Direction Axes)

| Trục | Quy chuẩn bắt buộc |
|---|---|
| **Góc nhìn (Camera)** | Top-Down trực giao (`90°`), có độ dày giả nhẹ hướng Tây-Bắc → Đông-Nam (`+1px X, +2px Y`) để công trình có khối mà không che ô băng chuyền kế bên. |
| **Hướng sáng** | Key light cố định từ **trên-trái (`315°`, `#FFF7E6` nhẹ)**; mảng trên-trái sáng hơn `+18%`, mảng dưới-phải tối hơn `-22%`. Không xoay hướng sáng khi xoay công trình (`R`). |
| **Độ dày viền (Outline)** | Địa hình: `0px` · Ống Lớp 0: `1px` · Công trình/Băng chuyền Lớp 1: **`1px` (`#0E131A`)** · Vật phẩm trên băng chuyền: **`1px` (`#0E131A`)** · Drone/Địch Lớp 2: `1px` + bóng đổ lệch xa. |
| **Phân tầng Sáng–Độ bão hòa (3-Band Law)** | **Tầng nền (6 Biomes):** Độ bão hòa thấp (`S ≤ 28%`), sáng trung bình-tối (`L* 22–46`).<br>**Tầng máy (Lớp 1):** Thân kim loại/bê tông trung tính (`S ≤ 18%`, `L* 35–58`), chỉ nhấn màu ở viền nhóm.<br>**Tầng tín hiệu (Vật phẩm, Ống, Đạn, Cảnh báo):** Độ bão hòa & sáng cao (`S 65–95%`, `L* 62–92`). |
| **Hệ tọa độ (`SIM_API.md`)** | Ô `Vector2i(x, y)` ↔ Thế giới `Vector2(x * 32.0, y * 32.0)` · Hướng: `0=EAST`, `1=SOUTH`, `2=WEST`, `3=NORTH`. |

---

## 2. Hệ thống UI, Typography & Kiểm chứng Tương phản WCAG AA

### 2.1. Bảng màu Giao diện (HUD, Thanh Xây dựng, Inspector)

Mọi tỷ lệ tương phản dưới đây đã được tính toán kiểm chứng trực tiếp theo công thức độ sáng tương đối **WCAG 2.1** trên cả 3 lớp nền tối (`#0E141C`, `#121821`, `#1A2330`). Tất cả đều đạt **AA (≥ 4.5:1)** hoặc **AAA (≥ 7.0:1)**:

| Token CSS / Theme | Hex | Vai trò hiển thị | Tương phản trên `#121821` | Tương phản trên `#1A2330` | Chuẩn |
|---|---|---|---:|---:|---|
| `--ui-bg-backdrop` | `#0B0F14` | Nền phủ khi Pause / Modal | — | — | Surface |
| `--ui-bg-panel` | `#121821` | Nền chính HUD, Build Bar, Inspector (`alpha 92%`) | — | — | Surface |
| `--ui-bg-elevated` | `#1A2330` | Card, Tab đang chọn, Tooltip | — | — | Surface |
| `--ui-bg-slot` | `#0E141C` | Ô chứa icon công trình / kho tài nguyên | — | — | Surface |
| `--ui-border-subtle` | `#2A3647` | Viền mảnh `1px` phân chia khung | — | — | Border |
| `--ui-border-focus` | `#56CCF2` | Viền `2px` mục đang chọn / focus bàn phím | `9.60:1` | `8.53:1` | AAA |
| `--ui-text-primary` | `#F1F5F9` | Tiêu đề, số liệu chính, tên công trình | `16.27:1` | `14.45:1` | AAA |
| `--ui-text-secondary` | `#A8B6C8` | Mô tả công thức, nhãn phụ, tooltip | `8.65:1` | `7.68:1` | AAA |
| `--ui-text-muted` | `#8294AA` | Phím tắt (`[R]`, `[Tab]`), đơn vị phụ | `5.74:1` | `5.10:1` | AA |
| `--status-ok` (`🟢`) | `#2ED573` | Điện đủ, đặt khối hợp lệ, đang sản xuất | `9.23:1` | `8.20:1` | AAA |
| `--status-warn` (`🟡`) | `#F5B73B` | Brownout, sắp đầy đầu ra, thiếu nhiên liệu | `9.95:1` | `8.83:1` | AAA |
| `--status-err-text` (`🔴`) | `#FF6B6B` | Chữ cảnh báo lỗi, thiếu tài nguyên, tắc máy | `6.42:1` | `5.70:1` | AA |
| `--status-err-icon` (`🔴`) | `#FF5252` | Icon cảnh báo, vùng đặt khối cấm, địch | `5.58:1` | `4.96:1` | AA |
| `--accent-power` (`⚡`) | `#FFE047` | Dây điện Lớp 2, thanh công suất kW | `13.58:1` | `12.06:1` | AAA |
| `--accent-fluid` (`💧`) | `#38BDF8` | Chế độ soi ống Lớp 0, lưu lượng lỏng | `8.32:1` | `7.39:1` | AAA |

### 2.2. Typography & Luật Bố cục UI (Dành cho Phòng 4)
- **Font chữ (Hỗ trợ đầy đủ dấu tiếng Việt):**
  - UI chính: `'Be Vietnam Pro', 'Inter', system-ui, sans-serif`
  - Số liệu, mã công trình (`M8`, `C1`), tốc độ (`12.5/s`, `450/600 kW`): `'JetBrains Mono', 'Cascadia Mono', monospace` kèm **`font-variant-numeric: tabular-nums`** (chống rung số khi tick 60 FPS).
- **Thang chữ chuẩn:** Tiêu đề Sóng/HUD lớn `20px (700)` · Tiêu đề Panel `14px (600)` · Nội dung & Tooltip `13px (400)` · Nhãn nhỏ/Phím tắt `11px (600)` *(cấm nhỏ hơn `11px`)*.
- **Luật Anti-Overflow & Tương tác:**
  - Mọi panel flex/grid dùng `min-h-0` và `min-w-0`, thanh hành động chốt ở đáy không bị cuộn mất; kiểm chứng sạch trên cả `1280×720` và `1920×1080`.
  - Mọi chuyển động UI (mở tab, hover nút, đổi chế độ `V5`/`D4`) nằm trong **`120ms–200ms`** (`cubic-bezier(0.2, 0.8, 0.2, 1)`), tắt hoàn toàn khi hệ thống bật `prefers-reduced-motion`.
  - **Tactical Pause (`Space`):** Viền màn hình hiện khung mảnh `2px` màu `--accent-fluid` (`#38BDF8`, alpha `60%`) + huy hiệu **`TẠM DỪNG CHIẾN THUẬT`** gọn ở mép trên để người chơi biết rõ thời gian đang dừng nhưng vẫn đặt/xem công trình được.

---

## 3. Bảng màu Địa hình 6 Vùng sinh thái (Biomes)

Nguyên tắc: Địa hình dùng tông trầm, độ tương phản nội bộ thấp (chênh lệch giữa 2 ô kề nhau `≤ 8%` sáng) để công trình và vật phẩm nhỏ luôn nổi bật tức thì.

| STT | Mã `id` (`data/biomes.json`) | Vùng sinh thái (GDD §2.2) | Milestone | Nền chính (Tile A/B) | Phụ / Bờ / Khe | Điểm nhấn Tài nguyên / Môi trường | Lưu ý Độ dễ đọc |
|---:|---|---|---|---|---|---|---|
| 1 | `plains_forest` | **Đồng bằng & Rừng** | M1 | `#4A5943` / `#55664C` | Rừng `#3B4A37` · Sông `#2C5970` | Tán cây mềm `#3E5C3A`, bờ sông `#6E6957` | Xanh ô-liu trầm — làm nổi Sắt/Đồng/Gỗ sáng |
| 2 | `rocky_hills` | **Đồi đá & Mỏ sâu** | M1 | `#4C515A` / `#5A606B` | Sườn đá `#393E46` · Khe `#2C3038` | Vân đá vôi/quặng ẩn nhẹ `#6F7682` | Xám đá lạnh vừa — tránh trùng Đá/Thép nhờ viền tối công trình |
| 3 | `desert_salt_flats` | **Sa mạc & Hồ muối** | M2 | `#7D6B52` / `#8C795E` | Hồ muối khô `#9E998C` | Gợn cát mềm `#6E5D46` · Vũng dầu `#221D28` | Vàng cát trầm, muối nền màu ghi kem (không trắng tinh) để Muối/Cát trên băng chuyền vẫn bật |
| 4 | `swamp_wetlands` | **Đầm lầy & Bờ ẩm** | M2 | `#374B45` / `#425850` | Nước đầm `#29403C` · Bùn `#4D483C` | Cụm tảo/rêu phát sáng dịu `#2B7A69` | Xanh rêu tối — làm nổi ống Nước & Băng chuyền gỗ/sắt |
| 5 | `volcanic_belt` | **Vành đai Núi lửa** | M2 | `#2E2A2D` / `#3B3438` | Vỏ bazan `#4A3F40` · Viền dung nham `#1A1416` | Hồ Dung nham `#D94E1F` → lõi `#FF9A2E` | Hồ Dung nham bắt buộc có bờ đen `3px` (`#1A1416`) tách biệt khỏi cảnh báo `🔴` |
| 6 | `polar_tundra` | **Vùng Cực lạnh** | M2 | `#6C7E8C` / `#7C8F9E` | Khe băng sâu `#4B6173` | Tuyết nén `#8CA0AE` (không dùng `#FFFFFF`) | Cấm dùng nền tuyết trắng chói để giữ tương phản cho Băng, Thiếc, Muối và dây điện vàng |

- **Đường rải Sỏi (`+25%` tốc độ Robot):** Lớp decal bán trong suốt màu `#888E96` có hạt sỏi rải gọn trong tâm ô, viền mờ `0px` để không nhầm với băng chuyền `V1`.

---

## 4. Quy chuẩn 21 Tài nguyên Cơ bản & Chống Nhầm lẫn (Màu + Silhouette)

**Luật bất biến cho người mù màu & kích thước nhỏ (`12×12 px`):** Mọi tài nguyên đều có **viền tối `1.5px` (`#0E131A`)** khi nằm trên băng chuyền, và **không 2 tài nguyên nào trùng cặp `(Tông màu + Hình dáng Silhouette)`**.

### 4.1. Danh mục Đầy đủ 21 Tài nguyên Cơ bản (Khớp 100% GDD §2.1)

| STT | Mã `id` (`data/resources.json`) | Nhóm | Tài nguyên cơ bản | Lớp | Màu chính | Màu nhấn | Hình dáng Silhouette (`12×12 px`) | Hoa văn trong Ống (Chỉ Lớp 0) |
|---:|---|---|---|---|---|---|---|---|
| 1 | `stone` | Khoáng | **Đá (Stone)** | L1 | `#9AA0A6` | `#6E747B` | Tảng ngũ giác thô gồ ghề (1 khối lớn) | — |
| 2 | `clay` | Khoáng | **Đất sét (Clay)** | L1 | `#C47A53` | `#8F5134` | Ụ đất bo tròn mềm, có 2 gờ ngang | — |
| 3 | `sand` | Khoáng | **Cát (Sand)** | L1 | `#E6C87C` | `#B8964B` | Đống hạt tam giác đáy cong + 3 chấm đỉnh | — |
| 4 | `limestone` | Khoáng | **Đá vôi (Limestone)** | L1 | `#DDD8C4` | `#ABA58E` | 2 phiến đá dẹt xếp lớp nằm ngang | — |
| 5 | `coal` | Khoáng | **Than đá (Coal)** | L1 | `#262A30` | `#5A6473` | Khối thoi sắc cạnh, có vết vát phản sáng | — |
| 6 | `iron_ore` | Khoáng | **Quặng Sắt (Iron Ore)** | L1 | `#B86B4B` | `#6D737C` | Cụm 2 mảnh quặng hình chữ V sắc, vân gỉ sắt | — |
| 7 | `copper_ore` | Khoáng | **Quặng Đồng (Copper Ore)** | L1 | `#E87A3E` | `#4FB286` | Tinh thể phân nhánh chữ Y + đốm đồng xanh | — |
| 8 | `tin_ore` | Khoáng | **Quặng Thiếc (Tin Ore)** | L1 | `#DDE6EE` | `#9BB3C7` | **Cụm 3 viên sỏi tròn sáng** chụm chặt | — |
| 9 | `lead_ore` | Khoáng | **Quặng Chì (Lead Ore)** | L1 | `#5A5475` | `#8D84B3` | **1 khối lập phương dày, nặng**, vát góc phải dưới | — |
| 10 | `salt` | Khoáng | **Muối (Salt)** | L1 | `#F7FBFF` | `#BCE6F5` | **2 tinh thể hình thoi nghiêng** trong mờ | — |
| 11 | `sulfur` | Khoáng | **Lưu huỳnh (Sulfur)** | L1 | `#E8D92A` | `#B59F10` | **Vương miện 3 gai nhọn** chỉa chéo lên phải | — |
| 12 | `wood` | Hữu cơ | **Gỗ (Wood)** | L1 | `#8C5832` | `#D4A373` | **Khúc gỗ trụ ngang**, lộ vòng tuổi tròn 1 đầu | — |
| 13 | `plant_fiber` | Hữu cơ | **Cỏ / Sợi cây (Plant Fiber)** | L1 | `#6CC24A` | `#3D8B2A` | **Bó 3 lá cỏ bó eo giữa** (hình quạt X) | — |
| 14 | `resin` | Hữu cơ | **Nhựa cây (Resin)** | L1 | `#E8921F` | `#FFD580` | **Giọt nhựa dẹt đáy**, ánh hổ phách + bọt sáng | — |
| 15 | `seeds` | Hữu cơ | **Hạt giống (Seeds)** | L1 | `#C5D86D` | `#5A7D32` | **2 hạt bầu dục nghiêng đôi**, đầu có mầm xanh | — |
| 16 | `algae` | Hữu cơ | **Rêu / Nấm / Tảo (Algae)** | L1 | `#1FB89A` | `#0F6E5C` | **Chùm 3 thùy hữu cơ uốn lượn** (tán nấm/tảo) | — |
| 17 | `water` | Lỏng/Khí | **Nước (Water)** | L0 | `#2FA8FF` | `#A6DCFF` | **Giọt nước trơn cổ điển** (1 giọt đơn) | Sóng song song mềm (`≈≈`) |
| 18 | `ice` | Lỏng/Khí | **Băng / Tuyết (Ice)** | L1 | `#B8EEFF` | `#FFFFFF` | **Lăng trụ lục giác sắc**, sọc phản sáng chéo | — *(Rắn trên Lớp 1)* |
| 19 | `crude_oil` | Lỏng/Khí | **Dầu thô (Crude Oil)** | L0 | `#2A2333` | `#74548F` | **Khối giọt nặng bẹt đáy đôi**, ánh tím đen | Giọt đặc chậm (`● ● ●`) |
| 20 | `natural_gas` | Lỏng/Khí | **Khí tự nhiên (Natural Gas)** | L0 | `#C084FC` | `#F3E8FF` | **3 dải khói chữ S bay lên** | Chấm bọt nổi (`° ° °`) |
| 21 | `lava` | Lỏng/Khí | **Dung nham (Lava)** | L0 | `#FF4D1A` | `#FFD23F` | **Sóng dung nham sôi + 2 tia lửa bay lên** | Nhịp sáng rực viền đen |

### 4.2. Kiểm chứng Chống Nhầm lẫn cho 4 Cặp/Nhóm Nhạy cảm Nhất

| Nhóm dễ nhầm | Thành phần | Tách biệt Màu sắc (Hue + Luma) | Tách biệt Silhouette (`12×12 px`) | Tách biệt Lớp / Hoa văn Ống |
|---|---|---|---|---|
| **Sắt vs Thép** | `Quặng Sắt` · `Sắt thỏi` · `Thép` | Gỉ nâu `#B86B4B` · Bạc sáng `#CBD5E1` · Xanh thép tối `#5B7083` | Cụm V thô · **Thỏi hình thang dẹt** · **Dầm chữ I / chữ H** | Cả 3 đều L1 — nhìn hình chữ I biết ngay `Thép` kể cả khi chuyển ảnh đen trắng |
| **Thiếc vs Chì** | `Quặng Thiếc/Thỏi` vs `Quặng Chì/Thỏi` | Trắng bạc lạnh `#DDE6EE` (sáng) vs Tím than nặng `#5A5475` (tối) | **3 viên tròn nhỏ / thanh đôi mảnh** vs **1 khối vuông dày nặng / gạch khía** | Khác cả độ sáng, sắc độ lẫn hình khối — miễn nhiễm hoàn toàn với mù màu |
| **Nước vs Làm mát** | `Nước` vs `Chất làm mát` | Xanh dương biển `#2FA8FF` vs Xanh ngọc băng phát sáng `#38F2D6` | **Giọt nước trơn** vs **Bông tuyết 6 cánh / lục giác lạnh** | Ống Nước chạy sóng (`≈≈`); ống Làm mát chạy mũi tên băng trắng (`>>>`) |
| **Bộ 3 Hóa dầu** | `Dầu thô` · `Nhiên liệu lỏng` · `Dầu bôi trơn` | Đen tím `#2A2333` · Đỏ cam lửa `#FF6B2B` · Vàng ô-liu kim loại `#B5C43B` | **Giọt nặng đáy đôi** · **Giọt hình ngọn lửa** · **Giọt nằm trong vòng bánh răng** | Ống Dầu thô: chấm đặc chậm (`●`); Nhiên liệu: vệt nhanh (`—`); Bôi trơn: sọc bóng chéo (`///`) |

### 4.3. Chuẩn Màu & Silhouette Nhóm Vật phẩm Chế biến Chính (T1–T3)
Để đồng bộ toàn chuỗi sản xuất (Phòng 4 & 5 dùng chung):
- **Vật liệu xây dựng & Luyện kim:** `Sỏi` (`#8E959E`, 4 hạt đa giác nhỏ) · `Gạch` (`#C95D42`, viên gạch chữ nhật có lỗ) · `Thủy tinh` (`#D8F3FF`, tấm kính vuông có 2 vạch chéo trắng) · `Xi măng` (`#B5B9BD`, bao/túi vuông buộc miệng) · `Than củi` (`#3B3532`, thanh trụ cháy có tia cam) · `Đồng thỏi` (`#F08A4B`, thỏi thang cam) · `Dây đồng` (`#FF9F5A`, cuộn dây tròn rỗng giữa) · `Bê tông` (`#98A0A8`, khối chữ nhật vát cạnh có 2 thanh cốt thép lòi) · `Đồng thanh` (`#C99A4E`, bánh răng/thỏi vàng đồng) · `Silicon` (`#6D83A3`, đĩa wafer tròn ánh xanh lục lam).
- **Hóa chất & Hữu cơ:** `Nhựa` (`#E2E8F0`, 3 hạt pellet nhựa bo tròn ánh trắng) · `Axit` (`#76FF03`, tam giác nhỏ giọt ăn mòn phát sáng) · `Hóa chất điện phân` (`#F43F9E`, hình thoi ion hồng rực có dấu `+`) · `Ắc quy` (`#22C55E` + cực `#FFE047`, khối pin đứng có 2 cực đầu) · `Cao su tự nhiên/tổng hợp` (`#3F4652`, vòng đai tròn dày) · `Sinh khối` (`#529E3B`, khối kiện ép vuông có dây buộc) · `Vải sợi` (`#E5D4B3`, cuộn vải đan chéo) · `Composite nhẹ` (`#4F8699`, tấm lục giác vân caro chéo) · `Bảng mạch` (`#16A34A` + mạch `#FACC15`, bảng vuông có chân đồng) · `Thuốc súng/nổ` (`#EF4444`, thỏi thuốc nổ trụ đỏ bọc đai đen).
- **4 Sản phẩm Hội tụ T3 (Nổi bật nhất trên băng chuyền):**
  1. `Vi mạch điều khiển`: `#06B6D4` lõi `#F8FAFC` — chip vuông có 8 chân vàng bao quanh.
  2. `Khung siêu bền`: `#64748B` lõi `#38BDF8` — khung chữ X gia cường 4 góc.
  3. `Lõi năng lượng`: `#FFE047` lõi `#FFFFFF` — quả cầu năng lượng bọc vòng tròn đen.
  4. `Đạn / Vũ khí hạng nặng`: `#FF4D4F` mũi `#F5B73B` — đầu đạn tên lửa chéo góc `45°`.

---

## 5. Ngôn ngữ Hình khối 8 Nhóm Công trình, 4 Tầng & 7 Cặp Biến thể Đôi (81 Khối)

### 5.1. Tiến hóa Vật liệu theo Tầng (`T0 → T3`)
Người chơi nhìn lướt qua là biết ngay công trình thuộc Tầng nào:
- **T0 (Thô sơ — Không cần điện):** Gỗ ván `#7C5338` + Đá ghép `#70757D` + đai sắt tán đinh.
- **T1 (Công nghiệp cơ bản):** Gạch nung `#8A4B3C` + Thép xám `#596573` + ống đồng `#B87344`.
- **T2 (Công nghiệp nặng):** Bê tông cốt thép `#7A828C` + Thép đen `#3D4856` + vạch an toàn vàng/đen + đồng hồ kính.
- **T3 (Công nghệ cao):** Hợp kim titan tối `#2E3947` + Giáp trắng bạc `#C7D2DF` + ống dẫn làm mát phát sáng `#38F2D6`.

### 5.2. Đặc trưng Hình dáng của 8 Nhóm (`C, K, V, M, D, T, W, R`)

| Nhóm | Mã GDD | Màu viền nhóm | Đặc trưng Silhouette từ trên xuống | Yêu cầu Hoạt ảnh (Task 5.3) |
|---|---|---|---|---|
| **Trung tâm** | `C1` (`5×5`) | `#38BDF8` | Pháo đài bát giác lớn, lõi năng lượng nhấp nháy ở tâm, 20 khe nhận hàng rõ trên 4 vách | Nhịp sáng lõi chậm (2s) |
| **Khai thác** | `K1–K9` (`2×2..3×3`) | `#E5A93C` | Khung 4 chân mở góc (nhìn xuyên xuống thấy mỏ khoáng) + đầu khoan/pít-tông/cánh gặt ở tâm | Xoay đầu khoan / giật pít-tông theo tốc độ thực |
| **Vận chuyển** | `V1–V14` (`1×1..3×3`) | `#7A93AC` | Profile thấp nhất Lớp 1; Băng chuyền có vạch mũi tên chạy liên tục; Ống có thân tròn bóng kính | Vạch băng chuyền & dòng chảy ống chạy theo đúng tốc độ |
| **Chế biến** | `M1–M16` (`2×2..3×3`) | `#E87A3E` / `#2BBBAD` | Thân hộp cơ khí kín có **tâm chức năng lộ thiên** (vỉ lửa lò, thùng trộn, tháp chưng cất 3 tầng `M8`, bể kính `M5`) | Ánh lửa lò / bọt hóa chất / cuộn làm mát bật khi `active` |
| **Điện lực** | `D1–D8` (`1×1..4×4`) | `#FFE047` | Cuộn dây đồng lộ rõ, cánh tuabin, sứ cách điện, vòng phát sáng vàng điện; `D8` có vòng lõi lớn | Tuabin quay; `D8` đổi vòng `Cyan → Vàng → Đỏ chớp` khi quá nhiệt |
| **Tường & Thủ** | `T1–T11` (`1×1..3×3`) | `#94A3B8` | Khối đặc vát mép phủ `96%` ô để ghép tường liền mạch không hở khe; `T8` có vòm hầm luồn ống/băng | `T3` mở trượt; `T5` quét radar; `T11` vòm lục giác bán trong suốt |
| **Tháp pháo** | `W1–W9` (`1×1..3×3`) | `#E64B4B` | Đế bát giác cố định + **nòng pháo/ụ xoay `360°` tách riêng lớp trên** (nhận ra vũ khí ngay lập tức) | Xoay nòng mượt + giật lùi `2px` + tia chớp nòng khi bắn |
| **Robot** | `R1–R6` (`2×2..4×4`) | `#38BDF8` + `#F5B73B` | Sàn chế tạo có vạch sọc vàng-đen + hình chiếu blueprint xanh; `R6` (`4×4`) có cửa mở 1 hướng cho Robot đi vào | Tia hàn quét khi đúc Robot; mũi tên cửa sáng trên `R6` |

### 5.3. Phân biệt Thị giác 7 Cặp Biến thể Đôi (`74 mã GDD → 81 building_id` theo `SIM_API.md`)

Mọi biến thể `a` / `b` dưới đây phải phân biệt được ngay ở zoom 100% mà không cần rê chuột đọc tooltip:

| Mã GDD | `building_id` A | Đặc trưng Thị giác A (`px` & Màu) | `building_id` B | Đặc trưng Thị giác B (`px` & Màu) |
|---|---|---|---|---|
| **`V8`** | **`V8a`** (Ống gốm — `1×1`) | Thân **đất nung mờ `#A86446`**, đai khớp đá xám, không lộ dòng trong; chịu Nước, **ăn mòn bởi Axit** | **`V8b`** (Ống thủy tinh — `1×1`) | Thân **ống kính trong suốt `#B8EEFF`** viền thép mảnh, **thấy rõ màu + hoa văn chất lỏng chảy xuyên bên trong**; chịu Axit/Dầu |
| **`T1`** | **`T1a`** (Tường Gỗ — `1×1`) | Ván gỗ nâu **`#8C5832` ghép dọc**, đai chéo hình chữ X; dễ cháy | **`T1b`** (Tường Đá — `1×1`) | Khối đá xám **`#70757D` ghép so le 3 hàng**, vát cạnh góc; không cháy |
| **`T4`** | **`T4a`** (Bẫy nhựa — `1×1`) | Lưới sắt thấp phủ **hồ nhựa hổ phách `#E8921F`** lấp lánh; làm chậm địch | **`T4b`** (Mìn nổ — `1×1`) | Đĩa thép tối tròn **`#3D4856`** có **lõi đèn đỏ chớp chậm `#FF5252`** & 4 ngòi kích góc |
| **`D2`** | **`D2a`** (Cột điện — `1×1`) | `32×32 px` — cột đơn **1 trụ gỗ/thép nhỏ + 2 sứ vàng `#FFE047`** | **`D2b`** (Tháp truyền xa — `2×2`) | `64×64 px` — tháp **giàn thép chữ X 4 chân + 4 sứ lớn + vòng phát sáng vàng** |
| **`T6`** | **`T6a`** (Bê tông — `1×1`) | `32×32 px` — khối bê tông **`#8C949E` đúc 1 tấm**, 4 chấm bu-lông góc | **`T6b`** (Bê tông — `2×2`) | `64×64 px` — khối bê tông **gia cường gân chữ thập + 4 góc thép vát lớn** |
| **`T7`** | **`T7a`** (Thép chống sét — `1×1`) | `32×32 px` — giáp thép tối **`#465566` + 1 mũi kim đồng mảnh `#FF9F5A`** giữa tâm | **`T7b`** (Thép chống sét — `2×2`) | `64×64 px` — giáp thép **đan sọc chữ V + 4 cọc thu lôi đồng tỏa tia sáng xanh nhạt** |
| **`T10`** | **`T10a`** (Khung siêu bền — `1×1`) | `32×32 px` — hợp kim titan **`#2E3947` viền bạc `#C7D2DF`**, **1 lõi cyan `#38F2D6`** | **`T10b`** (Khung siêu bền — `2×2`) | `64×64 px` — pháo đài titan **gia cố 4 cánh chéo + thanh năng lượng cyan chạy quanh tâm** |

### 5.4. Phân biệt Drone Người chơi (`PlayerDrone`) vs Drone Công nghiệp (`R1` / `R4`)

| Đặc điểm | **`PlayerDrone` (Điều khiển tay)** | **Drone `R1` (Đào/Xây tự động)** | **Drone `R4` (Bay/Chở hàng)** |
|---|---|---|---|
| **Kích thước** | **`22×22 px`** | `18×18 px` | `20×20 px` (Chở hàng: `24×24 px`) |
| **Silhouette** | **Thân thoi tròn mượt** kiểu tàu trinh sát + **2 càng kẹp phía trước** + đèn lõi **`#56CCF2` (Xanh sáng)** + vòng định vị mảnh dưới bóng | **Khối vuông công nghiệp nhỏ**, sọc vàng-đen (`#F5B73B`) | **Cánh tam giác / 4 cánh quạt rộng** (`R4` chiến đấu có **nòng súng đỏ `#E64B4B`**; chở hàng có khoang thùng vuông sau lưng) |
| **Vũ khí & Tia hiệu ứng** | Pháo xung nhẹ phía mũi bắn **đạn xung năng lượng (`#56CCF2`)** khi hỗ trợ chiến đấu, kết hợp **tia đào khoáng (`#FFE047`)** và **tia hàn xây dựng/phá khối (`#38BDF8` / `#FF6B6B`)** | Tia hàn xanh nhạt hoặc tia khai thác vàng | Đạn năng lượng / laser hoặc hộp hàng gắn bụng |

---

## 6. Quy chuẩn Phân tách Thị giác 3 Lớp & Sương mù Chiến tranh (Fog of War)

### 6.1. Thứ tự Chiều sâu Bắt buộc (Render Z-Order)

```text
Z=00  Địa hình 6 Biomes + Mỏ tài nguyên + Đường rải Sỏi
Z=10  LỚP 0 (LAYER_FLUID): Ống dẫn lỏng/khí (V8a, V8b, V9, V13) & Hầm chui ống (V6-L0)
Z=20  Bóng đổ mặt đất của Lớp 1 (+1px X, +2px Y, rgba(8,12,18,0.38))
Z=30  LỚP 1 (LAYER_GROUND): Băng chuyền (V1, V3, V12), Giao cắt/Chia (V4–V7), Thân công trình, Tường, Đế tháp
Z=35  Vật phẩm chạy trên băng chuyền + Nòng tháp pháo xoay + Robot & Địch đi bộ + Vòng chọn RTS
Z=40  Chỉ báo trực quan trên nóc máy (Vạch mức đầy M8/D6/K2, Icon công thức, Huy hiệu cảnh báo)
Z=50  Bóng đổ trên cao của Lớp 2 (+4px X, +7px Y, rgba(8,12,18,0.22))
Z=60  LỚP 2 (LAYER_AIR): Dây điện (D2a/b, D4), PlayerDrone, Drone bay (R1, R4), Địch bay, Đạn bay, Vòm khiên (T11)
Z=65  LỚP SƯƠNG MÙ (FOG OF WAR): Đọc từ get_fog_grid() — che địch/đạn ngoài tầm nhìn, giữ địa hình đã khám phá
Z=70  Bóng Preview đặt công trình + Khung RTS Box-Select + Cờ lệnh RTS + Đường quét T5 Radar
Z=80  Cảnh báo không gian (Đếm ngược nổ D8, Mũi tên hướng sóng địch từ Radar T5)
```

### 6.2. Quy chuẩn Sương mù Chiến tranh (Fog of War — BẬT)

Đọc trực tiếp mảng byte `get_fog_grid() -> PackedByteArray` từ `SimWorld` (`contracts/SIM_API.md` §1 & §3.3):

| Trạng thái (`FogState`) | Màu & Alpha lớp phủ (`Z=65`) | Địa hình & Mỏ | Công trình phe mình | Địch & Đạn địch | Chuyển biên |
|---|---|---|---|---|---|
| **`UNEXPLORED = 0`** (Chưa khám phá) | Đen xanh đặc **`#070A0F` (`alpha 100%`)** | Ẩn hoàn toàn | Không có | Ẩn hoàn toàn | Viền chuyển bậc pixel dithered 1–2 tile để mềm góc mà giữ chất Pixel Art |
| **`EXPLORED = 1`** (Đã từng qua) | Tối mờ lạnh **`#0B1018` (`alpha 58%`)** | Hiện mờ để lập kế hoạch kéo mỏ | Hiện bóng tĩnh (không chạy anim cháy/đạn nếu ngoài tầm) | **Ẩn hoàn toàn** (không lộ vị trí địch di chuyển) | Mềm 1 tile sang `VISIBLE` |
| **`VISIBLE = 2`** (Trong tầm nhìn sống) | Trong suốt **`alpha 0%`** | Sáng `100%` | Sáng `100%` | Sáng `100%` | — |

- **Hiệu ứng quét của `T5 Radar` (`2×2`):** Vòng tròn nét đứt mảnh **`#2ED573` (`alpha 45%`)** khi đặt/chọn; tia quét xoay tròn mượt `360°` mỗi `3.0s` quét `alpha 18%` bên trong tầm nhìn Radar (cắt sạch ở mép tầm nhìn, không lộ vào `UNEXPLORED` vượt bán kính).

### 6.3. Ma trận Độ rõ (Alpha) cho 3 Chế độ Nhìn (Khớp `tasks/dept-04-ui-render.md`)

| Thành phần | Chế độ 1: Mặc định | Chế độ 2: Cầm Ống hoặc nhấn/giữ `Tab` (X-Ray Lớp 0) | Chế độ 3: Cầm Cột điện (`D2a`/`D2b`/`D4`) |
|---|---|---|---|
| **Địa hình (Z=00)** | `100%` | Giảm sáng (`60%`, phủ màn tối `#0B0F14` 30%) | `85%` |
| **Lớp 0 — Ống lộ thiên** | `90%` (thấy màu chất lỏng êm) | **`100%` + viền sáng `1px` + mũi tên chảy + icon chất lỏng** | `35%` |
| **Lớp 0 — Ống nằm dưới Lớp 1** | **Bóng mờ `35%`** *(vẽ đè nhẹ lên băng chuyền bằng màu khử bão hòa, KHÔNG vẽ mũi tên để tránh rối mắt)* | **`100%` sắc nét hoàn toàn** *(nổi lên trên Lớp 1 mờ)* | `20%` |
| **Lớp 1 — Băng chuyền & Máy** | `100%` | **Giảm xuống `40%`** *(khử bão hòa dạng bản vẽ mờ để soi ống xuyên qua nhà máy)* | `75%` |
| **Lớp 2 — Dây điện** | `65%` (`1px`–`1.5px` vàng mảnh `#FFE047`, không che máy) | `20%` | **`100%` (`2px` phát sáng) + vòng vùng phủ + mũi tên Diode `D4`** |
| **Lớp 2 — Drone & Đạn** | `100%` | `60%` | `100%` |

---

## 7. Ngôn ngữ Ký hiệu Cổng, Vạch Đầy Ngăn & Cảnh báo Trực quan

### 7.1. Ký hiệu Cổng Vào/Ra (Luật Strict Omni-In + Directional-Out & `≤50%` cạnh)
- **Đầu ra có hướng (Directional-Out):**
  - Vẽ **mũi tên tam giác đặc hướng ra ngoài (`▶`)** đặt trong hốc cổng vát mép trên cạnh công trình: màu **Vàng cam (`#F5B73B`)** cho cổng Rắn (Lớp 1), màu **Xanh lơ (`#38BDF8`) hoặc đúng màu chất lỏng** cho cổng Lỏng/Khí (Lớp 0).
  - Với máy đa đầu ra (**`M8`**, **`D6`**, **`K2`**): Mỗi hốc đầu ra gắn thêm **mini-icon tài nguyên `10×10 px`** ngay phía sau mũi tên để người chơi không bao giờ nối nhầm băng chuyền/ống. Hỗ trợ preview xoay (`R`) và lật gương (`F`).
- **Đầu vào tự do có lọc (Strict Omni-In):**
  - Khi ở trạng thái bình thường, không vẽ chi chít mũi tên vào trên các cạnh trống để giữ màn hình sạch.
  - Chỉ hiện **khấc lõm hướng vào (`▸`)** khi người chơi đang rê băng chuyền/ống tới gần hoặc đang đặt máy: xanh lá `#2ED573` nếu khớp loại nguyên liệu, đỏ gạch chéo `✕ #FF5252` nếu sai loại hoặc cố nối chéo 2 ống chất lỏng khác nhau.
- **Trụ góc thị giác cho luật `≤50%` cạnh:** Mọi công trình từ `2×2` đến `5×5` luôn có trụ gia cố ở 4 góc để trực quan hóa ranh giới ô cổng, tránh cảm giác dày đặc.

### 7.2. Vạch Báo Đầy Ngăn Chứa trên Nóc Máy Đa Đầu Ra (`M8`, `D6`, `K2`)
- Vẽ trực tiếp ở lớp `Z=40` (nóc công trình) bằng khung tối `#0E131A` viền `1px`, thanh dày `4px`:
  - **`M8 Tháp chưng cất Dầu (3×3)`:** 3 thanh dọc song song đặt cạnh nhau, đúng màu từng phân đoạn: **Nhiên liệu `#FF6B2B`** | **Dầu bôi trơn `#B5C43B`** | **Nhựa `#E2E8F0`**.
  - **`D6 Địa nhiệt (3×3)`:** 1 thanh ngang màu Đá (`#9AA0A6`) báo mức tồn phụ phẩm Đá.
  - **`K2 Trạm Thu hoạch (2×2)`:** 2 thanh nhỏ song song ứng với cặp tài nguyên của Biome (ví dụ Gỗ + Nhựa cây).
- **Ngưỡng màu phản hồi:** `<85%` giữ màu tài nguyên · `85–99%` nhấp nháy nhẹ viền vàng (`🟡 #F5B73B`) · `100%` (gây tắc máy) chớp đỏ (`🔴 #FF5252`) kèm huy hiệu **`FULL`** nhắc gắn `V5 Overflow` hoặc `V11 Van xả`.

### 7.3. 6 Huy hiệu Cảnh báo Nóc Máy & Biểu tượng Công thức (Khớp `SIM_API.md` `get_building_warnings`)
- Kích thước chuẩn: **`14×14 px` – `16×16 px`** dạng viên thuốc nền `#0E131A`, viền `1px`–`2px`, nhịp thở êm `1.2s`:
  1. **`NO_POWER` (Thiếu điện / Brownout):** Icon `⚡` viền `#FF5252` (mất hẳn) hoặc `#F5B73B` (Brownout — kèm thanh `%` mảnh bên dưới).
  2. **`NO_WATER` (Thiếu Nước / Chất làm mát):** Icon `💧` gạch chéo viền `#FF5252`.
  3. **`NO_FUEL` (Thiếu Nhiên liệu đốt):** Icon `🔥` viền `#FF6B2B`.
  4. **`OUTPUT_FULL` (Đầy đầu ra / Tắc máy):** Icon `📦!` viền `#F5B73B` → `#FF5252`.
  5. **`OVERHEAT` (Quá nhiệt — đặc biệt `D8`):** Icon nhiệt kế đỏ chớp `#FF5252`; riêng `D8 Lò Lõi năng lượng` hiện số đếm ngược to **`9s…1s`** + vòng sóng cảnh báo lan rộng!
  6. **`ACID_DAMAGE` (Ăn mòn ống `V8a` bởi Axit):** Icon giọt xanh lá `#76FF03` chớp nháy viền đỏ `#FF5252` + khói ăn mòn nhẹ nhắc nâng lên `V8b` hoặc `V13`.
- **Huy hiệu Khóa Công thức (`M1, M2, M3, M5, M9`):** Nóc máy luôn hiển thị icon sản phẩm đang chọn (`12×12 px`, viền sáng mảnh); nếu chưa chọn công thức, hiện dấu **`?`** màu vàng `#F5B73B` nhấp nháy nhẹ để loại bỏ hoàn toàn trạng thái "máy đứng mà không hiểu tại sao".

### 7.4. Bóng Preview Đặt Công trình (Zero Blind Actions)
Khi chọn công trình trên Thanh Xây dựng:
- Tô lưới các ô chiếm dụng (`1×1..5×5`): xanh `#2ED573` (`25%` nền + `90%` viền) nếu hợp lệ; đỏ `#FF5252` (`30%` nền + gạch chéo) nếu vướng vật cản hoặc sai loại đất/nước.
- Hiện sẵn **mũi tên đầu ra** xoay tức thì theo phím `R` (và lật `F` cho máy đa đầu ra).
- Hiện **vòng tròn nét đứt** cho phạm vi chức năng: tầm phủ điện (`#FFE047`), tầm bắn tháp pháo (`#E64B4B`), tầm sửa chữa/khiên (`#38BDF8`), tầm radar (`#2ED573`).

### 7.5. UI Điều khiển RTS (Robot & Cờ lệnh) & Cây Công nghệ (Tech Tree)

#### A. Điều khiển RTS (`CombatSystem.select_units_in_rect` & `issue_rts_command`)
- **Khung kéo khoanh chuột (`Box-Select`):** Viền nét liền `1.5px` **`#56CCF2` (`alpha 90%`)**, nền phủ **`rgba(86, 204, 242, 0.14)`**; kéo chỉ bắt Robot phe mình (không chọn nhầm `PlayerDrone` hay công trình).
- **Vòng chọn dưới chân Robot:** Elip pixel xanh sáng **`#2ED573` (`1.5px`)** kèm thanh máu mỏng `2px` trên đầu (chỉ hiện khi được chọn hoặc đang mất máu `<100%`).
- **Đường nối & Cờ lệnh RTS (`cmd_type`, tắt dần sau `1.2s`):**
  - `"move"` (Di chuyển): Cờ/vòng sóng **Xanh lơ `#38BDF8`**
  - `"attack_move"` (Tấn công di chuyển): Cờ/vòng sóng **Cam vàng `#F5B73B`**
  - `"attack_target"` (Chỉ định mục tiêu): Tâm ngắm chữ thập **Đỏ `#FF5252`** khóa quanh địch
  - `"hold"` (Giữ vị trí): Khiên vuông mảnh **Trắng bạc `#E2E8F0`** ngay dưới chân Robot
  - `"rally_default"` (Điểm tập kết của `R2`): Cờ tam giác **Xanh lá `#2ED573`** nối nét đứt mảnh từ `R2`

#### B. 3 Trạng thái Node Cây Công nghệ (`tech_node_revealed` & `tech_node_unlocked`)
Nền bảng Tech Tree dùng `--ui-bg-panel` (`#121821`), đường nối `2px` (`#2A3647` khi khóa → `#56CCF2` khi đã hé lộ → `#2ED573` khi đã mở):

| Trạng thái Node | Nền & Viền | Nội dung Hiển thị | Độ tương tác |
|---|---|---|---|
| **1. Ẩn (`HIDDEN`)** | `#0B0F14` · viền đứt `#2A3647` | Bóng silhouette mờ (`opacity 25%`) + icon `?` (`#8294AA`) — không lộ chi tiết nhánh sau | Không bấm mở được; tooltip ghi *"Chưa khám phá tài nguyên yêu cầu"* |
| **2. Đã hé lộ (`REVEALED`)** | `#1A2330` · viền sáng **`#F5B73B`** (đủ nguyên liệu Core: **`#56CCF2`** nhấp nháy nhẹ) | Icon màu thật `100%` + tên công trình + danh sách chi phí tại `C1 Core` (đỏ `#FF6B6B` nếu thiếu, xanh `#2ED573` nếu đủ) | Bấm 1 click để mở khóa (`unlock_tech_node`) |
| **3. Đã mở khóa (`UNLOCKED`)** | `#152420` · viền **`#2ED573`** (`2px`) | Icon sáng `100%` + dấu tick nhỏ góc trên phải `✓` | Sẵn sàng xây trên Thanh Xây dựng |

---

## 8. Quy ước Bàn giao sang Task 5.2 & 5.3

- **Đặt tên tệp tài sản (`assets/`):** Bắt buộc bám sát `1:1` mã `id` trong `data/resources.json` và `data/buildings.json` (đủ **81 `building_id`**, gồm 7 cặp biến thể đôi `V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`):
  - `assets/icons/resources/<resource_id>.png` (`12×12` / `14×14` trên băng chuyền + `24×24` cho HUD)
  - `assets/sprites/buildings/<building_id>_{idle,active,turret,arrow}.png` (`32/64/96/128/160 px`)
  - `assets/sprites/units/<unit_id>.png` (`player_drone`, `R1`, `R3`, `R4`, `R6`, địch M1–M3, Boss)
  - `assets/tiles/biome_<biome_id>_*.png` (`32×32 px`)
  - `assets/audio/sfx/<sfx_id>.wav` (hoặc `.ogg`)
- **Trạng thái bắt buộc mỗi công trình ở Task 5.3:** Tối thiểu đủ 4 lớp/trạng thái: `idle`, `active`, `direction_arrow`, `warning_overlay` (thêm `turret` xoay riêng cho `W1–W9` và `fill_gauge` cho `M8/D6/K2`).
- **Quy tắc xuất file Godot 4:** Mọi PNG bật `RGBA`, không bleed viền nền giả (transparent thật), tắt mipmap & lọc `Nearest-Neighbor` trong `project.godot`.
- **Trạng thái hiện tại:** Đã **KHÓA `DESIGN.md` v1.1** theo Checkpoint 0. Đang chờ Phòng 1 hoàn thành `data/buildings.json` (Task 1.2) để Phòng 5 chạy **`Task 5.2` (`assets/MANIFEST.json` + `assets/AUDIO_SPEC.md`)**.

---

## 9. Chuẩn Đồ Họa Đa Lớp, HDR Bloom & Giao Diện Tinh Gọn (v1.2)

> **Mục tiêu v1.2:** Loại bỏ hoàn toàn sprite hình học phẳng, lỗi vẽ chồng chevron băng chuyền, thiếu chiều sâu ánh sáng và tình trạng HUD nhồi nút chữ; đồng thời giữ nguyên 100% logic mô phỏng & tương thích ngược với `assets/MANIFEST.json`.

### 9.1. Kiến trúc Sprite 3 Lớp (Base / Animated Top / Emissive HDR)

Thay cho 1 tệp ảnh phẳng duy nhất, mọi công trình và đơn vị cốt lõi được tách thành 3 lớp sprite chuẩn `RGBA8` (`Nearest-Neighbor`, `32×32 px/ô`):

| Lớp Sprite | Quy ước đặt tên | Nội dung & Chuẩn Pixel Art bắt buộc | Cách `renderer.gd` hiển thị |
|---|---|---|---|
| **Lớp 1: Base Hull** | `<id>_idle.png` | Thân công trình có **4 mức sáng–tối theo hướng sáng `315°`**: **Highlight (`+22%`)** mép trên-trái, **Midtone**, **Shadow (`-22%`)** mép dưới-phải, **Deep Recess (`-45%`)**; viền tối **`1px #0E131A`**; vát góc chamfer, đinh tán, rãnh tản nhiệt, dithering kim loại nhẹ. Bắt buộc đạt **`>= 6` sắc độ opaque** và **không có mảng phẳng đơn sắc `> 35%` diện tích**. | Vẽ cố định tại `Z=30` (Lớp 1); sau khi vẽ `<id>_idle.png` **KHÔNG `return` sớm** để luôn vẽ tiếp lớp `_top` và `_emissive`. |
| **Lớp 2: Animated Top / Turret** | `<id>_top.png` *(riêng pháo `W1, W3–W9` dùng `<id>_turret.png`)* | Bộ phận chuyển động tách rời hoàn toàn trên nền trong suốt: **đầu khoan (`K1–K9`)**, **cánh tuabin (`D1`, `D6`)**, **nắp lõi xoay (`C1`, `D8`)**, và **nòng pháo xoay `360°` (`W1, W3–W9`)**. | Xoay/giật lùi (`2–3px` cho nòng pháo) mượt theo trạng thái `active` và tốc độ sản xuất thực. |
| **Lớp 3: HDR Glow Mask** | `<id>_emissive.png` | Nền **trong suốt `100%`**, chỉ vẽ vùng phát sáng (lõi `C1`, vỉ lửa lò `M1/M3`, vòng điện `D2/D8`, tia laser `W7`, mắt/động cơ `PlayerDrone` & Boss). | Thu thập vẽ trên pass **`EmissiveZ45`** với `CanvasItemMaterial.BLEND_MODE_ADD` và **`modulate = Color(1.45, 1.45, 1.45, 1.0)`** để kích hoạt HDR Glow có kiểm soát. |

- **Luật riêng cho Băng chuyền (`V1`, `V3`, `V12`):** **BẮT BUỘC xóa sạch chevron tĩnh khỏi `<id>_idle.png`**. Ảnh `_idle.png` chỉ vẽ 2 gờ đường ray kim loại có đinh tán + lòng rãnh băng tối sâu; toàn bộ mũi tên/vạch chuyển động được vẽ bằng 1 lớp code/shader động duy nhất bên trong rãnh tối (triệt tiêu lỗi vẽ đè nhòe bẩn).

### 9.2. Bảng 6 Phom Dáng Công Trình (Silhouette-First)

Cấm vẽ công trình thành "hình vuông + chấm tròn". Mọi tài sản phải bám 1 trong 6 phom dáng đặc trưng sau:

| STT | Phom dáng (Silhouette) | Nhóm áp dụng | Đặc điểm hình khối & Đọc nhanh từ trên xuống |
|---:|---|---|---|
| 1 | **Pháo đài bát giác vát sâu** | `C1` (`5×5`), `W1–W9` (`1×1..3×3`) | 8 cạnh giáp tầng vát mép `45°`, hốc tròn chìm đặt lõi/ụ xoay ở tâm, 4 trụ gia cố góc rõ ràng. |
| 2 | **Khung giàn hở 4 chân** | `K1–K9` (`2×2..3×3`) | Khung thép 4 chân neo góc có **khoảng hở trong suốt ở tâm/cạnh để nhìn xuyên thấy mỏ khoáng bên dưới**, cụm đầu khoan/pít-tông `_top` xoay tại trục giữa. |
| 3 | **Bồn trụ / Tháp tròn có cầu ống** | `M8` (`3×3` 3 cột), `V10`, `D1`, `D7` | Thân trụ tròn chuyển sáng theo chiều ngang (cylindrical shading), có đai thép ngang, cầu ống nối và kính đo mức chất lỏng. |
| 4 | **Xưởng hộp vát góc lộ họng lửa/bể** | `M1–M16` (`2×2..3×3`) | Thân hộp công nghiệp vát góc, rãnh quạt tản nhiệt bên hông, họng lửa rực (`M1/M3`) hoặc bể hóa chất/kính phản ứng (`M5/M9`) lộ thiên ở mặt trên. |
| 5 | **Tường vát 3D liền mạch & Băng chuyền rãnh sâu** | `T1a–T11`, `V1–V14` | Tường vát cạnh 3D tự nối viền khi đặt cạnh nhau (`96%` ô); băng chuyền & ống có rãnh sâu, khớp nối đầu cuối dứt khoát. |
| 6 | **Đơn vị cơ khí có cánh / xích / bóng đổ** | **17 units** (`player_drone`, `R1–R6`, Địch, Boss) | Phân tách rõ thân giáp, cánh quạt/xích xe/động cơ đẩy `_emissive` và bóng đổ tách lớp dưới thân (`6–10px` với đơn vị bay). |

### 9.3. Thông số HDR Bloom An Toàn Cho UI (`project.godot` + `WorldEnvironment`)

Để lõi năng lượng, lửa lò và tia laser phát sáng rực rỡ mà **tuyệt đối không làm nhòe chữ hoặc icon giao diện**, cấu hình bắt buộc:

| Tham số | Nơi cấu hình | Giá trị chuẩn | Tác dụng |
|---|---|---|---|
| `rendering/viewport/hdr_2d` | `project.godot` | **`true`** | Bật buffer HDR cho viewport 2D trước bước hậu kỳ. |
| `background_mode` | `WorldEnvironment` (`main.gd`) | **`BG_CANVAS`** | Giữ nền canvas 2D trực giao không bị skybox che. |
| `glow_enabled` | `WorldEnvironment` (`main.gd`) | **`true`** | Bật hậu kỳ Bloom (có nút tắt nhanh trong `SettingsModal`). |
| `glow_hdr_threshold` | `WorldEnvironment` (`main.gd`) | **`1.15`** | **Khóa an toàn:** Mọi chữ, icon và panel UI ở dải **LDR (`<= 1.0`)** không bao giờ bị Bloom làm nhòe. |
| `glow_intensity` | `WorldEnvironment` (`main.gd`) | **`0.45`** | Quầng sáng vừa đủ sắc nét quanh lõi/tia năng lượng. |
| `glow_bloom` | `WorldEnvironment` (`main.gd`) | **`0.15`** | Độ lan quầng sáng mềm, tránh lóa bản đồ khi đặt nhiều máy. |
| `glow_blend_mode` | `WorldEnvironment` (`main.gd`) | **`GLOW_BLEND_MODE_ADDITIVE`** | Cộng sáng sạch trên vùng `_emissive` (`Color(1.45, 1.45, 1.45, 1.0)`). |

### 9.4. Ma trận HUD Tinh Gọn & Font Tiếng Việt (`assets/fonts/`)

- **Gói Font SIL OFL 1.1 đóng gói sẵn (`assets/fonts/`):** `BeVietnamPro-Regular.ttf`, `BeVietnamPro-SemiBold.ttf`, `BeVietnamPro-Bold.ttf` (toàn bộ nhãn & tiêu đề tiếng Việt) và `JetBrainsMono-Medium.ttf` (`tabular-nums` chống rung cho số lượng tài nguyên, công suất `kW`, đếm ngược sóng). Kèm giấy phép tại `assets/fonts/OFL_LICENSE.txt`.
- **Cắt giảm cụm phải `hud.gd` từ 9 nút chữ → 5 nút icon vuông `32×32 px` gọn:**

| Vị trí | Nút trên Thanh HUD | Phím tắt | Vai trò & Quy tắc |
|---:|---|---|---|
| 1 | **`[Ngầm Tab]`** | `Tab` | Bật/tắt chế độ X-Ray soi ống Lớp 0. |
| 2 | **`[Map M]`** | `M` | Mở/đóng bản đồ lớn toàn khu vực. |
| 3 | **`[Dừng Space]`** | `Space` | Bật/tắt Tạm dừng Chiến thuật. |
| 4 | **`[CN T]`** | `T` | Mở Cây Công nghệ (**giữ duy nhất 1 nút tại HUD — BẮT BUỘC xóa nút `CN [T]` bị trùng trên `build_bar.gd`**). |
| 5 | **`[⚙]`** | — | Mở popover Menu Hệ thống gọn gồm: **`Lưu`**, **`Cài đặt`** *(gồm bật/tắt Glow & Rung màn hình)*, **`Âm`**, **`Cam [V]`**, **`Menu [Esc]`**. |
