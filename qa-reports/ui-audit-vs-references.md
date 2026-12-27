# Báo Cáo Kiểm Định UI/UX `MInd` Đối Chiếu Chuẩn Ngành — Chốt Chặng 1 (`v5.1`)

- **Ngày lập:** 2026-12-27 · **Nhánh:** `feat/earthy-diorama` · **Chủ sở hữu:** Phòng 6 (`dept-6`)
- **Nguồn chứng cứ đã đối chiếu:**
  - `qa-reports/screenshots/ui_audit_v5/01..09*.png` (`12` ảnh Vulkan thật, `STDERR = 0 bytes`) & `ui_metrics.json`
  - `dept6_measurements.md` (`Rect2`, `%` che màn hình, WCAG 2.1 pixel thô & sRGB)
  - `dept4b_research.md` (Giải phẫu 7 trục `src/ui/*.gd` & wireframe)
  - `dept5_art_audit.md` (Kiểm định `assets/ui/*.png`, 81+54 icons, fonts & `DESIGN.md`)
- **Hình minh họa đề xuất:** `qa-reports/screenshots/ui_audit_v5/mockup_v5_1_proposal.png` (và `dept5_ui_proposal_preview.png` cho bảng 7 texture 9-slice Chặng 2).

---

## 1. Kết Luận Thẳng (BLUF) & So Sánh 3 Phương Án

**Kết luận thẳng:** Bố cục không gian chính của `MInd` ở trạng thái nghỉ đã gọn (`6.13%` màn hình ở `1080p`, `13.28%` ở `720p`), **nhưng UI hiện tại bị 3 nhóm lỗi chí mạng về thị giác và kỹ thuật khiến trải nghiệm tụt hạng so với nền world pixel-diorama:**
1. **Box Soup & 9-slice sai tỷ lệ:** `6/7` texture 9-slice (`tools/blender_forge/gen_earthy_ui.py:131-140`) nướng cứng viền đồng thau sáng + đinh tán + vệt Bayer kéo giãn, trong khi `ui_theme.gd:35` ép `NINE_SLICE_MARGIN = 10.0` lên cả nút `22–26px`, `HSlider` và `CheckBox`.
2. **4 lỗi layout/chồng lấn thực tế trên Vulkan:** `BuildBar` phình lên `119px` tràn mép dưới (`17px` @ `1080p`, `13px` @ `720p`) khi mở `BuildTooltip`; `HUD_SystemPopover` đè kín `100%` lên `MinimapCard`; `TechTreePanel` thiếu backdrop mờ và đè lên `5` cụm HUD/BuildBar ở `720p` (`84.0%` màn hình); `Kho Trung Tâm` cắt mất số ở cột 1 và 3.
3. **Sai lệch WCAG 2.1 & Bẫy `hdr_2d = true` (đã chứng minh toán học):**
   - **Lý do 12 ảnh PNG bị tối (`#090B0E`, `#905416`):** `project.godot:88` bật `viewport/hdr_2d=true`, khiến `capture_visual_slice.gd` đọc framebuffer `RGBA16F` tuyến tính chưa qua `linear_to_srgb()`. Phép tính kiểm chứng khớp từng byte:
     - `srgb_to_linear((54, 59, 66) / 255) * 255 = (9.4, 11.1, 13.9)` → **`#090B0E`** (`panel_cyber.png` trên PNG)
     - `srgb_to_linear((198, 155, 83) / 255) * 255 = (144, 84, 22)` → **`#905416`** (`COL_FOCUS` trên PNG)
     - Do đó **TUYỆT ĐỐI KHÔNG tăng sáng bừa bãi các asset PNG** để bù cho ảnh chụp thô (làm vậy sẽ cháy trắng UI trên màn hình swapchain sRGB thật!).
   - **Tuy nhiên, ngay cả sau giải mã `sRGB` chuẩn màn hình**, `panel_cyber.png` (`#363B42`, sáng gấp 3.6× so với `#1B1E23`), `panel_cyber_elevated.png` (`#474942`) và `btn_cyber_active.png` (`#9B7534`) **vẫn RỚT chuẩn WCAG 2.1 AA (`< 4.5:1`)** trên `COL_TEXT_MUTED` (`3.11–3.35:1`), `COL_FLUID` (`3.27–4.03:1`), `COL_OK` (`3.89–4.16:1`), `COL_ERR_TEXT` (`4.09–4.29:1`), `tooltip_meta` (`3.56:1`), `disabled` (`3.48–4.22:1`) và nút active (`3.35:1` / `1.65:1`). Vì vậy vẫn bắt buộc hạ nền panel thật về `#1B1E23 / #15191E`, sửa 9-slice, và tách token chữ sáng hơn.

### So sánh 3 Phương án Triển khai

| Tiêu chí | Phương án A (Chỉnh nhẹ, giữ MainMenu giữa) | **Phương án B-Hybrid [Khuyên dùng]** | Phương án B ngây thơ [Loại] |
|---|---|---|---|
| **Cơ chế `MainMenu`** | Giữ hộp card giữa màn hình, dọn chữ debug, phân cấp 4 bậc nút & áp hệ viền `v5.1`. | Cột trái `~380px` + **bộ ghép sprite diorama tĩnh/nhẹ** (`C1_idle`, `K1_idle`, `M1_idle`, `V1_idle`, `player_drone` + tiles) bên phải `62%` dưới vignette ấm + vòng la bàn mờ. | Khởi tạo toàn bộ `SimWorld + WorldRenderer` ngay khi boot `MainMenu`. |
| **An toàn `tests/run_tests.gd`** | `100%` an toàn. | **`100%` an toàn** — bảo toàn tuyệt đối bất biến `world == null` lúc boot của test `P2/G2/V10` (`tests/run_tests.gd:1264-1290, 1879-1905`). | **PHÁ VỠ** test `P2/G2` (lỗi `world != null` hoặc nặng RAM/CPU lúc mở game) và tăng nguy cơ leak `RefCounted`. |
| **Xử lý `103` icon cũ (`69` bldg + `34` res)** | Chưa xử lý. | **Tách thành ticket `ED-07` độc lập cho Phòng 5**, không chặn Chặng 2 sửa UI/9-slice/`StyleBoxFlat` triển khai ngay. | Đợi vẽ xong 103 icon mới sửa UI → tắc tiến độ toàn dự án. |
| **Thẩm mỹ & Ấn tượng đầu** | Sạch, chuẩn công nghiệp nhưng Menu vẫn cô độc giữa nền đen (~88.5% trống ở `1080p`). | **Đạt chuẩn Tactics Diorama + Factorio/Mindustry** ngay từ màn hình đầu tiên, lại nhẹ và zero rủi ro sim. | Nặng, dễ lỗi khởi tạo. |

---

## 2. Bảng Điểm 7 Trục (`1–10`) Đối Chiếu 4 Game Mẫu

| Trục đánh giá | Mindustry | Factorio *(0.17+)* | Into the Breach | Tactics Ogre / FFT / SoC | **`MInd` hiện tại (`ui_audit_v5`)** | Dẫn chứng thực tế (`PNG` + `file:line`) |
|---|---:|---:|---:|---:|---:|---|
| **1. Phối màu 60-30-10 & Tách tầng sáng** | 8.5 | 9.5 | 9.0 | 9.5 | **4.0** | `01..09`: `6/7` texture mang viền/lõi đồng thau sáng (`gen_earthy_ui.py:131-140`), `_border_tint` trả `Color.WHITE` (`ui_theme.gd:135-145`) → Box Soup; `hdr_2d` làm PNG thô sập tối. |
| **2. Bố cục `MainMenu` & Ấn tượng đầu** | 9.0 | 8.0 | 8.5 | 9.5 | **4.0** | `01_main_menu_1080p.png`: `MainMenuCard` chiếm `11.48%` giữa `88.5%` nền hex đen + chữ debug `// SURVEY ACTIVE` (`main_menu.gd:445-450`); 6 nút đồng phục; `SpinBox` mũi tên trắng. |
| **3. HUD Trước mặt (`720p` / `1080p`)** | 9.0 | 8.5 | 9.5 | 8.0 | **6.0** | `02`, `02b`, `09`: Chiếm `6.13%` (`1080p`) / `13.28%` (`720p`) rất gọn, nhưng dùng emoji `⚡`/`⚔`/`⚙` (`hud.gd:180,334`), `07` Popover đè `100%` Minimap, `09` `TẠM DỪNG` `CR=2.18:1` raw / `4.03:1` sRGB. |
| **4. `BuildBar` & Tooltip** | 9.0 | 9.0 | 8.5 | 7.5 | **4.5** | `02`, `02b` (`ui_metrics.json`): `BuildBar` phình `119px` tràn đáy `17px`/`13px` khi mở `BuildTooltip` (`build_bar.gd:268` `top_level=false`); `NINE_SLICE_MARGIN=10` bóp tab `22px`; `69/81` icon cũ. |
| **5. Minimap & Điều hướng** | 8.5 | 8.5 | 8.0 | 8.5 | **6.5** | `02`, `08`: Gọn `150×150`, nhưng lặp nút `Map` + `⤢` (`hud.gd:420`, `minimap_panel.gd:212`), `3` lớp viền chồng, vùng FoW đen đặc `85–90%`, chip hướng dẫn `08` có ô vuông xám thừa. |
| **6. Bảng phụ (`Inspector`, `TechTree`, `Settings`, `Kho`)** | 8.0 | 9.5 | 8.5 | 9.0 | **4.0** | `03` 8 nút công thức giống hệt nhau; `04b` `TechTree` thiếu backdrop & đè `5` cụm (`84%` màn hình), sọc vuông đen Bayer; `05` `HSlider`/`CheckBox` méo; `06` `Kho` cắt chữ cột 1 & 3. |
| **7. Typography, Ngôn ngữ & WCAG 2.1** | 8.5 | 9.0 | 9.5 | 9.0 | **5.0** | `5` vị trí `font_size=10` (`hud.gd:394,440`, `build_bar.gd:412,428,452`); tiếng Anh/Việt/viết tắt lẫn lộn; nhiều màu chữ `< 4.5:1` ngay cả trong sRGB thật (`muted 3.24`, `fluid 3.27`, `ok 3.89`, `err 4.09`). |
| **Điểm trung bình** | **8.6** | **8.9** | **8.9** | **8.7** | **4.9** | **Đạt không gian gọn gàng, rớt nặng ở hệ viền 9-slice, phân cấp trạng thái và WCAG AA.** |

---

## 3. Bảng "Học Được Gì Từ Mỗi Game Mẫu"

| Game mẫu | Nguyên tắc rút ra | Áp dụng trực tiếp vào `c:\MInd` (`v5.1`) |
|---|---|---|
| **Mindustry** | HUD công nghiệp neo sát mép; Build Dock dùng nền ô sẫm phẳng để icon máy tự nổi; `MainMenu` sống động khoe công trình. | • `BuildBar`: Thẻ nền `S0 (#15191E)` phẳng, bỏ đinh tán; chỉ sáng viền đồng thau `2px` ở ô đang chọn.<br>• Gộp điều khiển Minimap, bỏ tick/viền đè.<br>• `MainMenu` B-Hybrid ghép sa bàn diorama thật (`C1`, `K1`, `V1`, `M1`, `player_drone`). |
| **Factorio** *(GUI Overhaul 0.17+)* | **Value Separation thay Border Soup:** phân tầng bằng độ sáng `S0 → S1 → S2`, xóa sạch họa tiết lưới/vân kéo giãn, phân biệt rõ 5 trạng thái nút (Primary / Secondary / Selected / Hover / Disabled). | • Xóa dải Bayer ở vùng co giãn `10..53px` của 9-slice; dùng `StyleBoxFlat` sắc nét cho widget `<28px` và khung con.<br>• Nút đang chọn (`Inspector` recipe, `BuildBar` tab) dùng nền rêu/vạch đáy `2px`, nút Phá dùng đỏ cảnh báo rõ. |
| **Into the Breach** | **Playfield > 78%:** giữ viền mỏng, số `tabular-nums`, chữ lỗi/cảnh báo tông san hô/hổ phách dễ đọc, ẩn nhiễu khi chưa cần thiết. | • Giữ Persistent HUD `<= 7%` (`1080p`) và `<= 15%` (`720p`).<br>• Đổi mọi chữ lỗi sang `COL_ERR_TEXT (#E58577)` / `#F29F92`, chữ Tạm dừng sang `#8ED0EE` (`> 8:1`). |
| **Tactics Ogre / FFT / SoC** | Vật liệu Đá xám – Than – Giấy da (`#EAE5DA`) – Đồng thau (`#C69B53`) **tiết chế làm nẹp điểm nhấn**; Menu bất đối xứng 38/62. | • Đồng thau chỉ xuất hiện ở khung Modal/Focus và mục đang chọn — viền mặc định trả về Đá xám `#3A414A 1px`.<br>• Chuyển `MainMenu` sang cột trái `~380px` + sa bàn diorama `62%` bên phải. |

---

## 4. Toàn Bộ Phát Hiện Xếp Hạng `🔴 High` / `🟡 Medium` / `🟢 Low`

### 🔴 High (Phải sửa ngay ở Chặng 2)
1. **H1 — `BuildBar` phình `119px` & tràn đáy màn hình khi hover Tooltip (`02_gameplay_1080p.png`, `02b_gameplay_720p.png`):**
   - `src/ui/build_bar.gd:268`: `_tooltip_panel.top_level = false` làm `PanelContainer` cộng chiều cao Tooltip vào minimum size → `BuildBar` nhảy từ `100px` lên `119px`, tràn đáy `17px` ở `1080p` (`y=978..1097`) và `13px` ở `720p` (`y=614..733`).
2. **H2 — `HUD_SystemPopover` đè kín `100%` lên `MinimapCard` (`07_system_popover_1080p.png`):**
   - `src/ui/hud.gd:601-611`: `_system_popover` (`[1714, 44, 198, 172]`) trùng trực tiếp lên `MinimapCard` (`[1758, 46, 150, 150]`). Cần dịch `Popover` sang trái `Minimap` (`x = _cluster_right.position.x - sys_w - 8` hoặc bên trái vùng `[1758..1908]`).
3. **H3 — `TechTreePanel` thiếu `Backdrop` tối mờ & đè `5` cụm ở `720p` (`04_tech_tree_1080p.png`, `04b_tech_tree_720p.png`):**
   - `src/ui/tech_tree_panel.gd:122-145`: Không có `ColorRect` dim backdrop như `SettingsModal` hay `MinimapExpanded`. Ở `720p`, panel `[100, 20, 1080, 680]` (`84.0%` màn hình) đè chéo lên `HUD_ClusterLeft`, `HUD_ClusterCenter`, `HUD_ClusterRight`, `MinimapCard` và `BuildBar`; mỏ quặng ngoài map lọt qua nền `0.92`.
4. **H4 — Box Soup đồng thau & dải Bayer kéo giãn trên `6/7` file `assets/ui/*.png` (`01..09`, `gen_earthy_ui.py:76-140`, `ui_theme.gd:135-212`):**
   - `panel_cyber.png` (`#363B42`), `panel_cyber_elevated.png` (`#474942`), `btn_cyber_normal.png` (`#464E56`), `btn_cyber_hover.png` (`#5E666E`), `btn_cyber_active.png` (`#9B7534`) đều sáng hơn hằng số nền `#1B1E23` và mang viền đồng thau sáng; `_border_tint` bỏ qua tham số `bg` và pha chỉ `26%` màu trạng thái → nút chọn công thức & nút `Phá công trình` trong `03_inspector_building_1080p.png` giống hệt nhau; `04` có dãy ô vuông đen Bayer kéo giãn đáy cột `T0–T3`.
5. **H5 — `NINE_SLICE_MARGIN = 10.0` bóp méo widget `<= 26px`, `HSlider` và `CheckBox` (`02b`, `05`, `09`, `ui_theme.gd:35,334-366`):**
   - Biên `10+10 = 20px` nuốt hết ruột nút `22px` ở `BuildBar` tab/tool, nút `22×22` trên Minimap, nút `26px` trên HUD; biến `HSlider` (`05`) thành thanh dày lồi góc vuông 9-slice; làm `CheckBox` bật (`05`) đóng khung đồng thau quanh cả dòng chữ và dấu tích `✓` bị mờ xám `#544F45` (`0` pixel xanh lá).
6. **H6 — Rớt chuẩn WCAG 2.1 AA (`< 4.5:1`) ngay cả trong sRGB thật trên nhiều nhãn quan trọng (`dept6_measurements.md §3`):**
   - `tooltip_meta` (`3.56:1` sRGB / `3.07:1` raw), `inspector_meta` (`3.24:1` / `1.81:1`), `MainMenu_tag` (`3.28:1` / `1.84:1`), `Kho` dòng `= 0` (`3.35:1` / `1.72:1`), `TechTree` node `HIDDEN` (`3.33:1` / `1.79:1`), `TechTree` nút disabled (`3.48–4.22:1` / `1.97:1`), `Quân: 2/10` (`3.27:1` / `2.09:1`), `Chọn: 1` (`3.89:1` / `2.28:1`), `TẠM DỪNG CHIẾN THUẬT` (`4.03:1` / `2.18:1`), `Địch: 5` (`4.29:1` / `3.89:1`), `23/160 kW` (`4.09:1` sRGB), `btn_cyber_active` (`3.35:1` / chữ focus `1.65:1`).
7. **H7 — Cắt chữ trong `Kho Trung Tâm` (`06_core_storage_kho_1080p.png`, `hud.gd:844-861`):**
   - Lưới `3` cột trong chiều rộng `560px` cắt mất chữ số cuối của `"Vi mạch điều khiển: 500/100"` và `"Đạn / Vũ khí hạng nặng: 500,"`.

### 🟡 Medium (Cần xử lý trong Chặng 2 / Ticket riêng)
8. **M1 — Lỗi hiểu nhầm `hdr_2d = true` trong pipeline chụp ảnh & quan sát UI (`project.godot:88`, `capture_visual_slice.gd:943`):**
   - `ViewportTexture.get_image()` xuất pixel linear khiến ảnh PNG tối `x^2.2` (`#363B42 → #090B0E`). Cần áp `img.linear_to_srgb()` trong script QA khi `hdr_2d == true` để ảnh audit phản ánh đúng màu swapchain trên màn hình người chơi.
9. **M2 — Hai thế hệ icon `BuildBar` (`69/81`) & `Resource` (`34/54`) (`dept5_art_audit.md §2`):**
   - `69/81` công trình fallback về `*_idle.png` cũ (lệch màu, khoét lỗ đen ở `K2..K7`, `32→36px` lệch tỷ lệ); `34/54` tài nguyên vẫn là `24×24` cũ (gồm `copper_ingot`, `steel`, `concrete` trên HUD); `coal.png` tàng hình trên nền tối. *(Tách thành ticket `ED-07` cho Phòng 5 để không chặn sửa code UI.)*
10. **M3 — Vi phạm luật `>= 11px` tại `5` vị trí (`build_bar.gd:412,428,452`, `hud.gd:394,440`):** Dùng `font_size = 10`.
11. **M4 — Ngôn ngữ lai Cyber-Debug & Emoji hệ điều hành (`main_menu.gd:127,445-450`, `hud.gd:180,334`, `inspector.gd:16-23`):**
    - `MainMenu` chứa `// SURVEY ACTIVE`, `COMMAND_CORE :: READY`, `STATUS: STANDBY [OK]`, `TACTICAL INDUSTRIAL...`; HUD dùng `⚡`, `⚔`, `⚙` rơi về `Segoe UI Symbol` nhỏ/lệch tông.
12. **M5 — `DESIGN.md` mâu thuẫn nội bộ (`dept5_art_audit.md §4`):** Xung đột giữa `00` (`v5.0 Earthy`, `Nearest-Neighbor`) với `0A/0/2.1/9` (`v3.0 Cyber`, `LINEAR_WITH_MIPMAPS`), và số lượng màu tự mâu thuẫn `57` (`DESIGN.md:36`) vs `60` (`earthy_palette.py:2`) vs `64` (`ENGINE_SPEC.md:33`).
13. **M6 — Dead asset `card_cyber_selected.png` (`ui_theme.gd:27-32`) & `SpinBox` chưa theme hóa (`main_menu.gd:149`).**

### 🟢 Low (Đánh bóng)
14. **L1 — Lặp nút `Map` (`hud.gd:420`) + `⤢` (`minimap_panel.gd:212`)**, chip chú thích `Click/Kéo...` trên `08_minimap_expanded_1080p.png` gắn ô màu xám thừa, và nền `UNEXPLORED` đen đặc `90%` thiếu lưới trắc địa mờ.
15. **L2 — `Inspector` (`03`) thiếu thanh tiến độ chế tạo riêng** cho `M1` (hiện mới có text `"Tiến độ chu kỳ: 61%"`).
16. **L3 — `TechTree` đường nối `T1→T1` chồng thành vệt `||`/`|||`** (`04_tech_tree_1080p.png`) và nút `Cam: Tự do [V]` đang active trong `07` bị đổi chữ tối màu `#905416` do `font_pressed_color = COL_FOCUS`.

---

## 5. Bảng Token Màu, Quy Tắc Viền & Ranh Giới Hybrid (`v5.1`)

### 5.1. Token Màu Đề Xuất `v5.1` (sRGB chuẩn WCAG 2.1 AA/AAA)

| Token | Hex / RGBA | Vai trò | Tương phản trên `S1 (#1B1E23)` / `S2 (#252A31)` |
|---|---|---|---:|
| `COL_BG_BACKDROP` | `#121519` | Nền phủ sâu nhất | — |
| `COL_BG_SLOT` (`S0`) | `#15191E` | Lõi thẻ `BuildBar`, ô input, hộp con không viền sáng | `14.1:1` (với `#EAE5DA`) |
| `COL_BG_PANEL` (`S1`) | `Color("#1B1E23", 0.95)` | Nền chính HUD, BuildBar, Inspector, Minimap, Menu | `13.1:1` (với `#EAE5DA`) |
| `COL_BG_ELEVATED` (`S2`) | `#252A31` | Card nổi, nút mặc định, Tooltip, Popover | `11.1:1` (với `#EAE5DA`) |
| `COL_BG_HOVER` (`S3`) | `#313740` | Hover nút & hàng danh sách | `9.2:1` (với `#EAE5DA`) |
| `COL_BORDER` | `#3A414A` | **Viền đá xám mặc định (`1px`)** — thay thế viền đồng thau đại trà | — |
| `COL_BORDER_TECH` | `#4D5560` | Đường kẻ chia vùng `1px` | — |
| `COL_FOCUS` | `#C69B53` | **Đồng thau đánh bóng** (chỉ cho viền chọn/modal/active) | `5.7:1` trên `S1` (large/border) |
| `COL_FOCUS_LIGHT` | `#DEB86E` | Chữ nhấn đồng thau sáng (`tooltip_meta`, tiêu đề `MInd`) | **`7.6:1` trên `S2`** (đạt AAA) |
| `COL_TEXT_PRIMARY` | `#EAE5DA` | Giấy da sáng — chữ chính | `11.1–14.1:1` (AAA) |
| `COL_TEXT_SECONDARY` | `#C2BCB0` | Đá ấm sáng — chữ phụ | `8.5:1` trên `S1` (AAA) |
| `COL_TEXT_MUTED` | `#9A9486` | Vải lanh trầm — phím tắt, meta, hàng `= 0`, disabled | **`4.75:1` trên `S2`** (đạt AA) |
| `COL_OK` / `COL_OK_TEXT` | `#6B9E68` / `#84B880` | Viền/nền Primary CTA (`#354C32`) & chữ xanh đạt AA | **`6.5:1` trên `S2`** (đạt AA+) |
| `COL_WARN` | `#D69F4C` | Cảnh báo `SỤT ÁP`, `Hướng`, node đã hé lộ | `6.8:1` trên `S2` (đạt AA+) |
| `COL_ERR` / `COL_ERR_TEXT` | `#C95B4E` / `#E58577` | Viền/icon lỗi (`COL_ERR`) & chữ lỗi (`COL_ERR_TEXT`) | **`5.4:1` trên `S2`** (đạt AA) |
| `COL_FLUID` / `COL_FLUID_TEXT` | `#4B93B5` / `#8ED0EE` | Thanh/viền Ống & Pause (`COL_FLUID`); chữ `Quân` & `TẠM DỪNG` (`#8ED0EE`) | **`8.9:1` trên `S0/S1`** (đạt AAA) |

### 5.2. Quy Tắc Dùng Viền Đồng Thau `#C69B53` & Ranh Giới Hybrid (`StyleBoxFlat` vs `StyleBoxTexture`)

| Đối tượng UI | Cơ chế StyleBox (`v5.1` Hybrid) | Khi nào **KHÔNG** vẽ `#C69B53` | Khi nào **MỚI** vẽ `#C69B53` |
|---|---|---|---|
| **Khung lớn `>= 28px`** (`MainMenu`, `HUD` clusters, `BuildBar`, `Minimap`, `Inspector`, `Modals`, `Tooltip`) | `StyleBoxTexture` (`assets/ui/*.png` mới **không có dải Bayer giữa** và **`NINE_SLICE_MARGIN = 6.0`**, viền `3px`, notch `<=5px`) | `HUD` clusters, `BuildBar`, `Minimap` thu gọn: chỉ viền đá `#3A414A 1px`, **TẮT `attach_cyber_brackets`** | Chỉ khung **Modal nổi** (`MainMenu`, `TechTree`, `Settings`, `Inspector`, `Minimap` mở rộng, `Tooltip`) |
| **Widget `< 28px` & Control đặc biệt** (`BuildBar` tabs `22px`, `HUD` nút `26px`, nút `22×22`, `HSlider`, `CheckBox`, `ScrollBar`, `ProgressBar`) | **BẮT BUỘC `StyleBoxFlat` pixel-crisp** (`anti_aliasing = false`, viền `1–2px`) — **cấm** dùng 9-slice margin `6–10px` | Toàn bộ nút phụ, tab không chọn, `HSlider` track, `CheckBox` bình thường, section con `S0` | Chỉ nút **Primary CTA**, tab đang chọn (gạch chân `2px` `#C69B53`), hoặc trạng thái **Hover / Selected** |
| **Thẻ công trình `BuildBar` (`64×60`)** | Nền `S0 (#15191E)` + viền `1px` (hoặc `card_cyber.png` sạch mới); `card_cyber_selected.png` cho thẻ chọn | Thẻ bình thường / khóa / thiếu đồ (không tint đỏ cả ô; chỉ dùng badge `!` + chữ `COL_ERR_TEXT`) | **DUY NHẤT thẻ đang được chọn để đặt (`selected_building_id`)** lên viền `#C69B53` `2px` |

---

## 6. Wireframe ASCII Trước / Sau & Tham Chiếu Mockup

> **Xem hình render pixel thật `1920×1080` tại:** `c:\MInd\qa-reports\screenshots\ui_audit_v5\mockup_v5_1_proposal.png`  
> **Xem bảng so sánh 7 texture 9-slice tại:** `dept5_ui_proposal_preview.png`

### 6.1. `MainMenu` (`1920×1080`)
```text
TRƯỚC (01_main_menu_1080p.png — 11.48% giữa nền đen):       SAU (Phương án A — Giữ giữa):              SAU (Phương án B-Hybrid — Khuyên dùng):
+---------------------------------------------------+     +--------------------------------------+     +---------------------------------------------------+
| // SURVEY ACTIVE                  SECTOR//128x128 |     | (Nền lưới địa hình ấm, 0 chữ debug)  |     | ╔══════════════╗  SA BÀN DIORAMA TĨNH/NHẸ (62%)   |
| COMMAND_CORE :: READY                             |     |                                      |     | ║ [Drone] MInd ║  (Ghép sprite C1, K1, V1, M1,    |
|               ╔═══════════════════╗               |     |          ╔════════════════╗          |     | ║ CHIẾN TRƯỜNG ║   player_drone + tiles/nước thật |
|               ║ [Drone] MInd      ║               |     |          ║ [Drone] MInd   ║          |     | ║──────────────║   dưới vignette ấm + la bàn mờ;  |
|               ║ TACTICAL IND...   ║               |     |          ║ CHIẾN TRƯỜNG.. ║          |     | ║ [▶Chiến Dịch]║   0 khởi tạo SimWorld lúc boot) |
|               ║ [Seed: 42][Ngẫu]  ║               |     |          ║────────────────║          |     | ║ [Sandbox]    ║                                   |
|               ║ [Chơi Chiến Dịch] ║ (6 nút giống  |     |          ║ [▶Chiến Dịch]  ║ (CTA Rêu)|     | ║ [Tiếp Tục]   ║                                   |
|               ║ [Chơi Sandbox]    ║  nhau y hệt)  |     |          ║ [Chơi Sandbox] ║ (Đá)     |     | ║──────────────║                                   |
|               ║ [Tiếp Tục]        ║               |     |          ║ [Tiếp Tục]     ║ (Mờ hẳn) |     | ║ Seed:[42][Ng]║                                   |
|               ║ [CSDL Lõi][CàiĐặt]║               |     |          ║────────────────║          |     | ║ [CSDL Lõi]   ║                                   |
|               ║ [Thoát]           ║               |     |          ║ [CSDL] [CàiĐặt]║ (Tối nhẹ)|     | ║ [Cài Đặt]    ║                                   |
|               ║ [Phím tắt...]     ║               |     |          ║ [Thoát]        ║ (Đỏ trầm)|     | ║ [Thoát]      ║                                   |
|               ╚═══════════════════╝               |     |          ║ WASD·R/F·Tab   ║ (Chữ trần|     | ║ WASD·R/F·Tab ║                                   |
| EARTHY TACTICAL :: v5.0        STATUS:STANDBY[OK] |     |          ╚════════════════╝          |     | ╚══════════════╝  [Sa bàn mẫu · 0 SimWorld]       |
+---------------------------------------------------+     +--------------------------------------+     +---------------------------------------------------+
```

### 6.2. `Gameplay 1280×720`
```text
TRƯỚC (02b_gameplay_720p.png — BuildBar phình 119px, viền đồng thau khắp nơi):
y=4   [🪵560 🪨560 ⛏500 ▬500 Kho[+]]  [⚡23/160kW [SỤT ÁP] Sóng 1/15·02:29 [Gọi Sóng][Q]⚔]  [CN][Ống][Map][||][⚙]
                                                                                              [  Minimap [⤢] ] (3 lớp viền)
y=493                         [ BuildTooltip: "Tầng T1..." chữ mờ ]
y=614 [ [K·Khai][V·Vận]...[Phá[X]] ] <-- 9-slice margin=10 đè chữ 22px
      [ [1 ✓ K1·2x2] [2 ✓ K2·2x2]... ] <-- BỊ ĐẨY XUỐNG y=733 (TRÀN ĐÁY 13px!)

SAU (UI v5.1 — 1280×720, không tràn đáy, hết Box Soup):
y=4   ┌─────────────────────────────┐  ┌─────────────────────────────────────┐  ┌──────────────────┐
      │🪵560 🪨560 ⛏500 ▬500 /1k Kho│  │ 23/160 kW [SỤT ÁP] Sóng 1/15 · Gọi [Q]│  │ CN | Ống | M | || | Hệ │
      └─────────────────────────────┘  └─────────────────────────────────────┘  └──────────────────┘
      (^-- Viền đá #3A414A 1px, StyleBoxFlat nút 26px, không emoji ⚡/⚔/⚙)       ┌──────────┐ y=46
                                                                                │ Minimap  │ (1 viền đá 1px,
y=493                         [ BuildTooltip (top_level=true, #DEB86E) ]        │ (144×144)│  lưới FoW mờ)
                                                                                └──────────┘
y=614 ┌────────────────────────────────────────────────────────────────────────────────────────────┐
      │ K·Khai  V·Vận  M·Chế  D·Điện  T·Thủ  W·Pháo  R·Bot  C·Core │ Đông [R]│ Lật [F]│ Sỏi │ Phá[X]│
      │ ══════ (gạch chân 2px #C69B53)                             (vạch 1px tách nhóm công cụ)     │
      ├────────────────────────────────────────────────────────────────────────────────────────────┤
      │ ╔1✓════╗ ┌2✓────┐ ┌3✓────┐ ┌4✓────┐ ┌5✓────┐ ┌6✓────┐ ┌7✓────┐ ┌8✓────┐ ┌9✓────┐          │
      │ ║K1·2x2║ │K2·2x2│ │V1·1x1│ │M1·2x2│ │T1b·1x│ │W1·1x1│ │V4·1x1│ │V5·1x1│ │C1·5x5│ (S0 #15191E)
      │ ╚══════╝ └──────┘ └──────┘ └──────┘ └──────┘ └──────┘ └──────┘ └──────┘ └──────┘          │
      └────────────────────────────────────────────────────────────────────────────────────────────┘ (Đáy y=714 <= 720!)
```

---

## 7. Kế Hoạch Triển Khai Chặng 2 Theo Phòng & Ma Trận Bảo Toàn Test

### 7.1. Phân công Chặng 2
| Phòng ban | Phạm vi tệp | Nhiệm vụ Chặng 2 |
|---|---|---|
| **`dept-4b` (UI/UX)** | `src/ui/{ui_theme, main_menu, hud, build_bar, minimap_panel, inspector, tech_tree_panel, settings_modal}.gd` | • Áp bảng token `v5.1`, Hybrid `StyleBoxFlat` (widget `<28px`, `HSlider`, `CheckBox`, `ScrollBar`, `ProgressBar`, section con) vs `StyleBoxTexture` (`margin=6px` cho panel lớn), nối `card_cyber_selected.png`, theme hóa `SpinBox`.<br>• Fix 4 lỗi layout: `_tooltip_panel.top_level = true` (`BuildBar <= 100px`), dịch `_system_popover` khỏi `MinimapCard`, thêm `ColorRect` backdrop cho `TechTreePanel` & co gọn cho `720p`, chống cắt chữ `Kho Trung Tâm`.<br>• Làm `MainMenu` Phương án B-Hybrid (bộ ghép sprite tĩnh/nhẹ + 4 bậc CTA + xóa debug text), xóa emoji `⚡`/`⚔`/`⚙` trên HUD/Inspector, nâng `5` chỗ `font_size=10 → >= 11`. |
| **`dept-5-art` (Art)** | `tools/blender_forge/gen_earthy_ui.py`, `assets/ui/*.png`, `DESIGN.md` *(và ticket riêng `ED-07` cho `103` icons)* | • **Đợt UI ngay (không chờ icon):** Xuất lại `7` texture `assets/ui/*.png` sạch dải Bayer vùng co giãn, bỏ viền đồng thau khỏi `panel_cyber.png` & `btn_cyber_normal.png`, giảm viền về `3px` + notch `<=5px` (`margin=6px`), hạ sáng nền phù hợp `#1B1E23 / #252A31`. Dọn sạch mâu thuẫn `DESIGN.md` (`00.2` vs `0A/0/2.1/9`) & thống nhất `57` màu.<br>• **Ticket `ED-07` độc lập:** Phủ `69/81` icon công trình + `34/54` icon tài nguyên chuẩn Earthy (tăng sáng `coal.png`). |
| **`dept-6` (QA)** | `tests/capture_visual_slice.gd`, `tests/validate_visuals.py`, `qa-reports/*` | • Bổ sung xử lý `if ProjectSettings.get_setting("rendering/viewport/hdr_2d", false): img.linear_to_srgb()` trước `save_png()` (hoặc chụp cả 2 kiểm chứng) để PNG Audit khớp màn hình.<br>• Chạy lại full `run_tests.gd`, `validate_data.ps1`, `validate_visuals.py` và chụp lại 12 ảnh `ui_audit_v5` nghiệm thu Chặng 2 (`0 overlap`, `0 clip`, `100% WCAG AA`, `STDERR = 0`). |

### 7.2. Ma trận Bảo toàn `100%` Assertions trong `c:\MInd\tests\run_tests.gd`

| Assertion / Biến kiểm tra (`tests/run_tests.gd`) | Dòng | Cách bảo toàn trong Chặng 2 |
|---|---:|---|
| `_main_menu._seed_spin`, `get_seed_value()` | `1270–1271` | Giữ nguyên `_seed_spin: SpinBox` & phương thức `get_seed_value()`, chỉ gán `Theme` cho mũi tên/ô nhập. |
| `tech_tree._collect_db_entries`, `_db_search_edit`, `_active_tab` (`world == null`) | `1276–1292`, `1817–1827` | `MainMenu` B-Hybrid dùng sprite tĩnh ghép trực tiếp, **KHÔNG** tạo `SimWorld`; giữ nguyên toàn bộ API `TechTreePanel`. |
| `_settings_modal._card`, `_chk_shake`, `_slider_master`, `_chk_glow` | `1298–1313`, `1409`, `2011–2013` | Giữ nguyên tên biến/node, chỉ đổi `StyleBoxFlat` cho `HSlider` và `CheckBox`. |
| Zero-overlap `1280×720`, `1920×1080`, `2560×1080` (`_cluster_left/center/right`, `build_bar`, `minimap`, `inspector`) | `1336–1378` | Giữ `Top bar <= 44px`, `BuildBar <= 100px` (nhờ `top_level = true` cho tooltip), `Minimap 150×150`, `Inspector 284–316px`. |
| `build_bar._tooltip_panel`, `_slot_entries`, `_select_group` | `1382–1388` | Giữ nguyên `_tooltip_panel` & `_clamp_tooltip_to_viewport()`, cập nhật bằng `global_position` khi `top_level = true`. |
| `minimap._card`, `is_expanded()` | `1401–1405`, `1440–1444`, `1836–1851` | Giữ nguyên `_card` và logic toggle `[M]`. |
| `build_bar._orient_lbl.text.find("Nam") / find("Bật")` | `1431–1437` | Giữ nguyên `_orient_lbl` ẩn đồng bộ `"Hướng: ... · Lật: ..."`. |
| `hud._btn_freecam.button_pressed`, `hud._btn_auto_combat.button_pressed` | `1450–1458` | Giữ nguyên 2 `Button` với `toggle_mode = true`. |
| `hud._right_grid.get_child_count() == 5` & `hud._system_popover != null` | `1995–2001` | Giữ nguyên **đúng 5 `Button`** trong `_right_grid` và `_system_popover` (chỉ dịch tọa độ popover không đè Minimap). |
| Không có `Button` nào trong `build_bar` chứa `"CN"` hoặc `"Công nghệ"` | `2004–2010` | Giữ nguyên danh sách tab `K..C` và 4 nút công cụ `R/F/Sỏi/X`. |
