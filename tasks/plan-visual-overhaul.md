# Kế Hoạch Chi Tiết Nâng Cấp Đồ Họa, VFX & UI/UX (`feat/visual-overhaul`)

> **Phiên bản:** v1.0 · **Nhánh Git đích:** `feat/visual-overhaul` (tách từ `feat/mindustry-overhaul` `1466609`; **giữ nguyên 100%** `main` và `feat/mindustry-overhaul`)  
> **Engine:** Godot 4.8 Stable (Typed GDScript) · **Công cụ xử lý ảnh miễn phí trên máy:** Python `3.12.10` + Pillow `13.0.0`  
> **Nguyên tắc bất biến:** **KHÔNG** chạm `data/`, `src/sim/`, `src/combat/` (bảo toàn 100% `201/201` test lõi & cân bằng game). Mọi tài sản/font 100% tự tạo hoặc miễn phí hợp lệ (SIL OFL / CC0), 0 bản quyền ngoài.

---

## 1. Chẩn đoán Thực chứng — 5 Nguyên nhân Gốc khiến Game Chưa Đẹp

1. **Sprite dạng hình học phẳng sơ khai:** Các tệp PNG hiện tại (`C1_idle.png` `1.2 KB`, `M8_idle.png`, `K1_idle.png`, `W3_idle.png`, `boss_juggernaut.png`) chỉ vẽ hình vuông + hình tròn tô 1 màu phẳng, thiếu hoàn toàn vát khối ánh sáng `315°`, khe tối, đinh tán, độ sâu vật liệu và phom dáng riêng biệt.
2. **Lỗi kiến trúc trong `src/render/renderer.gd:730-747`:** Khi có PNG trên đĩa, `_draw_ground_building()` vẽ PNG tĩnh rồi **`return` sớm**, triệt tiêu toàn bộ phần lõi xoay/nhịp thở/ánh lửa; riêng băng chuyền `V1/V3/V12` vừa có chevron tĩnh in sẵn trong PNG vừa bị `_draw_belt_flow_chevrons()` vẽ đè lên (`renderer.gd:739`) gây nhòe bẩn.
3. **Thế giới không có ánh sáng, Bloom hay VFX:** Dự án hiện có `0` `WorldEnvironment`/HDR Glow, `0` `PointLight2D`, `0` hệ thống hạt (khói lò, tia lửa đào/hàn, chớp nòng, nổ), và địa hình chỉ dán 2 ô vuông phẳng `32×32` không có bờ nước/bờ dung nham auto-tile, không có vật thể trang trí, còn mỏ quặng trong `_build_deposit_stamps()` (`renderer.gd:400-450`) dùng các khối `fill_rect` thô.
4. **Thiếu Font chữ thật:** `DESIGN.md §2.2` yêu cầu `Be Vietnam Pro` + `JetBrains Mono` (`tabular-nums`), nhưng `assets/fonts/` hiện có `0` file `.ttf/.otf`, khiến `ui_theme.gd` rơi về font hệ thống mặc định.
5. **UI rối nút chữ & thiếu phân cấp:** `hud.gd:72-81` nhồi 9 nút chữ ở thanh trên (`CN [T]`, `Ngầm [Tab]`, `Map [M]`, `Cam [V]`, `Dừng [Space]`, `Âm`, `Lưu`, `Cài đặt`, `Menu`), `build_bar.gd` lặp lại nút `CN [T]` cùng nhiều nút chữ khác trên khung `1px` phẳng.

---

## 2. Kiến trúc Nâng cấp 4 Trụ cột (Phương án B — Chuẩn Mindustry)

### Trụ cột 1: Kiến trúc Sprite 3 Lớp + 6 Phom Dáng Độc lập (Silhouette-First)
Thay vì 1 ảnh phẳng cho mỗi công trình, chuẩn hóa hệ tài sản đa lớp (tương thích ngược 100% với `assets/MANIFEST.json`):
- **`<id>_idle.png` (Base Hull):** Thân công trình có **4 mức sáng-tối theo hướng sáng `315°`** (`Highlight +22%` mép trên-trái · `Midtone` · `Shadow -22%` mép dưới-phải · `Deep Recess -45%` + viền tối `1px #0E131A`), có vát góc chamfer, đinh tán, rãnh tản nhiệt, nhiễu hạt kim loại nhẹ (không có mảng màu phẳng chết `> 6×6 px`), và **tối thiểu `≥ 6` sắc độ hợp lệ** theo bảng màu `DESIGN.md`.
- **`<id>_top.png` (Animated Rotor / Turret / Piston / Cap):** Lớp chuyển động tách rời để `renderer.gd` xoay/giật mượt theo thời gian thực (đầu khoan `K1–K9`, cánh tuabin `D1/D6`, nòng pháo `W1/W3–W9` giật lùi `2–3px`, nắp lõi xoay `C1/D8`).
- **`<id>_emissive.png` (HDR Glow Mask):** Nền trong suốt `100%`, chỉ vẽ vùng phát sáng (lõi `C1`, lửa lò `M1/M3`, dung nham, vòng điện `D2/D8`, tia laser `W7`, mắt/động cơ `PlayerDrone` & Boss) để vẽ ở pass `BLEND_MODE_ADD` với `Color(1.45, 1.45, 1.45)`.
- **Băng chuyền (`V1/V3/V12`):** Xóa sạch chevron tĩnh khỏi `*_idle.png` — chỉ vẽ 2 gờ đường ray kim loại có đinh tán + lòng rãnh băng tối sâu; toàn bộ vạch chuyển động chạy mượt bằng code/shader 1 lớp duy nhất.
- **6 Phom dáng bắt buộc (Cấm vẽ mọi nhà thành ô vuông + chấm tròn):**
  1. **Pháo đài bát giác vát sâu** (`C1`, `W1–W9`): 8 cạnh giáp tầng + hốc tròn chìm lắp ụ xoay.
  2. **Khung giàn hở 4 chân** (`K1–K9`): Lộ khoảng hở trong suốt ở tâm/góc nhìn xuyên thấy mỏ quặng bên dưới + mũi khoan xoay ở tâm.
  3. **Bồn trụ / Tháp tròn có cầu ống** (`M8` 3 cột chưng cất, `V10`, `D1`, `D7`): Hình trụ có chuyển sáng ngang + ống kính đo mức.
  4. **Xưởng hộp vát góc có họng lộ thiên** (`M1–M16`): Vát góc 45°, rãnh quạt tản nhiệt, họng lửa/bể hóa chất rực màu.
  5. **Tường vát 3D liền mạch & Băng chuyền rãnh sâu** (`T1–T10`, `V1–V14`): Tự nối viền khi đặt sát nhau.
  6. **Đơn vị Cơ khí có chi tiết cánh/xích/buồng lái** (17 units `player_drone`, `R1–R6`, Địch, Boss): Tách rõ thân giáp, động cơ phát sáng và bóng đổ lệch `6–10px` trên mặt đất.

### Trụ cột 2: Render Pipeline, HDR Bloom An toàn cho UI, Auto-Tile Địa hình & VFX
- **An toàn HDR Bloom trong Godot 4 (`project.godot` + `main.gd`):**
  - Bật `rendering/viewport/hdr_2d = true` trong `project.godot`.
  - Tạo `WorldEnvironment` với `background_mode = Environment.BG_CANVAS`, `glow_enabled = true`, **`glow_hdr_threshold = 1.15`**, `glow_intensity = 0.45`, `glow_bloom = 0.15`, `glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE`.
  - **Luật bất biến chống nhòe UI:** Mọi chữ và icon HUD nằm ở dải LDR (`<= 1.0`) nên **hoàn toàn không bị Bloom**; chỉ các sprite/tia vẽ ở pass `EmissiveZ45` (`CanvasItemMaterial.BLEND_MODE_ADD`) với `modulate = Color(1.45, 1.45, 1.45, 1.0)` mới vượt ngưỡng `1.15` và phát sáng rực rỡ!
- **Địa hình Auto-Tiling 4 cạnh & Môi trường sống:**
  - Cập nhật `rebuild_terrain_cache()` trong `src/render/renderer.gd`: tính bitmask 4 hướng (`N/E/S/W`) để vẽ **bờ nước cát/sóng**, **vỏ đá nóng phát sáng quanh Dung nham** (thay vạch đen cứng `3px`), và **viền chuyển mượt giữa 6 Biomes** bằng dithering 2px.
  - Thay `fill_rect` trong `_build_deposit_stamps()` bằng cụm tinh thể/đá quặng PNG sắc nét (`assets/tiles/deposit_*.png`) + rải **đạo cụ môi trường không cản đường** (tán cỏ/cây mờ, sỏi nhỏ, vết nứt sa mạc, tinh thể băng) theo seed deterministic.
- **Hệ thống VFX nhẹ (`src/render/vfx_manager.gd`):**
  - Pool tối đa `180` hạt nhẹ (0 tạo node mỗi frame, vẽ batch siêu nhanh `≤ 0.6 ms/frame`): khói xám bốc lên từ lò/máy phát đang chạy, tia lửa vàng cam khi `PlayerDrone` đào/hàn, chớp nòng + vệt đạn sáng khi tháp bắn, sóng nổ tròn + mảnh vỡ khi địch/nhà vỡ, hit-flash trắng `80ms` khi mục tiêu trúng đạn, tia hologram xanh khi đang xây công trình (chất Mindustry!).
  - Gắn **Trauma Camera Shake** vào `src/render/camera.gd` (rung nhẹ khi pháo nặng/nổ lớn/Boss chết, có nút tắt trong `SettingsModal` cùng nút giảm Glow cho máy yếu / người nhạy sáng).

### Trụ cột 3: Rút gọn 50% Rối rắm UI/UX & Chuẩn Hóa Typography
- **Font chữ miễn phí SIL OFL nhúng trong `assets/fonts/`:**
  - `BeVietnamPro-Regular.ttf`, `BeVietnamPro-SemiBold.ttf`, `BeVietnamPro-Bold.ttf` (tiếng Việt hoàn hảo) + `JetBrainsMono-Medium.ttf` (cho số liệu kho/điện/sóng không rung). Ghi nguồn & giấy phép SIL OFL vào `assets/MANIFEST.json`.
- **Rút gọn HUD (`src/ui/hud.gd`):**
  - **Cụm Trái:** Kho tài nguyên Core gọn hơn (icon `16×16` + số `JetBrains Mono` thẳng cột, bấm mở rộng toàn bộ 54 món).
  - **Cụm Giữa:** Thanh trạng thái Điện (`+kW / -kW`, thanh % hiệu suất) + Đếm ngược Sóng địch gọn + nút gọi sóng icon `[▶]`.
  - **Cụm Phải (Cắt từ 9 nút chữ → 5 nút icon vuông `32×32` gọn + 1 menu `[⚙]`):**
    1. `[⚡/💧]` X-Ray Ống (`Tab`)
    2. `[🗺]` Bản đồ lớn (`M`)
    3. `[⏸]` Tạm dừng Chiến thuật (`Space`)
    4. `[★]` Cây Công nghệ (`T`) *(chỉ giữ 1 nút duy nhất ở đây — XÓA nút `CN [T]` lặp ở `build_bar.gd`!)*
    5. `[⚙]` Menu Hệ thống (mở popover nhỏ chứa `Lưu game`, `Cài đặt`, `Bật/Tắt Âm`, `Cam tự do [V]`, `Về Menu chính [Esc]`).
- **Tối ưu Thanh Xây dựng (`src/ui/build_bar.gd`):**
  - Giữ đủ 8 nhóm (`K..C`) nhưng nén chiều cao sạch hơn, icon công trình sắc nét `36×36`, badge tầng màu nhỏ ở góc, xóa nút `CN [T]` trùng lặp, viền khung vát sáng mép trên `1px` + rãnh tối `1px` (`ui_theme.gd`), tooltip gọn hiện đúng chi phí + năng suất.
- **Màn hình Chính (`src/ui/main_menu.gd`):**
  - Dùng font `Be Vietnam Pro Bold` cho logo **MInd**, khung thẻ sắc nét có đường nhấn năng lượng cyan, giữ trọn 5 nút (`Chiến dịch`, `Sandbox`, `Tiếp tục`, `Cơ sở dữ liệu Lõi`, `Cài đặt`, `Thoát`) + ô Seed sạch sẽ.

### Trụ cột 4: Cổng Kiểm Chứng Trực Quan 1 Màn Hình (Gate 0 — Core Slice)
**Tuyệt đối không sản xuất đại trà 394 ảnh trước khi duyệt mắt!**
- Sau **Wave 1**, chạy `tests/capture_visual_slice.gd` xuất ảnh chụp thật `1920×1080` + `1280×720` và Contact Sheet `4×` vào `qa-reports/screenshots/`.
- Đội QA (`dept-6`) dùng `read_file` **soi trực tiếp ảnh chụp thật** kiểm tra 6 tiêu chí (không nhòe chữ HUD bởi Bloom, không bết băng chuyền, thấy rõ xoay khoan/lửa lò/hạt khói, bờ nước sạch, HUD không tràn/chồng lấp) → đạt `PASS` mới mở **Wave 2** nhân rộng đủ 81 công trình & 6 Biomes!

---

## 3. Phân Công Phòng Ban Độc Quyền (Khớp `AGENTS.md` — Zero-Conflict cho Teamwork `helium medium`)

| Mã Worker | Tên Phòng ban chính thức | Vai trò trong đợt này | Thư mục / Tệp sở hữu độc quyền | Trạng thái |
|---|---|---|---|---|
| **PM (Coordinator)** | **Ban Quản lý Dự án (PM)** *(Neon High)* | Điều phối 4 Wave, duyệt Gate 0, cập nhật `README.md` & push GitHub | `README.md`, `tasks/visual-overhaul-tasks.md`, `.agents/PROJECT_MEMORY.md` | 🟢 Trực chiến |
| **`dept-5`** | **Phòng 5 · Mỹ thuật & Âm thanh (Art & Audio)** *(Helium Medium)* | Pipeline Pixel Art 3 lớp, Font SIL OFL, 81 công trình, 6 Biomes, 54 icon, 17 đơn vị, Contact Sheets | `DESIGN.md`, `assets/*`, `tools/art_gen/*`, `tasks/dept-05-art-audio.md` | 🟢 Trực chiến |
| **`dept-4a`** | **Phòng 4 · Tổ Hiển thị & Hiệu ứng (Render & VFX)** *(Helium Medium)* | Renderer 3 lớp (`base/top/emissive`), Auto-tile địa hình, `vfx_manager.gd`, `camera.gd` trauma shake | `src/render/*`, `project.godot` *(chỉ bật `hdr_2d=true`)* | 🟢 Trực chiến |
| **`dept-4b`** | **Phòng 4 · Tổ Giao diện & Trải nghiệm (UI/UX)** *(Helium Medium)* | Typography, `ui_theme.gd`, rút gọn `hud.gd` & `build_bar.gd`, gắn `WorldEnvironment` ở `main.gd`, `settings_modal.gd`, polish các màn UI | `src/ui/*`, `tasks/dept-04-ui-render.md` | 🟢 Trực chiến |
| **`dept-6`** | **Phòng 6 · Kiểm thử & Nghiệm thu (QA & Visual Verify)** *(Helium Medium)* | `validate_visuals.py`, `capture_visual_slice.gd`, soi ảnh Gate 0 & cuối, giữ `201/201` test GREEN, `visual-overhaul-report.md` | `tests/*`, `qa-reports/*`, `tasks/dept-06-qa-verify.md` | 🟢 Trực chiến |
| **`dept-1 / 2 / 3`** | **Phòng 1 (Data) · Phòng 2 (Core Sim) · Phòng 3 (Combat & AI)** | Không gọi chạy — **Đóng băng 100% READ-ONLY** để không làm lệch logic & 201 test lõi | `data/*`, `src/sim/*`, `src/combat/*` *(Cấm chạm)* | ⚪ Nghỉ đợt này |

---

## 4. Lộ trình 4 Đợt (Waves) & Điểm Kiểm Soát

```mermaid
flowchart LR
    W0["Wave 0: Branch + Spec v1.2 + Fonts\n(V-01, V-02)"] --> W1["Wave 1: Core Slice 6 Hero + Render/VFX + UI Declutter\n(V-03, V-04, V-05)"]
    W1 --> G0{"GATE 0: Core Slice Visual Check\n(V-06: Screenshot + Contact Sheet)"}
    G0 -- "Đạt chuẩn thị giác" --> W2["Wave 2: Full Scale 81 Buildings + 6 Biomes + 54 Icons + 17 Units\n(V-07, V-08, V-09)"]
    W2 --> W3["Wave 3: Full QA 201+ Tests + Screenshots + Push GitHub\n(V-10, V-11, V-12)"]
```

---

## 5. Pre-Mortem — Rủi ro & Cách Chặn Ngay

| Rủi ro | Dấu hiệu sớm | Biện pháp chặn cứng |
|---|---|---|
| Bloom làm mờ toàn bộ chữ/icon HUD | Ảnh chụp `1080p` thấy chữ trắng có quầng sáng mờ | Bật `hdr_2d = true`, khóa `glow_hdr_threshold = 1.15`, chỉ đẩy `HDR > 1.35` ở pass `EmissiveZ45` |
| Worker `helium medium` vẽ lại PNG vẫn phẳng như cũ | Script `validate_visuals.py` báo `< 6` màu hoặc mảng phẳng `> 35%` | Chạy `validate_visuals.py` + bắt buộc soi ảnh Contact Sheet `4×` bằng `read_file` ở Gate 0 |
| Rút gọn nút HUD làm hỏng các bài test UI cũ trong `tests/run_tests.gd` | `run_tests.gd` báo null reference khi tìm nút `_btn_save`/`_btn_settings` | Giữ nguyên các signal/public method của `GameHUD` & `BuildBar` (chỉ chuyển vị trí nút vào popover `[⚙]`), đồng bộ lại test layout ở `V-06` & `V-10` |
| Tải font từ Internet bị lỗi mạng/offline | Lệnh tải trả lỗi HTTP | Có fallback tự động tìm font hệ thống hỗ trợ tiếng Việt (`Segoe UI` / `Consolas` via `SystemFont`) và ghi rõ cảnh báo vào báo cáo |
