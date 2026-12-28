#!/usr/bin/env python3
"""
tools/audio_forge/earthy_dsp.py — Warm Earthy Electro-Mechanical DSP Core (Task ED-09)

Pure Python 3.12 stdlib + ffmpeg/ffprobe utilities for 100% original procedural synthesis.
Aesthetic: Warm wood, stone, weathered iron, burnished brass, steam/pneumatic hiss,
mechanical relays & clockwork — zero harsh sci-fi sawtooths or laser chirps.
"""

from __future__ import annotations

import array
import hashlib
import json
import math
import random
import subprocess
import tempfile
import wave
from pathlib import Path
from typing import Dict, List, Optional, Tuple

SR = 44100
TWO_PI = 2.0 * math.pi
ROOT = Path(__file__).resolve().parents[2]
FFMPEG = Path(r"C:\Users\kyuu4\AppData\Local\Microsoft\WinGet\Links\ffmpeg.exe")
FFPROBE = Path(r"C:\Users\kyuu4\AppData\Local\Microsoft\WinGet\Links\ffprobe.exe")


def resolve_tool(path: Path, fallback: str) -> str:
    return str(path) if path.exists() else fallback


def clamp(x: float, lo: float = -1.0, hi: float = 1.0) -> float:
    return lo if x < lo else (hi if x > hi else x)


def tanh_clip(x: float, drive: float = 1.0) -> float:
    if drive == 0.0:
        return x
    return math.tanh(x * drive) / math.tanh(drive)


def midi_to_hz(note: float) -> float:
    return 440.0 * (2.0 ** ((note - 69.0) / 12.0))


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def write_wav_f32_to_i16(path: Path, samples: array.array, channels: int, sr: int = SR) -> None:
    """Write interleaved float buffer [-1, 1] to 16-bit signed PCM WAV."""
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = array.array("h")
    append = pcm.append
    for s in samples:
        v = int(round(clamp(s, -0.99996, 0.99996) * 32767.0))
        append(v)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(channels)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())


def read_wav_i16(path: Path) -> Tuple[array.array, int, int]:
    """Read 16-bit PCM WAV into float array [-1, 1], channels, sr."""
    with wave.open(str(path), "rb") as wf:
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        sr = wf.getframerate()
        nf = wf.getnframes()
        if sw != 2:
            raise ValueError(f"Expected 16-bit WAV, got {sw * 8}-bit for {path}")
        raw = wf.readframes(nf)
    pcm = array.array("h")
    pcm.frombytes(raw)
    inv = 1.0 / 32768.0
    out = array.array("d", (s * inv for s in pcm))
    return out, ch, sr


def peak_and_rms(samples: array.array) -> Tuple[float, float, int]:
    """Return (peak_dbfs, rms_dbfs, clip_count)."""
    if not samples:
        return -120.0, -120.0, 0
    max_abs = 0.0
    sum_sq = 0.0
    clips = 0
    clip_thresh = 32766.5 / 32768.0
    for s in samples:
        a = abs(s)
        if a > max_abs:
            max_abs = a
        if a >= clip_thresh:
            clips += 1
        sum_sq += s * s
    rms = math.sqrt(sum_sq / len(samples))
    peak_db = 20.0 * math.log10(max(max_abs, 1e-12))
    rms_db = 20.0 * math.log10(max(rms, 1e-12))
    return peak_db, rms_db, clips


def normalize_peak(samples: array.array, target_dbfs: float) -> array.array:
    max_abs = max((abs(s) for s in samples), default=0.0)
    if max_abs < 1e-9:
        return samples
    target_lin = 10.0 ** (target_dbfs / 20.0)
    gain = target_lin / max_abs
    return array.array("d", (s * gain for s in samples))


def remove_dc(samples: array.array, channels: int = 1) -> array.array:
    if not samples:
        return samples
    out = array.array("d", samples)
    for c in range(channels):
        sl = out[c::channels]
        mean = sum(sl) / len(sl)
        for i in range(c, len(out), channels):
            out[i] -= mean
    return out


def apply_fade(samples: array.array, fade_in_s: float, fade_out_s: float, channels: int = 1, sr: int = SR) -> None:
    n_frames = len(samples) // channels
    fi = min(n_frames, int(round(fade_in_s * sr)))
    fo = min(n_frames, int(round(fade_out_s * sr)))
    if fi > 0:
        for i in range(fi):
            g = 0.5 - 0.5 * math.cos(math.pi * i / fi)
            base = i * channels
            for c in range(channels):
                samples[base + c] *= g
    if fo > 0:
        start = n_frames - fo
        for i in range(fo):
            g = 0.5 + 0.5 * math.cos(math.pi * i / fo)
            base = (start + i) * channels
            for c in range(channels):
                samples[base + c] *= g


def make_circular_pink_noise(length: int, rng: random.Random) -> array.array:
    """Create seamless circular pink noise (2-pass warm-up for exact wrap)."""
    white = [rng.uniform(-1.0, 1.0) for _ in range(length)]
    b0 = b1 = b2 = b3 = b4 = b5 = b6 = 0.0
    out = array.array("d", [0.0] * length)
    for pass_idx in range(2):
        for i in range(length):
            w = white[i]
            b0 = 0.99886 * b0 + w * 0.0555179
            b1 = 0.99332 * b1 + w * 0.0750759
            b2 = 0.96900 * b2 + w * 0.1538520
            b3 = 0.86650 * b3 + w * 0.3104856
            b4 = 0.55000 * b4 + w * 0.5329522
            b5 = -0.7616 * b5 - w * 0.0168980
            val = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362) * 0.11
            b6 = w * 0.115926
            if pass_idx == 1:
                out[i] = val
    return out


def make_biquad_bandpass(samples: array.array, freq_hz: float, q: float, sr: int = SR, circular: bool = False) -> array.array:
    w0 = TWO_PI * clamp(freq_hz, 20.0, sr * 0.45) / sr
    alpha = math.sin(w0) / (2.0 * max(q, 0.2))
    b0 = alpha
    b1 = 0.0
    b2 = -alpha
    a0 = 1.0 + alpha
    a1 = -2.0 * math.cos(w0)
    a2 = 1.0 - alpha
    b0 /= a0
    b1 /= a0
    b2 /= a0
    a1 /= a0
    a2 /= a0

    n = len(samples)
    out = array.array("d", [0.0] * n)
    x1 = x2 = y1 = y2 = 0.0
    passes = 2 if circular else 1
    for p in range(passes):
        for i in range(n):
            x0 = samples[i]
            y0 = b0 * x0 + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
            x2, x1 = x1, x0
            y2, y1 = y1, y0
            if p == passes - 1:
                out[i] = y0
    return out


def make_biquad_lowpass(samples: array.array, freq_hz: float, q: float = 0.707, sr: int = SR, circular: bool = False) -> array.array:
    w0 = TWO_PI * clamp(freq_hz, 20.0, sr * 0.45) / sr
    cos_w0 = math.cos(w0)
    alpha = math.sin(w0) / (2.0 * max(q, 0.2))
    b0 = (1.0 - cos_w0) * 0.5
    b1 = 1.0 - cos_w0
    b2 = b0
    a0 = 1.0 + alpha
    a1 = -2.0 * cos_w0
    a2 = 1.0 - alpha
    b0 /= a0
    b1 /= a0
    b2 /= a0
    a1 /= a0
    a2 /= a0

    n = len(samples)
    out = array.array("d", [0.0] * n)
    x1 = x2 = y1 = y2 = 0.0
    passes = 2 if circular else 1
    for p in range(passes):
        for i in range(n):
            x0 = samples[i]
            y0 = b0 * x0 + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
            x2, x1 = x1, x0
            y2, y1 = y1, y0
            if p == passes - 1:
                out[i] = y0
    return out


def one_pole_lp(samples: array.array, cutoff_hz: float, sr: int = SR, circular: bool = False) -> array.array:
    rc = 1.0 / (TWO_PI * max(cutoff_hz, 1.0))
    dt = 1.0 / sr
    alpha = dt / (rc + dt)
    n = len(samples)
    out = array.array("d", [0.0] * n)
    y = 0.0
    passes = 2 if circular else 1
    for p in range(passes):
        for i in range(n):
            y += alpha * (samples[i] - y)
            if p == passes - 1:
                out[i] = y
    return out


def one_pole_hp(samples: array.array, cutoff_hz: float, sr: int = SR) -> array.array:
    rc = 1.0 / (TWO_PI * max(cutoff_hz, 1.0))
    dt = 1.0 / sr
    alpha = rc / (rc + dt)
    n = len(samples)
    out = array.array("d", [0.0] * n)
    y = 0.0
    prev_x = 0.0
    for i in range(n):
        x = samples[i]
        y = alpha * (y + x - prev_x)
        prev_x = x
        out[i] = y
    return out


def make_warm_brass_table(tbl_n: int = 4096) -> List[float]:
    """Warm mellow horn/brass wavetable (rich low harmonics, rolled-off upper partials, zero harsh buzz)."""
    weights = [1.0, 0.72, 0.46, 0.28, 0.16, 0.09, 0.04, 0.015]
    raw = [
        sum(w * math.sin(TWO_PI * (h + 1) * i / tbl_n) for h, w in enumerate(weights))
        for i in range(tbl_n)
    ]
    pk = max(abs(v) for v in raw) or 1.0
    return [v / pk for v in raw]


def make_warm_reed_table(tbl_n: int = 4096) -> List[float]:
    """Warm woody reed / damped organ wavetable."""
    weights = [1.0, 0.35, 0.55, 0.18, 0.24, 0.08, 0.06]
    raw = [
        sum(w * math.sin(TWO_PI * (h + 1) * i / tbl_n) for h, w in enumerate(weights))
        for i in range(tbl_n)
    ]
    pk = max(abs(v) for v in raw) or 1.0
    return [v / pk for v in raw]


def make_tri_table(tbl_n: int = 4096) -> List[float]:
    return [(2.0 / math.pi) * math.asin(math.sin(TWO_PI * i / tbl_n)) for i in range(tbl_n)]


def run_ffmpeg(args: List[str]) -> None:
    ff = resolve_tool(FFMPEG, "ffmpeg")
    cmd = [ff, "-y", "-hide_banner", "-loglevel", "error", *args]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"ffmpeg failed: {' '.join(cmd)}\n{res.stderr}")


def ffprobe_info(path: Path) -> Dict[str, object]:
    fp = resolve_tool(FFPROBE, "ffprobe")
    cmd = [
        fp, "-v", "error", "-print_format", "json",
        "-show_format", "-show_streams", str(path),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"ffprobe failed on {path}: {res.stderr}")
    return json.loads(res.stdout)


def ffmpeg_master_wav(
    raw_wav: Path,
    out_wav: Path,
    af_chain: str,
    target_peak_dbfs: float,
    fade_in_s: float = 0.0005,
    fade_out_s: float = 0.010,
) -> None:
    """Process mono WAV through ffmpeg filtergraph, DC-remove, fade, & peak-normalize."""
    with tempfile.TemporaryDirectory() as td:
        tmp_mid = Path(td) / "mid.wav"
        run_ffmpeg([
            "-i", str(raw_wav),
            "-af", af_chain,
            "-ar", str(SR),
            "-ac", "1",
            "-c:a", "pcm_s16le",
            str(tmp_mid),
        ])
        samples, ch, sr = read_wav_i16(tmp_mid)
        samples = remove_dc(samples, ch)
        apply_fade(samples, fade_in_s, fade_out_s, ch, sr)
        samples = normalize_peak(samples, target_peak_dbfs)
        write_wav_f32_to_i16(out_wav, samples, ch, sr)


def fold_seamless_loop(samples: array.array, loop_frames: int, crossfade_frames: int, channels: int) -> array.array:
    out = array.array("d", samples[: loop_frames * channels])
    avail = min(crossfade_frames, (len(samples) // channels) - loop_frames)
    for i in range(avail):
        t = i / max(avail, 1)
        g_head = math.sin(0.5 * math.pi * t)
        g_tail = math.cos(0.5 * math.pi * t)
        head_base = i * channels
        tail_base = (loop_frames + i) * channels
        for c in range(channels):
            out[head_base + c] = out[head_base + c] * g_head + samples[tail_base + c] * g_tail
    return out


def encode_seamless_vorbis_loop(
    raw_samples: array.array,
    loop_frames: int,
    channels: int,
    crossfade_s: float,
    af_master: str,
    out_ogg: Path,
    max_peak_dbfs: float,
    max_loop_delta: float,
    initial_target_db: float,
    seam_blend_s: float = 0.015,
    vorbis_q: Optional[str] = "4",
    target_bitrate: Optional[str] = None,
    pre_slice_offset_frames: int = 0,
) -> None:
    """Master PCM via ffmpeg, fold seamless loop, polish seam, encode OGG Vorbis,
    and verify decoded peak, clipping, and loop_boundary_delta."""
    with tempfile.TemporaryDirectory() as td:
        raw_wav = Path(td) / "raw.wav"
        fx_wav = Path(td) / "fx.wav"
        loop_wav = Path(td) / "loop.wav"
        write_wav_f32_to_i16(raw_wav, raw_samples, channels=channels, sr=SR)

        run_ffmpeg([
            "-i", str(raw_wav),
            "-af", af_master,
            "-ar", str(SR),
            "-ac", str(channels),
            "-c:a", "pcm_s16le",
            str(fx_wav),
        ])

        fx_samples, ch, _ = read_wav_i16(fx_wav)
        if pre_slice_offset_frames > 0:
            fx_samples = fx_samples[pre_slice_offset_frames * ch :]
        cross_frames = int(round(crossfade_s * SR))
        loop_samples = fold_seamless_loop(fx_samples, loop_frames, cross_frames, ch)
        loop_samples = remove_dc(loop_samples, ch)

        def _polish_seam(buf: array.array, seam_frames: int, power: float = 1.0) -> None:
            for i in range(seam_frames):
                t = (i / max(seam_frames, 1)) ** power
                for c in range(ch):
                    a = buf[i * ch + c]
                    b = buf[(loop_frames - 1 - i) * ch + c]
                    avg = 0.5 * (a + b)
                    buf[i * ch + c] = a * t + avg * (1.0 - t)
                    buf[(loop_frames - 1 - i) * ch + c] = b * t + avg * (1.0 - t)

        seam_n = int(round(seam_blend_s * SR))
        _polish_seam(loop_samples, seam_n, 1.0)

        target_db = initial_target_db
        codec_args = ["-b:a", target_bitrate] if target_bitrate else ["-q:a", str(vorbis_q or "4")]
        for attempt in range(6):
            norm_samples = normalize_peak(loop_samples, target_db)
            write_wav_f32_to_i16(loop_wav, norm_samples, channels=ch, sr=SR)
            out_ogg.parent.mkdir(parents=True, exist_ok=True)
            run_ffmpeg([
                "-i", str(loop_wav),
                "-ar", str(SR),
                "-ac", str(ch),
                "-c:a", "libvorbis",
                *codec_args,
                str(out_ogg),
            ])
            dec_wav = Path(td) / "dec_check.wav"
            run_ffmpeg(["-i", str(out_ogg), "-c:a", "pcm_s16le", str(dec_wav)])
            dec_s, d_ch, _ = read_wav_i16(dec_wav)
            pk_db, _, clips = peak_and_rms(dec_s)
            n_frames = len(dec_s) // d_ch
            l_delta = max(abs(dec_s[(n_frames - 1) * d_ch + c] - dec_s[c]) for c in range(d_ch))
            if pk_db <= max_peak_dbfs and clips == 0 and l_delta <= max_loop_delta:
                break
            if pk_db > max_peak_dbfs or clips > 0:
                overshoot = max(0.0, pk_db - (max_peak_dbfs - 0.6))
                target_db -= max(0.5, overshoot)
            if l_delta > max_loop_delta:
                _polish_seam(loop_samples, int(round((seam_blend_s + 0.008 * (attempt + 1)) * SR)), 1.35)


def analyze_earthy_asset(
    rel_path: str,
    expect_ext: str,
    expect_ch: int,
    is_loop: bool,
    max_peak_dbfs: float,
    max_loop_delta: float,
    min_dur_s: float = 0.0,
    max_dur_s: float = 999.0,
) -> Dict[str, object]:
    full = ROOT / rel_path
    if not full.exists():
        raise FileNotFoundError(f"Missing generated file: {full}")
    info = ffprobe_info(full)
    stream = info["streams"][0]
    fmt = info["format"]
    codec = str(stream.get("codec_name", ""))
    sr = int(stream.get("sample_rate", 0))
    ch = int(stream.get("channels", 0))
    dur = float(fmt.get("duration", stream.get("duration", 0.0)))
    size_bytes = full.stat().st_size
    bitrate = int(fmt.get("bit_rate", 0)) if fmt.get("bit_rate") else 0

    with tempfile.TemporaryDirectory() as td:
        if expect_ext == "ogg":
            dec = Path(td) / "dec.wav"
            run_ffmpeg(["-i", str(full), "-c:a", "pcm_s16le", str(dec)])
            samples, d_ch, _ = read_wav_i16(dec)
        else:
            samples, d_ch, _ = read_wav_i16(full)

    peak_db, rms_db, clips = peak_and_rms(samples)
    loop_delta_max = None
    if is_loop:
        n_frames = len(samples) // d_ch
        deltas = [abs(samples[(n_frames - 1) * d_ch + c] - samples[c]) for c in range(d_ch)]
        loop_delta_max = round(max(deltas), 6)

    issues: List[str] = []
    ok = True
    if sr != SR:
        ok = False; issues.append(f"sr={sr}!={SR}")
    if ch != expect_ch:
        ok = False; issues.append(f"ch={ch}!={expect_ch}")
    if expect_ext == "ogg" and codec != "vorbis":
        ok = False; issues.append(f"codec={codec}!=vorbis")
    if expect_ext == "wav" and codec != "pcm_s16le":
        ok = False; issues.append(f"codec={codec}!=pcm_s16le")
    if peak_db > max_peak_dbfs:
        ok = False; issues.append(f"peak={peak_db:.2f}dBFS>{max_peak_dbfs}")
    if clips > 0:
        ok = False; issues.append(f"clips={clips}")
    if dur < min_dur_s or dur > max_dur_s:
        ok = False; issues.append(f"dur={dur:.3f}s not in [{min_dur_s}, {max_dur_s}]")
    if is_loop and loop_delta_max is not None and loop_delta_max > max_loop_delta:
        ok = False; issues.append(f"loop_delta={loop_delta_max}>{max_loop_delta}")

    return {
        "path": rel_path.replace("\\", "/"),
        "exists": True,
        "size_bytes": size_bytes,
        "sha256": sha256_file(full),
        "codec": codec,
        "sample_rate_hz": sr,
        "channels": ch,
        "duration_s": round(dur, 4),
        "bit_rate_bps": bitrate,
        "peak_dbfs": round(peak_db, 2),
        "rms_dbfs": round(rms_db, 2),
        "clip_count": clips,
        "loop_boundary_delta": loop_delta_max,
        "verified": ok,
        "issues": issues,
    }
