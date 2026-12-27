# Báo Cáo Nghiệm Thu — CỔNG GATE 0++ Ultra-HD `128×128 px/ô` + Junctions Showcase (`JX-05`)

> **Phòng thực hiện:** Phòng 6 (`dept-6` · QA & Verification) · **Nhánh:** `feat/cyber-overhaul`  
> **Kết luận (BLUF):** **`🟢 GO (CÓ GÓP Ý NHỎ POLISH)`** — Cả 4 cổng tự động đều **Exit `0` (`0` lỗi cứng, `0` cảnh báo, `0 STDERR`, `221/221 PASS`)**. Độ nét `128×128 px/ô` tại zoom `2.25×`, tường nối `T1b` `4×4`, đường sỏi `gravel_road_atlas`, ống cong `V8b` + van 1 chiều `V9` + vòng khóa đỏ `#F43F5E`, và hiệu năng (`QA-P01 = 4.116 ms/tick`, replay `p95 = 5.557 / 4.539 ms`) đều đạt xuất sắc.

---

## 1. Bảng Kết Quả Cổng Kiểm Thử

| Hạng mục | Lệnh / Phạm vi | Kết quả | Trạng thái |
|---|---|---|---|
| Asset & Quality Validator (`Gate 0++`) | `python tests/validate_visuals.py --scope gate0_jx128` | `136 checks passed, 0 errors, 0 warnings` (`ALPHA_FRINGE = 0`, emissive `<= 5.0%`, `mipmaps=true`, `0` cache `.import`, `assets/ <= 45.0 MB`) | 🟢 PASS |
| Asset Validator (Full Repo `{1×, 2×, 4×}`) | `python tests/validate_visuals.py --scope all` | `524 checks passed, 0 errors, 0 warnings` | 🟢 PASS |
| Headless Test Suite (`+14 JX05 tests`) | `godot --headless --script res://tests/run_tests.gd` | **`221 passed, 0 failed`** (`QA-P01`: `246.98 ms / 60 ticks = 4.116 ms/tick`, giảm mạnh từ `6.654 ms/tick` ở SD-04) | 🟢 PASS |
| Live Vulkan Showcase Capture | `godot --script res://tests/capture_visual_slice.gd` (`--slice gate0_jx128`) | Exit `0`, **`STDERR = 0`**, xuất đủ 5 PNG (`1.0×`, `1.5×`, `2.25×`, `X-Ray 1.5×`, `720p`) | 🟢 PASS |
| Replay Tuần tự Persona A | `bot_runner.py replay` (`trace_persona_a.json` → `jx_replay_a`) | Exit `0`, `25` bước, **`overall_frame_ms_p95 = 5.557 ms`** (SD-04: `10.765 ms`), `dead_clicks = 1` (bước 11 lịch sử), **`STDERR = 0`**, `0 px` UI shift | 🟢 PASS |
| Replay Tuần tự Persona B | `bot_runner.py replay` (`trace_persona_b.json` → `jx_replay_b`) | Exit `0`, `13` bước, **`overall_frame_ms_p95 = 4.539 ms`** (SD-04: `11.267 ms`), `dead_clicks = 0`, **`STDERR = 0`**, `0 px` UI shift | 🟢 PASS |

---

## 2. Kết Quả Soi Trực Tiếp 5 Ảnh Live Vulkan (`read_file`)

Tệp nguồn: `c:\MInd\qa-reports\screenshots\gate0_jx128\`

- **`jx128_zoom_100.png` (`1920×1080`, `1.0×`):** Toàn cảnh `C1 Core`, cụm `K1`/`M1`/`W1`/`PlayerDrone`, tuyến băng chuyền đa dáng, pháo đài `T1b`, sân sỏi `gravel_road` đều nét căng, 0 nhòe Bloom, 0 vỡ viền.
- **`jx128_zoom_150.png` (`1920×1080`, `1.5×`):** Rõ nét từng mối nối ray `V1`, cổng từ `V1_dock`, cầu vượt `V4`, bộ chia lọc `V5`, cầu `V6` vượt băng chuyền dưới, bộ xả `V7` và diode `D4`.
- **`jx128_zoom_225.png` (`1920×1080`, `2.25×` thật sau khi sửa `_target_zoom`):** Độ nét `128×128 px/ô` giữ nguyên sắc sảo tới cận cảnh cực đại. `T1b` góc `L`, ngã `T`, đoạn thẳng và trụ độc lập sạch mối nối; `V1_cross`/`V1_t_l` nối kín khít 3–4 hướng.
- **`jx128_xray_150.png` (`1920×1080`, `1.5×`, `Tab` X-Ray):** **Rất dễ đọc** — `V8b` ống kính cong (`bend_l`, `bend_r`, `t_l`) nối khít cạnh-tới-cạnh kèm mũi tên trắng; `V9` van 1 chiều sắc nét; **vòng khóa đỏ `#F43F5E` cảnh báo xung đột `water` vs `crude_oil` nổi bật tức thì**.
- **`jx128_720p.png` (`1280×720`, `1.0×`):** Bố cục HUD, Minimap, `BuildBar` sạch, 0 tràn/chồng lấp, chữ Việt & số `JetBrains Mono` sắc nét.

---

## 3. Lỗi & Góp Ý Cần Theo Dõi Trước Wave 2

| Mã | Mức độ | Phòng | Mô tả ngắn & Gợi ý |
|---|---|---|---|
| `JX-QA-01` | 🟡 Nhỏ (Polish) | `dept-5` | Trên `jx128_zoom_225.png`, mảnh **`V1_bend_r`/`V1_bend_l`** (`co + (9,1)` & `co + (10,1)`) có **2 nét viền sáng góc vuông mờ nằm ngoài đường cong**, hơi rối so với `T1b` rất sạch cạnh đó. Nên gọt gọn viền thừa góc ngoài để đường cong mượt liền mạch hơn. |
| `JX-QA-02` | 🟡 Nhỏ (Tồn đọng) | `dept-4b` | `QA-SD-03` / `QA-CY-04` chưa đóng: các ô `K2..K9` trên `BuildBar` vẫn nạp sprite `*_idle.png` tối thay vì icon UI `assets/icons/buildings/*.png`. |
| `JX-QA-03` | 🟢 Nhỏ | `dept-4a` / `dept-5` | Huy hiệu lọc trên `V5` ở góc `1.0×` hơi nhỏ (chỉ rõ khi zoom `>= 1.5×`); có thể tăng nhẹ độ tương phản khung nền badge khi mở rộng Wave 2. |

---

## 4. Thay Đổi Trong Phạm Vi Phòng 6 (`tests/*`, `qa-reports/*`, `tasks/dept-06-qa-verify.md`)
- `c:\MInd\tests\validate_visuals.py`: Thêm `--scope gate0_jx128` kiểm tra đầy đủ bộ v4.0 `128×128 px/ô`, `V1` 6 dáng + 6 dải 8 khung `1024×128` + `V1_dock`, `V4..V7`, `V8b` 6 dáng, `V9`, `T1b_atlas`/`gravel_road_atlas` `512×512`, `48×48` belt icons, `64×64` UI icons; đồng thời hỗ trợ `{1×, 2×, 4×}` cho `--scope all`.
- `c:\MInd\tests\capture_visual_slice.gd`: Thêm & đặt mặc định `-- --slice gate0_jx128`, dựng showcase đủ mọi cơ chế kết nối + vòng khóa đỏ `water`/`crude_oil` và sửa `set_zoom_index(6)` + `_target_zoom = 2.25` để chụp đúng zoom `2.25×` thật.
- `c:\MInd\tests\run_tests.gd`: Bổ sung `_run_jx128_topology_tests()` (`14` assertions kiểm chứng `TopologyResolver` + `PA-P01` xoay tại chỗ đồng bộ `belts.slots`/`fluids.pipes`).
- `c:\MInd\qa-reports\screenshots\gate0_jx128\jx128_{zoom_100,zoom_150,zoom_225,xray_150,720p}.png`
- `c:\MInd\qa-reports\playtest\jx_replay_a\*` & `jx_replay_b\*`
- `c:\MInd\qa-reports\gate0-jx128-report.md`
