# Gate 0+ Visual QA Report — Sharp Studio Neo-Cyber (`SD-04`)

> **Phòng ban:** Phòng 6 · QA & Verification (`dept-6`) · **Nhánh:** `feat/cyber-overhaul`  
> **Kết luận tổng thể:** **🟡 CONDITIONAL (`1 🔴 Blocker asset budget` · `2 🟡 Visual/UI polish` · `0 STDERR` · `207/207 PASS`)**

## 1. Bảng Kết quả Cổng Kiểm thử Tự động

| Hạng mục | Lệnh | Kết quả | Chỉ số chính | Trạng thái |
|---|---|---:|---|---:|
| Asset Validator (`gate0_sharp`) | `python tests/validate_visuals.py --scope gate0_sharp` | Exit `1` | `93` checks · **`1` lỗi `EMISSIVE_BUDGET`** (`V1_emissive.png`: `7.71% > 5.0%`) · **`0 ALPHA_FRINGE`** · `0` cache `.import` | 🔴 |
| Ngân sách dung lượng | `assets/` recursive | PASS | `13.14 MB / 45.0 MB` (`29.2%`) | 🟢 |
| Live Vulkan Captures (7 góc) | `godot --path c:\MInd --script res://tests/capture_visual_slice.gd` | Exit `0` | `7/7` PNG (`1920×1080` + `1280×720`) · **`STDERR = 0`** | 🟢 |
| Headless Regression & Perf | `godot --headless --path c:\MInd --script res://tests/run_tests.gd` | Exit `0` | **`207 passed, 0 failed`** · `QA-P01 = 6.654 ms/tick` (`< 10.0 ms/tick`) | 🟢 |
| Sequential Replay A | `bot_runner.py replay` (`trace_persona_a.json` → `sharp_replay_a`) | Exit `0` | `25` bước · `p95 = 10.765 ms` · `dead_clicks = 1` (lịch sử bước 11) · **`STDERR = 0`** | 🟢 |
| Sequential Replay B | `bot_runner.py replay` (`trace_persona_b.json` → `sharp_replay_b`) | Exit `0` | `13` bước · `p95 = 11.267 ms` · `dead_clicks = 0` · **`STDERR = 0`** | 🟢 |

### Chi tiết Emissive Budget (`<= 5.0%`) & Deposit Alpha
- **Emissive % (`a > 40 && max(r,g,b) >= 120`):** `C1` `1.39%` (PASS) · `K1` `0.85%` (PASS) · **`V1` `7.71%` (`316/4096`, FAIL)** · `M1` `2.51%` (PASS) · `T1b` `1.17%` (PASS) · `W1` `1.37%` (PASS) · `player_drone` `3.62%` (PASS — đã giảm từ `6.66%`).
- **Deposit Alpha (`64×64`):** `stone`, `iron_ore`, `copper_ore`, `coal` = `0.0%` transparent (full-bleed opaque); `deposit_wood.png` = `55.6%` transparent (PASS).
- **Cache `.import`:** `0` tệp `.import` trong `tools/blender_forge/_cache`, `_cache_cyber`, `_cache_pbr`, và `tools/audio_forge/_cache`.
- **Biome `L*`:** `plains_forest_{a..d}` = `20.4%–21.1%` (giảm mạnh từ `50.7–51.1%` ở `gate0_cyber`; hơi tối hơn cận dưới `26%` trong `ENGINE_SPEC.md`); `rocky_hills_{a..d}` = `24.9%–25.1%` (sát cận dưới `26%`).

## 2. Đánh giá Thị giác Trực tiếp (So sánh `gate0_sharp` vs `gate0_cyber`)

Đã mở và soi trực tiếp đủ **7 ảnh Vulkan thật** trong `qa-reports/screenshots/gate0_sharp/` (`menu_1080p`, `zoom_075`, `zoom_100`, `zoom_150`, `xray_100`, `combat_100`, `720p`) đối chiếu `gate0_cyber/cyber_gate0_zoom_100.png` & `150.png` cùng các texture gốc `deposit_*.png`, `V1_tread.png`, `V1_emissive.png`:

| Hạng mục kiểm tra | Nhận định trung thực | Đánh giá |
|---|---|---:|
| **Độ nét `0.75× / 1.0× / 1.5× / 720p` & Bloom `C1`** | `mipmap_bias = -0.45` giúp sắc nét ở mọi mức zoom và `720p`, không thấy nhấp nháy/shimmer trên nền, tường `T1b` hay chữ UI. **Quầng bloom sương trắng trên vỏ ceramic `C1` đã biến mất hoàn toàn** (`glow_hdr_threshold = 1.28`, `glow_bloom = 0.04`). | 🟢 |
| **Dual-pass drop shadow & foundation pads** | `C1`, `M1`, `W1`, `T1b`, `PlayerDrone` có bóng đổ tách lớp rõ, tạo chiều sâu 2.5D tốt. Đế móng bê tông `5×5`/`2×2` dưới `C1`/`M1` gọn gàng. **`K1` KHÔNG có đế móng che mỏ** — nhìn xuyên rõ vỉa `iron_ore` ngay dưới chân `K1` ở `zoom_150`. | 🟢 |
| **`rocky_hills` bên phải** | **Hết hẳn bàn cờ 32px cũ** — chuyển thành nền đá xám-đen mờ liền mạch, tự nhiên hơn hẳn `gate0_cyber`. | 🟢 |
| **`V1_tread` & `wood` 3D canopy / HD props** | `V1_tread` có 4 nan sắt vát sáng rõ nét, căn khít trong lòng ray `K1 → M1 → C1`, không chevron tĩnh lỗi; tán cây `wood` và đá `prop_rock_a` nổi khối 3D đẹp, bóng mềm tự nhiên. | 🟢 |
| **X-Ray `Tab` & Combat VFX** | Chế độ X-Ray (`sharp_gate0_xray_100.png`) hạ sáng công trình mượt, làm nổi bật ống ngầm xanh `V8a/V8b`. Combat (`sharp_gate0_combat_100.png`) hiện rõ vòng xung cyan, tia đạn `W1`, lửa nòng, và bóng đỏ kẻ địch. | 🟢 |
| **Vỉa quặng nối liền (`stone / iron / copper / coal`)** | **Chưa tự nhiên, còn quá gắt/Voronoi!** Kiểm tra trực tiếp texture `64×64`: cả 4 file đều dùng lưới nứt tế bào Voronoi dày. `deposit_stone.png` trông như **mạng nhện/vết nứt trắng chói**; `deposit_coal.png` giống **đá lát tổ ong/rùa** với khe đen sắc; `deposit_iron_ore.png` hơi rối cam-gỉ khi đứng cạnh `K1` và tia đào của `PlayerDrone`. Rìa ô giáp cỏ vẫn còn hơi vuông. | 🟡 |
| **Hiệu năng render thực tế (`p95`)** | Chạy **tuần tự** (không tranh chấp GPU), `sharp_replay_a/b` vẫn giữ `p95 = 10.765 / 11.267 ms` (cao hơn mức `4.4–5.6 ms` của Wave 3 trước Cyber, nhưng vẫn `< 16.6 ms` cho 60 FPS). Có spike cục bộ khi mở modal/chuyển cảnh (`48–114 ms`: bước 6/10/11/12 ở A, bước 4 ở B). | 🟡 |

## 3. Phiếu Lỗi & Đề xuất Chuyển Phòng

| Mã | Mức | Phòng phụ trách | Mô tả & Bước khắc phục |
|---|---:|---|---|
| **`QA-SD-01`** | 🔴 | `dept-5` | **`V1_emissive.png` vượt trần `5.0%` (`316/4096 = 7.71%`).** Hai dải cyan trên ray chạy suốt chiều ngang hơi dày (2–3 px). Thu gọn còn 1 px hoặc chia vạch đứt ngắn hơn để về `<= 4.5%`. |
| **`QA-SD-02`** | 🟡 | `dept-5` | **4 vỉa mỏ nối liền (`stone/coal/iron_ore/copper_ore`) bị lưới nứt Voronoi gắt.** Giảm độ tương phản/độ dày mạng Voronoi, chuyển sang vân đá phân tầng/ụ quặng trầm hơn (đặc biệt bỏ vân trắng chói của `stone` và khe tổ ong đen cứng của `coal`) và làm mềm mép ô tiếp giáp cỏ. |
| **`QA-SD-03`** | 🟡 | `dept-4b` | **`BuildBar` (`K2..K9`) vẫn dùng sprite `*_idle.png` tối** (tồn đọng từ `QA-CY-04`) thay vì icon UI `assets/icons/buildings/*.png` sáng rõ hơn; dễ thấy ở `sharp_gate0_720p.png`. |
| **`QA-SD-04`** | 🟢 | `dept-5` / `dept-4a` | `plains_forest` `L* = 20.4–21.1%` hơi dưới cận dưới `26%` của `ENGINE_SPEC.md` (nếu muốn giữ tối mờ có thể nới nhẹ spec hoặc nâng +4–5% `L*`). Ngoài ra `p95` thực tế `~11 ms` (từ `~5 ms` Wave 3) đáng lưu ý để tối ưu draw call/shader khi lên Wave 2 (`81` nhà đầy màn hình). |

## 4. Thay đổi Script Kiểm thử Đã Thực hiện
- [validate_visuals.py](file:///c:/MInd/tests/validate_visuals.py): Thêm `--scope gate0_sharp` (emissive `<= 5.0%`, `ALPHA_FRINGE == 0`, kiểm tra `V1_tread.png`, `biome_rocky_hills_{a..d}.png`, `prop_tree_{a,b}.png`, `prop_rock_a.png`, cho phép 4 vỉa quặng full-bleed opaque trong khi bắt buộc `deposit_wood.png` có nền alpha trong suốt).
- [capture_visual_slice.gd](file:///c:/MInd/tests/capture_visual_slice.gd): Thêm `-- --slice gate0_sharp` (đặt làm mặc định), gộp luồng dùng chung cho `gate0_cyber`/`gate0_sharp` để chụp 7 ảnh live Vulkan vào `qa-reports/screenshots/gate0_sharp/`.
