# Game Design Document (GDD) — Dự án Game Xây dựng Dây chuyền & Phòng thủ (1 Hành tinh)

> **Trạng thái:** Đã khóa toàn bộ cốt lõi (v1.1 — Checkpoint 0) · **Engine:** Godot 4 (GDScript) · **Đồ họa:** Pixel Art (chia tỉ lệ linh hoạt kiểu Mindustry, ô cơ sở `32×32 px`) · **Phạm vi:** 1 Hành tinh · 1 Bản đồ lớn 6 Biomes · 21 Tài nguyên cơ bản · 74 Mã công trình (81 biến thể) · 3 Lớp vận chuyển + Sương mù chiến tranh.

---

## 1. Tầm nhìn & 6 Trụ cột Thiết kế (Design Pillars)

1. **Độc bản & Hợp lý công nghiệp thật:** Không sao chép tên/hệ thống game khác; mọi chuỗi chế biến tuân theo logic luyện kim, hóa dầu, cơ khí và sinh học thực tế (không đốt cháy giai đoạn làm game dễ đi).
2. **Đa đường tới đích (Tự nhiên ↔ Công nghiệp):** Luôn có nhánh thay thế khi địa hình thiếu tài nguyên (ví dụ: `Gỗ → Than củi` thay `Than đá`; `Tảo → Dầu/Khí sinh học` thay `Dầu thô`; `Nhựa cây → Cao su tự nhiên` thay `Cao su tổng hợp`; `Băng ↔ Nước`; `Giếng ngầm` cứu bản đồ sa mạc nhưng sản lượng thấp).
3. **Không khóa chết đầu game (Zero Softlock):** Nhóm Tầng 0 chạy hoàn toàn bằng `Gỗ / Than`; `K3 Máy bơm nước cơ` và `K6 Giếng nước ngầm` chạy cơ/nhiên liệu không cần điện để luôn khởi động được `D1 Máy phát hơi nước`.
4. **Kiến trúc Lưới 3 Lớp (Giải quyết chồng chéo vận chuyển):**
   - **Lớp 0 (Ngầm / Sát mặt đất):** Ống dẫn Chất lỏng & Khí (`V8, V9, V13`) — đi xuyên dưới băng chuyền mà không va chạm; luôn hiện bóng mờ ~35% dưới băng chuyền và tự sáng 100% có mũi tên dòng chảy khi chọn công cụ ống hoặc bấm `Tab`.
   - **Lớp 1 (Mặt đất):** Băng chuyền rắn, Máy móc, Tường, Tháp, Kho — tuyến cùng lớp cắt nhau dùng `V4 Giao cắt (1×1)`, nhảy qua cụm làn/vật cản dùng `V6 Cầu vượt (1×1, tối đa 4 ô)`.
   - **Lớp 2 (Trên không):** Dây điện (`D2, D4`) & Robot/Drone bay (`R1, R4`) — không bao giờ chiếm diện tích hay chắn mặt đất.
5. **Luật Cổng vào/ra & Kích thước ô (≤50% cạnh bị chiếm):**
   - **Đầu vào tự do có lọc (Strict Omni-In):** Mọi cạnh trống đều nhận đúng nguyên liệu mà công thức máy yêu cầu; ống lỏng khóa theo loại chất đầu tiên và không tự nối chéo 2 chất lỏng khác nhau; máy không cho chất lỏng chảy xuyên qua.
   - **Đầu ra có hướng (Directional-Out):** Máy 1 đầu ra có 1 cạnh mũi tên xoay 4 hướng; máy đa đầu ra (`M8`, `D6`, `K2`) có các cổng đầu ra đánh nhãn rõ ràng và xoay/lật gương được để tránh đổ nhầm hàng sang băng chuyền đi ngang.
   - **Chuẩn kích thước ô:**

| Kích thước ô | Tổng số cạnh | Giới hạn cổng (≤50%) | Nhóm áp dụng |
|---|---:|---|---|
| **`1×1`** | 4 cạnh | 1–2 cổng *(hoặc khớp nối)* | Băng chuyền, Ống, Giao cắt, Cầu vượt, Bộ chia/lọc, Cột điện, Tường, Mìn, Tháp cơ `W1` |
| **`2×2`** | 8 cạnh | **Tối đa 4 cổng** | Máy khoan thường, Máy bơm, Lò nung, Máy T1–T2 đơn giản, Phát điện nhỏ, Pin, Tháp T1–T2, Radar, Trạm sửa |
| **`3×3`** | 12 cạnh | **5–6 cổng** hoặc **2–3 đầu ra** | Khoan công nghiệp, Giàn khoan Dầu/Khí, Trộn bê tông, Tháp lọc dầu, Toàn bộ máy T3, Địa nhiệt, Pháo nặng, Khiên, Xưởng Robot chiến đấu |
| **`4×4`** | 16 cạnh | **6–8 cổng** | Lò Lõi năng lượng (`D8`), Bệ Nâng cấp Robot (`R6` — có cửa cho Robot tự đi/bay vào) |
| **`5×5`** | 20 cạnh | **10–20 cổng** | Nhà chính (`C1 Core`) — ghép thêm `V14 Kho công nghiệp` sát vách để cộng sức chứa và tăng cạnh nhận hàng |

6. **3 Luật Vận hành Chung (Điện · Nước/Làm mát · Dầu/Nhiên liệu):**
   - **Điện (Brownout):** Thiếu điện không tắt ngang mà giảm tốc toàn lưới theo % công suất (trừ máy T3 bắt buộc Làm mát sẽ tự ngắt hoặc quá nhiệt nổ nếu mất làm mát). Dùng `D4 Diode 1 chiều` để cách ly lưới phát điện & phòng thủ khỏi xưởng sản xuất, chống vòng xoáy chết điện.
   - **Nước & Làm mát:** Bắt buộc ở máy hóa học/điện lực/T3; tùy chọn tăng tốc (+40% đến +60%) ở khoan, lò cao, tháp pháo.
   - **Dầu & Nhiên liệu:** Đốt nhiệt (`Gỗ/Than/Xăng/Khí`) · Nguyên liệu hóa dầu (`Dầu thô`) · Tinh chế **`Dầu bôi trơn`** cho máy tải nặng T2–T3 & tăng tốc băng chuyền cao tốc.

---

## 2. Hệ thống Tài nguyên (21 Tài nguyên cơ bản + 6 Vùng sinh thái)

### 2.1. Danh sách 21 Tài nguyên cơ bản (Tầng 0 — Thu trực tiếp từ bản đồ)

| STT | Nhóm | Tài nguyên cơ bản | Vùng sinh thái (Biome) | Thiết bị thu hoạch |
|---:|---|---|---|---|
| 1 | Khoáng & Đất đá | **Đá (Stone)** | Đồng bằng & Rừng *(+ phụ phẩm `D6`)* | `K1, K4, K9` |
| 2 | Khoáng & Đất đá | **Đất sét (Clay)** | Đồng bằng, Đầm lầy & Bờ ẩm | `K1, K4, K9` |
| 3 | Khoáng & Đất đá | **Cát (Sand)** | Sa mạc & Bờ biển | `K1, K4, K9` |
| 4 | Khoáng & Đất đá | **Đá vôi (Limestone)** | Đồi đá & Mỏ sâu | `K4, K9` *(mỏ cứng)* |
| 5 | Khoáng & Đất đá | **Than đá (Coal)** | Đồi đá & Mỏ sâu | `K1, K4, K9` |
| 6 | Khoáng & Đất đá | **Quặng Sắt (Iron Ore)** | Đồng bằng & Đồi đá | `K1, K4, K9` |
| 7 | Khoáng & Đất đá | **Quặng Đồng (Copper Ore)** | Đồng bằng & Đồi đá | `K1, K4, K9` |
| 8 | Khoáng & Đất đá | **Quặng Thiếc (Tin Ore)** | Đồi đá & Mỏ sâu | `K4, K9` *(mỏ cứng)* |
| 9 | Khoáng & Đất đá | **Quặng Chì (Lead Ore)** | Đồi đá & Mỏ sâu | `K4, K9` *(mỏ cứng)* |
| 10 | Khoáng & Đất đá | **Muối (Salt)** | Sa mạc & Hồ muối | `K4, K9` *(mỏ cứng)* |
| 11 | Khoáng & Đất đá | **Lưu huỳnh (Sulfur)** | Vành đai Núi lửa | `K4, K9` *(mỏ cứng)* |
| 12 | Thực vật & Hữu cơ | **Gỗ (Wood)** | Đồng bằng & Rừng | `K2` *(hoặc `K5` tái tạo)* |
| 13 | Thực vật & Hữu cơ | **Cỏ / Sợi cây (Plant Fiber)** | Đồng bằng & Đồng cỏ | `K2` *(hoặc `K5` tái tạo)* |
| 14 | Thực vật & Hữu cơ | **Nhựa cây (Resin)** | Đồng bằng & Rừng | `K2` |
| 15 | Thực vật & Hữu cơ | **Hạt giống (Seeds)** | Đồng bằng & Đồng cỏ | `K2` *(mồi cho `K5`)* |
| 16 | Thực vật & Hữu cơ | **Rêu / Nấm / Tảo (Algae)** | Đầm lầy & Bờ ẩm | `K2` *(hoặc `K5` nuôi)* |
| 17 | Chất lỏng & Khí | **Nước (Water)** | Sông, hồ, đầm lầy *(+ ngầm mọi nơi)* | `K3` *(mặt nước)*, `K6` *(ngầm 35%)*, `M6` *(tan Băng)* |
| 18 | Chất lỏng & Khí | **Băng / Tuyết (Ice)** | Vùng Cực lạnh | `K1, K4, K9` |
| 19 | Chất lỏng & Khí | **Dầu thô (Crude Oil)** | Sa mạc & Hồ muối | `K8` *(hoặc `M9` Dầu sinh học)* |
| 20 | Chất lỏng & Khí | **Khí tự nhiên (Natural Gas)** | Sa mạc & Hồ muối | `K8` *(hoặc `M9` Khí sinh học)* |
| 21 | Chất lỏng & Khí | **Dung nham (Lava)** | Vành đai Núi lửa | `K7` *(bơm chịu nhiệt)* / đặt sát `D6` |

### 2.2. Phân bố 6 Vùng sinh thái (Biomes) trên 1 Hành tinh

| Vùng địa hình | Tài nguyên gốc đặc trưng | Vai trò tiến trình |
|---|---|---|
| **1. Đồng bằng & Rừng** | `Đá, Đất sét, Sắt, Đồng, Gỗ, Sợi, Nhựa cây, Hạt giống, Nước` *(+ mỏ phụ `Cát` nhỏ ven sông)* | Vùng khởi đầu an toàn (T0 → đầu T1) |
| **2. Đồi đá & Mỏ sâu** | `Đá vôi, Than đá, Thiếc, Chì` *(+ khe phụ `Lưu huỳnh` trữ lượng nhỏ cho Ắc quy T1)* | Mở rộng luyện kim, Bê tông, Ắc quy (T1) |
| **3. Sa mạc & Hồ muối** | `Cát, Muối, Dầu thô, Khí tự nhiên` | Hóa dầu, Silicon, Điện phân (T1–T2; khan nước → cần `K6` + `M12`) |
| **4. Đầm lầy & Bờ ẩm** | `Đất sét, Rêu/Nấm/Tảo, Nước` | Nhánh sinh học thay thế Dầu/Khí |
| **5. Vành đai Núi lửa** | `Lưu huỳnh, Dung nham` | Axit, Cao su tổng hợp, Thuốc nổ, Điện Địa nhiệt (T2; xa căn cứ → dùng `R4` Drone chở hàng) |
| **6. Vùng Cực lạnh** | `Băng / Tuyết` | Sản xuất `Chất làm mát` cho công nghiệp nặng (T2–T3) |

---

## 3. Sơ đồ Quan hệ Nguyên liệu ↔ Thiết bị (Đã vá khép kín 100%)

### 3.1. Nhánh Xây dựng, Luyện kim & Nhiệt lạnh

```mermaid
flowchart LR
    R1["1. Đá"] --> M2(["M2: Xưởng sơ chế"])
    M2 --> P1["Sỏi - rải đường +25% tốc"]

    R2["2. Đất sét"] --> M1(["M1: Lò nung"])
    R3["3. Cát"] --> M1
    R4["4. Đá vôi"] --> M1
    R6["6. Quặng Sắt"] --> M1
    R7["7. Quặng Đồng"] --> M1
    R8["8. Quặng Thiếc"] --> M1
    R9["9. Quặng Chì"] --> M1
    R12["12. Gỗ"] --> M1

    M1 --> P2["Gạch"]
    M1 --> P3["Thủy tinh"]
    M1 --> P4["Xi măng"]
    M1 --> P5["Sắt thỏi"]
    M1 --> P6["Đồng thỏi"]
    M1 --> P7["Thiếc thỏi"]
    M1 --> P8["Chì thỏi"]
    M1 --> P9["Than củi - thay Than đá"]

    P6 --> M2B(["M2: Kéo dây"])
    M2B --> P10["Dây đồng"]

    P1 --> M4(["M4: Trộn bê tông"])
    P4 --> M4
    R3 --> M4
    R17["17. Nước"] --> M4
    M4 --> T2A["Bê tông"]

    P5 --> M3(["M3: Lò cao"])
    R5["5. Than đá"] --> M3
    P6 --> M3
    P7 --> M3
    M3 --> T2B["Thép"]
    M3 --> T2C["Đồng thanh"]

    R3 --> M7(["M7: Lò Silicon"])
    R5 --> M7
    M7 --> T2D["Silicon"]

    R18["18. Băng"] --> M6(["M6: Trạm làm lạnh"])
    R17 --> M6
    M6 --> P11["Chất làm mát"]

    R21["21. Dung nham"] --> D6(["D6: Trạm Địa nhiệt"])
    R17 --> D6
    D6 --> E1["Điện lớn"]
    D6 --> R1
```

### 3.2. Nhánh Hóa dầu, Hóa chất, Sinh học & Hội tụ Tầng 3

```mermaid
flowchart LR
    R19["19. Dầu thô"] --> M8(["M8: Tháp chưng cất Dầu 3x3"])
    R17B["17. Nước"] --> M8
    M8 --> P12["Nhiên liệu lỏng - L0"]
    M8 --> P13["Dầu bôi trơn - L0"]
    M8 --> P14["Nhựa - L1"]

    R20["20. Khí tự nhiên"] --> M5(["M5: Bể hóa chất - Điện phân"])
    R11["11. Lưu huỳnh"] --> M5
    R10["10. Muối"] --> M5
    R17B --> M5
    P8B["Chì thỏi"] --> M5
    M5 --> P15["Axit"]
    M5 --> P16["Hóa chất điện phân"]
    M5 --> T2F["Ắc quy"]
    M5 --> P17["Cao su tổng hợp"]

    R15["15. Hạt giống"] --> K5(["K5: Nhà kính - Bể tảo"])
    R16["16. Tảo / Nấm"] --> K5
    R17B --> K5
    K5 --> R12B["12. Gỗ"]
    K5 --> R13["13. Sợi cây"]
    K5 --> P18["Sinh khối"]

    R13 --> M2C(["M2: Dệt / Cán"])
    R14["14. Nhựa cây"] --> M2C
    M2C --> P19["Vải sợi"]
    M2C --> P20["Cao su tự nhiên"]

    P18 --> M9(["M9: Sinh khối & Composite"])
    P19 --> M9
    R14 --> M9
    M9 --> R19
    M9 --> R20
    M9 --> T2I["Composite nhẹ"]

    T2D["Silicon"] --> M10(["M10: Xưởng Bảng mạch"])
    P10B["Dây đồng"] --> M10
    P14 --> M10
    P20 --> M10
    M10 --> T2E["Bảng mạch"]

    R5B["5. Than"] --> M11(["M11: Xưởng Thuốc nổ"])
    R11 --> M11
    R10 --> M11
    P12 --> M11
    M11 --> T2H["Thuốc súng / Thuốc nổ"]

    T2E --> M13(["M13: Vi mạch 3x3"])
    P3B["Thủy tinh"] --> M13
    P14 --> M13
    P16 --> M13
    P11B["Chất làm mát"] --> M13
    M13 --> F1["Vi mạch điều khiển"]

    T2B["Thép"] --> M14(["M14: Khung siêu bền 3x3"])
    T2A["Bê tông"] --> M14
    T2I --> M14
    P13 --> M14
    P11B --> M14
    M14 --> F2["Khung siêu bền"]

    T2F --> M15(["M15: Lõi năng lượng 3x3"])
    P10B --> M15
    P8B --> M15
    P11B --> M15
    M15 --> F3["Lõi năng lượng"]

    T2H --> M16(["M16: Đạn nặng 3x3"])
    T2B --> M16
    P16 --> M16
    P12 --> M16
    P11B --> M16
    M16 --> F4["Đạn / Vũ khí hạng nặng"]
```

---

## 4. Danh mục 74 Công trình Chuẩn (8 Bảng Độc lập)

### Bảng 0: Trung tâm (`C`)

| STT | Mã | Tầng | Tên công trình | Ô | Chế tạo từ | Vận hành | Chức năng chính |
|---:|---|---|---|---|---|---|---|
| 1 | `C1` | T0 | **Nhà chính (Core)** | `5×5` | Có sẵn đầu màn | — | Kho tổng (20 cạnh nhận hàng); ghép `V14` sát vách để cộng sức chứa & thêm cổng |

### Bảng 1: Máy khoan & Khai thác (`K`)

| STT | Mã | Tầng | Tên công trình | Ô | Chế tạo từ | Vận hành (Điện · Nước · Dầu/NL) | Chức năng chính |
|---:|---|---|---|---|---|---|---|
| 1 | `K1` | T0 | **Máy khoan thô** | `2×2` | Gỗ + Đá | NL: **Gỗ / Than** | Đào Đá, Sét, Cát, Than, Sắt, Đồng, Băng mềm |
| 2 | `K2` | T0 | **Trạm Thu hoạch Thực vật** | `2×2` | Gỗ + Đá | NL: **Gỗ / Than** | Rừng→`Gỗ+Nhựa cây` · Đồng cỏ→`Sợi+Hạt` · Đầm lầy→`Tảo/Nấm` *(tốc độ vừa theo mọc tự nhiên)* |
| 3 | `K3` | T1 | **Máy bơm nước cơ** | `2×2` | Gạch + Gỗ + Sắt | Điện: Tùy chọn (+100% tốc) | Hút `Nước` trên sông/hồ *(chạy cơ không cần điện để tránh khóa lưới)* |
| 4 | `K4` | T1 | **Máy khoan điện** | `2×2` | Sắt + Dây đồng | Điện: **Thấp** · Nước / **Dầu bôi trơn** (+tốc) | Đào nhanh + đào mỏ cứng (`Đá vôi, Thiếc, Chì, Muối, Lưu huỳnh, Băng`) |
| 5 | `K5` | T1 | **Nhà kính & Bể tảo** | `2×2` | Thủy tinh + Gỗ + Ống | Điện: **Thấp** · **Nước** *(mồi Hạt/Tảo 1 lần)* | Sản xuất công nghiệp ổn định `Gỗ, Sợi cây, Sinh khối` |
| 6 | `K6` | T1 | **Giếng khoan nước ngầm** | `2×2` | Sắt + Gạch + Đồng thanh | NL: **Gỗ / Than** *(Điện +tốc)* | Hút `Nước ngầm` ở mọi vùng đất cạn *(lưu lượng chậm = 35% so với `K3`)* |
| 7 | `K7` | T2 | **Bơm Dung nham chịu nhiệt** | `2×2` | Thép + Gạch + Thủy tinh | Điện: **Vừa** | Đặt sát hồ `Dung nham`, bơm vào `V13 Ống áp suất` |
| 8 | `K8` | T2 | **Giàn khoan Dầu & Khí** | `3×3` | Thép + Đồng thanh + Ống | Điện: **Vừa** · **Nước** *(bơm ép giếng)* | Hút `Dầu thô` & `Khí tự nhiên` tại mỏ |
| 9 | `K9` | T2 | **Máy khoan công nghiệp** | `3×3` | Thép + Bảng mạch | Điện: **Cao** · **Làm mát** · **Dầu bôi trơn** | Đào tốc độ cực cao phủ 9 ô mỏ |

### Bảng 2: Vận chuyển & Lưu trữ (`V`)

| STT | Mã | Tầng | Tên công trình | Ô | Chế tạo từ | Lớp & Vận hành | Chức năng chính |
|---:|---|---|---|---|---|---|---|
| 1 | `V1` | T0 | **Băng chuyền gỗ/đá** | `1×1` | Gỗ + Đá | Lớp 1 · Không cần điện | Chở nguyên liệu rắn tốc độ cơ bản |
| 2 | `V2` | T0 | **Kho chứa thô** | `2×2` | Gỗ + Đá | Lớp 1 | Kho đệm tài nguyên rắn |
| 3 | `V3` | T1 | **Băng chuyền sắt** | `1×1` | Sắt + Đồng thanh | Lớp 1 · Không cần điện | Chở hàng tốc độ trung bình |
| 4 | `V4` | T1 | **Giao cắt cùng lớp (Junction)** | `1×1` | Sắt + Đồng thanh | Lớp 1 hoặc Lớp 0 | 2 băng chuyền *(hoặc 2 ống)* cắt vuông góc không trộn |
| 5 | `V5` | T1 | **Bộ Chia, Ưu tiên & Lọc** | `1×1` | Sắt + Đồng thanh | Lớp 1 · Điện cực thấp | 1 khối xoay hướng có nút đổi: `Chia đều / Xả tràn Overflow / Lọc 1 món` |
| 6 | `V6` | T1 | **Cầu vượt / Hầm chui (Bridge)** | `1×1` | Sắt + Đồng thanh | Lớp 1 hoặc Lớp 0 | Nhảy vượt qua tối đa 4 ô băng chuyền / ống / vật cản |
| 7 | `V7` | T1 | **Bộ Rút hàng chọn lọc (Unloader)** | `1×1` | Sắt + Đồng thanh | Lớp 1 | Rút đúng 1 loại hàng từ `C1 Core` hoặc `Kho` ra băng chuyền |
| 8 | `V8` | T1 | **Ống gốm & Ống thủy tinh** | `1×1` | Gạch / Thủy tinh + Sắt | **Lớp 0 (Ngầm)** | Đi xuyên dưới băng chuyền; Ống thủy tinh chịu được Axit/Dầu |
| 9 | `V9` | T1 | **Van 1 chiều & Bơm tăng áp** | `1×1` | Đồng thanh + Thủy tinh | **Lớp 0** · Điện cực thấp | Chặn chảy ngược & giữ áp suất đường ống dài |
| 10 | `V10` | T1 | **Bồn chứa lỏng** | `2×2` | Thủy tinh + Sắt | Lớp 0–1 | Dự trữ Nước / Dầu / Axit / Chất làm mát |
| 11 | `V11` | T1 | **Lò Hủy / Van xả thừa** | `1×1` | Gạch + Sắt | Điện cực thấp | Hủy rác rắn (`Đá` dư) hoặc xả lỏng/khí thừa → **chống đứng máy đa đầu ra** |
| 12 | `V12` | T2 | **Băng chuyền cao tốc** | `1×1` | Thép + Nhựa/Cao su | Lớp 1 · Điện nhẹ · **Dầu bôi trơn** (+max tốc) | Chở sản lượng lớn cho cụm nhà máy T2–T3 |
| 13 | `V13` | T2 | **Ống áp suất** | `1×1` | Thép + Nhựa + Thủy tinh | **Lớp 0 (Ngầm)** | Lưu lượng cao, chịu Dung nham, Dầu nóng, Khí, Axit, Làm mát |
| 14 | `V14` | T2 | **Kho chứa công nghiệp** | `3×3` | Bê tông + Thép | Lớp 1 | Sức chứa rất lớn; ghép sát `C1` để nối dài kho & tăng cổng nhận hàng |

### Bảng 3: Máy móc Chế biến & Lắp ráp (`M`)

*(Các máy đa công thức `M1, M2, M3, M5, M9` có **nút khóa Chọn công thức** trên UI)*

| STT | Mã | Tầng | Tên máy móc | Ô | Chế tạo từ | Vận hành (Điện · Nước · Dầu/NL) | Công thức bên trong |
|---:|---|---|---|---|---|---|---|
| 1 | `M1` | T0 | **Lò nung cơ bản** | `2×2` | Đá + Đất sét | NL: **Gỗ / Than** | Nung `Gạch, Thủy tinh, Xi măng, Than củi, Sắt/Đồng/Thiếc/Chì thỏi` |
| 2 | `M2` | T0 | **Xưởng nghiền & Sơ chế** | `2×2` | Gỗ + Đá | NL: **Gỗ / Than** (nhẹ) | `Đá→Sỏi` · `Đồng thỏi→Dây đồng` · `Sợi→Vải` · `Nhựa cây→Cao su tự nhiên` |
| 3 | `M3` | T1 | **Lò cao luyện hợp kim** | `2×2` | Gạch + Sắt | Điện: **Vừa** · NL: **Than/Khí** · Nước (+tốc) | `Sắt+Than→Thép` · `Đồng+Thiếc→Đồng thanh` |
| 4 | `M4` | T1 | **Máy trộn bê tông** | `3×3` | Sắt + Đồng thanh | Điện: **Thấp** · **Nước** | `Xi măng + Cát + Sỏi + Nước → Bê tông` *(5/12 cạnh)* |
| 5 | `M5` | T1–2 | **Bể hóa chất & Điện phân** | `2×2` | Thủy tinh + Gạch + Dây đồng | Điện: **Vừa** · **Nước** | `Lưu huỳnh→Axit` · `Muối→Hóa chất điện phân` · `Chì+Axit→Ắc quy` · `Khí+Lưu huỳnh→Cao su tổng hợp` *(≤4/8 cạnh)* |
| 6 | `M6` | T1 | **Trạm làm lạnh (Cooler)** | `2×2` | Đồng + Thủy tinh + Sắt | Điện: **Vừa** · **Nước** | `Băng + Nước → Chất làm mát` *(hoặc tan `Băng→Nước`)* |
| 7 | `M7` | T2 | **Lò hồ quang Silicon** | `2×2` | Thép + Gạch + Dây đồng | Điện: **Cao** · Nước/Mát (giữ tốc) | `Cát + Than → Silicon` |
| 8 | `M8` | T2 | **Tháp chưng cất Dầu** | `3×3` | Thép + Thủy tinh + Bê tông | Điện: **Vừa** · **Nước** · **Dầu thô** | `Dầu thô` → **`Nhiên liệu lỏng` (L0) + `Dầu bôi trơn` (L0) + `Nhựa` (L1)** *(5/12 cạnh · 3 vạch báo đầy)* |
| 9 | `M9` | T2 | **Xưởng Sinh khối & Composite** | `2×2` | Thép + Cao su | Điện: **Vừa** · **Dầu bôi trơn** (+tốc) | `Sinh khối→Dầu/Khí sinh học` · `Vải+Nhựa cây→Composite nhẹ` |
| 10 | `M10` | T2 | **Xưởng lắp Bảng mạch** | `2×2` | Thép + Dây đồng + Thủy tinh | Điện: **Cao** | `Silicon + Dây đồng + Nhựa/Cao su → Bảng mạch` *(4/8 cạnh)* |
| 11 | `M11` | T2 | **Xưởng trộn Thuốc nổ** | `2×2` | Bê tông + Sắt + Thủy tinh | Điện: **Thấp** · **Xăng** (cấp mạnh) | `Than+Lưu huỳnh+Muối→Thuốc súng` · `Thuốc súng+Xăng→Thuốc nổ mạnh` |
| 12 | `M12` | T2 | **Tháp giải nhiệt tuần hoàn** | `2×2` | Bê tông + Đồng + Ống | Điện: **Thấp** · **Nước** | Tái tuần hoàn & giảm hao nước làm mát cục bộ ở vùng sa mạc/không có Băng *(không tạo tài nguyên lỏng "Nước nóng" riêng)* |
| 13 | `M13` | T3 | **Nhà máy Vi mạch** | `3×3` | Thép + Bảng mạch + Thủy tinh | Điện: **Rất cao** · **Làm mát** | `Bảng mạch + Thủy tinh + Nhựa + Hóa chất điện phân → Vi mạch` *(6/12 cạnh)* |
| 14 | `M14` | T3 | **Nhà máy Khung siêu bền** | `3×3` | Bê tông + Thép + Bảng mạch | Điện: **Cao** · **Làm mát** · **Dầu bôi trơn** | `Thép + Bê tông + Composite → Khung siêu bền` *(6/12 cạnh)* |
| 15 | `M15` | T3 | **Nhà máy Lõi Năng lượng** | `3×3` | Thép + Bảng mạch + Chì | Điện: **Rất cao** · **Làm mát** *(thiếu nổ)* | `Ắc quy + Dây đồng + Chì → Lõi năng lượng` *(5/12 cạnh)* |
| 16 | `M16` | T3 | **Xưởng Đạn / Vũ khí nặng** | `3×3` | Bê tông + Thép + Bảng mạch | Điện: **Cao** · **Làm mát** · **Xăng** | `Thuốc nổ + Thép + Hóa chất điện phân → Đạn hạng nặng` *(6/12 cạnh)* |

### Bảng 4: Máy phát điện & Lưới điện (`D`)

| STT | Mã | Tầng | Tên công trình | Ô | Chế tạo từ | Vận hành (Nước · Dầu/NL) | Công suất & Đặc điểm |
|---:|---|---|---|---|---|---|---|
| 1 | `D1` | T1 | **Máy phát hơi nước** | `2×2` | Sắt + Đồng + Gạch | **Nước** · **Gỗ / Than / Xăng** | Điện **Thấp** — nguồn điện khởi đầu |
| 2 | `D2` | T1 | **Cột điện & Tháp truyền xa** | `1×1` / `2×2` | Dây đồng + Gỗ / Thép | **Lớp 2 (Trên không)** | Nối dây tự động không chiếm mặt đất |
| 3 | `D3` | T1 | **Trạm Pin / Ắc quy** | `2×2` | Sắt + Ắc quy + Dây đồng | — | Lưu trữ điện dư, chống sập lưới khi quá tải |
| 4 | `D4` | T1 | **Công tắc & Diode 1 chiều** | `1×1` | Sắt + Dây đồng + Thủy tinh | Lớp 2 | Cách ly nhánh hoặc chỉ cho điện chảy 1 chiều → chống chết lưới dây chuyền |
| 5 | `D5` | T1 | **Nguồn mồi thụ động (Gió/Mặt trời)** | `2×2` | Sắt + Thủy tinh + Dây đồng | Không cần nhiên liệu | Điện **Rất thấp**, giúp tự khởi động lại lưới sau mất điện |
| 6 | `D6` | T2 | **Trạm Địa nhiệt** | `3×3` | Bê tông + Thép + Gạch | **Nước** · Đặt cạnh `Dung nham` | Điện **Lớn** + phụ phẩm `Đá` *(phải xả ra kẻo tắc)* |
| 7 | `D7` | T2 | **Máy phát Khí / Dầu** | `3×3` | Thép + Ắc quy + Dây đồng | **Nước / Làm mát** · **Khí / Xăng** | Điện **Rất lớn**, phản hồi nhanh |
| 8 | `D8` | T3 | **Lò Lõi năng lượng** | `4×4` | Khung siêu bền + Vi mạch + Chì | **Làm mát** · **Lõi năng lượng** | Điện **Khổng lồ** · Cần điện mồi, **thiếu làm mát quá 10s sẽ nổ** |

### Bảng 5: Tường & Phòng thủ bị động (`T`)

| STT | Mã | Tầng | Tên công trình | Ô | Chế tạo từ | Vận hành | Chức năng chính |
|---:|---|---|---|---|---|---|---|
| 1 | `T1` | T0 | **Tường Gỗ / Đá** | `1×1` | Gỗ hoặc Đá | — | Chắn địch đầu game *(Tường gỗ dễ bắt lửa)* |
| 2 | `T2` | T1 | **Tường Sắt / Gạch** | `1×1` | Sắt + Gạch | — | Chống cháy, độ bền trung bình |
| 3 | `T3` | T1 | **Cổng cơ khí (Door)** | `1×1` | Sắt + Đồng thanh | — | Tự đóng/mở cho Robot phe mình đi qua, chặn địch |
| 4 | `T4` | T1–2 | **Bẫy / Mìn mặt đất** | `1×1` | T1: `Sắt + Nhựa cây` · T2: `Sắt + Thuốc súng` | — | Bản T1 làm chậm (bẫy nhựa); bản T2 nổ diện nhỏ (mìn thuốc súng khi mở `M11`) |
| 5 | `T5` | T1 | **Trạm Radar** | `2×2` | Sắt + Dây đồng + Thủy tinh | Điện: **Thấp** | Mở tầm nhìn & báo sớm hướng + thành phần sóng địch |
| 6 | `T6` | T2 | **Tường Bê tông** | `1×1` / `2×2` | Bê tông | — | Máu cao, kháng nổ cực tốt |
| 7 | `T7` | T2 | **Tường Thép & Chống sét** | `1×1` / `2×2` | Thép + Dây đồng | — | Kháng đạn xuyên & hút tia điện |
| 8 | `T8` | T2 | **Tường luồn ống/băng chuyền** | `1×1` | Bê tông + Thép | — | Đưa đạn/nước xuyên qua tường mà không để hở lỗ cho địch |
| 9 | `T9` | T2 | **Trạm Sửa chữa & Dập lửa** | `2×2` | Thép + Bảng mạch + Dây đồng | Điện: **Vừa** · Nước *(+sửa & dập lửa)* | Tự hồi máu công trình xung quanh + tự dập cháy khi có Nước |
| 10 | `T10` | T3 | **Tường Khung siêu bền** | `1×1` / `2×2` | Khung siêu bền | — | Bền nhất game |
| 11 | `T11` | T3 | **Trạm Khiên năng lượng** | `3×3` | Khung siêu bền + Vi mạch + Lõi | Điện: **Rất cao** · **Làm mát** | Tạo vòm chắn đạn diện rộng |

### Bảng 6: Vũ khí cố định / Tháp pháo (`W`)

| STT | Mã | Tầng | Tên vũ khí cố định | Ô | Chế tạo từ | Vận hành (Điện · Mát · Đạn) | Phong cách chiến đấu |
|---:|---|---|---|---|---|---|---|
| 1 | `W1` | T0 | **Tháp bắn cơ** | `1×1` | Gỗ + Đá + Sắt | Đạn: **Đá / Sắt** | Không cần điện, thủ đợt địch đầu tiên |
| 2 | `W2` | T1 | **Khối chuyền đạn nối tiếp** | `1×1` | Sắt + Đồng thanh | — | Đặt sau lưng hàng tháp để chuyền đạn liên hoàn dọc hàng |
| 3 | `W3` | T1 | **Tháp súng liên thanh** | `2×2` | Sắt + Đồng thanh | Nước (+tốc) · Đạn: **Sắt/Thép** | Bắn nhanh trị đàn địch đi bộ |
| 4 | `W4` | T1 | **Tháp phòng không** | `2×2` | Sắt + Thủy tinh + Đồng thanh | Nước (+tốc) · Đạn: **Thủy tinh/Chì** | Bắn mảnh chùm chuyên hạ mục tiêu bay |
| 5 | `W5` | T2 | **Tháp phun lửa & Dầu** | `2×2` | Thép + Ống áp suất | **Dầu thô / Xăng** | Phun gần gây cháy lan & làm chậm mục tiêu |
| 6 | `W6` | T2 | **Tháp pháo thuốc nổ** | `2×2` | Bê tông + Thép + Đồng thanh | Điện: **Thấp** · Nước · **Thuốc nổ** | Tầm xa, nổ diện rộng trị nhóm địch đông |
| 7 | `W7` | T2 | **Tháp Hồ quang / Laser** | `2×2` | Thép + Dây đồng + Bảng mạch | Điện: **Cao** · **Làm mát** (+tốc) | Dùng thẳng Điện (không cần đạn), xuyên giáp |
| 8 | `W8` | T2–3 | **Tháp đánh chặn tên lửa** | `2×2` | Thép + Bảng mạch + Thủy tinh | Điện: **Vừa** · Làm mát (+tốc) | Bắn hạ đạn pháo & tên lửa của Boss trước khi rơi xuống nhà |
| 9 | `W9` | T3 | **Pháo hạng nặng / Tên lửa** | `3×3` | Khung siêu bền + Vi mạch | Điện: **Cao** · **Làm mát** · **Đạn T3** | Tầm siêu xa, sát thương cực lớn diệt Boss |

### Bảng 7: Sản xuất Robot & Trạm hỗ trợ (`R`)

| STT | Mã | Tầng | Tên công trình | Ô | Chế tạo từ | Vận hành (Điện · Mát · NL) | Loại Robot & Vai trò |
|---:|---|---|---|---|---|---|---|
| 1 | `R1` | T1 | **Xưởng Robot Hỗ trợ** | `2×2` | Sắt + Đồng thanh + Ắc quy | Điện: **Vừa** · Xăng / Pin | Đúc **Drone Đào mỏ** & **Drone Xây/Sửa tự động** |
| 2 | `R2` | T1 | **Trạm Chỉ huy, Tập kết & Sửa Robot** | `2×2` | Sắt + Đồng thanh + Ắc quy + Dây đồng | Điện: **Vừa** | Đặt điểm tập kết, sửa Robot hư hại & cộng `+6` giới hạn quân số *(xây nhiều trạm hoặc nâng Bảng mạch cho đội lớn)* |
| 3 | `R3` | T2 | **Xưởng Robot Bộ binh** | `3×3` | Thép + Bảng mạch | Điện: **Cao** · Nước (+tốc) | Đúc **Robot Súng nhẹ** & **Robot Giáp cận chiến (Bậc 1)** |
| 4 | `R4` | T2 | **Xưởng Robot Bay** | `3×3` | Thép + Composite + Bảng mạch | Điện: **Cao** · Làm mát (+tốc) | Đúc **Drone Chiến đấu bay** & **Drone Chở hàng tầm xa** *(nối mỏ Núi lửa/Cực lạnh)* |
| 5 | `R5` | T2 | **Trạm Sạc & Tiếp dầu Robot** | `2×2` | Thép + Ắc quy + Ống áp suất | Điện: **Cao** · **Nhiên liệu lỏng** | Nạp lại pin & xăng cho Robot hết năng lượng |
| 6 | `R6` | T3 | **Bệ Nâng cấp Robot (Bậc 2–3)** | `4×4` | Khung siêu bền + Vi mạch + Lõi | Điện: **Rất cao** · **Làm mát** | Robot Bậc 1 **tự đi/bay vào cửa** để nâng thành Xe tăng / Tàu bay hạng nặng |

---

## 5. Danh sách Kiểm tra An toàn Thiết kế (Pre-Mortem Guardrails)

- [x] **Chống khóa chết sa mạc:** `K6 Giếng nước ngầm` chạy Gỗ/Than (T1, sản lượng 35%) + `M12 Tháp giải nhiệt tuần hoàn` (T2).
- [x] **Chống vòng xoáy chết điện:** `K3` & `K6` chạy cơ không cần điện + `D4 Diode 1 chiều` ưu tiên lưới phát điện + `D5 Nguồn mồi thụ động`.
- [x] **Chống tắc máy đa đầu ra (`M8`, `D6`, `K2`):** Hiển thị vạch mức đầy từng ngăn trên thân máy + mở sẵn `V5 Overflow` & `V11 Van xả thừa` từ T1.
- [x] **Chống rối lớp ngầm:** Luôn vẽ bóng mờ Lớp 0 (~35%) dưới băng chuyền và tự sáng rực khi cầm công cụ ống hoặc nhấn `Tab`.
- [x] **Chống mệt mỏi kéo băng chuyền quá xa:** Dùng `R4 Drone Chở hàng` (Lớp 2 trên không) cho các vùng mỏ xa (Núi lửa, Vùng lạnh) và rải `Sỏi` tăng tốc +25% cho Robot bộ binh.

---

## 6. Luật Trải nghiệm Chơi & Kiến trúc Game (Đã chốt Checkpoint 0 — v1.1)

| Hạng mục | Quyết định đã khóa | Hệ quả thiết kế & Luật vận hành |
|---|---|---|
| **Engine & Đồ họa** | **Godot 4 (GDScript)** + **Pixel Art** chia tỉ lệ linh hoạt kiểu Mindustry | Ô nền `32×32 px`; vật phẩm băng chuyền `10–14 px`; công trình theo bội số `32/64/96/128/160 px`; Robot/Địch/Tháp chia tỉ lệ riêng theo khối lượng; lọc ảnh `Nearest-Neighbor`. |
| **Nhân vật người chơi** | **Drone người chơi điều khiển trực tiếp** *(3 hành động: đào, xây/phá, phụ bắn nhẹ)* | Bay ở Lớp 2, thực hiện 3 hành động: (1) đào tay tài nguyên T0 đầu game, (2) xây/phá công trình đa tick theo hàng chờ trong tầm hoạt động, và (3) hỗ trợ chiến đấu tầm gần bằng pháo xung nhẹ (`auto_combat` hoặc bắn theo con trỏ; phòng thủ chính vẫn dựa vào Tháp & Robot); vỡ thì hồi sinh tại `C1 Core`. |
| **Cấu trúc Bản đồ** | **1 Bản đồ lớn duy nhất chứa đủ 6 Biomes** | Khởi đầu tại trung tâm `Đồng bằng & Rừng`, mở rộng dần ra `Đồi đá → Sa mạc / Đầm lầy → Núi lửa / Cực lạnh`. Có chế độ Sinh tồn/Chiến dịch chính + Sandbox. |
| **Kinh tế mỏ, Core & Phá nhà** | **Mỏ vô hạn** · **Đầy `C1` dừng băng chuyền** · **Phá nhà hoàn 70%** | Đầy kho `C1 Core` gây áp lực dừng ngược băng chuyền (ép cân bằng dòng hàng, mở `V14` hoặc xả tràn `V5 → V11`). Phá công trình hoàn trả `70%` tài nguyên (`floor`). |
| **Quy ước 74 mã / 81 biến thể** | Tách rõ 7 mã có 2 biến thể vật lý/kích thước | `V8a/V8b` (Gốm/Thủy tinh), `T1a/T1b` (Gỗ/Đá), `T4a/T4b` (Bẫy nhựa T1/Mìn nổ T2), `D2a/D2b` (`1×1`/`2×2`), `T6a/b`, `T7a/b`, `T10a/b` — khớp 1:1 giữa `data/` và `assets/`. |
| **Mở khóa Công nghệ (T0→T3)** | **Kết hợp A + B (Khám phá + Tiêu tài nguyên ở Core)** | Lần đầu chế tạo hoặc đưa nguyên liệu mới về `C1 Core` sẽ tự động **hé mở nhánh** tương ứng trên Cây công nghệ; sau đó tiêu tài nguyên trong Core để **mở khóa chính thức** công trình/nâng cấp. |
| **Sương mù chiến tranh (Fog of War)** | **BẬT** (`UNEXPLORED / EXPLORED / VISIBLE`) | Vùng chưa khám phá tối đen; Drone người chơi, công trình và đặc biệt **`T5 Radar`** (tầm soi cực xa + báo sớm hướng/đội hình sóng địch) sẽ mở tầm nhìn. |
| **Chiến đấu & Điều khiển Robot** | **Địch tự phá mỏ/công trình trên đường** · **Robot điều khiển kiểu RTS** | Địch sinh từ các ổ/rìa bản đồ ngoài tiến về `C1 Core` và bắn hạ công trình/mỏ trong tầm (ép phòng thủ mỏ xa). Robot chiến đấu (`R3–R6`) hỗ trợ **khoanh chuột chọn quân (RTS)** ra lệnh di chuyển / tấn công / giữ vị trí, mặc định tập kết tại `R2`. |
| **Chuẩn mặc định (Default Charter)** | Không Ngày/Đêm · Cháy lan cơ bản · Tactical Pause (`Space`) | Cố định hướng sáng `315°`; 4 vai trò địch chính (*Bầy nhanh / Quân bay / Giáp dày / Pháo tầm xa & Boss*); rung màn hình theo trauma (tắt được trong Settings) và âm thanh phản hồi có pooling tránh ồn. |
