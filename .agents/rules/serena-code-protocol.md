---
trigger: always_on
description: Quy trình 5 bước dùng Serena REPL + Godot 4.8 LSP khi tra cứu hoặc sửa cấu trúc GDScript trong c:\MInd
---

# Quy Trình Serena & Quản Lý Cấu Trúc Code (`c:\MInd`)

Mọi phiên AI (PM và 6 phòng ban) **bắt buộc tuân thủ** khi đọc, tìm, sửa hoặc tái cấu trúc tệp `.gd` trong `c:\MInd`:

## 1. Quy trình 5 bước tiết kiệm token & chống sửa vạ lây
1. **Định vị không đọc tràn lan:** Đọc `.agents/PROJECT_MEMORY.md` và ranh giới thư mục trong `AGENTS.md`. Khi cần khám phá tệp `.gd` lớn (>500 dòng như `renderer.gd`, `hud.gd`, `sim_world.gd`, `run_tests.gd`), dùng `serena_repl` gọi `get_symbols_overview` hoặc `find_symbol(..., include_body=False)` để lấy danh sách hàm và số dòng trong 1 lượt.
2. **Đọc đúng 1 hàm mục tiêu:** Chỉ kéo thân đúng hàm/biến cần sửa (`find_symbol(..., include_body=True)`). Gộp nhiều tra cứu trong **1 lần gọi `serena_repl`**, tránh gọi lắt nhắt 3–4 lượt MCP liên tiếp cho việc nhỏ.
3. **Soi vùng ảnh hưởng trước khi đổi/xóa:** Trước khi đổi tên, đổi tham số, xóa hàm/signal hoặc sửa biến dùng chung, bắt buộc chạy **cả hai**:
   - `find_referencing_symbols` (bắt 100% lời gọi tĩnh theo kiểu `Typed GDScript`).
   - `search_for_pattern` tìm chuỗi tên hàm/signal (bắt 100% lời gọi động `call("...")`, `has_method("...")`, `connect("...")`, `data/*.json`, `tests/run_tests.gd`).
   - **Cấm** xóa hoặc đổi tên hàm chỉ vì LSP báo `0` reference khi chưa kiểm tra chuỗi động.
4. **Sửa phẫu thuật & Kiểm tra lỗi ngay:** Chỉ sửa trong thư mục phòng ban mình sở hữu bằng `replace_symbol_body` hoặc `edit_file`. Sau khi sửa `.gd`, chạy `get_diagnostics_for_file` (hoặc `--check-only` nếu LSP tắt). Cấm tiện tay dọn dẹp hoặc sửa lan sang chức năng không liên quan.
5. **Luật đụng cấu trúc dự án:**
   - **Không nhồi thêm hàm lớn mới** vào các tệp vượt `800` dòng (đặc biệt `renderer.gd`, `sim_world.gd`, `hud.gd`, `inspector.gd`); khi thêm tính năng lớn, tách thành script module mới.
   - Mọi thay đổi giao diện liên phòng hoặc cấu trúc thư mục phải cập nhật `contracts/SIM_API.md` / `contracts/ENGINE_SPEC.md`, chạy `tests/run_tests.gd`, và cập nhật `.agents/PROJECT_MEMORY.md`.

## 2. An toàn cổng Godot LSP `6008` trên Windows
- Serena kết nối TCP `127.0.0.1:6008` tới **một** tiến trình `Godot --editor --headless --lsp-port 6008` đang chạy; **chỉ PM (hoặc người dùng)** bật/tắt bằng `powershell -File c:\MInd\tools\godot_lsp.ps1 -Action start|stop|status`. Worker con **cấm** tự mở thêm Godot Editor.
- **Bắt buộc tắt LSP trước khi chạy `--import` hoặc ghi đè asset PNG** (`tools/godot_lsp.ps1 -Action stop`) để tránh khóa tệp `.godot/` trên Windows.
- **Fallback không treo:** Nếu `godot_lsp.ps1 -Action status` trả về `OFF` (hoặc Serena không kết nối được cổng `6008`), kiểm tra tối đa **1 lần** rồi chuyển ngay sang `Select-String` + `read_file` theo khoảng dòng hẹp — **cấm đứng chờ hoặc retry vòng lặp**.
