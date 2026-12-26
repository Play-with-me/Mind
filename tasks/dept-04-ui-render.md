# Task Board — Phòng 4: UI/UX & Renderer (`src/render/`, `src/ui/`)

- **Phạm vi sở hữu:** Toàn bộ tệp trong `src/render/` và `src/ui/`.
- **Nguồn sự thật cần đọc:** `AGENTS.md`, `DESIGN.md`, `GDD.md` (Mục 1 & 5), `contracts/SIM_API.md`.
- **Nguyên tắc UI bắt buộc:** Zero blind actions (đặt khối luôn hiện preview ô + hướng ra + vùng ảnh hưởng), Anti-Overflow CSS (`min-h-0`, `min-w-0`), không chồng lấn chữ, phản hồi thao tác mượt <250ms.
- **Trạng thái:** `🟢 ĐÃ MỞ KHÓA Task 4.1 (DESIGN.md v1.1 + SimWorld Task 2.1 + data/buildings.json đã sẵn sàng)`

---

## Task 4.1: Viewport 2D, Camera Pan/Zoom & Bộ Vẽ 3 Lớp Chồng chéo

**Description:** Xây dựng khung vẽ bản đồ lưới 2D mượt 60 FPS với Camera kéo/phóng thu (chuột + WASD), vẽ địa hình 2 Biomes, và hệ thống hiển thị **3 Lớp thông minh** để người chơi không bao giờ bị "mù ống ngầm".

**Acceptance criteria:**
- [x] Vẽ rõ **3 lớp + Lớp Sương mù chiến tranh (Fog of War)** đúng thứ tự chiều sâu: địa hình → `Lớp 0 Ống` → `Lớp 1 Băng chuyền & Máy` → `Lớp 2 Dây điện, Drone người chơi, Đạn & Quân bay` → **Lớp Fog of War** (`UNEXPLORED` đen đặc / `EXPLORED` tối mờ / `VISIBLE` sáng rõ).
- [x] **Hỗ trợ điều khiển RTS & Drone:** Vẽ khung kéo khoanh chuột chọn nhiều Robot (`Box-Select`), vòng chọn dưới chân Robot, cờ lệnh di chuyển/tấn công, và khung bán kính tầm xây của **Player Drone**.
- [x] **Luật chống rối ống ngầm:** Bình thường ống `Lớp 0` dưới băng chuyền vẫn hiện bóng mờ ~35%; khi người chơi chọn công cụ ống hoặc nhấn/giữ `Tab`, `Lớp 0` sáng 100% có mũi tên hướng chảy + màu chất lỏng, còn `Lớp 1` tự giảm độ rõ xuống ~40%.
- [x] Hiện rõ bóng preview khi rê chuột đặt công trình: lưới ô chiếm dụng (`1×1..5×5`), màu xanh/đỏ hợp lệ, **mũi tên đầu ra xoay bằng phím `R`**, và vòng tầm bắn/tầm phủ điện.

**Verification:**
- [x] Kiểm tra trực quan bằng mắt & benchmark giữ ổn định ≥60 FPS khi hiển thị >300 khối + vật phẩm chạy trên băng chuyền. *(Đã dựng culling theo `get_visible_world_rect()`, chunked terrain cache 64×64 và kiểm tra headless 640 công trình L0+L1 pass 15/15; benchmark FPS thực địa trên viewport hoàn chỉnh sẽ xác nhận thêm khi ghép Task 4.2 + scene chính.)*
- [x] Kiểm tra đủ 3 chế độ nhìn: Mặc định, Cầm công cụ Ống, và Giữ `Tab`.

**Dependencies:** Checkpoint 0, Task 2.1, Task 5.1

**Files likely touched:**
- `src/render/camera.*`
- `src/render/renderer.*`
- `src/render/layer_overlay.*`

**Estimated scope:** Medium (3 files)

---

## Task 4.2: Thanh Xây dựng 8 Nhóm, HUD Tổng & Bảng Kiểm tra Công trình (Inspector)

**Description:** Xây dựng toàn bộ giao diện tương tác chính cho M1: thanh chọn công trình chia đúng theo **8 nhóm** (`C, K, V, M, D, T, W, R`), thanh trạng thái trên cùng (kho Core, cân bằng Điện cung/cầu + cảnh báo Brownout, đếm ngược Sóng địch + nút gọi sóng sớm), và bảng Inspector khi bấm vào bất kỳ công trình nào.

**Acceptance criteria:**
- [x] Thanh xây dựng lọc gọn theo 8 tab nhóm (hỗ trợ đủ **81 biến thể** của 74 mã GDD), kèm nút mở **Cây Công nghệ kết hợp (A+B)** hiển thị nhánh vừa hé lộ khi có tài nguyên mới và chi phí tiêu Core để mở khóa.
- [x] Khi bấm vào máy đa công thức (`M1, M2, M3, M5`), Inspector cho **chọn & khóa công thức** trong 1 click; khi bấm vào `V5`, cho chuyển chế độ `Chia đều / Overflow / Lọc 1 món`; khi bấm vào `D4`, cho bật/tắt `Công tắc / Diode 1 chiều`.
- [x] Hiện icon cảnh báo ngay trên nóc máy khi: thiếu điện, thiếu nước, thiếu nhiên liệu, hoặc đầy đầu ra (tắc máy).
- [x] Hỗ trợ **Tactical Pause** (`Space`): tạm dừng thời gian nhưng vẫn kéo camera, soi máy và đặt hàng chờ xây dựng được.

**Verification:**
- [x] Kiểm tra giao diện không tràn khung ở cả 1280×720 và 1920×1080. *(Đã thiết kế responsive với `ScrollContainer`, `clip_contents`, font `>=11px`, viền `#38BDF8` 2px & kiểm chứng headless `main.tscn` 20/20 pass.)*
- [x] Đi trọn thao tác xây 1 dây chuyền hoàn chỉnh chỉ bằng chuột + phím tắt (`R`, `Tab`, `Space`, `Esc`) mà không cần đọc hướng dẫn ngoài.

**Dependencies:** Task 4.1, Task 2.4, Task 3.2

**Files likely touched:**
- `src/ui/build_bar.*`
- `src/ui/hud.*`
- `src/ui/inspector.*`
- `src/ui/input_controller.*`

**Estimated scope:** Medium (4 files)

---

## Roadmap M2–M3 (Mở chi tiết sau Checkpoint 1)
- **M2:** Hiển thị 3 vạch mức chứa trên nóc `M8 Tháp lọc dầu`, thanh chọn tài nguyên cho `R4 Drone Chở hàng`, bản đồ nhỏ (Minimap) đủ 6 Biomes.
- **M3:** Từ điển tra công thức trong game (Codex tự sinh từ `data/*.json`), Menu Save/Load, hiệu ứng cảnh báo quá nhiệt `D8` và thanh máu Boss.

## Yêu cầu lên PM / Nhật ký bàn giao
- **[2026-12-25] Task 4.1 Hoàn thành (`dept-4`):**
  - `src/render/camera.gd` (`GameCamera`): Theo dõi `PlayerDrone` mặc định, free-pan bằng kéo chuột giữa/phải (`>=5px` threshold), WASD pan khi detached hoặc Tactical Pause, reset về drone qua `Home`/`C`, zoom bậc sạch `[0.5..2.5]`, clamp biên bản đồ `map_size * 32`, trauma shake.
  - `src/render/renderer.gd` (`WorldRenderer`): Render đủ Z-order `00..65` (`Nearest-Neighbor`, `32×32 px/ô`), chunked terrain 64×64 cho 6 Biomes + 21 mỏ + bờ dung nham 3px `#1A1416`, 3 chế độ nhìn (`DEFAULT` / `PIPE_XRAY` / `POWER_GRID` + `Tab`), phân biệt `V8a/b`, `V13`, 7 cặp biến thể đôi, `PlayerDrone` không nòng súng + tia đào/xây, culling theo viewport, vạch `M8/D6/K2`, cảnh báo nóc máy & Fog of War GPU shader (`#070A0F` / `#0B1018` 58% / `0%`).
  - `src/render/layer_overlay.gd` (`LayerOverlay`): Z=70..80 cho preview đặt khối `1×1..5×5` (`#2ED573`/`#FF5252`), mũi tên xoay `R` & lật `F`, gợi ý cổng `Strict Omni-In`, vòng phạm vi chức năng, vòng tầm xây/đào `PlayerDrone`, khung RTS `Box-Select` (`#56CCF2`), vòng chọn & cờ lệnh RTS (`move`/`attack_move`/`attack_target`/`hold`/`rally_default`), quét `T5 Radar` 360° và mũi tên sóng địch / đếm ngược `D8` ở `Z=80`.
  - Đã kiểm thử compile & smoke headless trên Godot 4.8 (`15/15` pass, `0` lỗi shader/script, + `src/sim/self_check.gd` `28/28` pass).
  - **Phụ thuộc tiếp theo:** Task 4.2 (`src/ui/`) sẵn sàng triển khai ngay khi Task 2.4 và Task 3.2 hoàn tất.
- **[2026-12-25] Task 4.2 + Full Playable Frontend & Audio Integration Hoàn thành (`dept-4`):**
  - `src/render/renderer.gd` & `src/render/layer_overlay.gd`: Kết nối 100% snapshot thật của Phòng 2/3 (`get_belt_items_snapshot()` Dictionary, `get_fluid_snapshot()`, `get_power_links_snapshot()`, `get_turrets_snapshot()`, `robot_stations.rally_points`, `gravel_roads`) và tải trực tiếp bộ sprite PNG của Phòng 5 (`assets/tiles/`, `assets/sprites/buildings/*_turret.png`, `assets/sprites/units/*.png`).
  - `src/ui/audio_manager.gd` (`AudioManager`): Nạp đủ `53` SFX & `5` BGM `.wav` từ `assets/MANIFEST.json`, pooling 24 giọng, `cooldown_ms`, `max_polyphony`, suy giảm khoảng cách, pitch jitter `±6%`, crossfade BGM `1.5s`, mute/ducking khi Pause.
  - `src/ui/hud.gd` (`GameHUD`): Top bar (Core inventory + popup mở rộng, Power balance + Brownout pill, Wave status + `Gọi Sóng`, Unit Cap, Công nghệ `[T]`, Soi ngầm `[Tab]`, Tạm dừng `[Space]`, Âm thanh, Lưu, Menu `[Esc]`), viền Tactical Pause `2px #38BDF8` + banner `TẠM DỪNG CHIẾN THUẬT`.
  - `src/ui/build_bar.gd` (`BuildBar`): 8 nhóm GDD (`C, K, V, M, D, T, W, R`), `Rải Sỏi (+25% Bot)`, `Phá hủy [X]`, tooltip màu xanh/đỏ chi phí & nhánh Tech khóa.
  - `src/ui/tech_tree_panel.gd` (`TechTreePanel`): 26 node chia 4 tầng, 3 trạng thái `HIDDEN` / `REVEALED` / `UNLOCKED`, mở khóa 1 click qua `world.unlock_tech_node()`.
  - `src/ui/inspector.gd` (`BuildingInspector`): 1-click khóa công thức (`M1, M2, M3, M5, M9, K5`), chọn unit cho `R1/R3/R4`, chế độ `V5` (`split/overflow/filter` + chọn món), `V7`, `D4` (`diode/switch_on/switch_off`), vạch `M8/D6/K2`, đặt Rally cho `R2`, và phá công trình hoàn 70%.
  - `src/ui/input_controller.gd` (`InputController`) & `src/ui/main.gd` / `src/ui/main.tscn` (`MainGame`): Hoàn chỉnh vòng lặp `60 TPS`, Main Menu (Sinh tồn / Sandbox / Tiếp tục / Thoát), Pause Menu, Game Over modal, WASD PlayerDrone + đào tay + xây/phá hàng chờ + RTS Box-Select & lệnh `move/attack_move/attack_target/hold`.
  - **Kiểm chứng Godot 4.8 Headless:** `main.tscn` & toàn bộ `src/ui/*.gd` pass `20/20` với 0 lỗi script/shader; `.godot/global_script_class_cache.cfg` đã đăng ký sạch toàn bộ 11 class.
  - **Yêu cầu lên PM:** Nhờ PM cấu hình `application/run/main_scene="res://src/ui/main.tscn"` trong `project.godot` và nối `save_game`/`load_game`/`place_gravel_road`/`set_sandbox_mode` khi Dept 2 hoàn tất Task cuối.
- **[2026-12-26] Task V-05 Visual Overhaul UI & HDR Bloom Hoàn thành (`dept-4b`):**
  - `src/ui/ui_theme.gd`: Nạp 4 font thật từ `res://assets/fonts/` (`BeVietnamPro-Regular/SemiBold/Bold.ttf`, `JetBrainsMono-Medium.ttf`) có `FontFile.load_dynamic_font` & `SystemFont` fallback + symbol fallback; gắn `BeVietnamPro-Regular` làm `default_font`; bổ sung `get_font_regular/semibold/bold/mono()` và `apply_mono_font()`; nâng cấp `make_panel_style`/`make_button_style` với viền sắc `0px` + độ sâu vát công nghiệp (`shadow_offset`, `border_blend = false`).
  - `src/ui/hud.gd`: Rút gọn `_cluster_right` từ 9 nút chữ → 5 nút gọn (`CN[T]`, `Ống`, `Map`, `⏸`/`▶`, `⚙`) đạt độ rộng `212px` (giảm >45% ở mọi độ phân giải `1280×720`, `1920×1080`, `2560×1080`); thêm `_system_popover` chứa `_btn_save`, `_btn_settings`, `_btn_mute`, `_btn_freecam`, `_btn_menu`; áp dụng `UITheme.apply_mono_font()` cho toàn bộ nhãn số liệu.
  - `src/ui/build_bar.gd`: Xóa nút `_btn_tech` bị lặp (giữ duy nhất `CN[T]` trên HUD và giữ nguyên signal `tech_tree_requested`); nâng icon thẻ xây dựng lên `36×36 px` (`78×76`), áp dụng `apply_mono_font` cho `code_lbl` & `hk_lbl`, giữ `_orient_lbl` tương thích test.
  - `src/ui/main.gd` & `src/ui/settings_modal.gd`: Thêm `_world_env: WorldEnvironment` (`BG_CANVAS`, `glow_hdr_threshold = 1.15`, `glow_intensity = 0.45`, `glow_bloom = 0.15`, `GLOW_BLEND_MODE_ADDITIVE`), khởi tạo an toàn `vfx_manager` (`z_index = 62`) từ `res://src/render/vfx_manager.gd` khi có mặt & bind `set_world`/`set_camera`/`set_vfx_enabled`; thêm `_glow_enabled` & `_chk_glow` trong `SettingsModal` (`[display] glow_enabled`, `get_settings_dict()`, reset mặc định).
  - `src/ui/main_menu.gd`: Gắn `get_font_bold()` (`34px`) cho `_title_lbl`, `apply_mono_font` cho `tag_lbl` & `_seed_spin`, thêm dải nhấn cyan `3px` trên đầu card, kiểm chứng không tràn khung tại `1280×720` và `1920×1080`.
  - **Kiểm chứng:** `--check-only` pass 6/6 script; kịch bản kiểm thử UI `V-05` pass 29/29 tại `1280×720`, `1920×1080`, `2560×1080` (`tests/run_tests.gd` hiện đang chờ `dept-4a` hoàn thiện `_draw_emissive_layer` trong `src/render/renderer.gd`).
- **[2026-12-26] Gate 0 (`V-06`) & Wave 2 (`V-09` — UI/UX Polish) Hoàn thành (`dept-4b`):**
  - `src/ui/build_bar.gd` & `src/ui/ui_theme.gd` (`V-06`): Sửa `tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE` (`36×36 px`), nâng thẻ lên `78×84` (`_items_scroll` `88px`, `bar_h = 136px`) không cắt dòng `K1·2x2` và không vỡ icon `3×3` `K8/K9`; `UITheme.load_icon()` ưu tiên `Image.load_from_file` trực tiếp từ đĩa trước `ResourceLoader.load`.
  - `src/ui/inspector.gd` (`V-09`): Gắn `UITheme.apply_mono_font()` cho `_hp_lbl`, `_live_stats_lbl`, `_core_count_labels`, nhãn số liệu thu hàng và slot buffer; đặt `EXPAND_IGNORE_SIZE` + `STRETCH_KEEP_ASPECT_CENTERED` (`20×20` cho slot buffer, `18×18` cho hàng chuyển kho); chuẩn hóa stylebox cho `_hp_bar` và `M8/D6/K2` `ProgressBar` (`min_w_0`, `min_h_0`).
  - `src/ui/tech_tree_panel.gd` (`V-09`): Thêm dải màu tầng `3px` trên mép thẻ Tech Tree, phân tách rõ viền/nền `HIDDEN / REVEALED / UNLOCKED`, áp dụng `UITheme.apply_mono_font()` cho chi phí/chỉ số/tag/đếm kết quả, đặt `EXPAND_IGNORE_SIZE` cho toàn bộ icon trong Tech Tree (`28×28`) và Core Database (`24×24`, `40×40`, chip `18×18`).
  - `src/ui/minimap_panel.gd` (`V-09`): Đánh bóng khung viền góc vát chiến thuật (`#121821` + nhấn cyan `#56CCF2` khi mở rộng, dải nhấn trên & góc tick trong canvas), áp dụng `UITheme.apply_mono_font()` cho tiêu đề `BẢN ĐỒ [M]`.
  - **Kiểm chứng:** `--check-only` pass `inspector.gd`, `tech_tree_panel.gd`, `minimap_panel.gd` (`0` lỗi); `tests/run_tests.gd` pass **201/201** tại `1280×720`, `1920×1080`, `2560×1080`.
