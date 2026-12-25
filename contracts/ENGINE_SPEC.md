# ENGINE_SPEC.md — Giao ước Kỹ thuật Engine (Checkpoint 0 — ĐÃ KHÓA)

> **Trạng thái:** ĐÃ KHÓA bởi Sếp & PM · **Chủ sở hữu:** PM (`contracts/`)

## 1. Engine & Ngôn ngữ Chuẩn
- **Engine:** **Godot 4.8 Stable** (`4.8.stable.official.6b1d9928d`, đã cài & kiểm chứng trên máy)
- **Ngôn ngữ:** **GDScript (Typed GDScript)** — sử dụng khai báo kiểu tường minh (`var x: int`, `func step(dt: float) -> void`) để bắt lỗi sớm và chạy nhẹ, không cần .NET SDK.
- **Đường dẫn thực thi đã kết nối:**
  - Lệnh ngắn (sau khi mở terminal/ứng dụng mới): `godot`
  - Đường dẫn trực tiếp (dùng được ngay trong mọi phiên AI đang mở, gắn sẵn bản `_console.exe` để in stdout/stderr đầy đủ): `C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd`
  - Mở Godot Editor cho dự án: `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd -e`

## 2. Cấu trúc Thư mục Dự án (Godot `res://` ↔ Ranh giới 6 Phòng)

```text
c:\MInd\
├── project.godot          # (PM / Phòng 2 khởi tạo khung rỗng, cấu hình pixel-crisp & input map)
├── data/                  # Phòng 1 (Design & Data) — JSON dữ liệu 100% data-driven
├── contracts/             # PM — ENGINE_SPEC.md, SIM_API.md
├── src/
│   ├── sim/               # Phòng 2 (Core Simulation) — Headless 100%, kế thừa RefCounted/Object, CẤM Node hiển thị
│   ├── combat/            # Phòng 3 (Combat & AI) — Headless logic chiến đấu, Flow-field, RTS Robot
│   ├── render/            # Phòng 4 (Renderer) — Node2D, TileMapLayer, Camera2D, Fog of War, 3-Layer X-Ray
│   └── ui/                # Phòng 4 (UI/UX) — Control scenes, Screen Stack, Build Bar, Tech Tree, HUD
├── assets/                # Phòng 5 (Art & Audio) — Pixel Art PNG, Atlas, SFX/BGM
├── tests/                 # Phòng 6 (QA & Verification) — Headless SceneTree test scripts
└── qa-reports/            # Phòng 6 — Báo cáo nghiệm thu
```

## 3. Quy chuẩn Đồ họa Pixel Art (Phong cách chia tỉ lệ linh hoạt kiểu Mindustry)
- **Đơn vị ô lưới cơ sở:** `1 ô = 32×32 px` logic.
- **Tỉ lệ kích thước linh hoạt theo từng loại thực thể (không ép cùng 1 khung pixel cố định):**
  - Tile địa hình: `32×32 px`.
  - Vật phẩm chạy trên băng chuyền: `10×10 px` đến `14×14 px` (vừa vặn trong lòng băng chuyền `32px`, sắc nét từng hình silhouette).
  - Công trình theo kích thước ô: `1×1 = 32×32 px` · `2×2 = 64×64 px` · `3×3 = 96×96 px` · `4×4 = 128×128 px` · `5×5 = 160×160 px`.
  - Nòng pháo xoay, cánh tuabin, Robot/Drone, Địch, Boss: chia tỉ lệ pixel riêng theo hình khối thực tế (ví dụ Drone nhỏ `18×18 px`, Robot bộ binh `20×20 px`, Xe tăng T2–T3 `40×40 px`, Boss `64×64–96×96 px`).
- **Cài đặt bắt buộc trong `project.godot`:**
  - `rendering/textures/canvas_textures/default_texture_filter = 0` (**Nearest-Neighbor**, cấm làm mờ pixel).
  - `window/size/viewport_width = 1920`, `window/size/viewport_height = 1080`.
  - `window/stretch/mode = "canvas_items"`, `window/stretch/aspect = "expand"` (HUD sắc nét ở mọi màn hình `1280×720` → `2560×1080`).
  - Camera game dùng bước zoom mượt hoặc bậc sạch, tránh rung giật pixel khi pan.

## 4. Vòng lặp Mô phỏng & Lệnh Kiểm thử Chuẩn
- **Fixed Timestep (Headless):** `SIM_TPS = 60` (`dt = 1.0 / 60.0` giây/tick). Toàn bộ `src/sim/` và `src/combat/` chạy deterministic qua `world.step_tick()`, không phụ thuộc `_process()` hay FPS render.
- **Lệnh chạy bộ Test Headless (Phòng 2, 3, 6):**
  ```powershell
  & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd
  ```
  *(Hoặc ngắn gọn `godot --headless --path c:\MInd --script res://tests/run_tests.gd` sau khi mở terminal mới)*
- **Lệnh kiểm tra toàn vẹn JSON (không cần Godot, chạy ngay bằng PowerShell):**
  ```powershell
  powershell -File c:\MInd\tests\validate_data.ps1
  ```
- **Chế độ Tạm dừng Chiến thuật (`Space`):** Đóng băng `step_tick()` mô phỏng nhưng vẫn cho phép camera di chuyển, soi lớp ống `Tab`, chọn công thức và xếp hàng chờ xây dựng (HUD & input dùng `PROCESS_MODE_ALWAYS`).
