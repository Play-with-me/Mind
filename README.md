# MInd — Game Xây Dựng Dây Chuyền Công Nghiệp & Phòng Thủ Chiến Thuật

![Engine](https://img.shields.io/badge/Engine-Godot%204.8%20Stable-478CBF?style=flat-square&logo=godotengine&logoColor=white)
![Language](https://img.shields.io/badge/Code-Typed%20GDScript-2E7D32?style=flat-square)
![Art](https://img.shields.io/badge/Art-Pixel%20Art%2032px%20Nearest-F59E0B?style=flat-square)
![QA](https://img.shields.io/badge/QA%20Headless-201%2F201%20PASS-22C55E?style=flat-square)
![Assets](https://img.shields.io/badge/Assets-394%20PNG%20%2B%2058%20WAV%20(100%25%20%C4%90%E1%BB%99c%20b%E1%BA%A3n)-8B5CF6?style=flat-square)

**MInd** là tựa game xây dựng nhà máy tự động hóa 3 lớp kết hợp phòng thủ tháp (Tower Defense) và điều khiển quân đội thời gian thực (RTS) theo phong cách Mindustry trên một hành tinh duy nhất. Trò chơi được phát triển hoàn toàn độc bản trên **Godot 4.8 Stable (Typed GDScript)** với đồ họa **Pixel Art `32×32 px/ô` (`Nearest-Neighbor`)**, tự động co giãn chuẩn xác qua các khung hình **`1280×720` → `1920×1080` → `2560×1080`**.

---

## Điểm nổi bật của Trò chơi

- **1 Hành tinh Lớn · 6 Vùng Sinh thái (Biomes):** Khởi đầu ở *Đồng bằng & Rừng* (`plains_forest`), mở rộng qua *Đồi đá & Mỏ sâu* (`rocky_hills`), *Sa mạc & Hồ muối* (`desert_salt_flats`), *Đầm lầy & Bờ ẩm* (`swamp_wetlands`), *Vành đai Núi lửa* (`volcanic_belt`) và *Vùng Cực lạnh* (`polar_tundra`).
- **21 Tài nguyên Cơ bản · 54 Vật phẩm · 40 Công thức (`T0 → T3`):**
  - Chuỗi công nghiệp chặt chẽ, không đơn giản hóa giả tạo: tách riêng `Thiếc` và `Chì`, nghiền `Đá → Sỏi` trước khi trộn `Bê tông`, chưng cất `Dầu thô` ở `M8` ra đúng **3 phân đoạn** (`Nhiên liệu lỏng`, `Dầu bôi trơn`, `Nhựa`), dùng `Hóa chất điện phân` cho `M13 Vi mạch` & `M16 Đạn nặng`.
  - Luôn có đường thay thế sinh học ↔ công nghiệp (`Gỗ → Than củi`, `Tảo → Dầu/Khí sinh học`, `Nhựa cây ↔ Cao su tổng hợp`), cùng `K3` & `K6 Giếng nước ngầm` vận hành **không cần điện** để chống khóa chết (softlock).
- **74 Mã Công trình · 81 Biến thể Thực tế (`1×1` đến `5×5`):**
  - Chuẩn **`≤ 50%` cạnh chiếm cổng**, đầu vào lọc thông minh (**Strict Omni-In**, cấm trộn chất lỏng, cấm chảy xuyên máy) và đầu ra xoay 4 hướng có mũi tên rõ (**Directional-Out**).
  - Tách minh bạch **7 cặp biến thể đôi (`a/b`)**: `V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`.
- **Kiến trúc Vận chuyển 3 Lớp + Sương mù Chiến tranh (Fog of War BẬT):**
  - **Lớp 0 (Ngầm):** Ống dẫn lỏng & khí (`V8a/V8b/V9/V13`) chạy dưới băng chuyền; hiện bóng mờ ~35% bình thường và bật sáng 100% có mũi tên dòng chảy khi chọn công cụ ống hoặc nhấn `Tab` (X-Ray).
  - **Lớp 1 (Mặt đất):** Băng chuyền rắn (`V1/V3/V12`), giao cắt (`V4`), chia/ưu tiên/lọc (`V5`), cầu vượt (`V6`), rút hàng (`V7`), lò hủy/van xả (`V11`), nhà máy, tường và tháp pháo `W1–W9`.
  - **Lớp 2 (Trên không):** Dây điện (`D2a/D2b`, `D4` Diode 1 chiều chống sập lưới lan truyền), **Drone người chơi (`PlayerDrone`)**, Robot/Drone bay và quân địch bay.
  - **Fog of War BẬT (`UNEXPLORED / EXPLORED / VISIBLE`):** Mở sáng bởi `PlayerDrone`, công trình, Robot đồng minh và `T5 Radar` (tầm quét 28 ô + cảnh báo hướng sóng địch).
- **Điều khiển & Cảm giác chơi kiểu Mindustry:**
  - **`PlayerDrone` 3 hành động đồng thời:**
    1. **Đào tay mỏ vô hạn:** Giữ `Chuột trái` vào mỏ T0 trong tầm Drone để khai thác trực tiếp về `C1 Core`.
    2. **Xây & Phá đa tick theo hàng chờ:** Công trình đặt ra vào hàng chờ bản vẽ có tiến độ theo `build_time_s` (tạm dừng tiến độ nếu Drone rời khỏi tầm và tiếp tục khi quay lại; hủy bản vẽ hoàn **100%** vật liệu; phá công trình hoàn **70%** làm tròn xuống).
    3. **Pháo xung hỗ trợ chiến đấu:** Nhấn `Q` (hoặc nút trên HUD) để bật/tắt tự động bắn mục tiêu `VISIBLE` trong tầm, hoặc nhấn giữ `E` / `Shift + Chuột trái` để bắn thủ công theo trỏ chuột (có thể vừa đào/xây vừa hỗ trợ bắn).
  - **Kéo đặt thông minh & Nạp/Thu trực tiếp:**
    - Kéo đặt băng chuyền (`V1/V3/V12`) & ống ngầm (`V8a/V8b/V13`) theo **đường chữ L (Manhattan)** có xem trước toàn tuyến, tự xoay góc cua, nhấn `F` đổi trục L, và tự thế giao cắt **`V4`** khi cắt vuông góc tuyến khác (nếu đã mở khóa & đủ vật liệu).
    - **Nạp từ Core / Thu về Core** trực tiếp trên `BuildingInspector` đối với công trình trong tầm Drone.
  - **Chiến đấu & RTS Khoanh chuột:** 15 sóng địch có Flow-Field thông minh; khoanh chuột chọn nhóm Robot (`R1–R6`) để ra 5 lệnh RTS (`move`, `attack_move`, `attack_target`, `hold`, `rally_default`).

---

## Hệ thống Giao diện (UI/UX Pixel Art)

- **`MainMenu`:** Chọn **Chiến dịch**, **Sandbox**, **Tiếp tục** (`user://savegame.json`), tùy chỉnh **Seed** bản đồ, mở **Cơ sở dữ liệu Lõi**, **Cài đặt** hoặc **Thoát**.
- **`SettingsModal` (`user://settings.cfg`):** Điều chỉnh âm lượng Tổng / SFX / Nhạc nền, Tắt tiếng, Rung màn hình (Screen Shake), Toàn màn hình, và tùy chọn Cam tự do mặc định.
- **`GameHUD` 3 cụm không tràn:** Bố cục tự thích nghi từ `1280×720` đến `2560×1080`, gồm Kho Core (kèm ngăn mở rộng đủ 54 vật phẩm), Thanh Điện / Sóng địch / Quân số & RTS / Pill `[Q]` Tự bắn, và Thanh công cụ nhanh.
- **`BuildBar` 8 nhóm theo tầng (`T0..T3`):** Phân nhóm `K, V, M, D, T, W, R, C`, phím nhanh `[1..9]` theo tab đang chọn, nhãn hướng xoay `[R]`/`[F]`, công cụ Rải Sỏi & Phá hủy `[X]`, cùng tooltip chống cắt mép màn hình.
- **`MinimapPanel` (`[M]`):** Minimap pixel thu gọn góc phải & bản đồ phóng lớn (hiển thị Biome, công trình, Fog of War, chấm địch, khung Camera — click/kéo để lia camera).
- **`BuildingInspector`:** Xem live ngăn vào/ra/lưu trữ, thanh đa đầu ra (`M8, D6, K2`), nút **Nạp từ Core / Thu về Core**, khóa công thức, chế độ `V5/V7/D4`, chọn loại Robot `R1/R3/R4`, đặt điểm tập kết `R2`, cảnh báo trạng thái & phá hoàn 70%.
- **`TechTreePanel` + Cơ sở dữ liệu Lõi (`Core Database`):** Cây công nghệ 26 nhánh kết hợp (Hé lộ khi chạm tài nguyên + Tiêu kho Core mở khóa) có đường nối phụ thuộc, kèm tab tra cứu tìm kiếm toàn bộ 54 tài nguyên, 81 công trình, 40 công thức, 6 Biomes, Robot và Địch.

---

## Cách Mở & Chơi Game Trên Windows

### Yêu cầu
- **Godot 4.8 Stable** *(đã cài tại `%LOCALAPPDATA%\Programs\Godot\Godot_v4.8-stable_win64.exe` hoặc có `godot` trong `PATH`)*.

### Mở game trực tiếp (Chọn 1 trong 3 cách)
1. **Mở nhanh không cửa sổ dòng lệnh:** Nhấp đúp **`MInd.lnk`** hoặc **`PlayMInd.vbs`** tại `c:\MInd\`.
2. **Chạy qua Batch Launcher:** Nhấp đúp **`PlayMInd.bat`** *(hoặc `PlayMInd.bat --editor` để mở trong Godot Editor)*.
3. **Chạy qua PowerShell:**
   ```powershell
   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd
   ```

---

## Bảng Phím tắt Đầy đủ

| Phím / Thao tác | Chức năng |
|---|---|
| `W / A / S / D` hoặc Mũi tên | Di chuyển `PlayerDrone` (hoặc lia Camera khi bật Cam tự do / Tạm dừng) |
| `Chuột trái` | Đặt công trình · Kéo đường L băng chuyền/ống · Đào tay mỏ T0 · Mở Inspector |
| `Shift + Chuột trái` hoặc `E` | Bắn pháo xung thủ công của `PlayerDrone` theo vị trí con trỏ |
| `Q` | Bật/Tắt chế độ **Tự động hỗ trợ bắn (`VISIBLE`)** của `PlayerDrone` |
| `R` | Xoay hướng đầu ra công trình (`Đông / Nam / Tây / Bắc`) |
| `F` | Lật gương công trình hoặc đổi trục bẻ góc L khi đang kéo đường băng chuyền/ống |
| `X` | Bật/Tắt công cụ **Phá hủy** công trình / hủy bản vẽ hàng chờ |
| `Tab` | Bật/Tắt chế độ **X-Ray Lớp 0** (soi rõ toàn bộ ống ngầm dưới băng chuyền) |
| `Space` | **Tạm dừng Chiến thuật (Tactical Pause)** — vẫn soi máy & xếp hàng chờ xây |
| `M` | Bật/Tắt **Bản đồ tổng quan (`MinimapPanel`)** |
| `V` | Bật/Tắt **Camera tự do (Free-Cam)** |
| `C` hoặc `Home` | Đưa Camera quay về bám theo `PlayerDrone` / `Core` |
| `H` | Ra lệnh **Giữ vị trí (`Hold`)** cho nhóm Robot RTS đang chọn |
| `T` | Mở/Đóng bảng **Cây Công nghệ & Cơ sở dữ liệu Lõi** |
| `1 .. 9` | Chọn nhanh ô `1..9` trong tab công trình đang mở trên `BuildBar` |
| `Esc` | Hủy công cụ đang cầm / Đóng modal & Inspector / Mở Menu Tạm dừng |
| `Chuột giữa` / `Kéo chuột phải` / `Cuộn chuột` | Lia (Pan) & Phóng thu (Zoom) Camera |
| `Khoanh chuột trái` + `Chuột phải` | Khoanh chọn nhóm Robot chiến đấu (RTS) & ra lệnh di chuyển / tấn công |

---

## Kiến trúc Dự án (6 Phòng ban Độc lập · Data-Driven 100%)

```text
c:\MInd\
├── MInd.lnk / PlayMInd.bat / PlayMInd.vbs   # Bộ launcher mở game trên Windows
├── project.godot                            # Cấu hình Godot 4.8 (Nearest-Neighbor, 1920×1080)
├── GDD.md / DESIGN.md / AGENTS.md
├── contracts/                               # ENGINE_SPEC.md, SIM_API.md (Giao ước liên phòng)
├── data/                                    # [Phòng 1] 8 tệp JSON dữ liệu + BALANCE.md
├── src/
│   ├── sim/                                 # [Phòng 2] Lõi mô phỏng headless 60 TPS (deterministic)
│   ├── combat/                              # [Phòng 3] Flow-Field, Sóng địch, Tháp pháo, Robot RTS
│   ├── render/                              # [Phòng 4] Camera, Renderer 3 lớp, Overlay, Fog of War
│   └── ui/                                  # [Phòng 4] MainMenu, Settings, Minimap, HUD, BuildBar, Inspector, Tech/DB
├── assets/                                  # [Phòng 5] MANIFEST.json, AUDIO_SPEC.md, 394 PNG + 58 WAV (100% độc bản)
├── tests/ & qa-reports/                     # [Phòng 6] validate_data.ps1, run_tests.gd & báo cáo nghiệm thu
└── tasks/                                   # Kế hoạch tổng (plan.md, todo.md) & bảng task 6 phòng ban
```

---

## Kiểm thử & Kết quả Nghiệm thu

Chạy toàn bộ bộ kiểm thử tự động không cần giao diện (headless):

```powershell
# 1. Kiểm tra toàn vẹn 8 tệp JSON dữ liệu + 5 bài thử đột biến bắt lỗi (RED-Proof)
powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck

# 2. Kiểm tra bộ tự kiểm lõi SimWorld (29 bài test)
& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://src/sim/self_check.gd

# 3. Kiểm tra tích hợp toàn hệ thống (201 bài test: 81 biến thể, 21 tài nguyên, 6 Biomes, UI đa độ phân giải, RTS, Combat, Save/Load)
& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd
```

| Hạng mục Kiểm chứng | Kết quả thực tế | Trạng thái |
|---|---|---|
| `validate_data.ps1 -RunMutationCheck` | `54` tài nguyên (`21` gốc), `6` Biomes, `81` biến thể (`74` mã GDD), `40` công thức, `26` Tech Nodes · **5/5** mutation `RED` | `🟢 PASS` |
| `src/sim/self_check.gd` | **29 / 29 PASS**, 0 cảnh báo, 0 rò rỉ | `🟢 PASS` |
| `tests/run_tests.gd` (Toàn hệ thống) | **201 / 201 PASS**, bao gồm 80/80 công trình đặt được + 81/81 sprite, 21/21 mỏ gốc trên 6 Biomes, FoW, 5 lệnh RTS, 3 hành động `PlayerDrone`, layout `1280×720` → `2560×1080` | `🟢 PASS` |
| Kiểm tra Cú pháp & Khởi chạy (`--check-only` & Smoke) | **39 / 39** tệp `.gd` sạch lỗi, chạy thực tế `1280×720` & `1920×1080` sạch `STDERR` | `🟢 PASS` |
| Kiểm tra Tài sản (`qa-reports/asset-audit.md`) | **394 PNG + 58 WAV** 100% nguyên tác độc bản, khớp 1:1 `MANIFEST.json`, `0 missing` | `🟢 PASS` |
| Hiệu năng Stress Test (`QA-P01`: 300 công trình + 50 địch) | **`5.503 ms/tick`** (vượt chuẩn `< 10.0 ms/tick` cho 60 FPS) | `🟢 PASS` |

---

## Tài liệu Nội bộ Dự án
- [`GDD.md`](GDD.md) — Tài liệu Thiết kế Game đầy đủ (v1.1)
- [`DESIGN.md`](DESIGN.md) — Quy chuẩn Mỹ thuật Pixel Art, WCAG AA/AAA & 3 Lớp (v1.1)
- [`contracts/ENGINE_SPEC.md`](contracts/ENGINE_SPEC.md) & [`contracts/SIM_API.md`](contracts/SIM_API.md) — Giao ước Kỹ thuật & Interface
- [`qa-reports/asset-audit.md`](qa-reports/asset-audit.md) — Báo cáo Kiểm toán Tài sản & 81 Biến thể (`394 PNG + 58 WAV`)
- [`qa-reports/phase3-handover.md`](qa-reports/phase3-handover.md) — Báo cáo Tổng kết & Bàn giao Overhaul Phase 1–3
- [`qa-reports/m1-report.md`](qa-reports/m1-report.md) — Báo cáo Nghiệm thu QA Gate 1 nền tảng
- [`tasks/plan.md`](tasks/plan.md) & [`tasks/todo.md`](tasks/todo.md) — Lộ trình và Bảng theo dõi Tiến độ Studio
