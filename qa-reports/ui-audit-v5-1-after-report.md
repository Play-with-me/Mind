# Báo Cáo Nghiệm Thu Chặng 2 (`UI v5.1`) — So Sánh Trước / Sau (`ui_audit_v5` vs `ui_audit_v5_after`)

- **Ngày nghiệm thu:** 2026-12-27 · **Nhánh:** `feat/earthy-diorama` · **Phòng phụ trách:** Phòng 6 (`dept-6`)
- **Kết luận cổng Gate:** **`🟢 PASS / GO — 0 🔴 Blocker / 0 🟡 Major / 0 STDERR`**
- **Chứng cứ ảnh Trước (`12` PNG):** `c:\MInd\qa-reports\screenshots\ui_audit_v5\01..09*.png`
- **Chứng cứ ảnh Sau (`12` PNG sRGB chuẩn):** `c:\MInd\qa-reports\screenshots\ui_audit_v5_after\01..09*.png` + `ui_metrics.json`

---

## 1. Kết Quả Bộ Kiểm Định Tự Động (Chạy Tuần Tự Sau `--import`)

| Cổng kiểm tra | Lệnh thực thi | ExitCode | Kết quả & Số liệu |
|---|---|---:|---|
| **Godot Re-import** | `godot --headless --path c:\MInd --import` | `0` | Nạp lại đủ 7/7 `assets/ui/*.png` & toàn bộ resource `0` lỗi. |
| **Validator Art (`art_lock_earthy`)** | `python c:\MInd\tests\validate_visuals.py --scope art_lock_earthy` | `0` | **`190 checks passed, 0 errors, 0 warnings`**. |
| **Validator Data (`QA-D01..D08`)** | `powershell -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` | `0` | `Resources=54 (Base=21), Biomes=6, Buildings=81 (GDD=74), Recipes=40, TechNodes=26` + **`5/5` RED-proof PASS**. |
| **Sim Core Self-Check** | `godot --headless --path c:\MInd --script res://src/sim/self_check.gd` | `0` | **`29 passed, 0 failed`**. |
| **Integration & Regression Suite** | `godot --headless --path c:\MInd --script res://tests/run_tests.gd` | `0` | **`221 passed, 0 failed`**, benchmark `QA-P01 = 302.69 ms / 60 ticks` = **`5.045 ms/tick`** (`< 10.0 ms/tick`). |
| **GDScript Syntax (`--check-only`)** | Kiểm tra toàn bộ `src/` + `tests/` (`res://` paths) | `0` | **`SYNTAX_CHECKED=43, SYNTAX_FAIL=0`**. |
| **Live Vulkan Capture (`ui_audit_v5_after`)** | `godot --path c:\MInd --script res://tests/capture_visual_slice.gd -- --slice ui_audit_v5_after` | `0` | `12/12` PNG (`linear_to_srgb()` chính xác) + `ui_metrics.json`, `STDOUT = 1560 bytes`, **`STDERR = 0 bytes`**. |

---

## 2. So Sánh Trước / Sau Layout, Bounding Box (`Rect2`) & Độ Che Phủ Màn Hình

| Ảnh / Thành phần | Trước (`ui_audit_v5`) | Sau (`ui_audit_v5_after`) | Trạng thái Sửa lỗi |
|---|---|---|---|
| **`01_main_menu_1080p`** (`MainMenuCard`) | `[715, 297, 490, 486]` (`11.48%`) giữa nền đen, 6 nút giống nhau, chữ debug `// SURVEY ACTIVE` | **`[56, 313.5, 440, 453]` (`9.61%`)** lệch trái (`~38/62`) + sa bàn diorama tĩnh/nhẹ (`C1`, `K1`, `V1`, `M1`, `5×T1b`, `W1`, `player_drone`, nước), 4 bậc CTA, 0 chữ debug | `🟢 ĐÓNG` |
| **`01b_main_menu_720p`** (`MainMenuCard`) | `[429, 120, 421.4, 479]` (`21.90%`) | **`[41, 133.5, 440, 453]` (`21.63%`)** (`~42/58`), sa bàn rõ nét, không cắt chữ | `🟢 ĐÓNG` |
| **`02_gameplay_1080p`** (`BuildBar` + `BuildTooltip`) | `BuildBar = [600, 978, 720, 119]` (**TRÀN ĐÁY `17px`**, `y+h=1097 > 1080`), persistent `6.79%` | **`BuildBar = [600, 978, 720, 96]` (`y+h=1074 <= 1080`)**, `BuildTooltip = [810, 857, 360, 113]` (`top_level = true`), persistent **`6.07%`** (tổng **`8.04%`**) | `🟢 ĐÓNG H1` |
| **`02b_gameplay_720p`** (`BuildBar` + `BuildTooltip`) | `BuildBar = [280, 614, 720, 119]` (**TRÀN ĐÁY `13px`**, `y+h=733 > 720`), persistent `14.76%` | **`BuildBar = [280, 618, 720, 96]` (`y+h=714 <= 720`)**, `BuildTooltip = [490, 497, 360, 113]`, persistent **`13.08%`** (tổng **`17.49%`**) | `🟢 ĐÓNG H1` |
| **`03_inspector_building_1080p`** (`BuildingInspector`) | `[1592, 204, 316, 745]`, 8 nút công thức & nút Phá giống hệt nhau, chỉ có text `61%` | **`[1592, 204, 316, 764]`**, công thức đang chọn (`✓ 2 Quặng Sắt → 1 Sắt thỏi`) sáng viền xanh, có **thanh tiến độ chu kỳ (`59%`)**, nút Phá đỏ rõ (`#E58577`), `0` overlap | `🟢 ĐÓNG H4/L2` |
| **`04_tech_tree_1080p` & `04b_tech_tree_720p`** (`TechTreePanel`) | Không backdrop; `720p` `[100, 20, 1080, 680]` đè 5 cụm; dãy ô vuông Bayer ở đáy | Có **`ColorRect` backdrop tối mờ `0.88`**; `1080p` `[440, 220, 1040, 640]`, `720p` **`[120, 40, 1040, 640]`** (`0` đụng Top HUD `y=4..38`); **0 sọc Bayer**, tách rõ 4 trạng thái node | `🟢 ĐÓNG H3/H4` |
| **`05_settings_modal_1080p`** (`SettingsCard`) | `HSlider` lồi góc 9-slice; `CheckBox` bật bọc khung cam; dấu tích mờ xám `#544F45` | **`[700, 324, 520, 432]`**, `HSlider` phẳng sắc nét, `CheckBox` không viền bao chữ, dấu tích xanh `#6B9E68` rõ ràng, nút `Lưu & Đóng` Primary CTA xanh rêu | `🟢 ĐÓNG H5` |
| **`06_core_storage_kho_1080p`** (`HUD_CorePopup`) | `[8, 44, 560, 470]`, 3 cột cắt chữ (`Vi mạch điều khiển: 500/100`, `Đạn / Vũ khí hạng nặng: 500,`) | **`[8, 44, 640, 470]`**, **2 cột**, **`0` cắt chữ** (`Đạn / Vũ khí hạng nặng 500/1000`, `Vi mạch điều khiển 500/1000` đủ 100%) | `🟢 ĐÓNG H7` |
| **`07_system_popover_1080p`** (`HUD_SystemPopover`) | `[1714, 44, 198, 172]` **đè kín 100%** `MinimapCard [1758, 46, 150, 150]` | **`[1550, 44, 198, 172]`** tách khỏi `MinimapCard [1758, 46, 150, 150]` (`10px` khe hở, **`0%` chồng lấn**), `Về Menu Chính [Esc]` viền/chữ đỏ rõ | `🟢 ĐÓNG H2` |
| **`08_minimap_expanded_1080p`** (`MinimapCard`) | `[639, 195, 642, 690]`, FoW đen đặc, chip hướng dẫn có ô xám thừa | **`[639, 196, 642, 688]`**, có **lưới trắc địa mờ** trên nền FoW, chip hướng dẫn sạch (bỏ ô xám thừa) | `🟢 ĐÓNG L1` |
| **`09_pause_and_combat_hud_1080p`** (`PauseBanner` & Combat HUD) | `TẠM DỪNG CHIẾN THUẬT` mờ tối (`2.18:1` raw / `4.03:1` sRGB), `Quân`/`Chọn` fail AA | `HUD_ClusterCenter = [617, 4, 686, 34]`, `HUD_PauseBanner = [820, 44, 280, 30]`, toàn bộ nhãn đạt **WCAG AA–AAA (`5.98–10.43:1`)** | `🟢 ĐÓNG H6` |

---

## 3. Đối Chiếu WCAG 2.1 Thực Tế Trên Pixel PNG (`ui_audit_v5` vs `ui_audit_v5_after`)

> Toàn bộ mẫu phía trước trên `12` ảnh `ui_audit_v5_after` đều đạt **`>= 4.5:1` WCAG AA** (**`0` mẫu lỗi** trong `after_analysis.json`).

| Vai trò / Thành phần | Trước (PNG thô → sRGB) | Sau (`ui_audit_v5_after` PNG sRGB thật) | Cặp màu đo thật `(FG / BG)` | Đánh giá |
|---|---|---|---|---|
| **`normal`** (`Chơi Chiến Dịch`, `Mở khóa ngay`, `Đông [R]`) | `11.68–12.04` → `9.95–10.04:1` | **`7.49 – 14.05 : 1`** | `#EAE5DA / #354C32` · `#EAE5DA / #252A31` · `#EAE5DA / #15191E` | **AAA** |
| **`hover`** (`Thẻ K4·2x2`, `BuildBar`) | `11.36` → `10.09:1` | **`11.97 – 12.84 : 1`** | `#EAE5DA / #262723` | **AAA** |
| **`disabled`** (`TechTree: Cần mở nhánh trước`) | `1.97` → `3.48–4.22:1` *(FAIL)* | **`5.73 – 6.28 : 1`** | `#9D9A8D / #151A1F` | **AA+ (Đạt)** |
| **`warning`** (`SỤT ÁP`, `Hướng: Bắc`) | `3.88–3.90` → `4.81–5.19:1` | **`6.71 – 7.50 : 1`** | `#D69F4C / #15191E` · `#D69F4C / #1F2328` | **AA+ / AAA** |
| **`error`** (`Địch: 5`, `Phá công trình`, `Thoát`) | `3.89` → `4.29:1` *(FAIL)* | **`5.98 – 6.68 : 1`** | `#E58577 / #1F2328` · `#E58577 / #2A1918` | **AA+ (Đạt)** |
| **`power`** (`Điện: 23/160 kW (14%)` / `720p`) | `4.68` → `4.09:1` *(FAIL)* | **`4.85 – 5.98 : 1`** | `#E58577 / #2F3331` · `#E58577 / #1F2328` | **AA (Đạt)** |
| **`fluid`** (`TẠM DỪNG CHIẾN THUẬT`, `Quân: 2/10`) | `2.09–2.18` → `3.27–4.03:1` *(FAIL)* | **`9.33 – 10.43 : 1`** | `#8ED0EE / #15191E` · `#8ED0EE / #1F2328` | **AAA (Đạt)** |
| **`ok`** (`Chọn: 1`, `BuildTooltip` chi phí xanh) | `2.28–2.36` → `3.89–4.16:1` *(FAIL)* | **`6.55 – 6.80 : 1`** | `#84B880 / #262723` · `#83B77F / #1F2328` | **AA+ (Đạt)** |
| **`tiêu đề MInd`** (`MainMenu` `30–34px`) | `3.27` → `4.66:1` | **`9.12 : 1`** | `#DEB86E / #1B1C19` | **AAA (Đạt)** |
| **`text phụ MainMenu`** (`CHIẾN TRƯỜNG...`, `Phím tắt`) | `1.84–3.79` → `3.28–5.12:1` *(FAIL)* | **`5.67 – 9.06 : 1`** | `#9A9486 / #1B1C19` · `#C2BCB0 / #1B1C19` | **AA+ / AAA** |
| **`tab BuildBar`** (`K·Khai` active / `V·Vận..C·Core`) | `10.98–11.87` → `9.01–9.13:1` | **`6.68 – 7.77 : 1`** | `#DDB76E / #252A31` · `#C2BCB0 / #2B2F33` | **AA+ / AAA** |
| **`tooltip`** (`title / meta / cost / notes`) | `meta 3.56:1`, `green 4.16:1` *(FAIL)* | **`6.55 – 11.97 : 1`** | `#EAE5DA`, `#DEB86E`, `#84B880`, `#C2BCB0` / `#262723` | **AA+ / AAA** |
| **`muted / hidden`** (`Inspector` meta, `TechTree` ẩn) | `1.79–1.81` → `3.24–3.33:1` *(FAIL)* | **`5.67 – 5.85 : 1`** | `#9A9486 / #1B1C19` · `#9A9486 / #15191E` | **AA (Đạt)** |

---

## 4. Ghi Nhận Thẳng Về Khía Cạnh Không Thuộc Blocker (Tech Debt Đã Khóa Phạm Vi)

1. **Ticket `ED-07` (`103` icons công trình & tài nguyên cũ):** Như đã thống nhất ở Chặng 1, `K2..K9` trên `BuildBar` và `34/54` icon tài nguyên trong `Kho` vẫn dùng bộ sprite/icon cũ, chờ `dept-5-art` xử lý trong ticket `ED-07` độc lập.
2. **Dải `BuildBar` dưới `Backdrop` ở `720p` (`04b_tech_tree_720p.png`):** `TechTreePanel` (`[120, 40, 1040, 640]`) đã tách hoàn toàn khỏi Top HUD (`y=4..38`), còn mép dưới của `BuildBar` (`y=680..714`) nằm phía sau lớp `Backdrop` tối mờ `0.88` (không chồng lấn tương tác, cùng cơ chế với `SettingsModal` và `MinimapExpanded`).
3. **Nút `Tiếp Tục (Tải Bản Lưu)` ở `01_main_menu`:** Vì thư mục `user://savegame.json` tồn tại sẵn trên máy test nên nút này hiển thị ở trạng thái khả dụng; trạng thái `disabled` thực tế đã được kiểm chứng trực tiếp trên nút `Cần mở nhánh trước` ở `04_tech_tree_1080p.png` (`CR = 5.73–6.28:1`).
