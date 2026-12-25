# Master Studio Board (`tasks/todo.md`)

> Bảng theo dõi tổng của PM. Chi tiết từng task nằm tại `tasks/dept-*.md`.

## Phase 0: Nền móng, Dữ liệu & Mỹ thuật (ĐÃ HOÀN TẤT CHECKPOINT 0 🟢)
- [x] **PM-0:** Sếp chốt Engine (**Godot 4.8 GDScript**), Đồ họa (**Pixel Art chia tỉ lệ linh hoạt kiểu Mindustry**) & đủ 6 Cánh cửa thiết kế → PM khóa `GDD.md v1.1`, `contracts/ENGINE_SPEC.md`, `contracts/SIM_API.md` & kết nối Godot 4.8
- [x] **D1-1:** Phòng 1 chuẩn hóa Schema & JSON cho 21 Tài nguyên cơ bản + 6 Biomes (`PASS — 54 resources, 6 biomes`)
- [x] **D1-2:** Phòng 1 chuẩn hóa JSON toàn bộ 74 mã / **81 biến thể công trình** + 40 Công thức + 26 Tech Nodes (`PASS — 0 errors, cổng ≤50%, K6/K3=0.35`)
- [x] **D1-3:** Phòng 1 viết bảng cân bằng Sóng địch (Waves 1–10) & thông số Đạn / Tường / Robot RTS M1 *(PASS — 9 turrets, 16 defenses, 8 enemies, 8 units, 15 waves)*
- [x] **D5-1:** Phòng 5 hoàn tất `DESIGN.md` **v1.1** (Pixel Art `32×32 px/ô` linh hoạt, **Fog of War**, **Player Drone**, **81 biến thể**, **RTS Box-Select** — `PASS 55/55 mục hợp đồng`)
- [x] **D5-2:** Phòng 5 lập danh mục Asset Manifest cho M1 (khớp 1:1 81 `building_id`) + `AUDIO_SPEC.md` *(PASS — 6 biomes, 54 resources, 81 buildings, 17 units, 53 SFX, 5 BGM)*

### Checkpoint 0: Khóa Nền móng — `🟢 ĐẠT 100%`
- [x] Sếp chốt Engine (Godot 4.8) + Đồ họa (Pixel Art linh hoạt) + 6 luật chơi cốt lõi
- [x] PM khóa `contracts/ENGINE_SPEC.md` và `contracts/SIM_API.md` + kết nối Godot 4.8
- [x] Phòng 1 hoàn tất `D1-2` (81 biến thể + 0 vòng lặp chết) & Phòng 5 hoàn tất `DESIGN.md v1.1` (Pixel Art + FoW)

---

## Milestone 1: MVP Chơi Được (T0 + T1 · Bản đồ lớn khởi đầu 2 Biomes · FoW Bật · 5 Sóng Địch)
- [x] **D2-1:** Khởi tạo khung `project.godot` + lõi lưới 2D (`SimGridMap`, `SimWorld`, `MapGen`, `PlayerDrone`, `FogOfWar`) *(PASS — 28/28 Godot 4.8 headless, 0 warning, 0 leak)*
- [x] **D2-2:** Đồng bộ parser `data/*.json` (Task 1.2) + Hệ thống 3 lớp vận chuyển M1 (`V1–V11`, `V8a/V8b`) & cổng Omni-In / Directional-Out *(PASS — 28/28 self_check)*
- [x] **D2-3:** Máy khai thác (`K1–K6`) & Máy chế biến (`M1–M6`) có khóa chọn công thức + tiêu thụ nhiên liệu/nước *(PASS — data-driven K1-K9 & M1-M16, 28/28 self_check)*
- [x] **D2-4:** Mạng lưới Điện Lớp 2 (`D1–D5` + `D6–D8`), Brownout theo %, Diode 1 chiều, và Core `C1` *(PASS — SimGenerators, SimPowerGrid, 28/28 self_check)*
- [x] **D3-1:** Tìm đường Flow-field + Sóng địch M1 (đi bộ + bay) + Tường/Cổng/Mìn/Radar (`T1–T5`) *(PASS — FlowField, WaveManager, EnemyManager, DefenseBlocks, CombatSystem)*
- [x] **D3-2:** Tháp pháo M1 (`W1–W4`) + đạn dược & chuyền đạn nối tiếp (`W2`) *(PASS — AmmoRelay, TurretManager W1-W9, ProjectileManager)*
- [x] **D3-3:** Robot Hỗ trợ & Chiến đấu (`R1–R6`) + Khung RTS Box-Select *(PASS — RobotStations, RobotManager, full RTS commands)*
- [x] **D4-1:** Bộ vẽ 3 Lớp + **Fog of War** + Camera Pan/Zoom + đặt khối xoay `R` + Player Drone + khung RTS *(PASS — 15/15 render smoke + 28/28 self_check)*
- [x] **D4-2:** Thanh công cụ xây dựng theo 8 nhóm + Cây công nghệ A+B + HUD + Inspector + Main Scene chơi được *(PASS — 20/20 UI/Audio/Render smoke check)*
- [x] **D5-3:** Xuất bộ tài sản hình ảnh Pixel Art & âm thanh M1–M3 theo `MANIFEST.json` *(PASS — 394 PNGs + 58 WAVs verified 100%)*
- [x] **D6-1:** Bộ test tự động toàn vẹn `data/*.json` (`validate_data.ps1`) + khung `tests/run_tests.gd` kiểm chứng `SimWorld` *(PASS — validate_data -RunMutationCheck 5/5 RED+GREEN, run_tests.gd syntax clean)*
- [ ] **D6-2:** Bộ test tích hợp toàn luồng M1–M3 (`validate_data.ps1`, `tests/run_tests.gd`, Pre-Mortem, E2E) & xuất `qa-reports/m1-report.md` *(🟢 Đang mở giao việc)*

### Checkpoint 1: Nghiệm thu MVP (M1)
- [ ] Toàn bộ test Phòng 6 xanh 100%
- [ ] Chơi mượt 60 FPS không treo, không softlock điện/nước
- [ ] Sếp chơi thử & duyệt chuyển sang M2 (T2 Hóa dầu, 6 Biomes, Robot chiến đấu)

---

## Milestone 2 & 3 (Sẽ mở khóa chi tiết sau Checkpoint 1)
- [ ] **M2 (T2):** Đủ 6 Biomes · `K7–K9` · `V12–V14` · `M7–M12` (`M8` lọc dầu 3 đầu ra) · `D6–D7` · `T6–T9` · `W5–W8` · `R3–R5` (Drone chở hàng & Robot chiến đấu)
- [ ] **M3 (T3):** 4 nhà máy hội tụ `M13–M16` · Lò `D8` quá nhiệt nổ · `T10–T11` · `W9` · `R6` nâng cấp Robot · Boss · Save/Load · Polish
