# Báo Cáo Thực Thi Option B (QA v2.0) — `c:\MInd` v8.0 (`feat/v8-gloss-ui`)

- **Ngày thực hiện:** 2027-01-02 · **Chế độ:** Chỉ thêm/nâng cấp công cụ QA trong `tests/` & `qa-reports/` (**`0` dòng sửa** trên `src/`, `data/`, `assets/`, `project.godot`, `DESIGN.md`).
- **Tài liệu chuẩn trong repo:** [GAME_QA_PLAYBOOK_V2.md](file:///c:/MInd/qa-reports/GAME_QA_PLAYBOOK_V2.md)
- **Dữ liệu người dùng (`%APPDATA%\Godot\app_userdata\MInd\`):** Đã sao lưu và **khôi phục nguyên vẹn** (`savegame.json = 45,637 B`, `settings.cfg = 191 B`).

---

## 1. Kết luận (BLUF)
Bộ QA v2.0 (Option B) **bắt trúng ngay 1 lỗi runtime `STDERR` thật của `v8.0` (`ui_surface_fx.gd:326`), 1 lỗi lộ Sương mù `P1` trên Minimap (`Campaign T0`), 10 cảnh báo keo dán chết (`static_contract_lint.py`), lỗi lệch padding `hover` nút `Nạp +1/+5` của `V14`, và lỗ hổng mất hoàn 70% khi Core đầy (`sim_world.gd:685-687`)**. Đổi lại, chuỗi dung nham thật `K7 → V13 → D6`, xưởng tàu `R7` ven biển, `BuildBar 90/90` và 6 vòng Heavy-Mode Save/Load đều **chạy chuẩn `0 NaN`**.

## 2. Kết quả từng bộ công cụ Option B

| Bộ công cụ | Đường dẫn | Kết quả thực tế | Trạng thái |
|---|---|---|---|
| **#1 Static Contract Lint** | [static_contract_lint.py](file:///c:/MInd/tests/static_contract_lint.py) | `46 .gd`, `8 .json`, `923 funcs`, `50 signals` → **`HIGH=10, MED=1`** | 🟡 |
| **#2 Soak & Real-Chain Invariants** | [soak_invariants_v2.gd](file:///c:/MInd/tests/soak_invariants_v2.gd) | `Test A (K7→V13→D6 thật)` **PASS** (`420 kW`) · `Test D (R7 ven biển)` **PASS** · `Test E (6,547 tick, 6× Save/Load, 0 NaN/âm, avg=3.07ms, p95=3.81ms, p99=4.48ms, max=214.07ms)` · `Test B/C` lộ lỗi fixture + 1 lỗ hổng refund thật | 🟡 |
| **#3 All-90-Building UI Smoke** | [smoke_all_90_ui.gd](file:///c:/MInd/tests/smoke_all_90_ui.gd) | `BuildBar 90/90` **PASS** (`max_h=122px`, `drift=0.0px`) · `Inspector 90×3` (`270` lượt): `0` crash, `0` orphan, bắt lỗi padding `V14` (`errors=39`) | 🟡 |
| **#4 Hardened Black-Box Bot + SBTM `V80-SBTM-01`** | [bot_runner.py](file:///c:/MInd/tests/bot_runner.py), [player_bot_bridge.gd](file:///c:/MInd/tests/player_bot_bridge.gd) | `--strict` chặn `rclick` (`exit 2`) · `actions=22, dead_clicks=0, screenshots=9, stderr=980 B, max_p95=172.9ms` (load map) · `resize 1152×648` sạch | 🔴 *(có `stderr`)* |

## 3. Danh sách lỗi thật vừa bắt được (kèm bằng chứng & `file:line`)

| Mức | Mã | Lỗi người chơi / hệ thống gặp | Bằng chứng & Vị trí gốc | Phòng sửa |
|---|---|---|---|---|
| **🔴 P1** | **QA8-01** | **Lỗi `STDERR` mỗi khi rê chuột lên nút có hiệu ứng `v8.0`:** `ERROR: The object does not have any 'meta' values with the key '_fx_hover_tw'` (phát 3 lần chỉ sau 2 click, `980 B stderr`). | `res://src/ui/ui_surface_fx.gd:326` (gọi `get_meta` chưa kiểm `has_meta`). | `dept-4b` |
| **🟠 P1** | **QA8-02** | **Lộ vị trí ổ địch xuyên Sương mù (FoW)** ngay phút 0 `Campaign T0` (chấm đỏ rực nằm giữa vùng đen `UNEXPLORED` Đông-Nam Core trên Minimap). | [step_02_ruler.png](file:///c:/MInd/qa-reports/v8_qa_option_b/sbtm_v8/step_02_ruler.png), [s3_after_move_tab.png](file:///c:/MInd/qa-reports/v8_qa_option_b/sbtm_v8/s3_after_move_tab.png) | `dept-4b` (`minimap_panel.gd`) |
| **🟡 P2** | **QA8-03** | **Phá công trình khi Core đầy làm mất luôn 70% hoàn tài nguyên** mà không cảnh báo (`core_try_insert` bỏ qua giá trị trả về). | `src/sim/sim_world.gd:685-687` (phát hiện khi chạy `Test C`). | `dept-2` |
| **🟡 P2** | **QA8-04** | **Lệch padding `hover` nút `Nạp +1` / `Nạp +5` trong `V14`** (`normal 6/6` vs `hover 10/10`, nhảy `4px` ngang khi rê chuột ở cả `100%/115%/130%`). | `smoke_90_ui.log` (`errors=39`, `V14` ở cả 3 cỡ UI). | `dept-4b` (`inspector.gd`) |
| **🟡 P2** | **QA8-05** | **10 fallback `has_method`/`.call` chết & 1 cảnh báo indirect `units` (`robots.json`):** `get_items_snapshot`, `is_building_unlocked`, `set_seed`/`generate_from_seed`/`set_preview_seed`. | `src/render/renderer.gd:2720-2721`, `src/ui/input_controller.gd:890-891`, `src/ui/main_menu.gd:394-399`, `src/combat/robot_stations.gd:180`. | `dept-4a`, `dept-4b`, `dept-3` |
| **🔵 P3** | **QA8-06** | **Cảnh báo leak lúc thoát** (`1 RID CanvasItem`, `2 ObjectDB instances`, `soak_v2.log` `orphan=1`), `s1_globe_rotated.png` đốm phản chiếu hơi sắc trên hồ nhỏ, và `bot_runner.py` nên đọc `utf-8-sig` để tránh lỗi BOM PowerShell 5.1. | [s1_globe_rotated.png](file:///c:/MInd/qa-reports/v8_qa_option_b/sbtm_v8/s1_globe_rotated.png), `stop` output | `dept-4a`, `dept-6` |

## 4. Cổng Chống Nịnh & Điểm mù chưa test (SBTM `V80-SBTM-01`)
- **Đã nêu rõ `>= 3` vấn đề thực tế** kèm ảnh/log/`file:line` (`QA8-01..QA8-06`).
- **Tách bạch lỗi fixture của test mới (không quy chụp cho game):** `Test B` chưa cấp nhiên liệu cho `K1`, `Test C` đặt `D5`/`W1` ngoài tầm Drone & bơm tồn kho vượt `core_capacity=50,000`, `Test E` bị thua ở Wave 7 do bố trí pháo yếu. *(Cần tinh chỉnh 3 fixture này trong `soak_invariants_v2.gd` ở lượt sau để chạy đủ 10,000 tick / Wave 20.)*
- **Chưa test trong Charter `V80-SBTM-01` (điểm mù còn lại):** giao tranh **Hải quân** ngoài biển sâu (`V15`/`M17`/`K10`/`W10`/`R7`), khoanh chọn **RTS**, `Save → Continue` trong `v8.0`, gạt công tắc `gloss_pbr` trong trận, âm thanh qua loa, và gõ tiếng Việt IME (Telex/VNI).

## 5. Bước xử lý ngắn gọn đề xuất
1. **Sửa nhanh gói bug `v8.0.1` (`~15 phút`):** `dept-4b` sửa `QA8-01` (`ui_surface_fx.gd:326`), `QA8-02` (ẩn chấm ổ địch trong FoW trên `minimap_panel.gd`), `QA8-04` (padding `V14` `Nạp +1/+5`), dọn fallback chết `QA8-05`; `dept-2` cân nhắc cảnh báo hoặc hoàn vào kho/chặn phá khi Core đầy (`QA8-03`).
2. **Mở [PlayMInd.bat](file:///c:/MInd/PlayMInd.bat) chơi thử 15 phút** kiểm âm thanh + IME + RTS/Hải quân trước khi gộp **`feat/v8-gloss-ui`** về `main`.
