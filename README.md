# MInd — Game Xây Dựng Dây Chuyền Công Nghiệp & Phòng Thủ Chiến Thuật

![Engine](https://img.shields.io/badge/Engine-Godot%204.8%20Stable-478CBF?style=flat-square&logo=godotengine&logoColor=white)
![Language](https://img.shields.io/badge/Code-Typed%20GDScript-2E7D32?style=flat-square)
![Art](https://img.shields.io/badge/Art-Pixel%20Art%2032px%20Flexible-F59E0B?style=flat-square)
![QA](https://img.shields.io/badge/QA%20Headless-111%2F111%20PASS-22C55E?style=flat-square)
![Assets](https://img.shields.io/badge/Assets-394%20PNG%20%2B%2058%20WAV-8B5CF6?style=flat-square)

**MInd** là tựa game xây dựng nhà máy tự động hóa 3 lớp kết hợp phòng thủ tháp (Tower Defense) và điều khiển quân đội thời gian thực (RTS) trên một hành tinh duy nhất, được xây dựng hoàn toàn độc bản trên **Godot 4.8 Stable (Typed GDScript)** theo phong cách **Pixel Art** sắc nét (`32×32 px/ô`, lọc `Nearest-Neighbor`).

---

## Điểm nổi bật của Trò chơi

- **1 Bản đồ Lớn · 6 Vùng Sinh thái (Biomes):** Khởi đầu ở *Đồng bằng & Rừng*, mở rộng dần sang *Đồi đá & Mỏ sâu*, *Sa mạc & Hồ muối*, *Đầm lầy & Bờ ẩm*, *Vành đai Núi lửa* và *Vùng Cực lạnh*.
- **21 Tài nguyên Cơ bản · 54 Vật phẩm · 40 Công thức (T0 → T3):**
  - Chuỗi công nghiệp chặt chẽ, không đơn giản hóa giả tạo: tách riêng `Thiếc` và `Chì`, nghiền `Đá → Sỏi` trước khi trộn `Bê tông`, chưng cất `Dầu thô` ở `M8` ra đúng **3 phân đoạn** (`Nhiên liệu lỏng`, `Dầu bôi trơn`, `Nhựa`), dùng `Hóa chất điện phân` cho `M13 Vi mạch` & `M16 Đạn nặng`.
  - Luôn có **đường thay thế sinh học ↔ công nghiệp** (`Gỗ → Than củi`, `Tảo → Dầu/Khí sinh học`, `Nhựa cây ↔ Cao su tổng hợp`, `K6 Giếng nước ngầm` chạy không cần điện chống khóa chết sa mạc).
- **74 Mã Công trình · 81 Biến thể Thực tế (`1×1` đến `5×5`):**
  - Chuẩn bố trí công nghiệp **`≤ 50%` cạnh chiếm cổng** giúp xếp dãy gọn và dễ cua dây chuyền.
  - Đầu vào lọc thông minh (**Strict Omni-In**, cấm trộn chất lỏng, cấm chảy xuyên máy) và đầu ra xoay 4 hướng có mũi tên rõ (**Directional-Out**).
  - Tách minh bạch 7 cặp biến thể (`V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`).
- **Kiến trúc Vận chuyển 3 Lớp + Sương mù Chiến tranh (Fog of War):**
  - **Lớp 0 (Ngầm):** Ống dẫn lỏng & khí (`V8a/V8b/V9/V13`) chạy xuyên dưới băng chuyền; luôn hiện bóng mờ ~35% bình thường và bật sáng 100% có mũi tên dòng chảy khi chọn công cụ ống hoặc nhấn `Tab`.
  - **Lớp 1 (Mặt đất):** Băng chuyền rắn (`V1/V3/V12`), giao cắt (`V4`), chia/ưu tiên/lọc (`V5`), cầu vượt (`V6`), rút hàng (`V7`), lò hủy/van xả (`V11`), nhà máy, tường và tháp pháo.
  - **Lớp 2 (Trên không):** Dây điện (`D2a/D2b`, `D4` Diode 1 chiều chống vòng xoáy sập lưới), **Drone người chơi** (bay đào tay & xây/phá theo hàng chờ, không vũ khí bắn), Robot/Drone bay và quân địch bay.
  - **Fog of War (`UNEXPLORED / EXPLORED / VISIBLE`):** Mở sáng bằng Drone người chơi, công trình, Robot phe mình và đặc biệt `T5 Radar` (tầm quét 28 ô + cảnh báo hướng sóng địch).
- **Chiến đấu, Sóng địch & Điều khiển Robot RTS:**
  - 15 sóng địch có **Flow-Field** thông minh (địch tự phá công trình/mỏ cản đường), 4 vai trò địch chính + Boss cuối.
  - Khoanh chuột chọn nhóm Robot chiến đấu (**RTS Box-Select**) ra lệnh Di chuyển / Tấn công / Giữ vị trí / Tập kết tại `R2`.
- **Cây Công nghệ Kết hợp (A + B) & Save/Load Đầy đủ:**
  - Chế tạo hoặc đưa tài nguyên mới về `C1 Core` để **hé lộ nhánh công nghệ**, sau đó tiêu tài nguyên trong Core để **mở khóa**.
  - Lưu & tiếp tục toàn bộ trạng thái bản đồ, kho Core, dây chuyền, lưới điện, Fog of War, đường Sỏi và sóng địch.

---

## Cách Mở & Chơi Game Ngay Trên Máy (Windows)

### Yêu cầu
- **Godot 4.8 Stable** *(đã cài sẵn tại `%LOCALAPPDATA%\Programs\Godot\Godot_v4.8-stable_win64.exe` hoặc có lệnh `godot` trong `PATH`)*.

### Mở game trực tiếp (Chọn 1 trong 3 cách)
1. **Nhấp đúp ứng dụng mở nhanh không cửa sổ đen:** Mở **`MInd.lnk`** hoặc **`PlayMInd.vbs`** ngay tại thư mục gốc `c:\MInd\`.
2. **Chạy qua Launcher `.bat`:** Nhấp đúp **`PlayMInd.bat`** *(hoặc chạy `PlayMInd.bat --editor` để mở trực tiếp trong Godot Editor)*.
3. **Chạy qua PowerShell:**
   ```powershell
   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd
   ```

---

## Phím tắt Điều khiển

| Phím / Thao tác | Chức năng |
|---|---|
| `W / A / S / D` hoặc phím mũi tên | Di chuyển Drone người chơi |
| `Chuột giữa` / `Kéo chuột phải` / `Cuộn chuột` | Di chuyển (Pan) & Phóng thu (Zoom) Camera |
| `Chuột trái` | Đặt công trình · Đào tay mỏ T0 · Chọn công trình mở Inspector |
| `R` | Xoay hướng đầu ra công trình (`Đông / Nam / Tây / Bắc`) |
| `Tab` | Bật/Tắt chế độ **X-Ray Lớp 0** (soi rõ toàn bộ ống ngầm dưới băng chuyền) |
| `Space` | **Tạm dừng Chiến thuật (Tactical Pause)** — vẫn soi máy & xếp hàng chờ xây được |
| `M` | Bật/Tắt bản đồ tổng quan / Minimap |
| `Kéo khoanh chuột trái` + `Chuột phải` | Khoanh chọn nhóm Robot chiến đấu (RTS) & ra lệnh di chuyển / tấn công |

---

## Kiến trúc Dự án (6 Phòng ban Độc lập · Data-Driven 100%)

```text
c:\MInd\
├── PlayMInd.bat / PlayMInd.vbs   # Launcher mở game trực tiếp trên Windows
├── project.godot                 # Cấu hình Godot 4.8 (Nearest-Neighbor, 1920x1080)
├── GDD.md / DESIGN.md / AGENTS.md
├── contracts/                    # ENGINE_SPEC.md, SIM_API.md (Giao ước liên phòng)
├── data/                         # [Phòng 1] 8 tệp JSON dữ liệu + BALANCE.md
├── src/
│   ├── sim/                      # [Phòng 2] Lõi mô phỏng headless 60 TPS (100% deterministic)
│   ├── combat/                   # [Phòng 3] Flow-Field, Sóng địch, Tháp pháo W1-W9, Robot RTS R1-R6
│   ├── render/                   # [Phòng 4] Camera, Renderer 3 lớp, Layer Overlay, Fog of War
│   └── ui/                       # [Phòng 4] Main Scene, HUD, Build Bar 8 nhóm, Tech Tree, Inspector, Audio
├── assets/                       # [Phòng 5] MANIFEST.json, AUDIO_SPEC.md, 394 PNG Pixel Art + 58 WAV
├── tests/ & qa-reports/          # [Phòng 6] validate_data.ps1, run_tests.gd & báo cáo nghiệm thu
└── tasks/                        # Kế hoạch tổng (plan.md, todo.md) & bảng task 6 phòng ban
```

---

## Kiểm thử & Kết quả Nghiệm thu (Gate 1 — `🟢 PASS`)

Toàn bộ dự án chạy kiểm thử tự động không cần mở giao diện (headless):

```powershell
# 1. Kiểm tra toàn vẹn 8 tệp JSON dữ liệu + 5 bài thử đột biến bắt lỗi (RED-Proof)
powershell -NoProfile -ExecutionPolicy Bypass -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck

# 2. Kiểm tra bộ tự kiểm lõi SimWorld (28 bài test)
& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://src/sim/self_check.gd

# 3. Kiểm tra tích hợp toàn hệ thống (Sim + 3-Layer Transport + Combat + RTS + UI + Save/Load + Benchmark)
& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd
```

| Hạng mục Kiểm chứng | Kết quả thực tế | Trạng thái |
|---|---|---|
| `validate_data.ps1 -RunMutationCheck` | `54` tài nguyên (`21` gốc), `6` Biomes, `81` công trình (`74` mã GDD), `40` công thức, `26` Tech Nodes · **5/5** mutation bắt `RED` | `🟢 PASS` |
| `src/sim/self_check.gd` | **28 / 28 PASS**, 0 warning, 0 leak | `🟢 PASS` |
| `tests/run_tests.gd` (Toàn hệ thống) | **111 / 111 PASS**, 0 lỗi biên dịch, 0 Blocker / 0 Major | `🟢 PASS` |
| Kiểm tra cú pháp toàn dự án (`--check-only`) | **35 / 35** tệp `.gd` sạch lỗi | `🟢 PASS` |
| Hiệu năng Stress Test (`QA-P01`: 300 công trình + 50 địch) | **`4.941 ms/tick`** (vượt chuẩn `< 10.0 ms/tick` cho 60 FPS) | `🟢 PASS` |

---

## Tài liệu Nội bộ Dự án
- [`GDD.md`](GDD.md) — Tài liệu Thiết kế Game đầy đủ (v1.1)
- [`DESIGN.md`](DESIGN.md) — Quy chuẩn Mỹ thuật Pixel Art, WCAG AA/AAA & 3 Lớp (v1.1)
- [`contracts/ENGINE_SPEC.md`](contracts/ENGINE_SPEC.md) & [`contracts/SIM_API.md`](contracts/SIM_API.md) — Giao ước Kỹ thuật & Interface
- [`qa-reports/m1-report.md`](qa-reports/m1-report.md) — Báo cáo Nghiệm thu QA Gate 1
- [`tasks/plan.md`](tasks/plan.md) & [`tasks/todo.md`](tasks/todo.md) — Lộ trình và Bảng theo dõi Tiến độ Studio
