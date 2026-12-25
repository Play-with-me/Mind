# Master Implementation Plan — Dự Án Game Xây Dựng Dây Chuyền & Phòng Thủ

**Source Spec:** `GDD.md` (v1.0 — 1 Hành tinh · 6 Biomes · 21 Tài nguyên cơ bản · 74 Công trình · 3 Lớp vận chuyển)
**Quản lý điều phối:** Phiên PM (không trực tiếp code/vẽ; chỉ quản lý `tasks/`, `contracts/`, nghiệm thu và giải quyết xung đột).

---

## 1. Kiến trúc Tổ chức 6 Phòng ban Chủ lực

```mermaid
flowchart TD
    PM["PM / Producer (Phiên này)\nGDD · contracts/ · tasks/ · Nghiệm thu"]
    D1["Phòng 1: Design & Data\ndata/*.json"]
    D5["Phòng 5: Art & Audio\nDESIGN.md · assets/"]
    D2["Phòng 2: Core Simulation\nsrc/sim/"]
    D3["Phòng 3: Combat & AI\nsrc/combat/"]
    D4["Phòng 4: UI/UX & Renderer\nsrc/render/ · src/ui/"]
    D6["Phòng 6: QA & Verification\ntests/ · qa-reports/"]

    PM --> D1
    PM --> D5
    D1 --> D2
    D1 --> D3
    D1 --> D4
    D5 --> D4
    D2 --> D3
    D2 --> D4
    D3 --> D4
    D2 --> D6
    D3 --> D6
    D4 --> D6
    D1 --> D6
```

### Nguyên tắc chia phòng (theo `codebase-design` & `ponytail`)
- **Tách Lõi Mô phỏng (`src/sim`) khỏi Hiển thị (`src/render`, `src/ui`):** Phòng 2 viết mô phỏng headless 100% deterministic → Phòng 6 test tự động 10.000 tick trong <1 giây mà không cần mở màn hình.
- **Data-Driven từ ngày đầu:** Phòng 1 định nghĩa toàn bộ 21 tài nguyên, 74 công trình và công thức trong `data/*.json` → Phòng 2/3/4 đọc dữ liệu thay vì hardcode, sửa cân bằng không cần sửa code.
- **Không trùng quyền sở hữu file:** 6 phòng có 6 vùng thư mục tách biệt, cho phép mở nhiều phiên AI chạy song song mà không ghi đè nhau.

---

## 2. Lộ trình Cắt lát Dọc (3 Vertical Slices / Milestones)

Thay vì làm một lúc cả 74 công trình (rất dễ vỡ tiến độ), toàn studio triển khai theo **3 Milestone chơi được thực sự**:

| Milestone | Phạm vi chơi được | Phòng ban tham gia | Điều kiện hoàn thành (Exit Gate) |
|---|---|---|---|
| **Phase 0 · Nền móng & Dữ liệu** | Khóa Engine, khóa `contracts/`, chuẩn hóa dữ liệu `data/` (T0–T1 trước), khóa `DESIGN.md` | PM + Phòng 1 + Phòng 5 | Schema JSON hợp lệ 100%, không lỗi vòng lặp chết, có `contracts/ENGINE_SPEC.md` & `DESIGN.md` |
| **M1 · MVP Chơi được (T0 + T1)** | 2 Biomes đầu (Đồng bằng & Đồi đá), `C1`, `K1–K6`, `V1–V11`, `M1–M6`, `D1–D5`, `T1–T5`, `W1–W4`, `R1–R2`, 3 lớp vận chuyển + 5 sóng địch đầu | Cả 6 phòng | Chơi trọn 15 phút từ tay trắng → xây điện hơi nước → chế Thép & Bê tông → thủ qua sóng 5, 0 softlock |
| **M2 · Công nghiệp Hóa dầu & Robot (T2)** | Đủ 6 Biomes, `K7–K9`, `V12–V14`, `M7–M12` (gồm `M8` 3 phân đoạn), `D6–D7`, `T6–T9`, `W5–W8`, `R3–R5` (Drone chở hàng & Bộ binh/Bay) | Cả 6 phòng | Dây chuyền lọc dầu 3 đầu ra vận hành & xả tràn chuẩn, Địa nhiệt xả Đá, Drone chở hàng nối mỏ xa |
| **M3 · Hội tụ T3, Boss & Hoàn thiện** | `M13–M16`, `D8` (quá nhiệt nổ), `T10–T11`, `W9`, `R6`, Boss cuối, Save/Load, âm thanh hoàn chỉnh, tối ưu hiệu năng | Cả 6 phòng | Đạt 60 FPS với >500 công trình + >100 địch, Save/Load chuẩn 100%, vượt toàn bộ bộ test QA |

---

## 3. Đồ thị Phụ thuộc & Khả năng Chạy Song song

- **Chạy song song NGAY (trước khi chốt Engine):**
  - `Phòng 1 (Task 1.1 – 1.3)` và `Phòng 5 (Task 5.1 – 5.2)`.
- **Cổng khóa tuần tự (Checkpoint 0):**
  - Sếp chốt Engine/Tech Stack → PM phát hành `contracts/ENGINE_SPEC.md` và `contracts/SIM_API.md`.
- **Chạy song song ở M1 (sau khi `Phòng 2` xong Task 2.1 khung dữ liệu lưới):**
  - `Phòng 2 (Task 2.2–2.5)` || `Phòng 3 (Task 3.1–3.2)` || `Phòng 4 (Task 4.1–4.2)` || `Phòng 5 (Task 5.3)` || `Phòng 6 (Task 6.1–6.2)`.

---

## 4. Rủi ro Dự án & Biện pháp Kiểm soát

| Rủi ro | Mức độ | Biện pháp kiểm soát của PM |
|---|---|---|
| Các phòng AI dùng sai tên trường dữ liệu (vd `itemId` vs `resource_id`) | Cao | Khóa JSON Schema ở `contracts/` ngay Phase 0; Phòng 6 chạy schema validator tự động |
| Phình context khiến AI quên luật `≤50% cổng` hoặc `3 lớp` | Cao | Nhồi 5 luật bất biến vào `AGENTS.md` + tách mỗi task quy mô `S/M` (≤5 file) |
| Tranh chấp file khi mở nhiều phiên AI song song | Trung bình | Ranh giới thư mục độc quyền trong `AGENTS.md`; cấm sửa chéo thư mục |
| Chậm khóa Engine làm nghẽn Phòng 2–4 | Cao | Đưa quyết định chọn Engine lên đầu **Open Questions** để Sếp chốt sớm |

---

## 5. Câu hỏi Mở cần Sếp chốt (Checkpoint 0)
1. **Engine / Nền tảng triển khai cho bản MVP:**
   - **A (Khuyên dùng cho tốc độ ra bản chơi thử + dễ cho AI code/test):** Web 2D (`TypeScript + Vite + HTML5 Canvas / PixiJS`), mở trình duyệt chơi ngay, test tự động cực nhanh.
   - **B:** `Godot 4` (GDScript / C#) — game desktop native nhẹ, mạnh về TileMap 2D.
   - **C:** `Unity 6` (C#) — mạnh cho phát hành đa nền tảng PC/Mobile về sau.
2. **Phong cách đồ họa chủ đạo (để Phòng 5 khóa `DESIGN.md`):**
   - **A (Khuyên dùng):** 2D Top-Down Công nghiệp Vector/Sắc nét (sạch, dễ đọc 3 lớp ống/băng chuyền/điện).
   - **B:** 2D Top-Down Pixel Art công nghiệp (kiểu Mindustry/Factorio cổ điển).
