# AUDIO_SPEC.md — Quy Chuẩn Âm Thanh, Pooling & Tổng Hợp Độc Bản (v3.0 · `ED-09`)

> **Phiên bản:** **v3.0 (`Crisp Earthy Pixel-Diorama` — Warm Earthy Electro-Mechanical Audio Forge, Task `ED-09`)** · **Sở hữu:** Phòng 5 (Art & Audio) · **Khớp 1:1:** `tools/audio_forge/earthy_audio_manifest.json` (`58` tracks) & `assets/MANIFEST.json` (`audio.sfx`, `audio.bgm`) & `contracts/ENGINE_SPEC.md`.  
> **Định hướng sáng tạo (v3.0):** **Warm Earthy Electro-Mechanical** — kết hợp chất liệu tự nhiên/cơ khí (gỗ marimba/kalimba, đá & sỏi, trống da, đồng thau/kèn horn ấm, lò than, xì hơi nước/khí nén, rơ-le & bánh răng cơ khí) với tổng hợp điện-cơ ấm áp, **loại bỏ hoàn toàn** laser sawtooth gắt tai hay tiếng bíp sci-fi chói.  
> **Định dạng xuất chuẩn v3.0 (`58` tracks):**  
> - **`5` BGM (`assets/audio/bgm/*.ogg`):** **OGG Vorbis** stereo `44,100 Hz`, ~`103–124 kbps` VBR, thời lượng `60.0–63.5s`, seamless equal-power crossfaded loop (`loop_boundary_delta <= 0.015`, thực đo `<= 0.009064`), **Peak giải mã `<= -3.0 dBFS`** (`0` clipping).  
> - **`10` SFX Loop máy & Drone (`assets/audio/sfx/*_loop.ogg`):** **OGG Vorbis** mono `44,100 Hz`, thời lượng `3.0–4.0s`, seamless loop (`loop_boundary_delta <= 0.01`, thực đo `<= 0.008514`), **Peak giải mã `<= -5.0 dBFS`** (`0` clipping).  
> - **`43` SFX Oneshots (`assets/audio/sfx/*.wav`):** **PCM WAV `pcm_s16le` `44,100 Hz · 16-bit · mono`**, Peak `<= -3.5 dBFS` (`ui_hover = -9.0 dBFS`, `ui_click = -4.2 dBFS`, `0` clipping).  
> - **Bẫy `R4` (Đã dọn sạch sau `ED-08`):** `15` file `.wav` trùng lặp cũ (`5` `bgm_*.wav` + `10` `*_loop.wav` cùng `.import`) đã được xóa sạch khỏi `assets/audio/` sau khi `ED-08` hợp nhất `MANIFEST.json v2.0` trỏ sang `.ogg`.  
> - **Bản quyền (Public Repo Rule):** **100% Original / Self-Authored** (tổng hợp procedural Python 3.12 stdlib + `ffmpeg 9.1` DSP) — không dùng sample ngoài. Ghi nhận tại `assets/LICENSES.md`.

---

## 1. Kiến trúc Bus Âm thanh (`AudioServer` Godot 4.8)

Hệ thống dùng đúng **4 Bus cố định** (`Master / SFX / Ambience / UI`) để tránh âm lượng máy móc át tiếng báo động hoặc giao diện (`src/ui/audio_manager.gd`):

| Bus | Cha | Mức Gain mặc định | Effect Chain bắt buộc | Hành vi khi Tactical Pause (`Space`) |
|---|---|---|---|---|
| **`Master`** | `—` | `0.0 dB` | `AudioEffectLimiter` (`ceiling = -1.0 dB`, `threshold = -3.0 dB`) | Giữ nguyên |
| **`SFX`** | `Master` | `-2.0 dB` | `AudioEffectCompressor` (`3:1`) chống dồn biên độ súng + nổ | Duck `-8.0 dB`, giữ âm đặt/xếp hàng xây |
| **`Ambience`** | `Master` | `-6.0 dB` | `AudioEffectLowPassFilter` (`cutoff = 6500 Hz` khi mở Menu/Pause) | Duck `-8.0 dB` êm, giữ BGM chạy liên tục |
| **`UI`** | `Master` | `-1.5 dB` | Không nén (giữ click & còi báo động sắc nét) | **Chạy bình thường (`PROCESS_MODE_ALWAYS`)** |

---

## 2. Luật Audio Pooling, Cooldown & Suy giảm Khoảng cách (Chống Ầm ĩ ≥50 Máy)

1. **Giới hạn Giọng Toàn cục:** `SFX` tối đa **`24` giọng đồng thời**, `Ambience` loop máy tối đa **`8` giọng đồng thời**. Ưu tiên: `alarm/outcome > weapon (W9/W6/W4/W1-W8) > combat > construction`.
2. **Gom Cụm Tần số Nhà máy:** Chỉ phát 1 giọng loop đại diện mỗi loại máy gần tâm `Camera2D` nhất, tăng nhẹ theo logarit số máy đang chạy: `gain_mult = clamp(1.0 + 0.15 * log2(active_count_in_view), 1.0, 1.45)`.
3. **Cooldown & Polyphony:** Kiểm tra `cooldown_ms` & `max_polyphony` theo từng `sfx_id`; đạn bắn (`turret_*`) và `enemy_hit` biến thiên pitch `±6%` (`0.94..1.06`).
4. **Suy giảm Khoảng cách (`distance_attenuation_px`):** Cull ngoài bán kính `distance_attenuation_px`; `UI`, `alarm_*`, `wave_warning_horn`, `boss_*` đặt `0` (nghe toàn bản đồ).
5. **Tôn trọng Fog of War:** Không phát SFX địch ở ô `FogState != VISIBLE` (trừ `wave_warning_horn` và `boss_spawn_roar`).

---

## 3. Danh mục Đầy đủ `58` Tracks Earthy Electro-Mechanical (`v3.0`)

### 3.1. Nhạc nền (`5` BGM `.ogg` — Stereo `44.1 kHz` Vorbis, `60–90s`, Peak `<= -3.0 dBFS`, `loop_delta <= 0.015`)

| `bgm_id` | Tệp | Milestone | BPM | Âm giai / Phong cách Earthy | Thời lượng | Peak / Loop Δ |
|---|---|---|---:|---|---:|---|
| `bgm_menu_theme` | `assets/audio/bgm/bgm_menu_theme.ogg` | M1 | `88` | **D Dorian:** Trống da nhịp chậm, marimba gỗ vọng stereo, kèn horn ấm, gió hẻm núi | `60.000s` | `-3.91 dBFS` / `0.009064` |
| `bgm_industrial_calm` | `assets/audio/bgm/bgm_industrial_calm.ogg` | M1 | `96` | **D Dorian:** Bass gảy ấm, gõ gỗ/con lăn cơ khí nhẹ, hợp âm reed-brass, marimba thủ công | `60.000s` | `-3.95 dBFS` / `0.004211` |
| `bgm_expansion_frontier` | `assets/audio/bgm/bgm_expansion_frontier.ogg` | M2 | `106` | **E Dorian:** Bộ gõ tay dồn, kalimba du hành, hợp âm kèn đồng rộng | `63.396s` | `-3.86 dBFS` / `0.000977` |
| `bgm_combat_wave` | `assets/audio/bgm/bgm_combat_wave.ogg` | M1 | `124` | **D Minor:** Trống khung & vành sắt dồn dập, bass kèn trầm, staccato gỗ-đồng | `61.935s` | `-3.84 dBFS` / `0.007019` |
| `bgm_boss_siege` | `assets/audio/bgm/bgm_boss_siege.ogg` | M3 | `136` | **D Phrygian:** Trống trận & đe sắt nặng, kèn đồng công thành, ostinato dồn ép | `63.529s` | `-3.94 dBFS` / `0.001892` |

### 3.2. Tiếng Máy Móc & Drone Loops (`10` `.ogg` — Mono `44.1 kHz` Vorbis, `2.5–4.0s`, Peak `<= -5.0 dBFS`, `loop_delta <= 0.01`)

| `sfx_id` | Tệp | Bus | `max_poly` | `atten_px` | Thời lượng | Peak / Loop Δ | Đặc tả Earthy Electro-Mechanical |
|---|---|---|---:|---:|---:|---|---|
| `drone_mine_loop` | `assets/audio/sfx/drone_mine_loop.ogg` | `SFX` | `1` | `900` | `3.000s` | `-5.71` / `0.003082` | Mô-tơ `55/110 Hz` + mũi đục đá `8 Hz` + mạt đá |
| `drone_weld_loop` | `assets/audio/sfx/drone_weld_loop.ogg` | `SFX` | `1` | `900` | `3.000s` | `-5.56` / `0.000488` | Biến áp đồng `120 Hz` + tia lửa hàn đồng thau lách tách |
| `belt_hum_loop` | `assets/audio/sfx/belt_hum_loop.ogg` | `Ambience` | `2` | `700` | `3.200s` | `-6.01` / `0.005035` | Ổ bi con lăn `6.25 Hz` + ma sát đai vải trầm `62.5 Hz` |
| `pipe_flow_loop` | `assets/audio/sfx/pipe_flow_loop.ogg` | `Ambience` | `2` | `650` | `3.200s` | `-6.09` / `0.000153` | Dòng chất lỏng chảy qua ống đồng-đá, bọt khí dịu |
| `drill_hum_loop` | `assets/audio/sfx/drill_hum_loop.ogg` | `Ambience` | `3` | `950` | `3.000s` | `-5.96` / `0.008514` | Động cơ diesel-điện `40/60 Hz` + nhịp khoan `4 Hz` + nghiền đá |
| `crafter_kiln_loop` | `assets/audio/sfx/crafter_kiln_loop.ogg` | `Ambience` | `3` | `950` | `3.500s` | `-5.80` / `0.005035` | Lò gạch than hồng + nhịp bễ thổi `1.14 Hz` + tí tách than |
| `crafter_heavy_loop` | `assets/audio/sfx/crafter_heavy_loop.ogg` | `Ambience` | `3` | `1050` | `3.600s` | `-6.03` / `0.003326` | Máy dập thủy lực + búa hơi nước + xì van xả |
| `generator_steam_loop` | `assets/audio/sfx/generator_steam_loop.ogg` | `Ambience` | `2` | `1000` | `3.200s` | `-5.58` / `0.003723` | Nồi hơi đồng `100 Hz` + nhịp xì hơi `3.125 Hz` |
| `generator_turbine_loop` | `assets/audio/sfx/generator_turbine_loop.ogg` | `Ambience` | `2` | `1100` | `3.000s` | `-5.85` / `0.002655` | Roto tuabin cân bằng `130/260 Hz` + luồng khí ấm |
| `reactor_core_loop` | `assets/audio/sfx/reactor_core_loop.ogg` | `Ambience` | `2` | `1300` | `4.000s` | `-5.84` / `0.007599` | Cộng hưởng lõi nhiệt `45/90/135 Hz` + tuần hoàn làm mát |

### 3.3. Hiệu ứng Ngắn Oneshots (`43` `.wav` — `pcm_s16le` Mono `44.1 kHz`, Peak `<= -3.5 dBFS`)

- **Xây dựng (`4`):** `build_place` (đóng khung gỗ-sắt + chốt đồng), `build_complete` (chuông đồng xác nhận), `deconstruct_start` (mở chốt cờ-lê), `deconstruct_refund` (thu hồi thỏi kim loại).
- **Cảnh báo (`8`):** `alarm_brownout`, `alarm_no_power`, `alarm_no_water` (gõ ống gỗ rỗng), `alarm_no_fuel`, `alarm_output_full`, `alarm_overheat` (còi hơi nước khẩn), `alarm_acid_damage` (xèo axit + chuông đỏ), `reactor_meltdown_explosion`.
- **Vũ khí `W1–W9` (`9`):** `turret_w1_fire` (pháo lò xo sắt), `turret_w2_relay` (nạp đạn cơ khí), `turret_w3_fire` (liên thanh nòng đôi), `turret_w4_fire` (cao xạ nổ tầm cao), `turret_w5_fire` (phun lửa dầu áp suất), `turret_w6_fire` (lựu pháo trầm), `turret_w7_fire` (phóng hồ quang cuộn đồng — không laser), `turret_w8_fire` (ống phóng tên lửa bột đen), `turret_w9_fire` (đại bác công thành).
- **Chiến đấu & Sóng (`9`):** `enemy_hit`, `enemy_death_small`, `enemy_death_heavy`, `boss_spawn_roar` (tù và công nghiệp trầm), `boss_death_explosion`, `landmine_explode`, `shield_absorb` (cồng đồng hãm xung), `building_destroyed`, `wave_warning_horn` (còi hơi 2 nốt).
- **RTS, UI & Tiến trình (`13`):** `rts_select`, `rts_order_move`, `rts_order_attack`, `rts_order_hold`, `ui_click` (`-4.2 dBFS`), `ui_hover` (`-9.0 dBFS`), `ui_rotate_toggle`, `ui_xray_toggle`, `ui_error`, `tech_reveal_ping`, `tech_unlock_chime`, `victory_fanfare`, `defeat_stinger`.

---

## 4. Tái tạo & Kiểm chứng Tự động (`build_audio.py`)

```powershell
# Tổng hợp đủ 58 tracks Warm Earthy + xuất earthy_audio_manifest.json
python tools/audio_forge/build_audio.py --scope earthy_all

# Chỉ kiểm chứng kỹ thuật toàn bộ 58 tracks (Peak, Clipping, SR, Codec, Loop Delta)
python tools/audio_forge/build_audio.py --verify-only
```
