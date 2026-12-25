# MInd — Game Xây Dựng Dây Chuyền Công Nghiệp & Phòng Thủ (1 Hành Tinh)

**MInd** là tựa game xây dựng nhà máy tự động hóa, quản lý dây chuyền 3 lớp và phòng thủ chiến thuật theo thời gian thực (RTS + Tower Defense), được xây dựng 100% độc bản trên **Godot 4.8 Stable (Typed GDScript)** với phong cách **Pixel Art** sắc nét (`32×32 px/ô`, `Nearest-Neighbor`).

---

## Tính năng Cốt lõi

- **1 Bản đồ Lớn · 6 Vùng Sinh thái (Biomes):** Khởi đầu tại *Đồng bằng & Rừng*, mở rộng qua *Đồi đá & Mỏ sâu*, *Sa mạc & Hồ muối*, *Đầm lầy & Bờ ẩm*, *Vành đai Núi lửa* và *Vùng Cực lạnh*.
- **21 Tài nguyên Cơ bản · 54 Vật phẩm · 40 Công thức:** Chuỗi sản xuất logic từ Tầng 0 đến Tầng 3 (Luyện kim, Hóa dầu 3 phân đoạn `M8`, Hóa chất & Điện phân, Sinh khối/Composite, Làm lạnh, Điện hạt nhân/Lõi năng lượng `D8`).
- **74 Mã Công trình · 81 Biến thể (`1×1` đến `5×5`):** Tuân thủ chuẩn cổng `≤ 50%` cạnh, đầu vào lọc thông minh (`Strict Omni-In`) và đầu ra có hướng (`Directional-Out`), tách rõ 7 cặp biến thể (`V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`).
- **Kiến trúc Vận chuyển 3 Lớp + Sương mù Chiến tranh (Fog of War):**
  - **Lớp 0 (Ngầm):** Ống dẫn chất lỏng & khí (`V8a/V8b/V9/V13`) đi xuyên dưới băng chuyền, hiện bóng mờ ~35% bình thường và sáng 100% khi cầm công cụ ống hoặc nhấn `Tab`.
  - **Lớp 1 (Mặt đất):** Băng chuyền rắn (`V1/V3/V12`), giao cắt (`V4`), chia/lọc/xả tràn (`V5`), cầu vượt (`V6`), nhà máy, tường và tháp pháo.
  - **Lớp 2 (Trên không):** Lưới điện (`D2a/D2b/D4` Diode 1 chiều chống sập lưới), Drone người chơi (đào tay & xây dựng, không vũ khí) và Robot/Quân bay.
- **Chiến đấu & Điều khiển Robot RTS:** Hỗ trợ khoanh chuột chọn quân (`Box-Select`), ra lệnh di chuyển / tấn công / giữ vị trí / tập kết tại `R2`, phòng thủ trước sóng địch đa dạng và Boss.
- **Mở khóa Công nghệ Kết hợp (A + B):** Chạm/đưa tài nguyên mới về `C1 Core` để hé lộ nhánh công nghệ, tiêu tài nguyên trong Core để mở khóa.

---

## Kiến trúc Dự án (6 Phòng ban Độc lập)

| Thư mục | Phòng ban | Trách nhiệm |
|---|---|---|
| `data/` | **Phòng 1 · Design & Data** | Dữ liệu JSON chuẩn hóa (`resources`, `biomes`, `buildings`, `recipes`, `tech_tree`, `combat`, `robots`, `waves`) & `BALANCE.md` |
| `src/sim/` | **Phòng 2 · Core Simulation** | Lõi mô phỏng headless 60 TPS (`SimWorld`, `SimGridMap`, `MapGen`, `PlayerDrone`, `FogOfWar`, vận chuyển 3 lớp, máy chế biến, lưới điện) |
| `src/combat/` | **Phòng 3 · Combat & AI** | Flow-field, sóng địch, tường/bẫy/radar, tháp pháo, hệ thống Robot & RTS |
| `src/render/`, `src/ui/` | **Phòng 4 · UI/UX & Renderer** | Viewport Pixel Art, Camera Pan/Zoom, X-Ray Lớp 0 (`Tab`), Fog of War, Build Bar 8 nhóm, Tech Tree, Inspector & HUD |
| `DESIGN.md`, `assets/` | **Phòng 5 · Art & Audio** | Quy chuẩn mỹ thuật WCAG AA/AAA, Asset Manifest, bộ Sprite Pixel Art & SFX/BGM |
| `tests/`, `qa-reports/` | **Phòng 6 · QA & Verification** | Kiểm tra toàn vẹn JSON, test headless Godot 4.8 & báo cáo nghiệm thu |

---

## Phím tắt Điều khiển

| Phím | Chức năng |
|---|---|
| `W / A / S / D` | Di chuyển Drone người chơi / điều hướng |
| `Chuột giữa` / `Kéo chuột phải` / `Cuộn chuột` | Kéo & Phóng thu Camera |
| `R` | Xoay hướng công trình (`0=Đông, 1=Nam, 2=Tây, 3=Bắc`) |
| `Tab` | Bật/Tắt chế độ X-Ray soi rõ Lớp 0 (Ống ngầm) |
| `Space` | Tạm dừng Chiến thuật (Tactical Pause — vẫn xếp hàng xây & soi máy được) |
| `Khoanh chuột trái` | Chọn nhóm Robot chiến đấu (RTS Box-Select) |

---

## Cài đặt, Chạy Game & Kiểm thử (Windows)

### Yêu cầu
- **Godot 4.8 Stable** (`godot` đã cấu hình trên máy hoặc tại `C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd`).

### Mở & Chơi Game Trực tiếp
- Mở trực tiếp bằng launcher tại thư mục gốc dự án (sau khi hoàn tất bản dựng tích hợp), hoặc chạy qua lệnh:
  ```powershell
  & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd
  ```

### Kiểm thử Toàn vẹn Dữ liệu & Headless Simulation
```powershell
# 1. Kiểm tra toàn vẹn dữ liệu JSON
powershell -File c:\MInd\tests\validate_data.ps1

# 2. Chạy bộ kiểm thử Headless Godot 4.8
& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd
```

---

## Tài liệu Nội bộ
- `GDD.md` — Tài liệu Thiết kế Game (v1.1)
- `DESIGN.md` — Quy chuẩn Mỹ thuật Pixel Art & UI (v1.1)
- `contracts/ENGINE_SPEC.md` & `contracts/SIM_API.md` — Giao ước Kỹ thuật & API liên phòng
- `tasks/plan.md` & `tasks/todo.md` — Lộ trình và Bảng theo dõi Tiến độ
