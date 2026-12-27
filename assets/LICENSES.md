# LICENSES.md — Sổ Cái Bản Quyền Tài Sản (Public Repo: `Play-with-me/Mind`)

> **Chính sách Bắt buộc:** Toàn bộ tài sản audio, hình ảnh và font trong repository công khai `Play-with-me/Mind` chỉ được phép sử dụng giấy phép **tự sáng tác (`Original/Self-Authored`)**, **`CC0-1.0` (Public Domain)**, hoặc **`SIL OFL 1.1`** (riêng font chữ).  
> **Cấm tuyệt đối:** Không tải, chỉnh sửa hoặc commit **Sonniss GDC**, gói âm thanh thương mại, hoặc sample/texture có bản quyền chưa rõ nguồn gốc.

---

## 1. Âm thanh Gate 0 — Electro-Mechanical Cyber Audio Forge (`Task CY-05`, v2.1)

Toàn bộ 8 tệp dưới đây được **tổng hợp nguyên bản 100% (Procedural / Multi-Layer DSP Synthesis)** bằng kịch bản tái lập được [`tools/audio_forge/build_audio.py`](../tools/audio_forge/build_audio.py) (`--scope gate0_cyber`, Python 3.12 stdlib, fixed RNG seeds) kết hợp xử lý/mastering & mã hóa bởi **`ffmpeg 9.1` (`libvorbis`, EQ, filter, `aecho`, `chorus`, `acompressor`, `alimiter`)**. Định hướng sáng tạo: **Electro-Mechanical Cyber** (kết hợp trọng lượng cơ khí thủy lực/titanium với synth analog ấm, glassy chimes và cộng hưởng FM kiểm soát). Không sử dụng bất kỳ sample bên ngoài nào.

| ID | Đường dẫn tệp | Định dạng | Thời lượng | Kích thước | Nguồn / Phương pháp | Công cụ | Giấy phép |
|---|---|---|---:|---:|---|---|---|
| `bgm_menu_theme` | `assets/audio/bgm/bgm_menu_theme.ogg` | OGG Vorbis, Stereo, 44.1 kHz, `116 kbps` | `60.000s` | `872,368 B` | Original/Self-Authored: orbital sci-fi D minor / Dorian, 88 BPM (22 bars), sub drone + crystalline detuned chord pads + glassy FM ping-pong echoes + equal-power fold (`loop_delta = 0.005737`) | Python 3.12 + `ffmpeg 9.1` (`libvorbis`) | `Original/Self-Authored` |
| `bgm_industrial_calm` | `assets/audio/bgm/bgm_industrial_calm.ogg` | OGG Vorbis, Stereo, 44.1 kHz, `131 kbps` | `60.000s` | `986,419 B` | Original/Self-Authored: Tactical Cyber factory groove, D Dorian, 96 BPM (24 bars), warm analog bassline + restrained percussive ticks + lush filtered synth bed + arpeggiated cyber pulse (`loop_delta = 0.001923`) | Python 3.12 + `ffmpeg 9.1` (`libvorbis`) | `Original/Self-Authored` |
| `ui_hover` | `assets/audio/sfx/ui_hover.wav` | PCM WAV `s16le`, Mono, 44.1 kHz | `0.035s` | `3,132 B` | Original/Self-Authored: micro-tick kính sapphire (air-brush lọc cao + harmonic ping `2480/3720 Hz` + thân capacitive nhẹ, peak `-8.50 dBFS`) | Python 3.12 + `ffmpeg 9.1` | `Original/Self-Authored` |
| `ui_click` | `assets/audio/sfx/ui_click.wav` | PCM WAV `s16le`, Mono, 44.1 kHz | `0.055s` | `4,896 B` | Original/Self-Authored: holographic tactile detent + muted titanium snap (transient + thân `540→260 Hz` + chime `1420→1980 Hz` + bounce `+15ms`) | Python 3.12 + `ffmpeg 9.1` | `Original/Self-Authored` |
| `build_place` | `assets/audio/sfx/build_place.wav` | PCM WAV `s16le`, Mono, 44.1 kHz | `0.260s` | `22,976 B` | Original/Self-Authored: khóa từ tính (sub thump `155→44 Hz` + khung thép + chốt titanium `+58ms` + ascending servo-charge sweep `220→880 Hz` + D6 lock chime) | Python 3.12 + `ffmpeg 9.1` | `Original/Self-Authored` |
| `drill_hum_loop` | `assets/audio/sfx/drill_hum_loop.wav` | PCM WAV `s16le`, Mono, 44.1 kHz | `3.000s` | `264,644 B` | Original/Self-Authored: lõi quay cơ-điện + rock-laser cavitation (`48/96/144/192.33/288/384/576 Hz` bội số nguyên + cavitation 3 dải circular-filtered, `loop_delta = 0.0`) | Python 3.12 + `ffmpeg 9.1` | `Original/Self-Authored` |
| `turret_w1_fire` | `assets/audio/sfx/turret_w1_fire.wav` | PCM WAV `s16le`, Mono, 44.1 kHz | `0.190s` | `16,802 B` | Original/Self-Authored: pháo xung cyber (magnetic rail snap + filtered plasma crack + chest thump `195→50 Hz` + titanium ring + bolt reset `+88ms`) | Python 3.12 + `ffmpeg 9.1` | `Original/Self-Authored` |
| `enemy_death_small` | `assets/audio/sfx/enemy_death_small.wav` | PCM WAV `s16le`, Mono, 44.1 kHz | `0.380s` | `33,560 B` | Original/Self-Authored: vỡ giáp obsidian + glitch static burst + deep controlled implosion tail (ceramic cracks + stepped-noise glitch + vacuum suck + sub boom `130→34 Hz`) | Python 3.12 + `ffmpeg 9.1` | `Original/Self-Authored` |

### Tái tạo & Kiểm chứng (`CY-05` Cyber / `HD-05` Legacy)
```powershell
python tools/audio_forge/build_audio.py --scope gate0_cyber
python tools/audio_forge/build_audio.py --scope gate0_cyber --verify-only
```
Chi tiết kết quả đo kỹ thuật (`codec`, `sample_rate_hz`, `duration_s`, `bit_rate_bps`, `peak_dbfs`, `rms_dbfs`, `clip_count`, `loop_boundary_delta`) được ghi tự động tại `tools/audio_forge/gate0_cyber_audio_manifest.json` (và giữ nguyên `tools/audio_forge/gate0_audio_manifest.json` cho bản `HD-05` trước đó).

---

## 2. Âm thanh Placeholder Cũ (`assets/audio/sfx/*.wav`, `assets/audio/bgm/*.wav`)
- Các tệp âm thanh v1.0 chưa được nâng cấp trong Gate 0 Cyber (bao gồm `assets/audio/bgm/bgm_menu_theme.wav` và `assets/audio/bgm/bgm_industrial_calm.wav` đang giữ tạm để tương thích ngược trước khi PM gộp `MANIFEST.json`) đều là âm thanh **tự tổng hợp nguyên bản (Original/Self-Authored procedural DSP)** thuộc bản quyền dự án MInd.

---

## 3. Font Chữ (`assets/fonts/`)
- **Be Vietnam Pro** (`Regular`, `SemiBold`, `Bold`) — `SIL Open Font License 1.1` (xem `assets/fonts/OFL_LICENSE.txt`).
- **JetBrains Mono** (`Medium`) — `SIL Open Font License 1.1` (xem `assets/fonts/OFL_LICENSE.txt`).

---

## 4. Texture PBR CC0-1.0 (`tools/blender_forge/_cache_pbr/` — Chỉ dùng lúc render, gitignored)

Các bộ texture PBR 1K JPG **CC0-1.0 (Public Domain)** dưới đây được tải tự động qua [`tools/blender_forge/fetch_ambientcg.py`](../tools/blender_forge/fetch_ambientcg.py) từ [ambientCG](https://ambientcg.com) và bake trực tiếp vào sprite/tile qua Blender 4.5.18 LTS Cycles (`BOX` projection + Height→Bump). Thư mục `_cache_pbr/` có `.gdignore` và không commit lên Git.

| Vai trò | Asset ID | Nguồn | URL | Giấy phép |
|---|---|---|---|---|
| `basalt_rock` | `Rock030` | ambientCG | https://ambientcg.com/view?id=Rock030 | `CC0-1.0` |
| `concrete_slate` | `Concrete034` | ambientCG | https://ambientcg.com/view?id=Concrete034 | `CC0-1.0` |
| `metal_plates` | `MetalPlates006` | ambientCG | https://ambientcg.com/view?id=MetalPlates006 | `CC0-1.0` |
| `desert_crust` | `Ground054` | ambientCG | https://ambientcg.com/view?id=Ground054 | `CC0-1.0` |
| `volcanic_rock` | `Lava004` | ambientCG | https://ambientcg.com/view?id=Lava004 | `CC0-1.0` |
| `glacial_ice` | `Ice003` | ambientCG | https://ambientcg.com/view?id=Ice003 | `CC0-1.0` |

### Tái tạo bộ Gate 0+ Sharp Studio Neo-Cyber (`SD-03`)
```powershell
python tools/blender_forge/fetch_ambientcg.py
& "C:\Users\kyuu4\AppData\Local\Programs\Blender\blender.exe" -b -P tools/blender_forge/render_cyber.py -- --scope gate0
python tools/blender_forge/postprocess.py
```
