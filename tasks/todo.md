# Master Studio Board (`tasks/todo.md`)

> Bảng theo dõi tổng của PM. Chi tiết từng task nằm tại `tasks/dept-*.md`.

## Phase 0: Nền móng, Dữ liệu & Mỹ thuật (`🟢 HOÀN TẤT 100%`)
- [x] **PM-0:** Chốt Engine (**Godot 4.8 Stable · Typed GDScript**), Đồ họa (**Pixel Art chia tỉ lệ linh hoạt kiểu Mindustry**) & đủ 6 Cánh cửa thiết kế → Khóa `GDD.md v1.1`, `contracts/ENGINE_SPEC.md`, `contracts/SIM_API.md`, kết nối Godot 4.8, cập nhật `AGENTS.md` (Swarm) và viết `README.md` tiếng Việt
- [x] **D1-1:** Phòng 1 chuẩn hóa Schema & JSON cho 21 Tài nguyên cơ bản + 6 Biomes (`PASS — 54 resources, 6 biomes`)
- [x] **D1-2:** Phòng 1 chuẩn hóa JSON toàn bộ 74 mã / **81 biến thể công trình** + 40 Công thức + 26 Tech Nodes (`PASS — 0 errors, cổng ≤50%, K6/K3=0.35`)
- [x] **D1-3:** Phòng 1 viết bảng cân bằng Sóng địch (Waves 1–15) & thông số Đạn / Tường / Robot RTS (`PASS — 9 turrets, 16 defenses, 8 enemies, 8 units, 15 waves`)
- [x] **D5-1:** Phòng 5 hoàn tất `DESIGN.md` **v1.1** (Pixel Art `32×32 px/ô` linh hoạt, **Fog of War**, **Player Drone**, **81 biến thể**, **RTS Box-Select** — `PASS 55/55 mục hợp đồng`)
- [x] **D5-2:** Phòng 5 lập danh mục Asset Manifest (khớp 1:1 81 `building_id`) + `AUDIO_SPEC.md` (`PASS — 6 biomes, 54 resources, 81 buildings, 17 units, 53 SFX, 5 BGM`)

### Checkpoint 0: Khóa Nền móng — `🟢 ĐẠT 100%`
- [x] Engine (Godot 4.8) + Đồ họa (Pixel Art linh hoạt) + 6 luật chơi cốt lõi đã khóa
- [x] `contracts/ENGINE_SPEC.md` và `contracts/SIM_API.md` đã khóa & kết nối Godot 4.8
- [x] Dữ liệu 81 biến thể + `DESIGN.md v1.1` đã đồng bộ 100%

---

## Milestone 1–3: Toàn bộ Bản dựng Tích hợp Chơi Được (`🟢 HOÀN TẤT 100%`)
- [x] **D2-1:** Khởi tạo `project.godot` + lõi lưới 2D (`SimGridMap`, `SimWorld`, `MapGen`, `PlayerDrone`, `FogOfWar`) (`PASS — 28/28 self_check`)
- [x] **D2-2:** Đồng bộ parser `data/*.json` + Hệ thống 3 lớp vận chuyển (`V1–V14`, `V8a/V8b`), `Strict Omni-In` / `Directional-Out`, đầy Core dừng ngược (`PASS`)
- [x] **D2-3:** Máy khai thác (`K1–K9`) & Máy chế biến (`M1–M16`, gồm `M8` lọc dầu 3 phân đoạn & `M13–M16` T3) data-driven 100% (`PASS`)
- [x] **D2-4:** Mạng lưới Điện Lớp 2 (`D1–D8`, `D2a/D2b`, `D4` Diode 1 chiều, `D3` Pin, `D6` Địa nhiệt, `D8` quá nhiệt nổ), Brownout theo %, Save/Load toàn trạng thái (`save_load.gd`), đường rải Sỏi & Sandbox (`PASS`)
- [x] **D3-1:** Flow-field tìm đường + Sóng địch 1–15 + Boss + Tường/Cổng/Bẫy/Mìn/Radar/Khiên (`T1a–T11`) (`PASS`)
- [x] **D3-2:** Tháp pháo đầy đủ (`W1–W9`) + đạn dược + chuyền đạn nối tiếp (`W2`) + bản vá `QA-B01` (`PASS`)
- [x] **D3-3:** Robot Hỗ trợ & Chiến đấu (`R1–R6`: Drone đào/xây/chở hàng, Bộ binh, Bay, Xe tăng/Tàu bay nâng cấp) + Khung điều khiển RTS Box-Select + bản vá `QA-B02` (`PASS`)
- [x] **D4-1:** Bộ vẽ 3 Lớp + **Fog of War** + Camera Pan/Zoom + X-Ray Lớp 0 (`Tab`) + đặt khối xoay `R` + Player Drone + khung RTS (`PASS`)
- [x] **D4-2:** Thanh công cụ 8 nhóm (`81` biến thể) + Cây công nghệ A+B + HUD + Inspector + Audio Manager + `src/ui/main.tscn` chơi được + bản vá `QA-B03` (`PASS`)
- [x] **D5-3:** Xuất trọn bộ tài sản Pixel Art & Âm thanh M1–M3 theo `MANIFEST.json` (`394` PNG + `58` WAV khớp 100%) (`PASS`)
- [x] **D6-1:** Bộ test tự động toàn vẹn dữ liệu (`tests/validate_data.ps1`, 5/5 mutation RED-proof) + `tests/run_tests.gd` (`PASS`)
- [x] **D6-2 & D6-3:** Nghiệm thu tích hợp toàn dự án Re-Gate 1 (`111/111 PASS`, `28/28 self_check`, `35/35` GDScript `--check-only` 0 lỗi, `QA-P01 = 4.941 ms/tick < 10 ms/tick`) & xuất `qa-reports/m1-report.md` (`🟢 PASS`)
- [x] **PM-Release:** Tạo ứng dụng/launcher mở game trực tiếp trên Windows (`PlayMInd.bat`, `PlayMInd.vbs`, `MInd.lnk`), hoàn thiện `README.md` tiếng Việt, đồng bộ Git commit & push lên `https://github.com/Play-with-me/Mind.git`

### Checkpoint Tích hợp & Bàn giao Cuối — `🟢 ĐẠT 100%`
- [x] Toàn bộ kiểm thử tự động & kiểm chứng hợp đồng xanh 100% (0 Blocker, 0 Major)
- [x] Hiệu năng mô phỏng headless `4.941 ms/tick` (dư sức chạy mượt 60 FPS với 300 công trình + 50 địch)
- [x] Có ứng dụng mở game trực tiếp ngay trên máy Windows & đã push sạch lên GitHub
