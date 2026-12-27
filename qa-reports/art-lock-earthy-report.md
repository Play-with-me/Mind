# Báo Cáo Kiểm Định Cổng Art Lock — `Crisp Earthy Pixel-Diorama` v5.0 (`ED-05` — Lần 2 sau Polish)

> **Phòng ban:** Phòng 6 · QA & Verification (`dept-6`)  
> **Nhánh:** `feat/earthy-diorama` · **Môi trường:** Godot `4.8.stable` · Vulkan `1.4.357` Forward+ (RTX 5070 Laptop GPU)  
> **Kết luận nhanh (BLUF):** **🟢 ĐẠT CHUẨN `ART LOCK` (`PASS 100%` toàn bộ cổng tự động & Live Vulkan).** `validate_visuals.py` đạt **`190/190 PASS, 0 lỗi, 0 cảnh báo`**, `run_tests.gd` **`221/221 PASS`**, `QA-P01` **`4.190 ms/tick`**, **`STDERR` = `0 byte`**, hết sạch lỗi `V1_emissive` cyan, hết sạch cỏ caro ô bàn cờ, `BuildBar` đúng **`96px`** (`<= 100px`), nước ống `V8b` `#3B748F` rất hài hòa với hồ. Chỉ còn **2 góp ý thẩm mỹ nhỏ (`LOW`)** (mặt `gravel_road_atlas` hơi phẳng sáng & viền nút tab BuildBar sát mép) có thể tinh chỉnh nhẹ trong Chặng 2 mà không chặn `Art Lock`.

---

## 1. Bảng Kết Quả Kiểm Định Tự Động & Live Vulkan (Lần 2)

| Hạng mục | Lệnh / Phạm vi | Lần 1 | Lần 2 (Sau Polish) | Trạng thái |
|---|---|---|---|---|
| **Visual Validator** | `validate_visuals.py --scope art_lock_earthy` | `12 lỗi / 190 check` | **`190 passed, 0 errors, 0 warnings`** | 🟢 PASS |
| **Unit & Integration** | `tests/run_tests.gd` (headless) | `221 passed, 0 failed` | **`221 passed, 0 failed`** | 🟢 PASS |
| **Hiệu năng Sim** | `QA-P01` (300 công trình + 50 địch × 60 tick) | `4.370 ms/tick` | **`4.190 ms/tick`** (`251.40 ms` / 60t) | 🟢 PASS |
| **Assets Budget** | `assets/` tổng dung lượng | `8.98 MB` | **`<= 45.0 MB` (PASS)** | 🟢 PASS |
| **19/19 Mỏ `64×64`** | `assets/tiles/deposit_*.png` | `19/19` đúng `64×64` | **`19/19` đúng `64×64`, 0 fringe, 100% palette** | 🟢 PASS |
| **Live Vulkan Capture** | `capture_visual_slice.gd --slice art_lock_earthy` | `6/6` ảnh, `0 B` STDERR | **`6/6` ảnh, `EXIT=0`, `STDERR=0 byte`** | 🟢 PASS |
| **BuildBar Height (`720p`)** | `P2 layout 1280×720` | `114px` | **`96px`** (`B=[P:(280,618), S:(720,96)]`) | 🟢 PASS |

---

## 2. Xác Nhận 6 Điểm Sửa Qua Soi Ảnh Trực Tiếp (`MediaResolution="high"`)

| Ảnh (`qa-reports/screenshots/art_lock_earthy/`) | Kiểm tra chính | Kết quả trực quan |
|---|---|---|
| `01_main_menu_1080p.png` (`1920×1080`) | Nền/viền đá-đồng thau sau `ED-02b` | 🟢 Nền hex hiện rõ, khung đồng thau vát sắc nét, nút nổi bật & đọc dễ hơn hẳn |
| `02_gameplay_1_0x_1080p.png` (`1920×1080`, `1.0×`) | `plains_forest` / `rocky_hills` / `gravel_road` | 🟢 **Hết sạch ô bàn cờ!** Cỏ ô-liu & đá rêu tự nhiên; 0 legacy `32×32` trong arena *(góp ý nhỏ: `gravel_road` hơi phẳng sáng giống bê tông)* |
| `03_gameplay_1_5x_1080p.png` (`1920×1080`, `1.5×`) | Công trình & nối góc `V1/V8b/T1b` | 🟢 Sắc nét 0% blur; `T1b` & `V1` nổi khối rõ hơn nhờ nâng midtone |
| `04_gameplay_2_0x_1080p.png` (`1920×1080`, `2.0×`) | `V1_emissive.png` + nước `V8b` | 🟢 **Hết sạch vệt cyan `#D0FFFF..#D3FFFF`!** Nước ống `V8b` (`#3B748F`) dịu mắt & đồng tông hồ nước; Bloom sạch |
| `05_xray_1080p.png` (`1920×1080`, `1.5×` `Tab`) | X-Ray Lớp 0 | 🟢 **10/10:** `V8b` 6 dáng, mũi tên trắng, `V9`, khóa đỏ `#C95B4E` cực kỳ dễ đọc |
| `06_gameplay_720p.png` (`1280×720`, `1.0×`) | HUD `1 hàng`, BuildBar `96px`, Minimap `150×150` | 🟢 **0 chồng lấn, 0 cắt chữ**; `0/6 kW (0%)` (`#E58577`) đọc rõ; Top bar `y=4..38` gọn *(góp ý nhỏ: viền nút tab BuildBar hơi sát mép khung trên)* |

---

## 3. Góp Ý Thẩm Mỹ Không Chặn (`LOW` — Có thể gộp vào Chặng 2)
1. **`gravel_road_atlas.png` (`dept-5-art`):** Hiện hơi **phẳng & sáng** (nhìn giống tấm bê tông xám hơn đường sỏi đá dăm). Nên giảm nhẹ độ sáng ~10–15% và thêm hạt sỏi pixel thô trong `ED-06` hoặc `ED-08`.
2. **`BuildBar` & `MainMenu` (`dept-4b`):** (a) Giảm nhẹ khoảng padding trên/dưới hoặc bỏ viền kép ở hàng tab `K·Khai..C·Core` để trông thoáng hơn trong khung `96px`; (b) tăng sáng nhẹ chữ phụ đề/hotkey ở `MainMenu` (nếu muốn tương phản cao hơn nữa ở màn hình sáng).
3. *(Ghi chú phạm vi: thẻ `K2..K9` trong `BuildBar` hiển thị icon cũ do thuộc `ED-07`.)*
