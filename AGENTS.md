# AGENTS.md — Luật Chung Toàn Dự Án (Single Source of Truth)

Mọi phiên AI làm việc trong workspace `c:\MInd` phải đọc tệp này trước khi thực hiện bất kỳ nhiệm vụ nào.

## 1. Nguồn sự thật & Phân cấp tài liệu
- **Thiết kế sản phẩm (bất biến nếu PM chưa duyệt đổi):** `GDD.md`
- **Kế hoạch tổng & tiến độ:** `tasks/plan.md` và `tasks/todo.md`
- **Giao ước dữ liệu / interface liên phòng:** `contracts/` (khóa trước khi các phòng chạy song song)
- **Trạng thái phiên & lịch sử quyết định:** `.agents/PROJECT_MEMORY.md`
- **Bản sắc hình ảnh & màu sắc:** `DESIGN.md` (do Phòng 5 tạo và duy trì)

## 2. Cấu trúc 6 Phòng ban & Ranh giới Sở hữu File (Zero-Conflict Ownership)

Mỗi phiên AI chỉ chỉnh sửa các tệp trong phạm vi sở hữu của phòng mình. Mọi thay đổi vượt phạm vi hoặc sửa `GDD.md` / `contracts/` phải ghi vào mục `Yêu cầu lên PM` ở cuối tệp task của phòng để PM điều phối.

| Phòng ban | Vai trò | Thư mục / Tệp sở hữu độc quyền | File Task |
|---|---|---|---|
| **PM (Phiên quản lý)** | Điều phối, nghiệm thu, giữ `GDD.md` & `contracts/` | `GDD.md`, `AGENTS.md`, `tasks/*`, `contracts/*`, `.agents/PROJECT_MEMORY.md` | `tasks/todo.md` |
| **Phòng 1 · Design & Data** | Dữ liệu chuẩn hóa & cân bằng kinh tế/chiến đấu | `data/*` | `tasks/dept-01-design-data.md` |
| **Phòng 2 · Core Simulation** | Lõi mô phỏng headless (lưới, 3 lớp, máy, điện, lỏng, save) | `src/sim/*` | `tasks/dept-02-core-sim.md` |
| **Phòng 3 · Combat & AI** | Sóng địch, tìm đường, tường, tháp pháo, robot/drone | `src/combat/*` | `tasks/dept-03-combat-ai.md` |
| **Phòng 4 · UI/UX & Renderer** | Hiển thị 3 lớp, camera, thanh xây dựng, HUD, inspector | `src/render/*`, `src/ui/*` | `tasks/dept-04-ui-render.md` |
| **Phòng 5 · Art & Audio** | Style guide, icon 21 tài nguyên, sprite 74 công trình, SFX/BGM | `DESIGN.md`, `assets/*` | `tasks/dept-05-art-audio.md` |
| **Phòng 6 · QA & Verification** | Test tự động, kịch bản phá game, báo cáo nghiệm thu | `tests/*`, `qa-reports/*` | `tasks/dept-06-qa-verify.md` |

## 3. 6 Luật Thiết Kế Bất Biến (Rút từ `GDD.md` v1.1)
1. **Độc bản 100%:** Không dùng tên, tài sản, sprite hay công thức sao chép từ game khác.
2. **Kích thước ô ≤50% cạnh & 81 biến thể:** `1×1` (4), `2×2` (tối đa 4 cổng), `3×3` (5–6 cổng / đa đầu ra), `4×4` (mega T3), `5×5` (`C1 Core` + ghép `V14`). 7 mã biến thể đôi bắt buộc tách rõ `V8a/b`, `T1a/b`, `T4a/b`, `D2a/b`, `T6a/b`, `T7a/b`, `T10a/b`.
3. **Vận chuyển 3 Lớp + Sương mù (FoW):** `Lớp 0 Ngầm` (Ống lỏng/khí, mờ ~35% dưới băng chuyền, sáng 100% khi chọn ống / bấm `Tab`), `Lớp 1 Mặt đất` (Băng chuyền & Công trình), `Lớp 2 Trên không` (Dây điện & Drone/Quân bay) + lớp **Fog of War** (BẬT).
4. **Cổng Strict Omni-In + Directional-Out:** Đầu vào tự do theo đúng loại yêu cầu (không trộn lỏng, không chảy xuyên máy); đầu ra xoay 4 hướng có mũi tên rõ.
5. **Chống Softlock & Không làm dễ:** Giữ logic công nghiệp thật (`K3/K6` chạy không cần điện, `M8` tách 3 phân đoạn, `V5 Overflow` + `V11 Van xả`, đầy Core dừng băng chuyền, phá nhà hoàn 70%).
6. **Drone người chơi & RTS:** Drone người chơi hỗ trợ đủ 3 hành động kiểu Mindustry: đào tay tài nguyên T0, xây/phá công trình đa tick theo hàng chờ, và hỗ trợ chiến đấu tầm gần bằng pháo xung nhẹ (`CAN_ATTACK = true`, tự động nhắm địch `VISIBLE` hoặc bắn theo con trỏ); Robot chiến đấu hỗ trợ khoanh chuột RTS; mở khóa công nghệ kết hợp Khám phá tài nguyên + Tiêu tài nguyên ở Core.

## 4. Tech Stack & Lệnh Chuẩn (ĐÃ KHÓA CHECKPOINT 0 & ĐÃ KẾT NỐI GODOT 4.8)
- **Engine / Tech Stack:** **Godot 4.8 Stable (Typed GDScript)** + **Pixel Art** chia tỉ lệ linh hoạt kiểu Mindustry (`32×32 px/ô`, `Nearest-Neighbor`). Chi tiết tại `contracts/ENGINE_SPEC.md` và `contracts/SIM_API.md`.
- **Binary Godot đã kết nối:** `C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd` *(đã thêm vào User PATH dưới lệnh `godot`, gắn bản `_console.exe` để xuất log headless chuẩn)*
- **Lệnh Kiểm thử Headless:** `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd`
- **Trạng thái mở khóa hiện tại:**
  - **ĐƯỢC CHẠY NGAY:** Phòng 1 (`Task 1.2`), Phòng 5 (cập nhật `DESIGN.md` v1.1 sang Pixel Art + Fog of War), Phòng 2 (`Task 2.1` nền lõi Godot 4 headless).
  - **CHỜ PHỤ THUỘC M1:** Phòng 3 (chờ `Task 1.3` & `Task 2.1`), Phòng 4 (chờ `DESIGN.md` v1.1 & `Task 2.1`), Phòng 6 (chờ `Task 1.2` để chạy `Task 6.1`).

## 5. Quy tắc Điều phối Swarm & Bàn giao (PM ↔ 6 Phòng ban)

### 5.1. Luật dành riêng cho PM (Coordinator)
- PM điều phối trực tiếp 6 phiên AI phòng ban (`dept-1`..`dept-6`) theo chế độ Swarm trong cùng workspace `c:\MInd` — **không xuất prompt copy-paste thủ công cho Sếp**, không trực tiếp viết code game hay vẽ tài sản.
- PM giao việc chi tiết cho từng phòng qua tin nhắn điều phối (ghi rõ tệp mục tiêu, schema/interface từ `contracts/`, điều kiện biên và luật GDD), đồng bộ `tasks/plan.md`, `tasks/todo.md`, `.agents/PROJECT_MEMORY.md`, `README.md` và thực hiện `git commit` + `git push` lên `https://github.com/Play-with-me/Mind.git` sau mỗi task hoàn thành.
- Chỉ hỏi lại Sếp nếu phát sinh nhu cầu bổ sung thông tin thiết kế game mới chưa có trong `GDD.md`.

### 5.2. Luật dành cho 6 Phòng ban (`dept-1`..`dept-6`)
- Mỗi phòng đọc `AGENTS.md`, `contracts/ENGINE_SPEC.md`, `contracts/SIM_API.md` và tệp `tasks/dept-*.md` của mình trước khi làm; giữ nguyên toàn bộ tệp đã hoàn thành trên đĩa và **chỉ chỉnh sửa trong thư mục sở hữu độc quyền**.
- Không tự ý sửa chéo sang thư mục phòng khác; mọi đề xuất thay đổi `GDD.md` hoặc `contracts/` phải báo về PM để PM điều phối.
- Khi hoàn thành mỗi Task (hoặc gặp điểm chặn), cập nhật tick `[x]` + nhật ký bàn giao vào `tasks/dept-*.md` và gửi báo cáo về PM gồm đầy đủ:
  - `Phòng ban` & `Task`
  - `Files đã tạo/sửa` (đường dẫn đầy đủ)
  - `Tóm tắt triển khai & Kiểm tra` (kết quả hoặc điểm chặn nếu có)
  - `Đề xuất / Phụ thuộc mở khóa tiếp`

### 5.3. Chính sách Kiểm thử Tích hợp (Swarm Execution)
- Trong quá trình triển khai từng task, các phòng ưu tiên hoàn thiện code/data/asset sạch cú pháp theo hợp đồng; **bỏ qua cổng test lặp lại sau từng task lẻ** và chạy **kiểm thử tích hợp toàn dự án** (`tests/validate_data.ps1`, `godot --headless --path c:\MInd --script res://tests/run_tests.gd`, đối chiếu `contracts/ENGINE_SPEC.md` & `contracts/SIM_API.md`) khi bản dựng tích hợp hoàn chỉnh.

## 6. Giao thức Serena REPL & Godot 4.8 LSP (Tiết kiệm Token & Chống Sửa Vạ Lây)
- **Tài liệu bắt buộc:** `.agents/rules/serena-code-protocol.md` (tự động nạp trong mọi phiên tại `c:\MInd`).
- **Tóm tắt nhanh cho cả 6 phòng ban:**
  - Tra cứu tệp `.gd` lớn (>500 dòng) bằng `serena_repl` (`get_symbols_overview`, `find_symbol`) trước khi đọc; không đọc tràn lan toàn file.
  - Trước khi đổi/xóa hàm hoặc signal, bắt buộc chạy cả `find_referencing_symbols` (tĩnh) và `search_for_pattern` (động: `call("...")`, `has_method`, `connect`, `data/*.json`).
  - Không nhồi thêm hàm lớn mới vào tệp vượt `800` dòng (`renderer.gd`, `sim_world.gd`, `hud.gd`, `inspector.gd`).
- **Quản lý 1 tiến trình Godot LSP `6008` duy nhất (chỉ PM/Sếp bật tắt):**
  - `powershell -File c:\MInd\tools\godot_lsp.ps1 -Action start | status | stop`
  - **Bắt buộc `stop`** trước khi chạy `--import` hoặc ghi đè asset PNG để tránh khóa `.godot/` trên Windows. Nếu LSP `OFF`, tự fallback về `Select-String` + `read_file` theo khoảng dòng hẹp.
