# Báo Cáo Nghiệm Thu Thị Giác & Hồi Quy Toàn Hệ Thống — `feat/visual-overhaul`

> **Phòng thực hiện:** Phòng 6 · QA & Verification (`dept-6`) · **Ngày chốt:** 2026-12-26  
> **Phạm vi:** Wave 0 → Wave 3 (`V-01` → `V-11`) · **Kết luận chung:** `🟢 PASS — 0 🔴 Blocker · 0 🟡 Major`

---

## 1. Kết luận Nghiệm thu (BLUF)

- **Trạng thái phát hành nhánh `feat/visual-overhaul`:** `🟢 ĐẠT CHUẨN TOÀN PHẦN`.
- **Hồi quy & Lõi mô phỏng (`data/`, `src/sim/`, `src/combat/`):** Bảo toàn 100% logic & cân bằng (`207/207` PASS trong `tests/run_tests.gd`, `29/29` PASS trong `src/sim/self_check.gd`, `5/5` RED-proof trong `tests/validate_data.ps1 -RunMutationCheck`, `QA-P01 = 5.230 ms/tick < 10.0 ms/tick`).
- **Tài sản đồ họa & Typography (`assets/`):** Vượt 100% kiểm định tự động (`514/514` checks PASS trong `tests/validate_visuals.py --scope all`) cho 81 công trình, 6 Biomes, 54 tài nguyên (`12×12` + `24×24`), 19 mỏ, 17 đơn vị và 4 font SIL OFL (`Be Vietnam Pro` + `JetBrains Mono`).
- **Soi ảnh chụp thật từ rasterizer Godot (Vulkan Forward+):** Cả 5 ảnh nghiệm thu cuối (`1920×1080` & `1280×720`) và 4 Contact Sheet đều sạch lỗi tràn/chồng lấp/nhòe Bloom; thể hiện rõ nghệ thuật Pixel Art 3 lớp (`_idle` + `_top`/`_turret` + `_emissive` HDR Glow), X-Ray Lớp 0 `100%`, bờ nước/dung nham auto-tile, vòm khiên `T11`, radar `T5` và chiến đấu với `boss_juggernaut`.

---

## 2. So sánh Trước / Sau (`plan-visual-overhaul.md` §1)

| Hạng mục | Trước (`feat/mindustry-overhaul`) | Sau (`feat/visual-overhaul`) | Bằng chứng xác nhận |
|---|---|---|---|
| **Sprite công trình & đơn vị** | Hình vuông/tròn tô màu phẳng 1 lớp | 81 công trình + 17 đơn vị theo 6 phom dáng, vát khối `315°` 4 bậc sáng-tối, viền `#0E131A`, tách lớp `_idle` / `_top` / `_turret` / `_emissive` | `validate_visuals.py --scope all` (`514/514 PASS`) + `contact_sheet_buildings.png` |
| **Lỗi kiến trúc `renderer.gd`** | `return` sớm triệt tiêu rotor/ánh lửa; băng chuyền `V1/V3/V12` vẽ chồng chevron đôi | Luôn vẽ tiếp lớp `_top` xoay & `_emissive` cộng tính (`BLEND_MODE_ADD`); lòng băng chuyền sạch chevron tĩnh (`y=10..21`), chỉ còn 1 lớp chevron động | `gameplay_base_1080p.png`, `V1/V3/V12_idle.png` |
| **Ánh sáng, Địa hình & VFX** | 0 `WorldEnvironment`/Glow, 0 hạt VFX, nước/dung nham vuông thô, mỏ `fill_rect` | `hdr_2d=true`, `glow_hdr_threshold=1.15` (UI LDR không nhòe); bờ nước/dung nham auto-tile 4 cạnh; 19 mỏ + 7 prop tự nhiên; `VfxManager` pool `<= 180` hạt (khói, tia lửa, muzzle flash, nổ, hit-flash) + Trauma Camera Shake | `gameplay_base_1080p.png`, `gameplay_combat_1080p.png`, `run_tests.gd` (`V10` assertions) |
| **Typography tiếng Việt** | Thiếu `.ttf` trong `assets/fonts/`, rơi về font hệ thống | Đóng gói đủ 4 `.ttf` SIL OFL (`BeVietnamPro` Regular/SemiBold/Bold + `JetBrainsMono-Medium`) + `OFL_LICENSE.txt` | `main_menu_1080p.png`, `gameplay_720p.png`, `run_tests.gd` (`FontFile` check) |
| **Bố cục HUD & BuildBar** | 9 nút chữ ở cụm phải HUD, lặp nút `CN [T]` ở `BuildBar` | Rút gọn cụm phải còn 5 nút (`CN[T]`, `Ống`, `Map`, `⏸`, `⚙` popover); xóa `CN [T]` lặp trên `BuildBar`; thẻ `K1..K9` hiển thị trọn vẹn ở `1080p` & `720p` | `gameplay_base_1080p.png`, `gameplay_720p.png`, `run_tests.gd` (`P2` + `V10`) |

---

## 3. Kết quả Các Cổng Kiểm Thử Tự Động (Task V-10)

| STT | Lệnh kiểm thử | Kết quả | Chỉ số chi tiết | Trạng thái |
|---|---|---|---|---|
| 1 | `python c:\MInd\tests\validate_visuals.py --scope all` | Exit `0` | `514 checks passed, 0 errors` (4 fonts + OFL, 81 buildings, 6 biomes, 54×2 icons, 19 deposits, 17 units, shores/props, V1/V3/V12 no static chevron) | 🟢 PASS |
| 2 | `powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` | Exit `0` | `Resources=54 (Base=21), Biomes=6, Buildings=81 (GDD=74), Recipes=40, TechNodes=26`; `5/5` đột biến bắt đúng `RED` | 🟢 PASS |
| 3 | `godot --headless --path c:\MInd --script res://src/sim/self_check.gd` | Exit `0` | `29 passed, 0 failed` | 🟢 PASS |
| 4 | `godot --headless --path c:\MInd --script res://tests/run_tests.gd` | Exit `0` | `207 passed, 0 failed`; Benchmark `QA-P01`: `313.78 ms / 60 ticks` = **`5.230 ms/tick`** (`< 10.0 ms/tick`) | 🟢 PASS |
| 5 | `godot --headless --check-only` + `godot --headless --quit` | Exit `0` | `self_check.gd`, `run_tests.gd`, `capture_visual_slice.gd` `--check-only` 0 lỗi; toàn dự án (`41` `.gd` files) nạp sạch `EXIT=0` | 🟢 PASS |
| 6 | `godot --path c:\MInd --script res://tests/capture_visual_slice.gd -- --slice final` | Exit `0` | Xuất đủ 5 ảnh thật từ rasterizer Vulkan 1.4 (`1920×1080` & `1280×720`) | 🟢 PASS |

---

## 4. Nghiệm Thu Thị Giác Thực Tế (Task V-11 — Soi Trực Tiếp Qua `read_file`)

### 4.1. Bộ 5 Ảnh Nghiệm Thu Cuối (`qa-reports/screenshots/`)
1. **`main_menu_1080p.png` (`1920×1080`):**
   - Logo **MInd** + icon `PlayerDrone` sắc nét với vạch nhấn cyan, chữ tiếng Việt có dấu đầy đủ (`Chơi Chiến Dịch (Sinh Tồn)`, `Seed Hành Tinh: 42`, `Cơ Sở Dữ Liệu Lõi`, `Cài Đặt`, `Thoát`), không nhòe Bloom, tương phản cao.
2. **`gameplay_base_1080p.png` (`1920×1080`):**
   - Cụm nhà máy hoạt động ổn định (`⚡ 443/384 kW (100%)`), thấy rõ `C1` bát giác + `C1_top` + HDR cyan, `K1`/`K4` khung hở lộ mỏ `iron_ore`/`tin_ore`, `M1` rực lửa lò, `M8` đủ 3 vạch phân đoạn (`cam/vàng chanh/trắng`), `D6` rực sáng cạnh hồ dung nham auto-tile, ao nước `water_shore_*` sạch sẽ, quét radar `T5`, vòm lục giác `T11`, `R1` + robot đồng minh, `PlayerDrone` đào `copper_ore` kèm tia lửa vàng.
   - HUD 3 cụm thoáng, cụm phải đúng 5 nút (`CN[T]`, `Ống`, `Map`, `⏸`, `⚙`), `BuildBar` hiển thị trọn vẹn `K1·2x2`..`K9·3x3`.
3. **`gameplay_xray_1080p.png` (`1920×1080`):**
   - Khi bật X-Ray (`Tab`), nút `Ống` sáng viền xanh, Lớp 1 giảm còn `40%`, toàn bộ mạng ống Lớp 0 (`V8a`, `V8b`, `V9`, `V13`) chạy dưới băng chuyền `V1`/`V3` hiển thị `100%` kèm mũi tên hướng dòng và màu chất lỏng riêng biệt (`Nước` xanh dương, `Dầu thô` tối, `Axit` xanh lá chanh).
4. **`gameplay_combat_1080p.png` (`1920×1080`):**
   - Đàn địch (`swarmer_ground`, `bruiser_ground`, `flier_scout`, `boss_juggernaut` `80×80` 4 nòng lõi cam rực) tiến vào tầm `VISIBLE` trước vòm khiên `T11` và phòng tuyến `T1b` + `W1/W3/W4`; thấy rõ đạn tracer, tia lửa va chạm và hạt nổ từ `VfxManager`, HUD chuyển đỏ `Sóng 1/15 · Địch: 7`.
5. **`gameplay_720p.png` (`1280×720`):**
   - Kiểm tra độ phân giải tối thiểu `1280×720`: 3 cụm HUD trên, Minimap phải, và toàn bộ thanh `BuildBar` (`K·Khai`..`C·Core`, thẻ `1..9`, thanh công cụ phải) không bị tràn khung, không cắt chữ và không chồng lấp; bắt được cả hiệu ứng `hit-flash` trắng trên mục tiêu đang trúng đạn.

### 4.2. Contact Sheets Tham Chiếu (`assets/previews/`)
- `contact_sheet_wave1.png`, `contact_sheet_buildings.png` (`81` công trình), `contact_sheet_resources.png` (`54` icon `24×24` + `12×12` + `19` mỏ), `contact_sheet_units_biomes.png` (`17` đơn vị + `6` Biomes + `water/lava_shore` + `7` props): đồng nhất bảng màu `DESIGN.md v1.2`, phân biệt rõ silhouette và tiến hóa vật liệu `T0 → T3`.

---

## 5. Nhật Ký Đóng Lỗi Từ Gate 0

| Mã lỗi | Phát hiện ở | Mô tả | Cách xử lý & Xác nhận đóng |
|---|---|---|---|
| `🔴 GATE0-B01` | Gate 0 (`V-06`) | Game nạp cache `.godot/imported/*.ctex` cũ của M1 và bỏ qua `_top`/`_emissive`/`water_*`/`deposit_*`/`prop_*` chưa có `.import` | `dept-4a/4b` bổ sung fallback `Image.load_from_file()` + PM chạy `godot --headless --import` (421 file); xác nhận **ĐÓNG** ở Re-Gate 0 & Wave 3 (`gameplay_base_1080p.png`). |
| `🟡 GATE0-M01` | Gate 0 (`V-06`) | Đáy thẻ công trình `BuildBar` bị cắt mất dòng mã `K1·2x2` ở `1080p` & `720p` | `dept-4b` tăng chiều cao `BuildBar` (`136px`) và chỉnh padding thẻ `slot_btn`; xác nhận **ĐÓNG** ở Re-Gate 0 & `gameplay_720p.png`. |

---

## 6. Kết luận Bàn Giao

**0 🔴 Blocker · 0 🟡 Major · Tất cả cổng kiểm thử & nghiệm thu thị giác đạt `🟢 PASS`.**  
Nhánh `feat/visual-overhaul` đủ điều kiện chuyển sang **Task V-12** (PM cập nhật `README.md`, `PROJECT_MEMORY.md`, commit & push GitHub).
