# AUDIO_SPEC.md — Quy Chuẩn Âm Thanh, Pooling & Tổng Hợp Độc Bản (M1 → M3)

> **Phiên bản:** **v2.1 (Gate 0 Electro-Mechanical Cyber Audio — Task CY-05)** · **Sở hữu:** Phòng 5 (Art & Audio) · **Khớp 1:1:** `assets/MANIFEST.json` (`audio.sfx`, `audio.bgm`) & `contracts/SIM_API.md`  
> **Định hướng sáng tạo (v2.1):** **Electro-Mechanical Cyber** — kết hợp trọng lượng công nghiệp xúc giác (hydraulic thump, titanium latch, deep sub-bass punch, crisp transient clicks) với tổng hợp Cyber hiện đại tinh gọn (warm analog detuned synth pads, glassy holographic chimes, tight filtered arpeggiated pulses, FM metallic resonance kiểm soát). Tuyệt đối tránh laser sawtooth thô rẻ tiền.  
> **Định dạng xuất chuẩn v2.1 (Hybrid OGG/WAV):**  
> - **BGM (`assets/audio/bgm/*.ogg`):** **OGG Vorbis** stereo `44,100 Hz`, ~`112–128 kbps` (VBR `-q:a 5`), thời lượng `>= 60s`, seamless equal-power crossfaded loop (`loop_boundary_delta <= 0.015`), **Peak giải mã `<= -3.0 dBFS`** (`0` clipping).  
> - **SFX (`assets/audio/sfx/*.wav`):** **PCM WAV `pcm_s16le` `44,100 Hz · 16-bit · mono`**, Peak `<= -3.5 dBFS` (`ui_click <= -4.0`, `ui_hover <= -8.0`, `drill_hum_loop <= -5.5`, `0` clipping), loop máy móc cắt tại equal-power fold (`loop_boundary_delta <= 0.01`).  
> - **Bản quyền (Public Repo Rule):** **100% CC0 1.0 hoặc tự tổng hợp nguyên bản (Original / Self-Authored Procedural + ffmpeg DSP)** — tuyệt đối **không** dùng Sonniss GDC hay pack có bản quyền. Mọi asset đều ghi rõ nguồn/phương pháp/giấy phép tại `assets/LICENSES.md`.

---

## 1. Kiến trúc Bus Âm thanh (`AudioServer` Godot 4.8)

Hệ thống dùng đúng **4 Bus cố định** (`Master / SFX / Ambience / UI`) để tránh âm lượng máy móc át tiếng báo động hoặc giao diện:

| Bus | Cha | Mức Gain mặc định | Effect Chain bắt buộc | Hành vi khi Tactical Pause (`Space`) |
|---|---|---|---|---|
| **`Master`** | `—` | `0.0 dB` | `AudioEffectLimiter` (`ceiling = -1.0 dB`, `threshold = -3.0 dB`) | Giữ nguyên |
| **`SFX`** | `Master` | `-2.0 dB` | `AudioEffectCompressor` nhẹ (tỉ lệ `3:1`) chống dồn biên độ súng + nổ | **Tạm dừng / Mute mềm** các loop máy, giữ âm đặt/xếp hàng xây |
| **`Ambience`** | `Master` | `-6.0 dB` | `AudioEffectLowPassFilter` (`cutoff = 6500 Hz` khi mở Menu/Pause) | Giảm `-8.0 dB` êm, giữ BGM chạy liên tục |
| **`UI`** | `Master` | `-1.5 dB` | Không nén (giữ tiếng click & còi báo động sắc nét) | **Chạy bình thường (`PROCESS_MODE_ALWAYS`)** |

---

## 2. Luật Audio Pooling, Cooldown & Suy giảm Khoảng cách (Chống Ầm ĩ ≥50 Máy)

Khi bản đồ có 50+ máy chạy cùng lúc hoặc 20 tháp pháo `W3` bắn dồn, Phòng 4 bắt buộc thực thi các quy tắc pooling sau dựa trên thông số trong `assets/MANIFEST.json`:

1. **Giới hạn Giọng Toàn cục (Global Voice Budget):**
   - `SFX`: tối đa **`24` giọng đồng thời** (`AudioStreamPlayer2D` / pool tái sử dụng). Nếu đầy, ưu tiên theo thứ tự: `alarm/outcome > weapon (W9/W6/W4/W1-W8) > combat > construction`.
   - `Ambience` (Vòng lặp nhà máy): tối đa **`8` giọng loop đồng thời** cho toàn bản đồ (`belt_hum_loop`, `pipe_flow_loop`, `drill_hum_loop`, `crafter_*`, `generator_*`, `reactor_core_loop`).
2. **Gom Cụm Tần số Nhà máy (Spatial Clustering cho ≥50 máy):**
   - Không tạo `AudioStreamPlayer2D` riêng cho từng băng chuyền `V1` hay lò `M1`.
   - Chỉ gắn **1 giọng loop đại diện** cho cụm máy gần tâm Camera nhất mỗi loại, tăng nhẹ âm lượng theo logarit số máy đang hoạt động trong khung hình: `gain_mult = clamp(1.0 + 0.15 * log2(active_count_in_view), 1.0, 1.45)`.
3. **Cooldown & Polyphony theo từng `sfx_id`:**
   - Trước khi phát `sfx_id`, kiểm tra `now_ms - last_played_ms[sfx_id] >= cooldown_ms` VÀ `active_voices[sfx_id] < max_polyphony`. Vi phạm → bỏ qua êm (drop), không xếp hàng trễ.
   - Đạn bắn & tiếng trúng đích (`turret_w3_fire`, `enemy_hit`) áp dụng biến thiên pitch ngẫu nhiên **`±6%` (`0.94..1.06`)** để tránh hiệu ứng "machine-gun phasing" đơn điệu.
4. **Suy giảm Khoảng cách (`distance_attenuation_px`):**
   - Các `sfx_id` có `distance_attenuation_px > 0` phát theo vị trí thế giới `Vector2` tương đối so với tâm `Camera2D`:
     - `dist == 0`: Gain `100%`
     - Suy giảm tuyến tính-log mượt tới `dist == distance_attenuation_px` → `0%` (ngoài bán kính này **cull hẳn**, không chiếm giọng pool).
     - Các âm `UI`, `alarm_*`, `wave_warning_horn`, `boss_spawn_roar`, `boss_death_explosion` đặt `distance_attenuation_px = 0` (nghe toàn bản đồ bất kể camera đang ở đâu).
5. **Tôn trọng Fog of War:**
   - Không phát SFX của thực thể địch ở ô có `FogState != VISIBLE` (trừ `wave_warning_horn` và `boss_spawn_roar`).

---

## 3. Danh mục Chi tiết Hiệu ứng Âm thanh (`SFX` — M1 → M3)

Toàn bộ `id` khớp **1:1** với `assets/MANIFEST.json` (`audio.sfx`) và đường dẫn `assets/audio/sfx/<sfx_id>.wav`.

### 3.1. Xây dựng & PlayerDrone (`M1`)

| `sfx_id` | Milestone | Bus | Loop | `cooldown_ms` | `max_polyphony` | `distance_attenuation_px` | Đặc tả Tổng hợp & Cảm giác |
|---|---|---|---|---:|---:|---:|---|
| `build_place` | M1 | `SFX` | Không | `45` | `4` | `1400` | Tiếng đóng khung thép/gỗ chắc tay (`180 Hz → 95 Hz` thud + click `1.8 kHz`, `90ms`) |
| `build_complete` | M1 | `SFX` | Không | `60` | `4` | `1400` | Tiếng khóa chốt khí nén + âm xác nhận sáng nhẹ (`520 Hz → 780 Hz`, `140ms`) |
| `deconstruct_start` | M1 | `SFX` | Không | `50` | `4` | `1400` | Tiếng tháo bu-lông đảo chiều (`620 Hz → 240 Hz` sweep, `110ms`) |
| `deconstruct_refund` | M1 | `SFX` | Không | `60` | `3` | `1400` | Tiếng thu hồi vật liệu leng keng ngắn (`880 Hz + 1320 Hz`, hoàn 70%, `130ms`) |
| `drone_mine_loop` | M1 | `SFX` | Có | `0` | `1` | `900` | Tia khoan xung điện tần số trung-cao (`140 Hz` rung + harmonic `420 Hz` nhịp `12 Hz`) |
| `drone_weld_loop` | M1 | `SFX` | Có | `0` | `1` | `900` | Hồ quang hàn lách tách dịu (filtered pink noise + `950 Hz` sizzle nhẹ) |

### 3.2. Tiếng Máy Móc & Hạ Tầng Công Nghiệp (`M1 → M3`, Pooled Ambience)

| `sfx_id` | Milestone | Bus | Loop | `cooldown_ms` | `max_polyphony` | `distance_attenuation_px` | Đặc tả Tổng hợp & Cảm giác |
|---|---|---|---|---:|---:|---:|---|
| `belt_hum_loop` | M1 | `Ambience` | Có | `0` | `2` | `700` | Tiếng con lăn băng chuyền chạy êm trầm (`75 Hz` + nhịp lăn nhẹ `6 Hz`, rất êm) |
| `pipe_flow_loop` | M1 | `Ambience` | Có | `0` | `2` | `650` | Dòng chất lỏng chảy qua ống (band-pass noise `350–900 Hz` điều biến chậm `0.8 Hz`) |
| `drill_hum_loop` | M1 | `Ambience` | Có | `0` | `3` | `950` | Động cơ khoan cơ/điện `K1/K4/K9` (`95 Hz` sawtooth lọc trầm + gõ đá nhẹ) |
| `crafter_kiln_loop` | M1 | `Ambience` | Có | `0` | `3` | `950` | Tiếng lò nung & xưởng nghiền `M1–M5` (lửa ủ trầm `110 Hz` + xung nén cơ khí) |
| `crafter_heavy_loop` | M2 | `Ambience` | Có | `0` | `3` | `1050` | Dây chuyền nặng `M7–M16` (động cơ công nghiệp `65 Hz` + pít-tông thủy lực nhịp `2 Hz`) |
| `generator_steam_loop` | M1 | `Ambience` | Có | `0` | `2` | `1000` | Máy phát hơi nước `D1` (hơi xì đều + tuabin quay `130 Hz`) |
| `generator_turbine_loop` | M2 | `Ambience` | Có | `0` | `2` | `1100` | Tuabin khí/địa nhiệt `D6/D7` (rít tuabin êm `260 Hz` + trầm `60 Hz`) |
| `reactor_core_loop` | M3 | `Ambience` | Có | `0` | `2` | `1300` | Lò Lõi năng lượng `D8` (âm cộng hưởng plasma trầm sâu `52 Hz` + `156 Hz` lơ lửng) |

### 3.3. Cảnh Báo Sự Cố (`SIM_API` 6 Cờ Cảnh báo + Nổ Lò `D8`)

| `sfx_id` | Milestone | Bus | Loop | `cooldown_ms` | `max_polyphony` | `distance_attenuation_px` | Liên kết `SIM_API` & Đặc tả |
|---|---|---|---|---:|---:|---:|---|
| `alarm_brownout` | M1 | `UI` | Không | `4000` | `1` | `0` | `is_brownout`: 2 nốt hạ điện áp (`440 Hz → 293 Hz`, âm trầm cảnh báo không gắt tai) |
| `alarm_no_power` | M1 | `UI` | Không | `3500` | `1` | `0` | `NO_POWER`: Tín hiệu ngắt điện ngắn (`330 Hz → 220 Hz`, `220ms`) |
| `alarm_no_water` | M1 | `UI` | Không | `3500` | `1` | `0` | `NO_WATER`: Tiếng van khô + 2 tiếng bíp hụt (`520 Hz`, `180ms`) |
| `alarm_no_fuel` | M1 | `UI` | Không | `3500` | `1` | `0` | `NO_FUEL`: Tiếng lò tắt ngúm + bíp cam (`392 Hz → 311 Hz`, `200ms`) |
| `alarm_output_full` | M1 | `UI` | Không | `4000` | `1` | `0` | `OUTPUT_FULL`: Tiếng kẹt cọc cạch + ping cảnh báo (`660 Hz × 2`, `160ms`) |
| `alarm_overheat` | M3 | `UI` | Không | `1000` | `1` | `0` | `OVERHEAT` (`D8`/`M15` đếm ngược 10s): Còi xung khẩn cấp tăng dần (`880 Hz ↔ 1175 Hz`, `250ms`) |
| `alarm_acid_damage` | M1 | `UI` | Không | `2500` | `1` | `0` | `ACID_DAMAGE` (ống `V8a` ăn mòn): Tiếng xèo axit + ping đỏ ngắn (`1200 Hz` hiss + `740 Hz`) |
| `reactor_meltdown_explosion` | M3 | `SFX` | Không | `500` | `2` | `2400` | Nổ lò `D8`: Sub-bass `35 Hz` kéo dài `1.4s` + tiếng nổ vỡ kim loại rộng |

### 3.4. Hệ thống Vũ khí Tháp pháo `W1–W9` (`M1 → M3`)

| `sfx_id` | Tháp | Milestone | Bus | `cooldown_ms` | `max_polyphony` | `distance_attenuation_px` | Đặc tả Tổng hợp |
|---|---|---|---|---:|---:|---:|---|
| `turret_w1_fire` | `W1` Cơ | M1 | `SFX` | `90` | `4` | `1200` | Tiếng lò xo bật + đạn đá/sắt khô giòn (`280 Hz → 90 Hz` punch, `85ms`) |
| `turret_w2_relay` | `W2` Chuyền đạn | M1 | `SFX` | `120` | `2` | `800` | Tiếng lách cách nạp đạn cơ khí rất nhỏ (`1.4 kHz` click nhẹ, `40ms`) |
| `turret_w3_fire` | `W3` Liên thanh | M1 | `SFX` | `75` | `4` | `1250` | Tiếng súng máy công nghiệp dứt khoát (`420 Hz → 110 Hz` + noise transient, `65ms`) |
| `turret_w4_fire` | `W4` Phòng không | M1 | `SFX` | `110` | `4` | `1400` | Phát nổ chùm cao xạ (`180 Hz` thump + crack nổ tầm cao `650 Hz`, `150ms`) |
| `turret_w5_fire` | `W5` Phun lửa | M2 | `SFX` | `140` | `3` | `1200` | Tiếng phụt lửa dầu áp suất (`160 Hz` whoosh + roar lọc dải `400–1600 Hz`, `220ms`) |
| `turret_w6_fire` | `W6` Pháo nổ | M2 | `SFX` | `160` | `4` | `1600` | Tiếng pháo hạng trung trầm ấm (`95 Hz → 42 Hz` + đuôi vang ngắn, `260ms`) |
| `turret_w7_fire` | `W7` Laser/Hồ quang | M2 | `SFX` | `110` | `4` | `1400` | Tia hồ quang điện sắc (`1600 Hz → 480 Hz` FM zap, `140ms`) |
| `turret_w8_fire` | `W8` Đánh chặn | M2 | `SFX` | `140` | `3` | `1500` | Tiếng rít phóng tên lửa đánh chặn (`900 Hz` chirp + `500–2200 Hz` thruster, `190ms`) |
| `turret_w9_fire` | `W9` Pháo hạng nặng | M3 | `SFX` | `250` | `3` | `2000` | Tiếng đại bác/tên lửa diệt Boss cực lực (`55 Hz` sub impact + `240 Hz` metallic crack, `380ms`) |

### 3.5. Chiến đấu, Địch, Sóng & Bẫy (`M1 → M3`)

| `sfx_id` | Milestone | Bus | `cooldown_ms` | `max_polyphony` | `distance_attenuation_px` | Đặc tả Tổng hợp |
|---|---|---|---|---:|---:|---|
| `enemy_hit` | M1 | `SFX` | `65` | `5` | `1200` | Tiếng va chạm giáp chitin gọn (`540 Hz → 210 Hz`, `55ms`) |
| `enemy_death_small` | M1 | `SFX` | `70` | `5` | `1300` | Tiếng vỡ vỏ cơ-sinh học nhỏ (`320 Hz → 80 Hz` crunch, `150ms`) |
| `enemy_death_heavy` | M2 | `SFX` | `120` | `4` | `1600` | Tiếng nổ xe tăng/máy bay địch (`85 Hz` boom + mảnh vỡ kim loại, `320ms`) |
| `boss_spawn_roar` | M3 | `SFX` | `1000` | `1` | `0` | Tiếng còi gầm cơ khí trầm dài báo Boss xuất hiện (`48 Hz + 144 Hz` brass-synth, `1.2s`) |
| `boss_death_explosion` | M3 | `SFX` | `1000` | `1` | `0` | Chuỗi nổ 3 nhịp khi Boss sụp đổ (`38 Hz` sub + shockwave, `1.5s`) |
| `landmine_explode` | M2 | `SFX` | `90` | `4` | `1400` | Nổ mìn `T4b` gọn sắc (`70 Hz` punch + crack đất đá, `220ms`) |
| `shield_absorb` | M3 | `SFX` | `80` | `4` | `1400` | Đạn chạm vòm khiên `T11` (âm rung cộng hưởng pha lê `780 Hz → 1120 Hz`, `120ms`) |
| `building_destroyed` | M1 | `SFX` | `120` | `4` | `1500` | Công trình sụp đổ (`65 Hz` thud + tiếng sắt thép vỡ, `300ms`) |
| `wave_warning_horn` | M1 | `UI` | `3000` | `1` | `0` | Còi báo động sóng địch mới / bấm gọi sóng sớm (2 nốt đồng trầm `220 Hz → 277 Hz`, `650ms`) |

### 3.6. Điều khiển RTS, UI & Tiến trình (`M1 → M3`)

| `sfx_id` | Milestone | Bus | `cooldown_ms` | `max_polyphony` | `distance_attenuation_px` | Đặc tả Tổng hợp |
|---|---|---|---|---:|---:|---|
| `rts_select` | M1 | `UI` | `60` | `2` | `0` | Xác nhận khoanh chọn Robot (`640 Hz → 960 Hz` crisp beep, `70ms`) |
| `rts_order_move` | M1 | `UI` | `80` | `2` | `0` | Lệnh di chuyển / Rally (`520 Hz → 780 Hz` dual-pip, `90ms`) |
| `rts_order_attack` | M1 | `UI` | `80` | `2` | `0` | Lệnh Attack-Move / Khóa mục tiêu (`740 Hz → 587 Hz` tactical lock, `110ms`) |
| `rts_order_hold` | M1 | `UI` | `80` | `2` | `0` | Lệnh Hold Position (`440 Hz → 440 Hz` double-lock trầm, `95ms`) |
| `ui_click` | M1 | `UI` | `40` | `3` | `0` | Click nút sạch gọn (`1100 Hz` short pulse, `35ms`) |
| `ui_hover` | M1 | `UI` | `50` | `2` | `0` | Tick siêu nhẹ khi rê qua ô Build Bar (`1800 Hz`, `-14 dB`, `18ms`) |
| `ui_rotate_toggle` | M1 | `UI` | `40` | `2` | `0` | Xoay `R` / Lật `F` / Đổi chế độ `V5`/`D4` (`720 Hz → 860 Hz` ratchet, `45ms`) |
| `ui_xray_toggle` | M1 | `UI` | `80` | `1` | `0` | Bật/tắt `Tab` soi ống Lớp 0 (`480 Hz ↔ 960 Hz` sonar sweep, `110ms`) |
| `ui_error` | M1 | `UI` | `150` | `2` | `0` | Đặt sai ô / thiếu tài nguyên (`210 Hz → 155 Hz` buzz mềm, `140ms`) |
| `tech_reveal_ping` | M1 | `UI` | `250` | `2` | `0` | Hé lộ node mới (`tech_node_revealed`): hợp âm ping 2 nốt (`880 Hz + 1318 Hz`, `240ms`) |
| `tech_unlock_chime` | M1 | `UI` | `250` | `2` | `0` | Mở khóa node (`tech_node_unlocked`): hợp âm trưởng sáng (`C5-E5-G5-C6` arpeggio, `420ms`) |
| `victory_fanfare` | M3 | `UI` | `1000` | `1` | `0` | Khải hoàn chiến thắng sau Boss cuối (hợp âm đồng tổng hợp sáng `1.8s`) |
| `defeat_stinger` | M1 | `UI` | `1000` | `1` | `0` | `C1 Core` bị phá hủy (hợp âm thứ hạ tông trầm `1.4s`) |

---

## 4. Nhạc nền Công nghiệp (`BGM` — `assets/audio/bgm/*.wav`)

Tất cả BGM chạy trên bus **`Ambience`**, chuyển mượt bằng crossfade **`1.5s`** theo trạng thái trận đấu từ `CombatSystem.get_combat_snapshot()`:

| `bgm_id` | Milestone | BPM | Loop | Ngữ cảnh kích hoạt & Phong cách |
|---|---|---:|---|---|
| `bgm_menu_theme` | M1 | `88` | Có | Màn hình chính & chuẩn bị chiến dịch: synth pad lạnh + nhịp máy chậm đều |
| `bgm_industrial_calm` | M1 | `96` | Có | Pha xây dựng M1 (giữa các sóng): bass trầm nhịp nhàng, arpeggio cơ khí nhẹ, không gây mệt tai khi chơi lâu |
| `bgm_expansion_frontier` | M2 | `106` | Có | Pha mở rộng ra Sa mạc / Đầm lầy / Núi lửa / Cực lạnh: thêm bộ gõ công nghiệp nhẹ & pad rộng |
| `bgm_combat_wave` | M1 | `124` | Có | Khi sóng địch đang tràn vào (`active_enemies > 0`): tăng nhịp bass + synth pulse căng thẳng vừa phải |
| `bgm_boss_siege` | M3 | `136` | Có | Khi `boss_juggernaut` xuất hiện: trống công nghiệp nặng + lead synth sắc nét |

---

## 5. Ghi chú Triển khai cho Phòng 4 (`AudioManager`) & Task 5.3
- Phòng 4 đọc trực tiếp `assets/MANIFEST.json` (`audio.buses`, `audio.pooling_defaults`, `audio.sfx`, `audio.bgm`) để nạp pool tự động, **không hard-code** đường dẫn hay cooldown trong GDScript.
- `AudioManager._get_stream()` ưu tiên đường dẫn trong `MANIFEST.json` và tự động fallback giữa `.wav` ↔ `.ogg`, đồng thời đặt cờ loop tương ứng (`AudioStreamOggVorbis.loop` hoặc `AudioStreamWAV.LOOP_FORWARD`).

---

## 6. Chuẩn Âm Thanh v2.0 — Hybrid OGG/WAV, Factorio-Style Industrial DSP & Quy Tắc CC0 (`HD-05`)

> **Áp dụng từ nhánh `feat/factorio-hd-assets` (Wave 1 Gate 0 → Wave 2+).** Toàn bộ quy trình sinh/master nằm tại `tools/audio_forge/build_audio.py`, tái tạo 100% deterministic (fixed RNG seeds, $0 chi phí, không cần `numpy`).

### 6.1. Thông số Kỹ thuật Chuẩn v2.0

| Loại | Thư mục & Đuôi | Codec / Bit-depth | Kênh | Sample Rate | Bitrate / Dung lượng | Peak Ceiling | Loop Verification |
|---|---|---|---|---:|---|---|---|
| **BGM** | `assets/audio/bgm/*.ogg` | **OGG Vorbis** (`libvorbis`) | Stereo (`2ch`) | `44,100 Hz` | `~128 kbps` (~0.95 MB / 60s) | `<= -3.0 dBFS` *(đo sau khi decode ngược từ Vorbis!)* | Render dư đuôi → equal-power crossfade `2.5s` → kiểm `loop_boundary_delta <= 0.04` |
| **SFX (Oneshot)** | `assets/audio/sfx/*.wav` | **PCM WAV** (`pcm_s16le`) | Mono (`1ch`) | `44,100 Hz` | Uncompressed (`16-bit`) | `<= -3.0 dBFS` (`0` clips) | Fade-out cuối mượt `7–25ms` về 0 |
| **SFX (Loop máy)** | `assets/audio/sfx/*_loop.wav` | **PCM WAV** (`pcm_s16le`) | Mono (`1ch`) | `44,100 Hz` | Uncompressed (`16-bit`) | `<= -3.0 dBFS` (`0` clips) | Tần số bội số nguyên của `1/T`, circular noise/filter, trích chu kỳ 2 sau settle → `loop_boundary_delta <= 0.04` |

### 6.2. Lộ trình Gate 0 (`HD-05`, 6 Asset Nâng Cấp Mẫu)

| `id` | File mục tiêu | Thiết kế đa lớp (Factorio-Style Industrial DSP) | Trạng thái tích hợp |
|---|---|---|---|
| `bgm_industrial_calm` | `assets/audio/bgm/bgm_industrial_calm.ogg` | `60.0s` / `96 BPM` (`24 bars`, **D Dorian**): sub-drone ấm + pad 5 nốt detuned sweeping LP + gió nhà máy cộng hưởng + nhịp thủy lực nhẹ + arpeggio chuông thép FM + forge swells | Tệp `.ogg` mới (giữ tạm `.wav` cũ đến khi PM gộp `MANIFEST.json` ở `HD-06`) |
| `ui_click` | `assets/audio/sfx/ui_click.wav` | `~62ms` công tắc cơ khí microswitch (transient lọc cao + thân gỗ/phenolic + vỏ thép nhẹ + contact bounce `+14ms`) | Ghi đè in-place |
| `build_place` | `assets/audio/sfx/build_place.wav` | `~240ms` đóng khung thủy lực nặng (sub punch `148→46 Hz` + khung thép + chốt khóa `+52ms` + xì khí nén + đá sỏi lắng) | Ghi đè in-place |
| `drill_hum_loop` | `assets/audio/sfx/drill_hum_loop.wav` | `3.000s` seamless loop khoan đá (động cơ `40/60/120/180.33 Hz` + nhịp chug `4 Hz` + va đập răng khoan + nghiền đá circular-filtered) | Ghi đè in-place |
| `turret_w1_fire` | `assets/audio/sfx/turret_w1_fire.wav` | `~195ms` pháo tự động cơ khí (crack đầu nòng + recoil sub-thump + tiếng thuốc súng 2 dải + ngân nòng thép + tiếng khóa nòng lùi `+95ms`) | Ghi đè in-place |
| `enemy_death_small` | `assets/audio/sfx/enemy_death_small.wav` | `~360ms` vỡ giáp cơ-sinh học + nổ lửa nhỏ (cụm crack vỏ + boom trầm `135→35 Hz` + cầu lửa quét dải + 8 mảnh văng kim loại + đuôi xèo hơi) | Ghi đè in-place |

### 6.3. Chính sách Giấy phép Kho Công Khai (`Play-with-me/Mind`)
- **ĐƯỢC PHÉP:** `CC0-1.0` (Public Domain, có URL & checksum xác minh) hoặc **`Original/Self-Authored`** (tự tổng hợp bằng Python/ffmpeg DSP).
- **CẤM TUYỆT ĐỐI:** Tải hoặc commit file âm thanh từ **Sonniss GDC**, gói thương mại/copyrighted, hoặc sample không rõ giấy phép vào repo công khai.
- **Sổ cái bản quyền:** `assets/LICENSES.md` ghi rõ nguồn gốc, phương pháp, công cụ và giấy phép cho từng asset.
- **Bàn giao PM (HD-05):** `tools/audio_forge/gate0_audio_manifest.json` chứa metadata & kết quả đo tự động (`ffprobe` + decoded PCM) để PM hợp nhất sạch vào `assets/MANIFEST.json` ở `HD-06`.

---

## 7. Chuẩn Âm Thanh v2.1 — Electro-Mechanical Cyber Gate 0 (`CY-05`)

> **Áp dụng trên nhánh `feat/cyber-overhaul` (Wave 1 Gate 0 → Wave 2+).** Kịch bản sinh & kiểm chứng: `python tools/audio_forge/build_audio.py --scope gate0_cyber` (100% deterministic Python 3.12 stdlib + `ffmpeg 9.1`, $0 chi phí, không phụ thuộc bên ngoài).

### 7.1. Ngân sách & Ngưỡng Kỹ thuật Gate 0 Cyber (`CY-05`)

| Loại | Đường dẫn | Codec / Bit-depth | Kênh / SR | Bitrate / Ngân sách | Peak Ceiling | Loop Δ Ceiling |
|---|---|---|---|---|---|---|
| **BGM** | `assets/audio/bgm/*.ogg` | **OGG Vorbis** (`libvorbis`, `-q:a 5`) | Stereo / `44.1 kHz` | `~112–128 kbps` VBR (~0.85–1.0 MB / 60s) | `<= -3.0 dBFS` *(sau decode)* | `<= 0.015` |
| **SFX UI Hover** | `assets/audio/sfx/ui_hover.wav` | **PCM WAV** `pcm_s16le` | Mono / `44.1 kHz` | `~35ms` (~3 KB) | `<= -8.0 dBFS` | — |
| **SFX UI Click** | `assets/audio/sfx/ui_click.wav` | **PCM WAV** `pcm_s16le` | Mono / `44.1 kHz` | `~55ms` (~5 KB) | `<= -4.0 dBFS` | — |
| **SFX Action / Combat** | `assets/audio/sfx/*.wav` | **PCM WAV** `pcm_s16le` | Mono / `44.1 kHz` | `190–380ms` (~17–34 KB) | `<= -3.5 dBFS` | — |
| **SFX Loop Máy** | `assets/audio/sfx/*_loop.wav` | **PCM WAV** `pcm_s16le` | Mono / `44.1 kHz` | `3.000s` (~265 KB) | `<= -5.5 dBFS` | `<= 0.01` |

### 7.2. 8 Asset Mẫu Gate 0 Cyber (`CY-05`)

| `id` | File mục tiêu | Thiết kế Electro-Mechanical Cyber | Peak / RMS / Loop Δ | Trạng thái tích hợp |
|---|---|---|---|---|
| `bgm_menu_theme` | `assets/audio/bgm/bgm_menu_theme.ogg` | `60.0s` / `88 BPM` (`22 bars`, **D minor/Dorian**): deep warm sub drone, shimmering crystalline detuned pads, orbital hull air, sparse glassy FM ping-pong pulse echoes | `-3.68` / `-12.83 dBFS` / `Δ=0.005737` | Tệp `.ogg` mới (giữ tạm `.wav` cũ đến khi PM gộp `MANIFEST.json`) |
| `bgm_industrial_calm` | `assets/audio/bgm/bgm_industrial_calm.ogg` | `60.0s` / `96 BPM` (`24 bars`, **D Dorian**): warm analog bassline, restrained tight percussive ticks + rim detent, lush filtered industrial synth bed, arpeggiated cyber pulse | `-3.74` / `-14.49 dBFS` / `Δ=0.001923` | Tệp `.ogg` mới (giữ tạm `.wav` cũ đến khi PM gộp `MANIFEST.json`) |
| `ui_hover` | `assets/audio/sfx/ui_hover.wav` | `35ms` ultra-subtle crisp glassy micro-tick | `-8.50` / `-21.87 dBFS` | Ghi đè in-place |
| `ui_click` | `assets/audio/sfx/ui_click.wav` | `55ms` holographic tactile detent + muted titanium snap | `-4.20` / `-17.22 dBFS` | Ghi đè in-place |
| `build_place` | `assets/audio/sfx/build_place.wav` | `260ms` magnetic lock engagement (sub thump + titanium latch + ascending servo-charge sweep + D6 lock chime) | `-3.60` / `-12.53 dBFS` | Ghi đè in-place |
| `drill_hum_loop` | `assets/audio/sfx/drill_hum_loop.wav` | `3.000s` seamless electro-mechanical rotary core hum + filtered rock-laser cavitation texture | `-5.60` / `-16.08 dBFS` / `Δ=0.0` | Ghi đè in-place |
| `turret_w1_fire` | `assets/audio/sfx/turret_w1_fire.wav` | `190ms` cyber pulse-autocannon (magnetic rail snap + filtered plasma crack + chest thump + bolt reset) | `-3.60` / `-14.45 dBFS` | Ghi đè in-place |
| `enemy_death_small` | `assets/audio/sfx/enemy_death_small.wav` | `380ms` obsidian armor shatter + short glitchy static burst + deep controlled implosion tail | `-3.60` / `-13.73 dBFS` | Ghi đè in-place |

- **Bàn giao PM:** `tools/audio_forge/gate0_cyber_audio_manifest.json` (`schema_version = 2.1.0-gate0-cyber`) để PM gộp sạch vào `assets/MANIFEST.json`.
