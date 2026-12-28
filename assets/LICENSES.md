# LICENSES.md — Sổ Cái Bản Quyền Tài Sản (Public Repo: `Play-with-me/Mind`)

> **Chính sách Bắt buộc:** Toàn bộ tài sản audio, hình ảnh và font trong repository công khai `Play-with-me/Mind` chỉ được phép sử dụng giấy phép **tự sáng tác (`Original/Self-Authored`)**, **`CC0-1.0` (Public Domain)**, hoặc **`SIL OFL 1.1`** (riêng font chữ).  
> **Cấm tuyệt đối:** Không tải, chỉnh sửa hoặc commit **Sonniss GDC**, gói âm thanh thương mại, hoặc sample/texture có bản quyền chưa rõ nguồn gốc.

---

## 1. Toàn Bộ `58` Âm Thanh `Warm Earthy Electro-Mechanical` (`Task ED-09`, v3.0)

Toàn bộ **`58` tệp âm thanh chính thức** (`5` BGM `.ogg` stereo + `10` SFX loop máy `.ogg` mono + `43` SFX oneshot `.wav` mono) được **tổng hợp nguyên bản 100% (Procedural / Multi-Layer DSP Synthesis)** bằng bộ kịch bản tái lập xác định (fixed RNG seeds) [`tools/audio_forge/build_audio.py`](../tools/audio_forge/build_audio.py) + [`tools/audio_forge/earthy_dsp.py`](../tools/audio_forge/earthy_dsp.py) + [`tools/audio_forge/earthy_bgm.py`](../tools/audio_forge/earthy_bgm.py) + [`tools/audio_forge/earthy_sfx.py`](../tools/audio_forge/earthy_sfx.py) (Python 3.12 stdlib) kết hợp xử lý/mastering & mã hóa **`ffmpeg 9.1` (`libvorbis`, EQ, biquad, `aecho`, `chorus`, `acompressor`, `alimiter`)**.

- **Định hướng âm sắc:** *Warm Earthy Electro-Mechanical* (gỗ marimba/kalimba, đá & sỏi, trống da, đồng thau/kèn horn ấm, lò than, xì hơi nước/khí nén, rơ-le & bánh răng cơ khí — không dùng sample ngoài, không laser sawtooth gắt).
- **Giấy phép:** **`Original/Self-Authored`** cho toàn bộ 58/58 tracks.
- **Sổ cái kỹ thuật chi tiết (`SHA256`, `size_bytes`, `duration_s`, `peak_dbfs`, `loop_boundary_delta`, `clip_count = 0`):** [`tools/audio_forge/earthy_audio_manifest.json`](../tools/audio_forge/earthy_audio_manifest.json).

| Nhóm | Số lượng | Định dạng | Thông số đã kiểm định | Dung lượng nhóm | Giấy phép |
|---|---:|---|---|---:|---|
| **BGM (`assets/audio/bgm/*.ogg`)** | `5` | OGG Vorbis, Stereo, 44.1 kHz (`103–124 kbps`) | `60.0–63.5s`, peak `-3.95..-3.84 dBFS`, `loop_delta <= 0.009064`, `0` clips | `~4.29 MB` | `Original/Self-Authored` |
| **SFX Loop Máy & Drone (`assets/audio/sfx/*_loop.ogg`)** | `10` | OGG Vorbis, Mono, 44.1 kHz | `3.00–4.00s`, peak `-6.09..-5.56 dBFS`, `loop_delta <= 0.008514`, `0` clips | `~0.24 MB` | `Original/Self-Authored` |
| **SFX Oneshots (`assets/audio/sfx/*.wav`)** | `43` | PCM WAV `s16le`, Mono, 44.1 kHz | `0.035–1.860s`, peak `-9.00..-3.60 dBFS`, `0` clips | `~1.33 MB` | `Original/Self-Authored` |
| **Tổng cộng (`58` tracks v3.0)** | **`58`** | Hybrid OGG/WAV | `58/58 PASS` (`build_audio.py --verify-only`) | **`5.858 MB`** | `Original/Self-Authored` |

### Tái tạo & Kiểm chứng (`ED-09`)
```powershell
python tools/audio_forge/build_audio.py --scope earthy_all
python tools/audio_forge/build_audio.py --verify-only
```

---

## 2. Dọn Sạch Tệp `.wav` Legacy (Hoàn Tất Bẫy `R4` Sau `ED-08`)
- Sau khi `ED-08` hợp nhất `MANIFEST.json v2.0` trỏ toàn bộ `5` BGM và `10` SFX loop sang `.ogg`, **`15` tệp `.wav` trùng lặp cũ** (`5` `assets/audio/bgm/*.wav` + `10` `assets/audio/sfx/*_loop.wav` cùng `.import`) đã được dọn sạch hoàn toàn. Toàn bộ `58/58` tệp âm thanh chính thức còn lại trên đĩa (`5` BGM `.ogg` + `10` loop `.ogg` + `43` oneshot `.wav`) đều là `Original/Self-Authored`.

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
