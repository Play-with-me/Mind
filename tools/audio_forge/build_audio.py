#!/usr/bin/env python3
"""
tools/audio_forge/build_audio.py — Gate 0 Industrial Audio Forge (Task HD-05)

Reproducible $0 procedural/DSP multi-layer industrial foley & ambient synthesizer
using Python 3.12 stdlib + ffmpeg/ffprobe mastering.
License: 100% Original / Self-Authored (no external copyrighted samples).

Generates Gate 0 slice (6 assets):
  1. assets/audio/bgm/bgm_industrial_calm.ogg   (60.0s seamless stereo OGG Vorbis 44.1kHz ~128kbps)
  2. assets/audio/sfx/ui_click.wav              (~62ms mono 16-bit PCM WAV 44.1kHz)
  3. assets/audio/sfx/build_place.wav           (~240ms mono 16-bit PCM WAV 44.1kHz)
  4. assets/audio/sfx/drill_hum_loop.wav        (3.000s seamless mono 16-bit PCM WAV 44.1kHz)
  5. assets/audio/sfx/turret_w1_fire.wav        (~195ms mono 16-bit PCM WAV 44.1kHz)
  6. assets/audio/sfx/enemy_death_small.wav     (~360ms mono 16-bit PCM WAV 44.1kHz)

Leaves assets/audio/bgm/bgm_industrial_calm.wav and assets/MANIFEST.json untouched.
Outputs tools/audio_forge/gate0_audio_manifest.json for PM integration.
"""

from __future__ import annotations

import array
import json
import math
import os
import random
import struct
import subprocess
import sys
import tempfile
import wave
from pathlib import Path
from typing import Dict, List, Tuple

SR = 44100
TWO_PI = 2.0 * math.pi
ROOT = Path(__file__).resolve().parents[2]
FFMPEG = Path(r"C:\Users\kyuu4\AppData\Local\Microsoft\WinGet\Links\ffmpeg.exe")
FFPROBE = Path(r"C:\Users\kyuu4\AppData\Local\Microsoft\WinGet\Links\ffprobe.exe")
MANIFEST_OUT = ROOT / "tools" / "audio_forge" / "gate0_audio_manifest.json"
CYBER_MANIFEST_OUT = ROOT / "tools" / "audio_forge" / "gate0_cyber_audio_manifest.json"
EARTHY_MANIFEST_OUT = ROOT / "tools" / "audio_forge" / "earthy_audio_manifest.json"
MAX_PEAK_DBFS = -3.0


def resolve_tool(path: Path, fallback: str) -> str:
    return str(path) if path.exists() else fallback


# ---------------------------------------------------------------------------
# Low-level DSP helpers (pure Python, fast array math)
# ---------------------------------------------------------------------------

def clamp(x: float, lo: float = -1.0, hi: float = 1.0) -> float:
    return lo if x < lo else (hi if x > hi else x)


def tanh_clip(x: float, drive: float = 1.0) -> float:
    return math.tanh(x * drive) / math.tanh(drive) if drive != 0.0 else x


def midi_to_hz(note: float) -> float:
    return 440.0 * (2.0 ** ((note - 69.0) / 12.0))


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
    """Create seamless circular pink-ish noise (low-frequency weighted, wrapped cleanly)."""
    white = [rng.uniform(-1.0, 1.0) for _ in range(length)]
    # 2-pass Paul Kellet style warm-up for seamlessness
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
    """Direct Form I biquad bandpass filter (optional wraparound warmup for seamless loops)."""
    w0 = TWO_PI * freq_hz / sr
    alpha = math.sin(w0) / (2.0 * q)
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


def run_ffmpeg(args: List[str]) -> None:
    ff = resolve_tool(FFMPEG, "ffmpeg")
    cmd = [ff, "-y", "-hide_banner", "-loglevel", "error", *args]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"ffmpeg failed: {' '.join(cmd)}\n{res.stderr}")


def ffmpeg_master_wav(raw_wav: Path, out_wav: Path, af_chain: str, target_peak_dbfs: float, fade_out_s: float = 0.008) -> None:
    """Process WAV through ffmpeg filtergraph, then DC-remove & peak-normalize in Python."""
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
        if fade_out_s > 0.0:
            apply_fade(samples, 0.0005, fade_out_s, ch, sr)
        samples = normalize_peak(samples, target_peak_dbfs)
        write_wav_f32_to_i16(out_wav, samples, ch, sr)


def fold_seamless_loop(samples: array.array, loop_frames: int, crossfade_frames: int, channels: int) -> array.array:
    """Fold tail [loop_frames : loop_frames + crossfade_frames] into start [0 : crossfade_frames]
    using equal-power sin/cos crossfade for zero-click seamless looping."""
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


# ---------------------------------------------------------------------------
# 1. BGM: bgm_industrial_calm.ogg (60.000s seamless stereo, 96 BPM, D Dorian)
# ---------------------------------------------------------------------------

def build_bgm_industrial_calm(out_ogg: Path) -> None:
    """
    Original Factorio-inspired ambient industrial track:
      - Key: D Dorian / D minor
      - Tempo: 96 BPM (1 bar = 2.5s, 24 bars = 60.000s EXACT)
      - Layers:
          1. Warm detuned stereo sub-drone & analog fifth
          2. Evolving minor-9th / suspended warm pad chords with breathing lowpass
          3. Distant factory vent air & resonant steel tube overtones
          4. Subtle muted hydraulic pulse + soft brushed piston tick (96 BPM groove)
          5. Sparse melancholic FM glass-steel arpeggio motif (bars 5..20)
          6. Deep forge swells every 8 bars
      - Mastered via ffmpeg (EQ, stereo reverb aecho, chorus, gentle compression, limiter)
      - Equal-power folded tail for seamless 60.000s loop, encoded to OGG Vorbis stereo 44.1kHz ~128kbps
      - Auto-adjusts gain if Vorbis decode peak ever exceeds -3.0 dBFS!
    """
    print("  [1/6] Synthesizing bgm_industrial_calm.ogg (60.0s, 96 BPM, D Dorian)...")
    rng = random.Random(202601)
    bar_s = 2.5
    beat_s = 0.625
    loop_bars = 24
    tail_bars = 4
    total_bars = loop_bars + tail_bars
    loop_frames = int(round(loop_bars * bar_s * SR))  # 2,646,000 exact
    total_frames = int(round(total_bars * bar_s * SR))  # 3,087,000

    # Pre-build 4096-point sine & soft-saw lookup tables for fast Python synthesis
    tbl_n = 4096
    sin_tbl = [math.sin(TWO_PI * i / tbl_n) for i in range(tbl_n)]
    # Band-limited warm saw (harmonics 1..7)
    saw_tbl = [
        sum(((-1.0) ** (h + 1)) * (1.0 / h) * math.sin(TWO_PI * h * i / tbl_n) for h in range(1, 8)) * 0.56
        for i in range(tbl_n)
    ]

    # Chord progression (6 x 4-bar phrases, wraps smoothly Dm9 <- Am7/Cadd9)
    # (bass_midi, [pad_midis])
    progression = [
        (38, [50, 53, 57, 60, 64]),  # Bars 1-4:  Dm9
        (34, [46, 50, 53, 57, 64]),  # Bars 5-8:  Bbmaj7#11
        (31, [43, 46, 50, 53, 57]),  # Bars 9-12: Gm9
        (33, [45, 48, 52, 55, 62]),  # Bars 13-16: Am7/11
        (38, [50, 57, 60, 62, 64]),  # Bars 17-20: Dm7(add9)
        (36, [48, 52, 55, 57, 62]),  # Bars 21-24: C6/9 -> Am resolve
    ]
    # Note: bars 25-28 mirror bars 1-4 so reverb tail folds naturally into loop start!

    # Sparse melancholic arpeggio motif (bar_idx_mod_24, beat_offset, midi_note, vel, pan)
    arp_events: List[Tuple[float, int, float, float]] = []
    motif_patterns = {
        # (beat, midi, vel, pan)
        4: [(0.0, 69, 0.24, -0.35), (1.5, 64, 0.19, 0.30), (2.5, 62, 0.20, -0.15)],
        5: [(0.5, 65, 0.18, 0.40), (2.0, 64, 0.21, -0.25)],
        6: [(0.0, 69, 0.22, -0.20), (1.0, 72, 0.16, 0.35), (3.0, 64, 0.18, 0.10)],
        8: [(0.0, 67, 0.22, 0.25), (1.5, 62, 0.19, -0.35), (2.5, 65, 0.17, 0.30)],
        9: [(0.5, 69, 0.18, -0.30), (2.5, 62, 0.20, 0.20)],
        10: [(0.0, 67, 0.20, 0.30), (2.0, 60, 0.17, -0.25)],
        12: [(0.0, 64, 0.23, -0.35), (1.0, 69, 0.20, 0.35), (2.5, 67, 0.18, -0.10)],
        13: [(0.5, 62, 0.19, 0.25), (2.0, 64, 0.21, -0.30)],
        14: [(1.0, 71, 0.16, 0.40), (2.5, 69, 0.18, -0.25)],
        16: [(0.0, 74, 0.20, -0.25), (1.5, 69, 0.21, 0.30), (3.0, 65, 0.18, 0.10)],
        17: [(0.5, 64, 0.20, 0.35), (2.0, 62, 0.22, -0.30)],
        18: [(0.0, 69, 0.22, -0.20), (1.5, 67, 0.19, 0.30), (2.5, 64, 0.20, -0.15)],
        19: [(1.0, 62, 0.18, 0.25), (2.5, 57, 0.19, -0.20)],
        20: [(0.5, 64, 0.16, -0.30), (2.5, 67, 0.15, 0.30)],
        21: [(1.0, 65, 0.15, 0.25), (3.0, 64, 0.14, -0.20)],
    }
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        if b_mod in motif_patterns:
            for beat_off, midi, vel, pan in motif_patterns[b_mod]:
                t_sec = bar_i * bar_s + beat_off * beat_s
                arp_events.append((t_sec, midi, vel, pan))

    # Downsample control-rate rendering for pads? No, compute full 44.1kHz fast with local bindings.
    # For speed in pure Python, compute sub+pad+air at 22.05kHz? Better: render at 44.1kHz using
    # vectorized-style chunk loop for pad envelopes! Actually 3.08M frames in Python takes ~18-25s if tight.
    # Let's optimize pad/drone rendering by running control-rate (block of 64 samples) pitch/env interpolation
    # and integer-phase table lookup for the heavy oscillator bank -> ~4-6s total!
    left = array.array("d", [0.0] * total_frames)
    right = array.array("d", [0.0] * total_frames)

    # Precompute circular air noise (half-length repeated or full loop_frames)
    air_n = loop_frames
    air_base = make_circular_pink_noise(air_n, rng)
    # Two resonant industrial steel air modes tuned to D2(73.4Hz)/D3(146.8Hz)/A3(220Hz)/E4(329.6Hz)
    air_low = make_biquad_bandpass(air_base, 146.83, 4.5, SR, circular=True)
    air_mid = make_biquad_bandpass(air_base, 220.0, 5.5, SR, circular=True)
    air_hi = make_biquad_bandpass(air_base, 440.0, 6.0, SR, circular=True)

    # Synthesize continuous beds (drone + evolving pads + factory air) in 256-sample control blocks
    blk = 256
    inv_sr = 1.0 / SR
    tbl_scale = tbl_n / TWO_PI
    mask = tbl_n - 1

    # Oscillator phase accumulators (in table units 0..tbl_n)
    sub_ph = 0.0
    sub5_ph = 0.0
    # 5 pad voices x 2 detuned stereo oscillators each
    pad_ph_l = [0.0] * 5
    pad_ph_r = [0.0] * 5
    pad_lp_l = 0.0
    pad_lp_r = 0.0
    # Smoothly interpolated frequencies
    cur_bass_hz = midi_to_hz(progression[0][0])
    cur_pad_hz = [midi_to_hz(m) for m in progression[0][1]]

    # Gentle drone note D2 (73.42 Hz)
    drone_hz = midi_to_hz(38)
    drone_ph1 = 0.0
    drone_ph2 = 0.0

    phrase_s = 4.0 * bar_s  # 10.0s per chord
    loop_s = loop_bars * bar_s  # 60.0s

    for start in range(0, total_frames, blk):
        end = min(total_frames, start + blk)
        t_mid = (start + 0.5 * (end - start)) * inv_sr
        t_mod = t_mid % loop_s
        phrase_idx = int(t_mod / phrase_s) % len(progression)
        bass_midi, pad_midis = progression[phrase_idx]

        # Smooth glissando between chords (sounds like warm analog tape/pad!)
        tgt_bass_hz = midi_to_hz(bass_midi)
        cur_bass_hz += (tgt_bass_hz - cur_bass_hz) * 0.045
        for vi in range(5):
            tgt = midi_to_hz(pad_midis[vi])
            cur_pad_hz[vi] += (tgt - cur_pad_hz[vi]) * 0.032

        # Breathing filter cutoff (slow integer cycles over 60s!)
        lfo1 = math.sin(TWO_PI * (t_mod / loop_s) * 3.0)
        lfo2 = math.sin(TWO_PI * (t_mod / loop_s) * 5.0 + 1.1)
        pad_cutoff = 460.0 + 230.0 * (0.5 + 0.5 * lfo1) + 95.0 * lfo2
        lp_alpha = (TWO_PI * pad_cutoff * inv_sr) / (1.0 + TWO_PI * pad_cutoff * inv_sr)

        # Phrase swell envelope (smooth dip near chord change, never silent)
        phrase_pos = (t_mod % phrase_s) / phrase_s
        pad_swell = 0.78 + 0.22 * math.sin(math.pi * phrase_pos)
        # Slow global industrial breathing (2 cycles / 60s)
        air_sw_l = 0.65 + 0.35 * math.sin(TWO_PI * (t_mod / loop_s) * 2.0)
        air_sw_r = 0.65 + 0.35 * math.sin(TWO_PI * (t_mod / loop_s) * 2.0 + 1.9)
        hi_sw = 0.45 + 0.55 * (0.5 + 0.5 * math.sin(TWO_PI * (t_mod / loop_s) * 4.0 + 0.6))

        d_sub = cur_bass_hz * tbl_n * inv_sr
        d_sub5 = cur_bass_hz * 1.498307 * tbl_n * inv_sr  # slightly warm fifth
        d_dr1 = drone_hz * tbl_n * inv_sr
        d_dr2 = (drone_hz * 1.0035) * tbl_n * inv_sr
        d_pl = [hz * 0.9965 * tbl_n * inv_sr for hz in cur_pad_hz]
        d_pr = [hz * 1.0038 * tbl_n * inv_sr for hz in cur_pad_hz]

        for i in range(start, end):
            # Sub bass & warm fifth drone
            sub_val = (
                sin_tbl[int(sub_ph) & mask] * 0.26
                + sin_tbl[int(sub5_ph) & mask] * 0.06
                + saw_tbl[int(sub_ph) & mask] * 0.05
            )
            sub_ph += d_sub
            sub5_ph += d_sub5

            dr_l = sin_tbl[int(drone_ph1) & mask] * 0.11
            dr_r = sin_tbl[int(drone_ph2) & mask] * 0.11
            drone_ph1 += d_dr1
            drone_ph2 += d_dr2

            # Stereo detuned pad stack
            pl = 0.0
            pr = 0.0
            for vi in range(5):
                pl += saw_tbl[int(pad_ph_l[vi]) & mask]
                pr += saw_tbl[int(pad_ph_r[vi]) & mask]
                pad_ph_l[vi] += d_pl[vi]
                pad_ph_r[vi] += d_pr[vi]
            pl *= 0.072 * pad_swell
            pr *= 0.072 * pad_swell

            # One-pole breathing lowpass on pads
            pad_lp_l += lp_alpha * (pl - pad_lp_l)
            pad_lp_r += lp_alpha * (pr - pad_lp_r)

            # Distant factory air bed (wrapped seamlessly from loop_frames)
            ai = i % air_n
            a_l = air_low[ai] * 0.55 * air_sw_l + air_mid[ai] * 0.30 * air_sw_r + air_hi[ai] * 0.16 * hi_sw
            a_r = air_low[ai] * 0.50 * air_sw_r + air_mid[ai] * 0.34 * air_sw_l + air_hi[(ai + 4410) % air_n] * 0.16 * hi_sw

            left[i] = sub_val + dr_l + pad_lp_l + a_l
            right[i] = sub_val + dr_r + pad_lp_r + a_r

    # Layer 4: Subtle muted hydraulic pulse + brushed metallic piston tick (96 BPM)
    # Kick pulse: quiet on beats 1 and 2.5 (soft ambient heartbeat)
    kick_len = int(0.32 * SR)
    kick_env = [math.exp(-i / (0.095 * SR)) for i in range(kick_len)]
    tick_len = int(0.065 * SR)
    tick_noise = [rng.uniform(-1.0, 1.0) for _ in range(tick_len)]
    tick_bp = make_biquad_bandpass(array.array("d", tick_noise), 2900.0, 2.8, SR)
    tick_env = [math.exp(-i / (0.014 * SR)) for i in range(tick_len)]

    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        # Gentle hydraulic thump on beat 0, and subtle secondary thump on beat 2.5 every other bar
        pulse_beats = [0.0]
        if b_mod >= 4 and b_mod % 2 == 1:
            pulse_beats.append(2.5)
        for pb in pulse_beats:
            pos = int(round((bar_i * bar_s + pb * beat_s) * SR))
            ph = 0.0
            for j in range(kick_len):
                idx = pos + j
                if idx >= total_frames:
                    break
                f_inst = 46.0 + 48.0 * math.exp(-j / (0.032 * SR))
                ph += TWO_PI * f_inst * inv_sr
                v = math.sin(ph) * kick_env[j] * 0.14
                left[idx] += v
                right[idx] += v

        # Soft brushed mechanical tick (subtle 8th-note pocket in middle phrases)
        if 2 <= b_mod <= 22:
            for tb, vel, pan in [(1.0, 0.038, -0.35), (2.0, 0.025, 0.40), (3.5, 0.035, 0.15)]:
                pos = int(round((bar_i * bar_s + tb * beat_s) * SR))
                gl = vel * (1.0 - pan * 0.45)
                gr = vel * (1.0 + pan * 0.45)
                for j in range(tick_len):
                    idx = pos + j
                    if idx >= total_frames:
                        break
                    s = tick_bp[j] * tick_env[j]
                    left[idx] += s * gl
                    right[idx] += s * gr

    # Layer 5: Sparse melancholic FM steel-glass arpeggio motif
    note_len = int(2.6 * SR)
    for t_sec, midi, vel, pan in arp_events:
        pos = int(round(t_sec * SR))
        f0 = midi_to_hz(midi)
        f_mod = f0 * 2.0  # pure harmonic steel bell
        gl = vel * math.cos((pan + 1.0) * math.pi * 0.25)
        gr = vel * math.sin((pan + 1.0) * math.pi * 0.25)
        ph_c = 0.0
        ph_m = 0.0
        for j in range(note_len):
            idx = pos + j
            if idx >= total_frames:
                break
            t_j = j * inv_sr
            att = min(1.0, t_j / 0.012)
            env = att * math.exp(-t_j / 0.68)
            mod_idx = 1.65 * math.exp(-t_j / 0.22)
            ph_c += TWO_PI * f0 * inv_sr
            ph_m += TWO_PI * f_mod * inv_sr
            s = math.sin(ph_c + mod_idx * math.sin(ph_m)) * env
            left[idx] += s * gl
            right[idx] += s * gr

    # Layer 6: Deep distant forge swells (bars 7, 15, 23)
    swell_len = int(4.8 * SR)
    for s_bar in (6, 14, 22):
        pos = int(round(s_bar * bar_s * SR))
        f_sw = midi_to_hz(38)  # D2
        for j in range(swell_len):
            idx = pos + j
            if idx >= total_frames:
                break
            u = j / swell_len
            env = math.sin(math.pi * u) ** 2.2
            t_j = j * inv_sr
            s = (math.sin(TWO_PI * f_sw * t_j) * 0.55 + math.sin(TWO_PI * f_sw * 1.498 * t_j) * 0.35 + math.sin(TWO_PI * f_sw * 2.01 * t_j) * 0.15) * env * 0.13
            left[idx] += s * 0.92
            right[idx] += s * 1.05

    # Interleave & gentle soft-clip saturation pre-master
    inter = array.array("d", [0.0] * (total_frames * 2))
    for i in range(total_frames):
        inter[2 * i] = tanh_clip(left[i] * 0.92, 1.35)
        inter[2 * i + 1] = tanh_clip(right[i] * 0.92, 1.35)

    with tempfile.TemporaryDirectory() as td:
        raw_wav = Path(td) / "bgm_raw.wav"
        fx_wav = Path(td) / "bgm_fx.wav"
        loop_wav = Path(td) / "bgm_loop.wav"
        write_wav_f32_to_i16(raw_wav, inter, channels=2, sr=SR)

        # Studio mastering chain in ffmpeg (warm, spacious, non-fatiguing!)
        af_master = ",".join([
            "highpass=f=28",
            "equalizer=f=95:t=q:w=1.1:g=1.8",
            "equalizer=f=3200:t=q:w=1.4:g=-2.2",
            "lowpass=f=11500",
            "aecho=0.82:0.78:375|625|937:0.26|0.20|0.14",
            "chorus=0.55:0.85:48|62:0.30|0.22:0.25|0.33:1.8|1.3",
            "acompressor=threshold=-16dB:ratio=2.4:attack=25:release=220:makeup=2.0",
            "alimiter=limit=-3.2dB:attack=5:release=80:level=false",
        ])
        run_ffmpeg([
            "-i", str(raw_wav),
            "-af", af_master,
            "-ar", str(SR),
            "-ac", "2",
            "-c:a", "pcm_s16le",
            str(fx_wav),
        ])

        # Read back, fold tail bars onto start with 2.5s equal-power crossfade for PERFECT loop!
        fx_samples, ch, sr = read_wav_i16(fx_wav)
        cross_frames = int(round(2.5 * SR))
        loop_samples = fold_seamless_loop(fx_samples, loop_frames, cross_frames, ch)
        loop_samples = remove_dc(loop_samples, ch)
        # Ensure clean exact seam safety (tiny 12ms linear micro-blend right at seam)
        seam_n = int(0.012 * SR)
        for i in range(seam_n):
            t = i / seam_n
            for c in range(ch):
                a = loop_samples[i * ch + c]
                b = loop_samples[(loop_frames - 1 - i) * ch + c]
                avg = 0.5 * (a + b)
                loop_samples[i * ch + c] = a * t + avg * (1.0 - t)
                loop_samples[(loop_frames - 1 - i) * ch + c] = b * t + avg * (1.0 - t)

        # Target -3.8 dBFS pre-encode so lossy Vorbis inter-sample peak stays strictly <= -3.0 dBFS!
        target_db = -3.8
        for attempt in range(4):
            norm_samples = normalize_peak(loop_samples, target_db)
            write_wav_f32_to_i16(loop_wav, norm_samples, channels=2, sr=SR)
            out_ogg.parent.mkdir(parents=True, exist_ok=True)
            run_ffmpeg([
                "-i", str(loop_wav),
                "-ar", str(SR),
                "-ac", "2",
                "-c:a", "libvorbis",
                "-q:a", "5",
                str(out_ogg),
            ])
            # Decode back to check actual Vorbis peak!
            dec_wav = Path(td) / "dec_check.wav"
            run_ffmpeg(["-i", str(out_ogg), "-c:a", "pcm_s16le", str(dec_wav)])
            dec_s, _, _ = read_wav_i16(dec_wav)
            pk_db, _, clips = peak_and_rms(dec_s)
            if pk_db <= MAX_PEAK_DBFS and clips == 0:
                break
            overshoot = pk_db - (MAX_PEAK_DBFS - 0.5)
            target_db -= max(0.5, overshoot)


# ---------------------------------------------------------------------------
# 2. SFX: ui_click.wav (~62ms mechanical microswitch click)
# ---------------------------------------------------------------------------

def build_ui_click(out_wav: Path) -> None:
    print("  [2/6] Synthesizing ui_click.wav (mechanical microswitch)...")
    rng = random.Random(202602)
    dur = 0.062
    n = int(round(dur * SR))
    raw_noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    snap_bp = make_biquad_bandpass(raw_noise, 3400.0, 1.6, SR)
    tick_hp = one_pole_hp(raw_noise, 2100.0, SR)

    out = array.array("d", [0.0] * n)
    ph_body = 0.0
    ph_m1 = 0.0
    ph_m2 = 0.0
    inv_sr = 1.0 / SR
    bounce_i = int(round(0.014 * SR))

    for i in range(n):
        t = i * inv_sr
        # Crisp detent transient
        snap = (snap_bp[i] * 0.9 + tick_hp[i] * 0.55) * math.exp(-t / 0.0022)
        # Damped phenolic/wooden switch body (490 -> 255 Hz)
        f_body = 255.0 + 235.0 * math.exp(-t / 0.0045)
        ph_body += TWO_PI * f_body * inv_sr
        body = math.sin(ph_body) * math.exp(-t / 0.0085) * 0.72
        # Subtle steel housing resonance
        ph_m1 += TWO_PI * 1680.0 * inv_sr
        ph_m2 += TWO_PI * 2460.0 * inv_sr
        metal = (math.sin(ph_m1) * 0.18 + math.sin(ph_m2) * 0.11) * math.exp(-t / 0.005)
        # Physical contact bounce micro-tick at +14ms
        bounce = 0.0
        if i >= bounce_i:
            tb = (i - bounce_i) * inv_sr
            bounce = (snap_bp[i] * 0.32 + math.sin(TWO_PI * 1420.0 * tb) * 0.12) * math.exp(-tb / 0.0025)
        out[i] = tanh_clip(snap + body + metal + bounce, 1.45)

    with tempfile.TemporaryDirectory() as td:
        rw = Path(td) / "raw.wav"
        write_wav_f32_to_i16(rw, out, 1, SR)
        af = "highpass=f=150,equalizer=f=2800:t=q:w=1.5:g=2.5,equalizer=f=420:t=q:w=1.3:g=1.8"
        ffmpeg_master_wav(rw, out_wav, af, target_peak_dbfs=-4.0, fade_out_s=0.007)


# ---------------------------------------------------------------------------
# 3. SFX: build_place.wav (~240ms heavy hydraulic clunk + latch thud)
# ---------------------------------------------------------------------------

def build_build_place(out_wav: Path) -> None:
    print("  [3/6] Synthesizing build_place.wav (hydraulic clunk + steel latch)...")
    rng = random.Random(202603)
    dur = 0.240
    n = int(round(dur * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    hiss_hi = make_biquad_bandpass(noise, 3100.0, 1.4, SR)
    hiss_lo = make_biquad_bandpass(noise, 1450.0, 1.2, SR)
    gravel = one_pole_lp(array.array("d", [rng.uniform(-1.0, 1.0) if rng.random() < 0.09 else 0.0 for _ in range(n)]), 1100.0, SR)

    out = array.array("d", [0.0] * n)
    ph_sub = 0.0
    ph_c1 = 0.0
    ph_c2 = 0.0
    ph_c3 = 0.0
    inv_sr = 1.0 / SR
    latch_i = int(round(0.052 * SR))
    hiss_i = int(round(0.018 * SR))

    for i in range(n):
        t = i * inv_sr
        # Heavy hydraulic sub punch (148 -> 46 Hz)
        f_sub = 46.0 + 102.0 * math.exp(-t / 0.028)
        ph_sub += TWO_PI * f_sub * inv_sr
        sub = math.sin(ph_sub) * math.exp(-t / 0.056) * 0.92

        # Mid chassis steel thud (inharmonic modes)
        ph_c1 += TWO_PI * 224.0 * inv_sr
        ph_c2 += TWO_PI * 348.0 * inv_sr
        ph_c3 += TWO_PI * 523.0 * inv_sr
        chassis = (
            math.sin(ph_c1) * 0.36
            + math.sin(ph_c2) * 0.24
            + math.sin(ph_c3) * 0.14
        ) * math.exp(-t / 0.042)

        # Initial steel seating clank
        clank = (hiss_lo[i] * 0.55 + math.sin(TWO_PI * 980.0 * t) * 0.22 + math.sin(TWO_PI * 1910.0 * t) * 0.14) * math.exp(-t / 0.011)

        # Secondary locking bolt snap at +52ms
        latch = 0.0
        if i >= latch_i:
            tl = (i - latch_i) * inv_sr
            latch = (
                math.sin(TWO_PI * 860.0 * tl + 1.4 * math.sin(TWO_PI * 1720.0 * tl)) * 0.26
                + hiss_hi[i] * 0.35
            ) * math.exp(-tl / 0.015)

        # Tight pneumatic release hiss
        pneum = 0.0
        if i >= hiss_i:
            th = (i - hiss_i) * inv_sr
            att = min(1.0, th / 0.012)
            env_h = att * math.exp(-th / 0.068)
            blend = clamp(th / 0.12, 0.0, 1.0)
            pneum = (hiss_hi[i] * (1.0 - blend) + hiss_lo[i] * blend) * env_h * 0.24

        # Subtle ground settle crunch
        settle = gravel[i] * math.exp(-t / 0.045) * 0.9

        out[i] = tanh_clip(sub + chassis + clank + latch + pneum + settle, 1.65)

    with tempfile.TemporaryDirectory() as td:
        rw = Path(td) / "raw.wav"
        write_wav_f32_to_i16(rw, out, 1, SR)
        af = ",".join([
            "highpass=f=36",
            "equalizer=f=90:t=q:w=1.2:g=2.0",
            "equalizer=f=1800:t=q:w=1.5:g=1.8",
            "aecho=0.88:0.75:14|27:0.16|0.09",
            "acompressor=threshold=-14dB:ratio=3.0:attack=4:release=90:makeup=2.0",
        ])
        ffmpeg_master_wav(rw, out_wav, af, target_peak_dbfs=-3.5, fade_out_s=0.018)


# ---------------------------------------------------------------------------
# 4. SFX: drill_hum_loop.wav (3.000s seamless industrial auger loop)
# ---------------------------------------------------------------------------

def build_drill_hum_loop(out_wav: Path) -> None:
    print("  [4/6] Synthesizing drill_hum_loop.wav (3.000s seamless auger loop)...")
    rng = random.Random(202604)
    loop_s = 3.0
    loop_frames = int(round(loop_s * SR))  # 132,300 exact
    # Render 2x length + 0.15s overhang so ffmpeg filter states settle AND tail continuation folds cleanly
    xf_frames = int(round(0.080 * SR))
    total_frames = loop_frames * 2 + xf_frames

    # Circular rock grind & dust noise (wraps cleanly every 3.0s)
    rock_white = make_circular_pink_noise(loop_frames, rng)
    rock_low = make_biquad_bandpass(rock_white, 260.0, 2.0, SR, circular=True)
    rock_mid = make_biquad_bandpass(rock_white, 860.0, 2.4, SR, circular=True)
    rock_grit = make_biquad_bandpass(rock_white, 1850.0, 2.8, SR, circular=True)

    # Exact integer-cycle frequencies over 3.0s (all multiples of 1/3 Hz!)
    # 40 Hz (120 cyc), 60 Hz (180 cyc), 120 Hz (360 cyc), 180.333 Hz (541 cyc), 240 Hz (720 cyc)
    inv_sr = 1.0 / SR
    out = array.array("d", [0.0] * total_frames)

    # Deterministic per-chug rock impact envelope (12 heavy auger chugs per 3.0s = 4 Hz)
    chugs = 12
    chug_weights = [0.85, 1.0, 0.92, 1.08, 0.88, 1.02, 0.95, 1.10, 0.86, 1.04, 0.90, 1.00]
    chug_period = loop_frames / chugs

    for i in range(total_frames):
        li = i % loop_frames
        t = li * inv_sr
        # Rhythmic chug modulation (4 Hz primary + 2 Hz load wobble + 1/3 Hz subtle cycle)
        chug_lfo = 0.72 + 0.28 * math.sin(TWO_PI * 4.0 * t)
        load_wob = 0.88 + 0.12 * math.sin(TWO_PI * 2.0 * t + 0.7)
        drift = 0.94 + 0.06 * math.sin(TWO_PI * (1.0 / 3.0) * t)

        # Heavy electric-diesel motor + auger rumble
        sub = math.sin(TWO_PI * 40.0 * t) * 0.28
        hum = math.sin(TWO_PI * 60.0 * t) * 0.34 + math.sin(TWO_PI * 120.0 * t + 0.4) * 0.18
        # Slight harmonic growl via soft-clipped saw approximation
        growl = tanh_clip(
            math.sin(TWO_PI * 60.0 * t) * 0.5
            + math.sin(TWO_PI * 120.0 * t) * 0.35
            + math.sin(TWO_PI * (541.0 / 3.0) * t) * 0.16
            + math.sin(TWO_PI * 240.0 * t) * 0.08,
            1.9,
        ) * 0.22 * chug_lfo

        # Cyclic bit-tooth rock impact thud locked to 4 Hz auger rotation
        c_idx = int(li / chug_period) % chugs
        c_pos = (li - c_idx * chug_period) * inv_sr
        w_c = chug_weights[c_idx]
        impact = (
            math.sin(TWO_PI * (85.0 + 60.0 * math.exp(-c_pos / 0.015)) * c_pos) * 0.22
            + rock_mid[li] * 0.95
        ) * math.exp(-c_pos / 0.042) * w_c

        # Continuous dusty rock grind texture (slightly brighter for industrial auger crunch)
        grind = (
            rock_low[li] * 0.65 * chug_lfo
            + rock_mid[li] * 0.68 * load_wob
            + rock_grit[li] * 0.52 * (0.5 + 0.5 * math.sin(TWO_PI * 4.0 * t - 0.5))
        )

        out[i] = tanh_clip((sub + hum + growl + impact + grind) * drift * 0.85, 1.55)

    with tempfile.TemporaryDirectory() as td:
        rw = Path(td) / "raw.wav"
        fx = Path(td) / "fx.wav"
        write_wav_f32_to_i16(rw, out, 1, SR)
        af = ",".join([
            "highpass=f=32",
            "lowpass=f=2800",
            "equalizer=f=110:t=q:w=1.2:g=1.6",
            "equalizer=f=1150:t=q:w=1.4:g=2.2",
            "acompressor=threshold=-16dB:ratio=2.2:attack=15:release=140:makeup=1.5",
        ])
        run_ffmpeg([
            "-i", str(rw),
            "-af", af,
            "-ar", str(SR),
            "-ac", "1",
            "-c:a", "pcm_s16le",
            str(fx),
        ])
        fx_s, ch, sr = read_wav_i16(fx)
        # Extract settled cycle 2 [loop_frames : 2*loop_frames] and fold TRUE continuation overhang into start
        second = fold_seamless_loop(fx_s[loop_frames:], loop_frames, xf_frames, 1)
        # Tiny 4ms seam continuity polish across exact boundary
        seam_n = int(0.004 * SR)
        for i in range(seam_n):
            t = i / seam_n
            a = second[i]
            b = second[loop_frames - 1 - i]
            avg = 0.5 * (a + b)
            second[i] = a * t + avg * (1.0 - t)
            second[loop_frames - 1 - i] = b * t + avg * (1.0 - t)
        second = remove_dc(second, 1)
        second = normalize_peak(second, -5.5)
        write_wav_f32_to_i16(out_wav, second, 1, SR)


# ---------------------------------------------------------------------------
# 5. SFX: turret_w1_fire.wav (~195ms punchy mechanical autocannon shot)
# ---------------------------------------------------------------------------

def build_turret_w1_fire(out_wav: Path) -> None:
    print("  [5/6] Synthesizing turret_w1_fire.wav (mechanical autocannon shot)...")
    rng = random.Random(202605)
    dur = 0.195
    n = int(round(dur * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    crack_hi = one_pole_hp(noise, 2400.0, SR)
    blast_mid = make_biquad_bandpass(noise, 920.0, 0.9, SR)
    blast_body = make_biquad_bandpass(noise, 380.0, 1.1, SR)

    out = array.array("d", [0.0] * n)
    ph_thump = 0.0
    ph_m1 = 0.0
    ph_m2 = 0.0
    inv_sr = 1.0 / SR
    bolt_i = int(round(0.095 * SR))

    for i in range(n):
        t = i * inv_sr
        # Supersonic muzzle crack (0..12ms)
        crack = crack_hi[i] * math.exp(-t / 0.0065) * 1.15
        # Recoil cannon sub-thump (185 -> 48 Hz)
        f_thump = 48.0 + 137.0 * math.exp(-t / 0.017)
        ph_thump += TWO_PI * f_thump * inv_sr
        thump = math.sin(ph_thump) * math.exp(-t / 0.036) * 0.95
        # Layered gunpowder burst
        blast = (
            blast_body[i] * math.exp(-t / 0.048) * 0.85
            + blast_mid[i] * math.exp(-t / 0.034) * 0.72
            + crack_hi[i] * math.exp(-t / 0.025) * 0.35
        )
        # Breech / barrel metallic ring
        ph_m1 += TWO_PI * 810.0 * inv_sr
        ph_m2 += TWO_PI * 1510.0 * inv_sr
        ring = (math.sin(ph_m1) * 0.22 + math.sin(ph_m2) * 0.14) * math.exp(-t / 0.024)
        # Mechanical bolt return clack at +95ms
        bolt = 0.0
        if i >= bolt_i:
            tb = (i - bolt_i) * inv_sr
            bolt = (
                math.sin(TWO_PI * 1240.0 * tb) * 0.15
                + math.sin(TWO_PI * 2380.0 * tb) * 0.09
                + crack_hi[i] * 0.26
            ) * math.exp(-tb / 0.008)

        out[i] = tanh_clip(crack + thump + blast + ring + bolt, 1.95)

    with tempfile.TemporaryDirectory() as td:
        rw = Path(td) / "raw.wav"
        write_wav_f32_to_i16(rw, out, 1, SR)
        af = ",".join([
            "highpass=f=45",
            "lowpass=f=9500",
            "equalizer=f=125:t=q:w=1.2:g=3.0",
            "equalizer=f=2200:t=q:w=1.3:g=1.4",
            "aecho=0.84:0.65:16|32:0.18|0.08",
            "acompressor=threshold=-15dB:ratio=3.5:attack=2:release=70:makeup=2.5",
            "atrim=0:0.200",
        ])
        ffmpeg_master_wav(rw, out_wav, af, target_peak_dbfs=-3.5, fade_out_s=0.018)


# ---------------------------------------------------------------------------
# 6. SFX: enemy_death_small.wav (~360ms armor shatter + fiery mini-explosion)
# ---------------------------------------------------------------------------

def build_enemy_death_small(out_wav: Path) -> None:
    print("  [6/6] Synthesizing enemy_death_small.wav (armor shatter + mini-explosion)...")
    rng = random.Random(202606)
    dur = 0.360
    n = int(round(dur * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    fire_hi = make_biquad_bandpass(noise, 3200.0, 0.85, SR)
    fire_mid = make_biquad_bandpass(noise, 1100.0, 0.8, SR)
    fire_lo = make_biquad_bandpass(noise, 310.0, 0.9, SR)
    sizzle = one_pole_hp(noise, 4100.0, SR)

    # Armor shatter crack impulses & scattering debris hits
    crack_times = [0.0, 0.006, 0.013, 0.022, 0.031, 0.044]
    debris = [
        (0.048, 1640.0, 0.22, 0.014),
        (0.072, 2380.0, 0.16, 0.011),
        (0.095, 1120.0, 0.20, 0.018),
        (0.118, 2910.0, 0.12, 0.010),
        (0.146, 1480.0, 0.16, 0.014),
        (0.175, 2120.0, 0.11, 0.012),
        (0.208, 1890.0, 0.09, 0.011),
        (0.242, 2540.0, 0.07, 0.009),
    ]

    out = array.array("d", [0.0] * n)
    ph_boom = 0.0
    inv_sr = 1.0 / SR

    for i in range(n):
        t = i * inv_sr
        # Low explosive boom (135 -> 35 Hz)
        f_boom = 35.0 + 100.0 * math.exp(-t / 0.036)
        ph_boom += TWO_PI * f_boom * inv_sr
        boom = math.sin(ph_boom) * math.exp(-t / 0.092) * 0.88

        # Sweeping fireball roar (high -> low over 320ms)
        prog = clamp(t / 0.26, 0.0, 1.0)
        fire = (
            fire_hi[i] * ((1.0 - prog) ** 2.0) * math.exp(-t / 0.075) * 0.65
            + fire_mid[i] * (1.0 - 0.55 * prog) * math.exp(-t / 0.125) * 0.82
            + fire_lo[i] * math.exp(-t / 0.155) * 0.78
        )

        # Armor carapace shatter cluster
        shatter = 0.0
        for ct in crack_times:
            if t >= ct:
                tc = t - ct
                if tc < 0.018:
                    shatter += (fire_hi[i] * 0.45 + math.sin(TWO_PI * 1950.0 * tc) * 0.16) * math.exp(-tc / 0.0032)

        # Debris shrapnel pings/rattles
        shrap = 0.0
        for dt_s, f_d, amp, tau in debris:
            if t >= dt_s:
                td = t - dt_s
                if td < tau * 5.0:
                    shrap += (math.sin(TWO_PI * f_d * td) * 0.6 + math.sin(TWO_PI * (f_d * 1.41) * td) * 0.4) * amp * math.exp(-td / tau)

        # Brief sizzling steam/acid pop tail
        siz = sizzle[i] * min(1.0, t / 0.045) * math.exp(-t / 0.13) * 0.14

        out[i] = tanh_clip(boom + fire + shatter + shrap + siz, 1.75)

    with tempfile.TemporaryDirectory() as td:
        rw = Path(td) / "raw.wav"
        write_wav_f32_to_i16(rw, out, 1, SR)
        af = ",".join([
            "highpass=f=38",
            "lowpass=f=9000",
            "equalizer=f=105:t=q:w=1.2:g=3.2",
            "equalizer=f=1850:t=q:w=1.3:g=1.2",
            "aecho=0.86:0.68:22|46:0.19|0.10",
            "acompressor=threshold=-16dB:ratio=3.2:attack=3:release=105:makeup=2.2",
            "atrim=0:0.375",
        ])
        ffmpeg_master_wav(rw, out_wav, af, target_peak_dbfs=-3.5, fade_out_s=0.028)


# ---------------------------------------------------------------------------
# Verification & Manifest Export
# ---------------------------------------------------------------------------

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


def analyze_asset(rel_path: str, expect_ext: str, expect_ch: int, is_loop: bool) -> Dict[str, object]:
    full = ROOT / rel_path
    if not full.exists():
        raise FileNotFoundError(f"Missing generated file: {full}")
    info = ffprobe_info(full)
    stream = info["streams"][0]
    fmt = info["format"]
    codec = stream.get("codec_name", "")
    sr = int(stream.get("sample_rate", 0))
    ch = int(stream.get("channels", 0))
    dur = float(fmt.get("duration", stream.get("duration", 0.0)))
    size_bytes = full.stat().st_size
    bitrate = int(fmt.get("bit_rate", 0)) if fmt.get("bit_rate") else 0

    # Decode to PCM to inspect true peak, RMS, clipping, and loop seam delta
    with tempfile.TemporaryDirectory() as td:
        if expect_ext == "ogg":
            dec = Path(td) / "dec.wav"
            run_ffmpeg(["-i", str(full), "-c:a", "pcm_s16le", str(dec)])
            samples, d_ch, d_sr = read_wav_i16(dec)
        else:
            samples, d_ch, d_sr = read_wav_i16(full)

    peak_db, rms_db, clips = peak_and_rms(samples)
    loop_delta_max = None
    if is_loop:
        # Compare last frame vs first frame across all channels
        n_frames = len(samples) // d_ch
        deltas = [abs(samples[(n_frames - 1) * d_ch + c] - samples[c]) for c in range(d_ch)]
        loop_delta_max = round(max(deltas), 6)

    # Validation checks
    checks = []
    ok = True
    if sr != SR:
        ok = False; checks.append(f"sr={sr}!={SR}")
    if ch != expect_ch:
        ok = False; checks.append(f"ch={ch}!={expect_ch}")
    if expect_ext == "ogg" and codec != "vorbis":
        ok = False; checks.append(f"codec={codec}!=vorbis")
    if expect_ext == "wav" and codec != "pcm_s16le":
        ok = False; checks.append(f"codec={codec}!=pcm_s16le")
    if peak_db > MAX_PEAK_DBFS:
        ok = False; checks.append(f"peak={peak_db:.2f}dBFS>{MAX_PEAK_DBFS}")
    if clips > 0:
        ok = False; checks.append(f"clips={clips}")
    if is_loop and loop_delta_max is not None and loop_delta_max > 0.04:
        ok = False; checks.append(f"loop_delta={loop_delta_max}>0.04")

    return {
        "path": rel_path.replace("\\", "/"),
        "exists": True,
        "size_bytes": size_bytes,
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
        "issues": checks,
    }


def write_gate0_manifest(metrics: Dict[str, Dict[str, object]]) -> None:
    manifest = {
        "schema_version": "2.0.0-gate0",
        "task_id": "HD-05",
        "generator": "tools/audio_forge/build_audio.py",
        "license": "Original/Self-Authored (100% procedural Python + ffmpeg DSP)",
        "notes": (
            "Gate 0 audio slice ready for PM merge into assets/MANIFEST.json (Task HD-06). "
            "bgm_industrial_calm.ogg added alongside untouched legacy bgm_industrial_calm.wav; "
            "5 hero SFX WAVs replaced in-place at 44.1kHz 16-bit mono PCM."
        ),
        "legacy_kept_temporarily": [
            "assets/audio/bgm/bgm_industrial_calm.wav"
        ],
        "bgm": [
            {
                "id": "bgm_industrial_calm",
                "path": "assets/audio/bgm/bgm_industrial_calm.ogg",
                "milestone": "M1",
                "bus": "Ambience",
                "loop": True,
                "bpm": 96,
                "format": "ogg_vorbis",
                "license": "Original/Self-Authored",
                "metrics": metrics["bgm_industrial_calm"],
            }
        ],
        "sfx": [
            {
                "id": "ui_click",
                "path": "assets/audio/sfx/ui_click.wav",
                "milestone": "M1",
                "bus": "UI",
                "category": "ui",
                "cooldown_ms": 40,
                "max_polyphony": 3,
                "distance_attenuation_px": 0,
                "loop": False,
                "format": "wav_pcm_s16le",
                "license": "Original/Self-Authored",
                "metrics": metrics["ui_click"],
            },
            {
                "id": "build_place",
                "path": "assets/audio/sfx/build_place.wav",
                "milestone": "M1",
                "bus": "SFX",
                "category": "construction",
                "cooldown_ms": 45,
                "max_polyphony": 4,
                "distance_attenuation_px": 1400,
                "loop": False,
                "format": "wav_pcm_s16le",
                "license": "Original/Self-Authored",
                "metrics": metrics["build_place"],
            },
            {
                "id": "drill_hum_loop",
                "path": "assets/audio/sfx/drill_hum_loop.wav",
                "milestone": "M1",
                "bus": "Ambience",
                "category": "machinery_loop",
                "cooldown_ms": 0,
                "max_polyphony": 3,
                "distance_attenuation_px": 950,
                "loop": True,
                "format": "wav_pcm_s16le",
                "license": "Original/Self-Authored",
                "metrics": metrics["drill_hum_loop"],
            },
            {
                "id": "turret_w1_fire",
                "path": "assets/audio/sfx/turret_w1_fire.wav",
                "milestone": "M1",
                "bus": "SFX",
                "category": "weapon",
                "cooldown_ms": 90,
                "max_polyphony": 4,
                "distance_attenuation_px": 1200,
                "loop": False,
                "format": "wav_pcm_s16le",
                "license": "Original/Self-Authored",
                "metrics": metrics["turret_w1_fire"],
            },
            {
                "id": "enemy_death_small",
                "path": "assets/audio/sfx/enemy_death_small.wav",
                "milestone": "M1",
                "bus": "SFX",
                "category": "combat",
                "cooldown_ms": 70,
                "max_polyphony": 5,
                "distance_attenuation_px": 1300,
                "loop": False,
                "format": "wav_pcm_s16le",
                "license": "Original/Self-Authored",
                "metrics": metrics["enemy_death_small"],
            },
        ],
    }
    MANIFEST_OUT.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST_OUT.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


# ---------------------------------------------------------------------------
# Gate 0 Cyber Audio Forge (Task CY-05) — Electro-Mechanical Cyber DSP
# ---------------------------------------------------------------------------

def make_bandlimited_saw_table(tbl_n: int = 4096, harmonics: int = 10) -> List[float]:
    return [
        sum(((-1.0) ** (h + 1)) * (1.0 / h) * math.sin(TWO_PI * h * i / tbl_n) for h in range(1, harmonics + 1)) * 0.54
        for i in range(tbl_n)
    ]


def make_tri_table(tbl_n: int = 4096) -> List[float]:
    return [
        (2.0 / math.pi) * math.asin(math.sin(TWO_PI * i / tbl_n))
        for i in range(tbl_n)
    ]


def encode_seamless_vorbis_loop(
    raw_inter: array.array,
    loop_frames: int,
    crossfade_s: float,
    af_master: str,
    out_ogg: Path,
    initial_target_db: float = -3.8,
    seam_blend_s: float = 0.012,
    vorbis_q: str = "5",
) -> None:
    """Master stereo PCM via ffmpeg, fold tail with equal-power crossfade,
    polish seam, and encode OGG Vorbis with peak-safe decoded verification."""
    with tempfile.TemporaryDirectory() as td:
        raw_wav = Path(td) / "raw.wav"
        fx_wav = Path(td) / "fx.wav"
        loop_wav = Path(td) / "loop.wav"
        write_wav_f32_to_i16(raw_wav, raw_inter, channels=2, sr=SR)

        run_ffmpeg([
            "-i", str(raw_wav),
            "-af", af_master,
            "-ar", str(SR),
            "-ac", "2",
            "-c:a", "pcm_s16le",
            str(fx_wav),
        ])

        fx_samples, ch, _ = read_wav_i16(fx_wav)
        cross_frames = int(round(crossfade_s * SR))
        loop_samples = fold_seamless_loop(fx_samples, loop_frames, cross_frames, ch)
        loop_samples = remove_dc(loop_samples, ch)

        seam_n = int(round(seam_blend_s * SR))
        for i in range(seam_n):
            t = i / seam_n
            for c in range(ch):
                a = loop_samples[i * ch + c]
                b = loop_samples[(loop_frames - 1 - i) * ch + c]
                avg = 0.5 * (a + b)
                loop_samples[i * ch + c] = a * t + avg * (1.0 - t)
                loop_samples[(loop_frames - 1 - i) * ch + c] = b * t + avg * (1.0 - t)

        target_db = initial_target_db
        for _ in range(5):
            norm_samples = normalize_peak(loop_samples, target_db)
            write_wav_f32_to_i16(loop_wav, norm_samples, channels=2, sr=SR)
            out_ogg.parent.mkdir(parents=True, exist_ok=True)
            run_ffmpeg([
                "-i", str(loop_wav),
                "-ar", str(SR),
                "-ac", "2",
                "-c:a", "libvorbis",
                "-q:a", vorbis_q,
                str(out_ogg),
            ])
            dec_wav = Path(td) / "dec_check.wav"
            run_ffmpeg(["-i", str(out_ogg), "-c:a", "pcm_s16le", str(dec_wav)])
            dec_s, d_ch, _ = read_wav_i16(dec_wav)
            pk_db, _, clips = peak_and_rms(dec_s)
            n_frames = len(dec_s) // d_ch
            l_delta = max(abs(dec_s[(n_frames - 1) * d_ch + c] - dec_s[c]) for c in range(d_ch))
            if pk_db <= MAX_PEAK_DBFS and clips == 0 and l_delta <= 0.015:
                break
            if pk_db > MAX_PEAK_DBFS or clips > 0:
                overshoot = max(0.0, pk_db - (MAX_PEAK_DBFS - 0.6))
                target_db -= max(0.5, overshoot)
            else:
                # Extra seam smoothing if Vorbis boundary delta crept up
                for i in range(seam_n):
                    t = (i / seam_n) ** 1.4
                    for c in range(ch):
                        a = loop_samples[i * ch + c]
                        b = loop_samples[(loop_frames - 1 - i) * ch + c]
                        avg = 0.5 * (a + b)
                        loop_samples[i * ch + c] = a * t + avg * (1.0 - t)
                        loop_samples[(loop_frames - 1 - i) * ch + c] = b * t + avg * (1.0 - t)


# ---------------------------------------------------------------------------
# CY-05 [1/8] BGM: bgm_menu_theme.ogg (60.0s, 88 BPM, 22 bars, D minor/Dorian)
# ---------------------------------------------------------------------------

def build_cyber_bgm_menu_theme(out_ogg: Path) -> None:
    print("  [1/8] Synthesizing bgm_menu_theme.ogg (60.0s, 88 BPM, orbital sci-fi D minor/Dorian)...")
    rng = random.Random(202611)
    beat_s = 60.0 / 88.0          # 0.681818... s
    bar_s = 4.0 * beat_s          # 2.727272... s
    loop_bars = 22                # 22 * 2.727272... = 60.000s EXACT
    tail_bars = 3
    total_bars = loop_bars + tail_bars
    loop_frames = int(round(loop_bars * bar_s * SR))  # 2,646,000 exact
    total_frames = int(round(total_bars * bar_s * SR))
    loop_s = loop_bars * bar_s    # 60.0s
    inv_sr = 1.0 / SR

    tbl_n = 4096
    mask = tbl_n - 1
    sin_tbl = [math.sin(TWO_PI * i / tbl_n) for i in range(tbl_n)]
    saw_tbl = make_bandlimited_saw_table(tbl_n, harmonics=9)
    tri_tbl = make_tri_table(tbl_n)

    # 22-bar harmonic progression: (start_bar, end_bar, bass_midi, pad_midis)
    # Wraps cleanly from floating Dorian Asus4/G -> Dm9
    sections = [
        (0, 4, 38, [50, 53, 57, 60, 64]),   # Dm9 — dark orbital expanse
        (4, 8, 34, [46, 50, 53, 57, 64]),   # Bbmaj9#11 — wide horizon
        (8, 12, 31, [43, 46, 50, 53, 62]),  # Gm9 — brooding deep space
        (12, 16, 33, [45, 48, 52, 55, 62]), # Am11 — Dorian lift
        (16, 20, 36, [48, 52, 55, 57, 62]), # C6/9 — crystalline clarity
        (20, 22, 33, [45, 50, 55, 57, 64]), # A7sus4(add9) -> smooth loop to Dm9
    ]

    def chord_at_bar(b_mod: float):
        for s0, s1, bass_m, pads in sections:
            if s0 <= b_mod < s1:
                return bass_m, pads
        return sections[0][2], sections[0][3]

    # Circular atmospheric orbital hull air (tuned steel/glass modes)
    air_base = make_circular_pink_noise(loop_frames, rng)
    air_lo = make_biquad_bandpass(air_base, 146.83, 4.8, SR, circular=True)   # D3
    air_mid = make_biquad_bandpass(air_base, 293.66, 6.2, SR, circular=True)  # D4
    air_air = make_biquad_bandpass(air_base, 880.0, 5.0, SR, circular=True)   # A5 sheen

    left = array.array("d", [0.0] * total_frames)
    right = array.array("d", [0.0] * total_frames)

    blk = 256
    sub_ph = sub_ph2 = dr_ph1 = dr_ph2 = 0.0
    pad_ph_l = [[0.0, 0.0] for _ in range(5)]
    pad_ph_r = [[0.0, 0.0] for _ in range(5)]
    shim_ph_l = [0.0] * 3
    shim_ph_r = [0.0] * 3

    pad_lp1_l = pad_lp2_l = pad_lp1_r = pad_lp2_r = 0.0
    cur_bass_hz = midi_to_hz(38)
    cur_pad_hz = [midi_to_hz(m) for m in sections[0][3]]
    drone_hz = midi_to_hz(38)  # D2

    for start in range(0, total_frames, blk):
        end = min(total_frames, start + blk)
        t_mid = (start + 0.5 * (end - start)) * inv_sr
        t_mod = t_mid % loop_s
        b_mod = t_mod / bar_s
        bass_m, pad_midis = chord_at_bar(b_mod)

        tgt_bass = midi_to_hz(bass_m)
        cur_bass_hz += (tgt_bass - cur_bass_hz) * 0.028
        for vi in range(5):
            tgt_p = midi_to_hz(pad_midis[vi])
            cur_pad_hz[vi] += (tgt_p - cur_pad_hz[vi]) * 0.024

        # Slow breathing filter sweep (exact integer cycles over 60s)
        cyc = t_mod / loop_s
        cutoff = 400.0 + 360.0 * (0.5 + 0.5 * math.sin(TWO_PI * cyc * 2.0 - 0.6)) + 140.0 * math.sin(TWO_PI * cyc * 4.0)
        lp_a = (TWO_PI * cutoff * inv_sr) / (1.0 + TWO_PI * cutoff * inv_sr)
        # Shimmer upper harmonic swell
        shim_g = 0.018 + 0.022 * (0.5 + 0.5 * math.sin(TWO_PI * cyc * 3.0 - 0.9))
        # Subtle orbital pad swell
        pad_sw = 0.72 + 0.28 * (0.5 + 0.5 * math.sin(TWO_PI * cyc * 2.0))
        air_sw_l = 0.58 + 0.42 * math.sin(TWO_PI * cyc * 2.0)
        air_sw_r = 0.58 + 0.42 * math.sin(TWO_PI * cyc * 2.0 + 1.8)
        air_hi_sw = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(TWO_PI * cyc * 5.0 + 0.4))

        d_sub = cur_bass_hz * tbl_n * inv_sr
        d_sub2 = cur_bass_hz * 0.5 * tbl_n * inv_sr  # deep orbital sub octave
        d_dr1 = drone_hz * tbl_n * inv_sr
        d_dr2 = (drone_hz * 1.498307) * tbl_n * inv_sr  # warm A2 fifth
        # Wide detuned stereo pad oscillators (2 detuned oscillators per voice per side)
        d_pl0 = [hz * 0.9952 * tbl_n * inv_sr for hz in cur_pad_hz]
        d_pl1 = [hz * 0.9986 * tbl_n * inv_sr for hz in cur_pad_hz]
        d_pr0 = [hz * 1.0016 * tbl_n * inv_sr for hz in cur_pad_hz]
        d_pr1 = [hz * 1.0052 * tbl_n * inv_sr for hz in cur_pad_hz]
        # Crystalline shimmer octave (top 3 pad notes +12 semitones)
        d_shl = [cur_pad_hz[vi + 2] * 1.997 * tbl_n * inv_sr for vi in range(3)]
        d_shr = [cur_pad_hz[vi + 2] * 2.003 * tbl_n * inv_sr for vi in range(3)]

        for i in range(start, end):
            # Deep warm sub drone
            sub_v = (
                sin_tbl[int(sub_ph) & mask] * 0.21
                + sin_tbl[int(sub_ph2) & mask] * 0.14
                + tri_tbl[int(sub_ph) & mask] * 0.06
            )
            sub_ph += d_sub
            sub_ph2 += d_sub2

            dr_l = sin_tbl[int(dr_ph1) & mask] * 0.09 + tri_tbl[int(dr_ph2) & mask] * 0.032
            dr_r = sin_tbl[int(dr_ph1) & mask] * 0.085 + tri_tbl[int(dr_ph2) & mask] * 0.036
            dr_ph1 += d_dr1
            dr_ph2 += d_dr2

            pl = pr = 0.0
            for vi in range(5):
                pl += saw_tbl[int(pad_ph_l[vi][0]) & mask] + saw_tbl[int(pad_ph_l[vi][1]) & mask]
                pr += saw_tbl[int(pad_ph_r[vi][0]) & mask] + saw_tbl[int(pad_ph_r[vi][1]) & mask]
                pad_ph_l[vi][0] += d_pl0[vi]
                pad_ph_l[vi][1] += d_pl1[vi]
                pad_ph_r[vi][0] += d_pr0[vi]
                pad_ph_r[vi][1] += d_pr1[vi]
            pl *= 0.044 * pad_sw
            pr *= 0.044 * pad_sw

            # Cascaded 2-pole smooth lowpass
            pad_lp1_l += lp_a * (pl - pad_lp1_l)
            pad_lp2_l += lp_a * (pad_lp1_l - pad_lp2_l)
            pad_lp1_r += lp_a * (pr - pad_lp1_r)
            pad_lp2_r += lp_a * (pad_lp1_r - pad_lp2_r)

            sh_l = sh_r = 0.0
            for vi in range(3):
                sh_l += sin_tbl[int(shim_ph_l[vi]) & mask]
                sh_r += sin_tbl[int(shim_ph_r[vi]) & mask]
                shim_ph_l[vi] += d_shl[vi]
                shim_ph_r[vi] += d_shr[vi]
            sh_l *= shim_g
            sh_r *= shim_g

            ai = i % loop_frames
            a_l = air_lo[ai] * 0.36 * air_sw_l + air_mid[ai] * 0.24 * air_sw_r + air_air[ai] * 0.14 * air_hi_sw
            a_r = air_lo[ai] * 0.33 * air_sw_r + air_mid[ai] * 0.26 * air_sw_l + air_air[(ai + 6615) % loop_frames] * 0.14 * air_hi_sw

            left[i] = sub_v + dr_l + pad_lp2_l + sh_l + a_l
            right[i] = sub_v + dr_r + pad_lp2_r + sh_r + a_r

    # Sparse glassy crystalline pulse echoes (stereo ping-pong taps baked cleanly)
    pulse_notes = [
        # (bar_idx, beat, midi, vel, pan)
        (1, 0.0, 74, 0.14, -0.35), (1, 2.5, 69, 0.11, 0.42),
        (3, 1.0, 76, 0.12, 0.30),  (3, 3.0, 72, 0.10, -0.40),
        (5, 0.5, 74, 0.14, -0.30), (5, 2.0, 69, 0.12, 0.38),
        (7, 0.0, 76, 0.13, 0.45),  (7, 2.5, 77, 0.10, -0.35),
        (9, 0.0, 74, 0.13, -0.25), (9, 1.5, 70, 0.12, 0.32), (9, 3.0, 67, 0.11, -0.42),
        (11, 1.0, 72, 0.12, 0.38), (11, 2.5, 74, 0.11, -0.25),
        (13, 0.0, 76, 0.14, -0.40),(13, 2.0, 74, 0.12, 0.35),
        (15, 0.5, 79, 0.11, 0.42), (15, 2.5, 76, 0.12, -0.30),
        (17, 0.0, 76, 0.14, -0.32),(17, 1.5, 74, 0.12, 0.40), (17, 3.0, 69, 0.11, -0.35),
        (19, 1.0, 79, 0.12, 0.30), (19, 2.5, 74, 0.11, -0.40),
        (20, 2.0, 76, 0.10, 0.35), (21, 1.0, 72, 0.09, -0.30),
    ]
    note_len = int(2.8 * SR)
    echo_offsets = [
        (0, 1.0, 1.0),
        (int(round(beat_s * 0.75 * SR)), 0.46, -1.0),
        (int(round(beat_s * 1.50 * SR)), 0.24, 1.0),
        (int(round(beat_s * 2.25 * SR)), 0.12, -1.0),
    ]
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        for pb, beat, midi, vel, pan in pulse_notes:
            if pb != b_mod:
                continue
            base_pos = int(round((bar_i * bar_s + beat * beat_s) * SR))
            f0 = midi_to_hz(midi)
            f_m1 = f0 * 2.0
            f_m2 = f0 * 3.0
            for d_samp, gain_e, pan_sign in echo_offsets:
                p_cur = clamp(pan * pan_sign, -0.85, 0.85)
                gl = vel * gain_e * math.cos((p_cur + 1.0) * math.pi * 0.25)
                gr = vel * gain_e * math.sin((p_cur + 1.0) * math.pi * 0.25)
                pos = base_pos + d_samp
                ph_c = ph_m1 = ph_m2 = 0.0
                for j in range(note_len):
                    idx = pos + j
                    if idx >= total_frames:
                        break
                    t_j = j * inv_sr
                    env = min(1.0, t_j / 0.008) * math.exp(-t_j / 0.62)
                    mod1 = 1.25 * math.exp(-t_j / 0.16)
                    mod2 = 0.45 * math.exp(-t_j / 0.09)
                    ph_c += TWO_PI * f0 * inv_sr
                    ph_m1 += TWO_PI * f_m1 * inv_sr
                    ph_m2 += TWO_PI * f_m2 * inv_sr
                    s = math.sin(ph_c + mod1 * math.sin(ph_m1) + mod2 * math.sin(ph_m2)) * env
                    left[idx] += s * gl
                    right[idx] += s * gr

    # Subtle deep orbital heartbeat pulse (bars 4..18, every 2 bars on beat 0)
    hb_len = int(0.52 * SR)
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        if 4 <= b_mod <= 18 and b_mod % 2 == 0:
            pos = int(round(bar_i * bar_s * SR))
            ph = 0.0
            for j in range(hb_len):
                idx = pos + j
                if idx >= total_frames:
                    break
                t_j = j * inv_sr
                f_inst = 42.0 + 38.0 * math.exp(-t_j / 0.045)
                ph += TWO_PI * f_inst * inv_sr
                v = math.sin(ph) * min(1.0, t_j / 0.015) * math.exp(-t_j / 0.18) * 0.13
                left[idx] += v
                right[idx] += v

    # Slow warm horizon swells (bars 7, 15)
    swell_len = int(5.4 * SR)
    for s_bar in (6, 14):
        pos = int(round(s_bar * bar_s * SR))
        f_sw = midi_to_hz(38)  # D2
        for j in range(swell_len):
            idx = pos + j
            if idx >= total_frames:
                break
            u = j / swell_len
            env = math.sin(math.pi * u) ** 2.1
            t_j = j * inv_sr
            s = (
                math.sin(TWO_PI * f_sw * t_j) * 0.50
                + math.sin(TWO_PI * f_sw * 1.498 * t_j) * 0.32
                + math.sin(TWO_PI * f_sw * 2.005 * t_j) * 0.16
            ) * env * 0.11
            left[idx] += s * 0.94
            right[idx] += s * 1.06

    inter = array.array("d", [0.0] * (total_frames * 2))
    for i in range(total_frames):
        inter[2 * i] = tanh_clip(left[i] * 0.92, 1.28)
        inter[2 * i + 1] = tanh_clip(right[i] * 0.92, 1.28)

    af_master = ",".join([
        "highpass=f=28",
        "equalizer=f=80:t=q:w=1.0:g=1.6",
        "equalizer=f=280:t=q:w=1.3:g=-2.0",
        "equalizer=f=3600:t=q:w=1.4:g=-1.4",
        "equalizer=f=7600:t=q:w=1.1:g=1.8",
        "lowpass=f=13500",
        "aecho=0.82:0.78:410|682|1023:0.28|0.21|0.14",
        "chorus=0.52:0.86:44|61:0.28|0.20:0.24|0.31:1.6|1.2",
        "acompressor=threshold=-16dB:ratio=2.2:attack=28:release=240:makeup=2.0",
        "alimiter=limit=-3.2dB:attack=5:release=90:level=false",
    ])
    encode_seamless_vorbis_loop(
        inter,
        loop_frames=loop_frames,
        crossfade_s=bar_s,
        af_master=af_master,
        out_ogg=out_ogg,
        initial_target_db=-3.8,
        seam_blend_s=0.014,
        vorbis_q="5",
    )


# ---------------------------------------------------------------------------
# CY-05 [2/8] BGM: bgm_industrial_calm.ogg (60.0s, 96 BPM, 24 bars, Cyber Groove)
# ---------------------------------------------------------------------------

def build_cyber_bgm_industrial_calm(out_ogg: Path) -> None:
    print("  [2/8] Synthesizing bgm_industrial_calm.ogg (60.0s, 96 BPM, tactical cyber groove)...")
    rng = random.Random(202612)
    bar_s = 2.5
    beat_s = 0.625
    loop_bars = 24                # 24 * 2.5 = 60.000s EXACT
    tail_bars = 4
    total_bars = loop_bars + tail_bars
    loop_frames = int(round(loop_bars * bar_s * SR))
    total_frames = int(round(total_bars * bar_s * SR))
    loop_s = loop_bars * bar_s
    inv_sr = 1.0 / SR

    tbl_n = 4096
    mask = tbl_n - 1
    sin_tbl = [math.sin(TWO_PI * i / tbl_n) for i in range(tbl_n)]
    saw_tbl = make_bandlimited_saw_table(tbl_n, harmonics=9)
    tri_tbl = make_tri_table(tbl_n)

    # Modern Tactical Cyber chord progression (D Dorian, 6 x 4-bar phrases)
    progression = [
        (38, [50, 53, 57, 60, 64], [50, 57, 60, 64, 69]),  # Dm9
        (36, [48, 52, 55, 57, 62], [48, 55, 57, 62, 67]),  # C6/9
        (34, [46, 50, 53, 57, 62], [46, 53, 57, 62, 65]),  # Bbmaj9
        (31, [43, 46, 50, 53, 62], [43, 50, 53, 57, 62]),  # Gm9
        (33, [45, 48, 52, 55, 62], [45, 52, 55, 59, 64]),  # Am9
        (38, [50, 53, 57, 62, 64], [50, 55, 57, 60, 64]),  # Dm11 -> smooth wrap
    ]

    # Circular atmospheric bed
    air_base = make_circular_pink_noise(loop_frames, rng)
    air_lo = make_biquad_bandpass(air_base, 196.0, 4.5, SR, circular=True)
    air_mid = make_biquad_bandpass(air_base, 440.0, 5.2, SR, circular=True)
    air_hi = make_biquad_bandpass(air_base, 1760.0, 5.5, SR, circular=True)

    left = array.array("d", [0.0] * total_frames)
    right = array.array("d", [0.0] * total_frames)

    # Layer 1: Lush filtered industrial synth bed + sub foundation
    blk = 256
    pad_ph_l = [0.0] * 5
    pad_ph_r = [0.0] * 5
    pad_lp1_l = pad_lp2_l = pad_lp1_r = pad_lp2_r = 0.0
    sub_ph = 0.0
    cur_bass_hz = midi_to_hz(progression[0][0])
    cur_pad_hz = [midi_to_hz(m) for m in progression[0][1]]
    phrase_s = 4.0 * bar_s  # 10.0s

    for start in range(0, total_frames, blk):
        end = min(total_frames, start + blk)
        t_mid = (start + 0.5 * (end - start)) * inv_sr
        t_mod = t_mid % loop_s
        cyc = t_mod / loop_s
        p_idx = int(t_mod / phrase_s) % len(progression)
        bass_m, pad_midis, _ = progression[p_idx]

        cur_bass_hz += (midi_to_hz(bass_m) - cur_bass_hz) * 0.052
        for vi in range(5):
            cur_pad_hz[vi] += (midi_to_hz(pad_midis[vi]) - cur_pad_hz[vi]) * 0.036

        # Slow breathing lowpass (subtle harmonic drift across 60s)
        cutoff = 420.0 + 340.0 * (0.5 + 0.5 * math.sin(TWO_PI * cyc * 3.0 - 0.5)) + 110.0 * math.sin(TWO_PI * cyc * 6.0)
        lp_a = (TWO_PI * cutoff * inv_sr) / (1.0 + TWO_PI * cutoff * inv_sr)
        # Subtle sidechain-style pulse at quarter-note beats (2 beats per half bar)
        beat_phase = (t_mod % beat_s) / beat_s
        pump = 0.80 + 0.20 * min(1.0, beat_phase * 2.8)
        pad_sw = (0.76 + 0.24 * math.sin(math.pi * ((t_mod % phrase_s) / phrase_s))) * pump
        air_sw_l = 0.60 + 0.40 * math.sin(TWO_PI * cyc * 2.0)
        air_sw_r = 0.60 + 0.40 * math.sin(TWO_PI * cyc * 2.0 + 1.6)

        d_sub = cur_bass_hz * tbl_n * inv_sr
        d_pl = [hz * 0.9960 * tbl_n * inv_sr for hz in cur_pad_hz]
        d_pr = [hz * 1.0041 * tbl_n * inv_sr for hz in cur_pad_hz]

        for i in range(start, end):
            sub_v = (sin_tbl[int(sub_ph) & mask] * 0.16 + tri_tbl[int(sub_ph) & mask] * 0.05) * pump
            sub_ph += d_sub

            pl = pr = 0.0
            for vi in range(5):
                pl += saw_tbl[int(pad_ph_l[vi]) & mask]
                pr += saw_tbl[int(pad_ph_r[vi]) & mask]
                pad_ph_l[vi] += d_pl[vi]
                pad_ph_r[vi] += d_pr[vi]
            pl *= 0.062 * pad_sw
            pr *= 0.062 * pad_sw

            pad_lp1_l += lp_a * (pl - pad_lp1_l)
            pad_lp2_l += lp_a * (pad_lp1_l - pad_lp2_l)
            pad_lp1_r += lp_a * (pr - pad_lp1_r)
            pad_lp2_r += lp_a * (pad_lp1_r - pad_lp2_r)

            ai = i % loop_frames
            a_l = air_lo[ai] * 0.24 * air_sw_l + air_mid[ai] * 0.16 * air_sw_r + air_hi[ai] * 0.06
            a_r = air_lo[ai] * 0.22 * air_sw_r + air_mid[ai] * 0.18 * air_sw_l + air_hi[(ai + 4410) % loop_frames] * 0.06

            left[i] = sub_v + pad_lp2_l + a_l
            right[i] = sub_v + pad_lp2_r + a_r

    # Layer 2: Warm analog bassline (syncopated sleek cyber 8th-note groove)
    bass_pattern = [
        # (eighth_step 0..7, semi_offset, dur_beats, vel)
        (0, 0, 0.72, 0.24),
        (2, 0, 0.42, 0.16),
        (3, 12, 0.38, 0.13),
        (4, 0, 0.65, 0.21),
        (6, 7, 0.42, 0.15),
        (7, 0, 0.36, 0.14),
    ]
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        p_idx = (b_mod // 4) % len(progression)
        root_m = progression[p_idx][0]
        # Build gently: sparser bars 0-1, fuller groove bars 2-22
        if b_mod < 2:
            steps = [bass_pattern[0], bass_pattern[4]]
        elif b_mod >= 22:
            steps = [bass_pattern[0], bass_pattern[2], bass_pattern[4]]
        else:
            steps = bass_pattern
        # Subtle filter brightness drift
        filt_base = 290.0 + 260.0 * (0.5 + 0.5 * math.sin(TWO_PI * (b_mod / loop_bars) * 2.0 - 0.8))

        for step, semi, dur_b, vel in steps:
            pos = int(round((bar_i * bar_s + step * 0.5 * beat_s) * SR))
            n_len = int(round(dur_b * beat_s * SR))
            hz = midi_to_hz(root_m + semi)
            ph = 0.0
            lp = 0.0
            for j in range(n_len):
                idx = pos + j
                if idx >= total_frames:
                    break
                t_j = j * inv_sr
                att = min(1.0, t_j / 0.005)
                env = att * math.exp(-t_j / (dur_b * beat_s * 0.62))
                raw = (
                    saw_tbl[int(ph) & mask] * 0.52
                    + sin_tbl[int(ph) & mask] * 0.48
                    + tri_tbl[int(ph * 0.5) & mask] * 0.25
                )
                ph += hz * tbl_n * inv_sr
                cf = filt_base + 780.0 * math.exp(-t_j / 0.075)
                a = (TWO_PI * cf * inv_sr) / (1.0 + TWO_PI * cf * inv_sr)
                lp += a * (raw - lp)
                v = lp * env * vel
                left[idx] += v
                right[idx] += v

    # Layer 3: Restrained tight tactical percussion (soft kick + crisp micro-ticks + muted rim detent)
    kick_len = int(0.24 * SR)
    tick_len = int(0.042 * SR)
    tick_noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(tick_len)])
    tick_hi = make_biquad_bandpass(tick_noise, 5200.0, 2.2, SR)
    rim_len = int(0.055 * SR)
    rim_noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(rim_len)])
    rim_bp = make_biquad_bandpass(rim_noise, 1950.0, 2.6, SR)

    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        # Clean tight muted kick on beats 0 and 2 (bar 0..23)
        k_beats = [0.0, 2.0] if b_mod >= 2 else [0.0]
        if 8 <= b_mod <= 19 and b_mod % 2 == 1:
            k_beats.append(3.5)
        for kb in k_beats:
            pos = int(round((bar_i * bar_s + kb * beat_s) * SR))
            ph = 0.0
            k_vel = 0.22 if kb in (0.0, 2.0) else 0.12
            for j in range(kick_len):
                idx = pos + j
                if idx >= total_frames:
                    break
                t_j = j * inv_sr
                f_inst = 48.0 + 72.0 * math.exp(-t_j / 0.024)
                ph += TWO_PI * f_inst * inv_sr
                v = math.sin(ph) * math.exp(-t_j / 0.068) * k_vel
                left[idx] += v
                right[idx] += v

        # Restrained tight crisp hi-hat / servo micro-ticks (8th/16th pocket)
        if 1 <= b_mod <= 23:
            for e_i in range(8):
                # Subtle dynamic groove pattern
                vel = 0.055 if e_i % 2 == 1 else 0.028
                if b_mod < 4 and e_i % 2 == 0:
                    continue
                pan = -0.35 if e_i % 2 == 0 else 0.35
                pos = int(round((bar_i * bar_s + e_i * 0.5 * beat_s) * SR))
                gl = vel * (1.0 - pan * 0.48)
                gr = vel * (1.0 + pan * 0.48)
                for j in range(tick_len):
                    idx = pos + j
                    if idx >= total_frames:
                        break
                    s = tick_hi[j] * math.exp(-j / (0.008 * SR))
                    left[idx] += s * gl
                    right[idx] += s * gr

        # Muted metallic rim detent on beat 1 & 3 (bars 4..20)
        if 4 <= b_mod <= 20:
            for rb, vel, pan in [(1.0, 0.058, 0.18), (3.0, 0.052, -0.18)]:
                pos = int(round((bar_i * bar_s + rb * beat_s) * SR))
                gl = vel * (1.0 - pan * 0.45)
                gr = vel * (1.0 + pan * 0.45)
                for j in range(rim_len):
                    idx = pos + j
                    if idx >= total_frames:
                        break
                    t_j = j * inv_sr
                    s = (rim_bp[j] * 0.65 + math.sin(TWO_PI * 1420.0 * t_j) * 0.25 + math.sin(TWO_PI * 760.0 * t_j) * 0.20) * math.exp(-t_j / 0.011)
                    left[idx] += s * gl
                    right[idx] += s * gr

    # Layer 4: Tight filtered arpeggiated cyber pulse (8th notes with evolving pattern)
    arp_orders = [0, 2, 1, 3, 2, 4, 3, 1]
    arp_len = int(0.46 * SR)
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        if b_mod < 2 or b_mod > 22:
            continue
        p_idx = (b_mod // 4) % len(progression)
        arp_notes = progression[p_idx][2]
        # Dynamic volume arc across the 60s track
        sec_gain = 0.075 + 0.045 * math.sin(math.pi * (b_mod / 23.0))
        for step in range(8):
            if b_mod in (2, 3, 21, 22) and step % 2 == 1:
                continue
            note_m = arp_notes[arp_orders[step] % len(arp_notes)] + (12 if step == 5 and b_mod % 2 == 0 else 0)
            f0 = midi_to_hz(note_m)
            pan = -0.45 + 0.90 * ((step % 4) / 3.0)
            gl = sec_gain * (0.75 + 0.25 * ((step + 1) % 2)) * math.cos((pan + 1.0) * math.pi * 0.25)
            gr = sec_gain * (0.75 + 0.25 * ((step + 1) % 2)) * math.sin((pan + 1.0) * math.pi * 0.25)
            pos = int(round((bar_i * bar_s + step * 0.5 * beat_s) * SR))
            ph_c = ph_m = 0.0
            lp = 0.0
            for j in range(arp_len):
                idx = pos + j
                if idx >= total_frames:
                    break
                t_j = j * inv_sr
                env = min(1.0, t_j / 0.004) * math.exp(-t_j / 0.145)
                mod = 1.45 * math.exp(-t_j / 0.065)
                ph_c += TWO_PI * f0 * inv_sr
                ph_m += TWO_PI * (f0 * 2.0) * inv_sr
                raw = math.sin(ph_c + mod * math.sin(ph_m)) * 0.72 + math.sin(ph_c * 0.5) * 0.28
                cf = 520.0 + 1350.0 * math.exp(-t_j / 0.055)
                a = (TWO_PI * cf * inv_sr) / (1.0 + TWO_PI * cf * inv_sr)
                lp += a * (raw - lp)
                left[idx] += lp * env * gl
                right[idx] += lp * env * gr

    # Subtle crystalline phrase accent chord at bar 0, 8, 16
    acc_len = int(2.6 * SR)
    for a_bar in (0, 8, 16):
        p_idx = (a_bar // 4) % len(progression)
        notes = progression[p_idx][2][:3]
        pos = int(round(a_bar * bar_s * SR))
        for ni, nm in enumerate(notes):
            f0 = midi_to_hz(nm + 12)
            pan = -0.35 + 0.35 * ni
            gl = 0.045 * math.cos((pan + 1.0) * math.pi * 0.25)
            gr = 0.045 * math.sin((pan + 1.0) * math.pi * 0.25)
            ph = 0.0
            for j in range(acc_len):
                idx = pos + j
                if idx >= total_frames:
                    break
                t_j = j * inv_sr
                env = min(1.0, t_j / 0.025) * math.exp(-t_j / 0.85)
                ph += TWO_PI * f0 * inv_sr
                s = math.sin(ph) * env
                left[idx] += s * gl
                right[idx] += s * gr

    inter = array.array("d", [0.0] * (total_frames * 2))
    for i in range(total_frames):
        inter[2 * i] = tanh_clip(left[i] * 0.90, 1.32)
        inter[2 * i + 1] = tanh_clip(right[i] * 0.90, 1.32)

    af_master = ",".join([
        "highpass=f=30",
        "equalizer=f=88:t=q:w=1.2:g=1.6",
        "equalizer=f=320:t=q:w=1.3:g=-1.6",
        "equalizer=f=3100:t=q:w=1.4:g=-1.8",
        "equalizer=f=8500:t=q:w=1.2:g=1.2",
        "lowpass=f=13000",
        "aecho=0.84:0.74:187|375|562:0.20|0.15|0.09",
        "chorus=0.45:0.86:38|52:0.24|0.18:0.22|0.29:1.4|1.1",
        "acompressor=threshold=-16dB:ratio=2.4:attack=22:release=180:makeup=2.2",
        "alimiter=limit=-3.2dB:attack=5:release=80:level=false",
    ])
    encode_seamless_vorbis_loop(
        inter,
        loop_frames=loop_frames,
        crossfade_s=bar_s,
        af_master=af_master,
        out_ogg=out_ogg,
        initial_target_db=-3.8,
        seam_blend_s=0.012,
        vorbis_q="5",
    )


# ---------------------------------------------------------------------------
# CY-05 [3/8] SFX: ui_hover.wav (~35ms ultra-subtle glassy micro-tick)
# ---------------------------------------------------------------------------

def build_cyber_ui_hover(out_wav: Path) -> None:
    print("  [3/8] Synthesizing ui_hover.wav (~35ms glassy micro-tick)...")
    rng = random.Random(202613)
    dur = 0.035
    n = int(round(dur * SR))
    raw_noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    brush = one_pole_hp(raw_noise, 4300.0, SR)
    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    ph1 = ph2 = ph_b = 0.0
    for i in range(n):
        t = i * inv_sr
        att = min(1.0, t / 0.0012)
        air = brush[i] * math.exp(-t / 0.0018) * 0.42
        ph1 += TWO_PI * 2480.0 * inv_sr
        ph2 += TWO_PI * 3720.0 * inv_sr
        glass = (math.sin(ph1) * 0.58 + math.sin(ph2) * 0.24) * att * math.exp(-t / 0.0068)
        ph_b += TWO_PI * 980.0 * inv_sr
        body = math.sin(ph_b) * math.exp(-t / 0.0032) * 0.30
        out[i] = tanh_clip(air + glass + body, 1.15)

    with tempfile.TemporaryDirectory() as td:
        rw = Path(td) / "raw.wav"
        write_wav_f32_to_i16(rw, out, 1, SR)
        af = "highpass=f=420,equalizer=f=2800:t=q:w=1.6:g=2.0,atrim=0:0.035"
        ffmpeg_master_wav(rw, out_wav, af, target_peak_dbfs=-8.5, fade_out_s=0.008)


# ---------------------------------------------------------------------------
# CY-05 [4/8] SFX: ui_click.wav (~55ms holographic tactile detent + metal snap)
# ---------------------------------------------------------------------------

def build_cyber_ui_click(out_wav: Path) -> None:
    print("  [4/8] Synthesizing ui_click.wav (~55ms holographic detent + metal snap)...")
    rng = random.Random(202614)
    dur = 0.055
    n = int(round(dur * SR))
    raw_noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    snap_bp = make_biquad_bandpass(raw_noise, 3600.0, 1.7, SR)
    tick_hp = one_pole_hp(raw_noise, 2400.0, SR)

    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    ph_body = ph_holo = ph_m1 = 0.0
    latch_i = int(round(0.015 * SR))

    for i in range(n):
        t = i * inv_sr
        # Crisp tactile snap
        snap = (snap_bp[i] * 0.85 + tick_hp[i] * 0.50) * math.exp(-t / 0.0020)
        # Muted titanium housing detent (540 -> 260 Hz)
        f_body = 260.0 + 280.0 * math.exp(-t / 0.0040)
        ph_body += TWO_PI * f_body * inv_sr
        body = math.sin(ph_body) * math.exp(-t / 0.0072) * 0.72
        # Tight holographic glassy chime accent (1420 -> 1980 Hz quick zip)
        f_holo = 1980.0 - 560.0 * math.exp(-t / 0.0045)
        ph_holo += TWO_PI * f_holo * inv_sr
        holo = math.sin(ph_holo) * min(1.0, t / 0.001) * math.exp(-t / 0.0095) * 0.42
        # Damped steel harmonic ping
        ph_m1 += TWO_PI * 2940.0 * inv_sr
        metal = math.sin(ph_m1) * math.exp(-t / 0.0048) * 0.14
        # Tiny secondary latch echo at +15ms
        latch = 0.0
        if i >= latch_i:
            tl = (i - latch_i) * inv_sr
            latch = (snap_bp[i] * 0.28 + math.sin(TWO_PI * 1660.0 * tl) * 0.12) * math.exp(-tl / 0.0024)
        out[i] = tanh_clip(snap + body + holo + metal + latch, 1.38)

    with tempfile.TemporaryDirectory() as td:
        rw = Path(td) / "raw.wav"
        write_wav_f32_to_i16(rw, out, 1, SR)
        af = "highpass=f=180,equalizer=f=2400:t=q:w=1.5:g=2.2,equalizer=f=420:t=q:w=1.3:g=1.4,atrim=0:0.055"
        ffmpeg_master_wav(rw, out_wav, af, target_peak_dbfs=-4.2, fade_out_s=0.007)


# ---------------------------------------------------------------------------
# CY-05 [5/8] SFX: build_place.wav (~260ms magnetic lock engagement)
# ---------------------------------------------------------------------------

def build_cyber_build_place(out_wav: Path) -> None:
    print("  [5/8] Synthesizing build_place.wav (~260ms magnetic lock engagement)...")
    rng = random.Random(202615)
    dur = 0.260
    n = int(round(dur * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    hiss_hi = make_biquad_bandpass(noise, 3400.0, 1.6, SR)
    hiss_lo = make_biquad_bandpass(noise, 1300.0, 1.3, SR)

    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    ph_sub = ph_c1 = ph_c2 = ph_c3 = ph_srv = ph_srv_m = ph_lock = 0.0
    latch_i = int(round(0.058 * SR))
    servo_start = int(round(0.040 * SR))
    lock_i = int(round(0.165 * SR))

    for i in range(n):
        t = i * inv_sr
        # Deep magnetic mass thump (155 -> 44 Hz)
        f_sub = 44.0 + 111.0 * math.exp(-t / 0.030)
        ph_sub += TWO_PI * f_sub * inv_sr
        sub = math.sin(ph_sub) * math.exp(-t / 0.064) * 0.96

        # Solid deck chassis seating modes
        ph_c1 += TWO_PI * 212.0 * inv_sr
        ph_c2 += TWO_PI * 356.0 * inv_sr
        ph_c3 += TWO_PI * 618.0 * inv_sr
        chassis = (math.sin(ph_c1) * 0.34 + math.sin(ph_c2) * 0.22 + math.sin(ph_c3) * 0.14) * math.exp(-t / 0.044)

        # Initial contact snap
        clank = (hiss_lo[i] * 0.50 + math.sin(TWO_PI * 980.0 * t) * 0.20 + math.sin(TWO_PI * 2260.0 * t) * 0.12) * math.exp(-t / 0.010)

        # Crisp titanium latch bolt at +58ms
        latch = 0.0
        if i >= latch_i:
            tl = (i - latch_i) * inv_sr
            latch = (
                math.sin(TWO_PI * 920.0 * tl + 1.5 * math.sin(TWO_PI * 1840.0 * tl)) * 0.26
                + math.sin(TWO_PI * 2310.0 * tl) * 0.14
                + hiss_hi[i] * 0.36
            ) * math.exp(-tl / 0.014)

        # Brief ascending electromagnetic servo-charge sweep (40..175ms)
        servo = 0.0
        if servo_start <= i < int(0.185 * SR):
            ts = (i - servo_start) * inv_sr
            u = clamp(ts / 0.130, 0.0, 1.0)
            f_srv = 220.0 + 660.0 * (u ** 1.45)
            ph_srv += TWO_PI * f_srv * inv_sr
            ph_srv_m += TWO_PI * (f_srv * 2.0) * inv_sr
            env_s = math.sin(math.pi * clamp(ts / 0.145, 0.0, 1.0)) ** 0.85
            servo = math.sin(ph_srv + 0.55 * math.sin(ph_srv_m)) * env_s * 0.24

        # Subtle glassy magnetic lock chime at +165ms (D6 harmonic confirm)
        lock = 0.0
        if i >= lock_i:
            tk = (i - lock_i) * inv_sr
            ph_lock += TWO_PI * 1174.66 * inv_sr
            lock = (math.sin(ph_lock) * 0.7 + math.sin(ph_lock * 1.5) * 0.2) * min(1.0, tk / 0.003) * math.exp(-tk / 0.036) * 0.22

        # Controlled pneumatic vent hiss
        pneum = 0.0
        if t >= 0.020:
            th = t - 0.020
            env_p = min(1.0, th / 0.010) * math.exp(-th / 0.062)
            pneum = (hiss_hi[i] * 0.45 + hiss_lo[i] * 0.55) * env_p * 0.18

        out[i] = tanh_clip(sub + chassis + clank + latch + servo + lock + pneum, 1.58)

    with tempfile.TemporaryDirectory() as td:
        rw = Path(td) / "raw.wav"
        write_wav_f32_to_i16(rw, out, 1, SR)
        af = ",".join([
            "highpass=f=36",
            "equalizer=f=88:t=q:w=1.2:g=2.2",
            "equalizer=f=1900:t=q:w=1.5:g=1.6",
            "aecho=0.88:0.74:15|29:0.14|0.08",
            "acompressor=threshold=-14dB:ratio=2.8:attack=4:release=90:makeup=2.0",
            "atrim=0:0.260",
        ])
        ffmpeg_master_wav(rw, out_wav, af, target_peak_dbfs=-3.6, fade_out_s=0.018)


# ---------------------------------------------------------------------------
# CY-05 [6/8] SFX: drill_hum_loop.wav (3.000s rotary core + rock-laser cav.)
# ---------------------------------------------------------------------------

def build_cyber_drill_hum_loop(out_wav: Path) -> None:
    print("  [6/8] Synthesizing drill_hum_loop.wav (3.000s rotary core + rock-laser cavitation)...")
    rng = random.Random(202616)
    loop_s = 3.0
    loop_frames = int(round(loop_s * SR))  # 132,300 exact
    xf_frames = int(round(0.090 * SR))
    total_frames = loop_frames * 2 + xf_frames

    base_n = make_circular_pink_noise(loop_frames, rng)
    cav_lo = make_biquad_bandpass(base_n, 320.0, 2.2, SR, circular=True)
    cav_mid = make_biquad_bandpass(base_n, 1080.0, 2.8, SR, circular=True)
    cav_hi = make_biquad_bandpass(base_n, 2650.0, 3.2, SR, circular=True)

    inv_sr = 1.0 / SR
    out = array.array("d", [0.0] * total_frames)

    # All tonal frequencies are exact integer multiples of 1/3 Hz over 3.0s!
    # 48 Hz (144 cyc), 96 Hz (288), 144 Hz (432), 192.333 Hz (577), 288 Hz (864), 384 Hz (1152), 576 Hz (1728)
    for i in range(total_frames):
        li = i % loop_frames
        t = li * inv_sr
        rotor_lfo = 0.74 + 0.26 * math.sin(TWO_PI * 4.0 * t)
        cav_pulse = 0.62 + 0.38 * (0.5 + 0.5 * math.sin(TWO_PI * 6.0 * t + 0.4))
        sizzle_mod = 0.48 + 0.52 * (0.5 + 0.5 * math.sin(TWO_PI * 12.0 * t - 0.5))
        drift = 0.93 + 0.07 * math.sin(TWO_PI * (1.0 / 3.0) * t)

        # Sleek electro-mechanical rotary core hum
        sub = math.sin(TWO_PI * 48.0 * t) * 0.30
        core = math.sin(TWO_PI * 96.0 * t) * 0.28 + math.sin(TWO_PI * 144.0 * t + 0.3) * 0.14
        servo = tanh_clip(
            math.sin(TWO_PI * (577.0 / 3.0) * t) * 0.36
            + math.sin(TWO_PI * 288.0 * t) * 0.24
            + math.sin(TWO_PI * 96.0 * t) * 0.26,
            1.65,
        ) * 0.20 * rotor_lfo
        # Subtle clean turbine harmonic shimmer (sleek cyber whine, restrained)
        turbine = (
            math.sin(TWO_PI * 384.0 * t + 0.45 * math.sin(TWO_PI * 4.0 * t)) * 0.065
            + math.sin(TWO_PI * 576.0 * t) * 0.032
        ) * (0.70 + 0.30 * math.sin(TWO_PI * 2.0 * t))

        # Filtered rock-laser cavitation texture (smooth pulsing ablation)
        cav = (
            cav_lo[li] * 0.68 * rotor_lfo
            + cav_mid[li] * 0.72 * cav_pulse
            + cav_hi[li] * 0.52 * sizzle_mod
        )

        out[i] = tanh_clip((sub + core + servo + turbine + cav) * drift * 0.86, 1.48)

    with tempfile.TemporaryDirectory() as td:
        rw = Path(td) / "raw.wav"
        fx = Path(td) / "fx.wav"
        write_wav_f32_to_i16(rw, out, 1, SR)
        af = ",".join([
            "highpass=f=34",
            "lowpass=f=3400",
            "equalizer=f=96:t=q:w=1.2:g=1.8",
            "equalizer=f=1200:t=q:w=1.5:g=1.8",
            "acompressor=threshold=-16dB:ratio=2.2:attack=16:release=140:makeup=1.6",
        ])
        run_ffmpeg([
            "-i", str(rw),
            "-af", af,
            "-ar", str(SR),
            "-ac", "1",
            "-c:a", "pcm_s16le",
            str(fx),
        ])
        fx_s, _, _ = read_wav_i16(fx)
        second = fold_seamless_loop(fx_s[loop_frames:], loop_frames, xf_frames, 1)
        seam_n = int(0.006 * SR)
        for i in range(seam_n):
            t = i / seam_n
            a = second[i]
            b = second[loop_frames - 1 - i]
            avg = 0.5 * (a + b)
            second[i] = a * t + avg * (1.0 - t)
            second[loop_frames - 1 - i] = b * t + avg * (1.0 - t)
        second = remove_dc(second, 1)
        second = normalize_peak(second, -5.6)
        write_wav_f32_to_i16(out_wav, second, 1, SR)


# ---------------------------------------------------------------------------
# CY-05 [7/8] SFX: turret_w1_fire.wav (~190ms cyber pulse-autocannon)
# ---------------------------------------------------------------------------

def build_cyber_turret_w1_fire(out_wav: Path) -> None:
    print("  [7/8] Synthesizing turret_w1_fire.wav (~190ms cyber pulse-autocannon)...")
    rng = random.Random(202617)
    dur = 0.190
    n = int(round(dur * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    crack_hi = one_pole_hp(noise, 2700.0, SR)
    plasma_mid = make_biquad_bandpass(noise, 1350.0, 1.1, SR)
    plasma_lo = make_biquad_bandpass(noise, 460.0, 1.1, SR)

    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    ph_thump = ph_snap = ph_plas = ph_ring = 0.0
    bolt_i = int(round(0.088 * SR))

    for i in range(n):
        t = i * inv_sr
        # Tight magnetic rail snap (0..10ms)
        ph_snap += TWO_PI * (1850.0 * math.exp(-t / 0.008) + 420.0) * inv_sr
        mag_snap = (
            crack_hi[i] * math.exp(-t / 0.0052) * 1.15
            + math.sin(ph_snap + 1.2 * math.sin(ph_snap * 2.0)) * math.exp(-t / 0.0078) * 0.42
        )

        # Short low-end chest thump (195 -> 50 Hz)
        f_thump = 50.0 + 145.0 * math.exp(-t / 0.016)
        ph_thump += TWO_PI * f_thump * inv_sr
        thump = math.sin(ph_thump) * math.exp(-t / 0.034) * 1.02

        # Controlled filtered plasma crack sweep (no cheap sawtooth laser!)
        prog = clamp(t / 0.065, 0.0, 1.0)
        f_plas = 580.0 + 1250.0 * math.exp(-t / 0.014)
        ph_plas += TWO_PI * f_plas * inv_sr
        plasma = (
            plasma_mid[i] * (1.0 - 0.55 * prog) * math.exp(-t / 0.030) * 0.80
            + plasma_lo[i] * math.exp(-t / 0.044) * 0.72
            + math.sin(ph_plas) * math.exp(-t / 0.019) * 0.24
        )

        # Titanium barrel shimmer resonance
        ph_ring += TWO_PI * 1120.0 * inv_sr
        ring = math.sin(ph_ring) * math.exp(-t / 0.018) * 0.14

        # Subtle electromagnetic bolt reset at +88ms
        bolt = 0.0
        if i >= bolt_i:
            tb = (i - bolt_i) * inv_sr
            bolt = (
                math.sin(TWO_PI * 1480.0 * tb) * 0.14
                + math.sin(TWO_PI * 2680.0 * tb) * 0.08
                + crack_hi[i] * 0.24
            ) * math.exp(-tb / 0.007)

        out[i] = tanh_clip(mag_snap + thump + plasma + ring + bolt, 1.85)

    with tempfile.TemporaryDirectory() as td:
        rw = Path(td) / "raw.wav"
        write_wav_f32_to_i16(rw, out, 1, SR)
        af = ",".join([
            "highpass=f=44",
            "lowpass=f=10500",
            "equalizer=f=120:t=q:w=1.2:g=2.8",
            "equalizer=f=2600:t=q:w=1.4:g=1.6",
            "aecho=0.84:0.65:15|30:0.15|0.08",
            "acompressor=threshold=-15dB:ratio=3.2:attack=2:release=70:makeup=2.4",
            "atrim=0:0.190",
        ])
        ffmpeg_master_wav(rw, out_wav, af, target_peak_dbfs=-3.6, fade_out_s=0.018)


# ---------------------------------------------------------------------------
# CY-05 [8/8] SFX: enemy_death_small.wav (~380ms obsidian shatter + glitch + implosion)
# ---------------------------------------------------------------------------

def build_cyber_enemy_death_small(out_wav: Path) -> None:
    print("  [8/8] Synthesizing enemy_death_small.wav (~380ms obsidian shatter + glitch + implosion)...")
    rng = random.Random(202618)
    dur = 0.380
    n = int(round(dur * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    shard_hi = one_pole_hp(noise, 3400.0, SR)
    mid_n = make_biquad_bandpass(noise, 1300.0, 0.9, SR)
    lo_n = make_biquad_bandpass(noise, 280.0, 0.95, SR)

    # Short glitchy stepped-static burst (18..112ms), filtered so sleek & cyber
    glitch_raw = array.array("d", [0.0] * n)
    g_start = int(0.018 * SR)
    g_end = int(0.112 * SR)
    hold_val = 0.0
    hold_left = 0
    for i in range(g_start, g_end):
        if hold_left <= 0:
            hold_val = rng.uniform(-1.0, 1.0)
            hold_left = rng.randint(6, 15)
        hold_left -= 1
        glitch_raw[i] = hold_val
    glitch_bp = make_biquad_bandpass(glitch_raw, 2200.0, 1.2, SR)

    crack_times = [0.0, 0.005, 0.012, 0.020, 0.031, 0.046]
    obsidian_shards = [
        (0.042, 2480.0, 0.22, 0.012),
        (0.068, 3620.0, 0.16, 0.010),
        (0.095, 1980.0, 0.18, 0.014),
        (0.128, 4120.0, 0.12, 0.009),
        (0.162, 2840.0, 0.14, 0.013),
        (0.204, 3360.0, 0.09, 0.011),
        (0.252, 2220.0, 0.08, 0.010),
    ]

    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    ph_boom = ph_suck = 0.0

    for i in range(n):
        t = i * inv_sr
        # Obsidian armor shatter cracks (brittle glass-ceramic)
        shatter = 0.0
        for ct in crack_times:
            if t >= ct:
                tc = t - ct
                if tc < 0.016:
                    shatter += (shard_hi[i] * 0.55 + math.sin(TWO_PI * 3180.0 * tc) * 0.18) * math.exp(-tc / 0.0028)

        # Short glitchy static burst
        glitch = 0.0
        if g_start <= i < g_end:
            tg = (i - g_start) * inv_sr
            env_g = math.sin(math.pi * clamp(tg / 0.094, 0.0, 1.0)) ** 0.7
            glitch = glitch_bp[i] * env_g * 0.42

        # Controlled mid-vacuum suck snapping into deep implosion boom
        f_suck = 140.0 + 780.0 * math.exp(-t / 0.055)
        ph_suck += TWO_PI * f_suck * inv_sr
        suck_env = min(1.0, t / 0.022) * math.exp(-t / 0.095)
        implo_mid = (mid_n[i] * 0.55 + math.sin(ph_suck) * 0.20) * suck_env

        f_boom = 34.0 + 96.0 * math.exp(-t / 0.045)
        ph_boom += TWO_PI * f_boom * inv_sr
        boom_att = min(1.0, t / 0.014)
        boom = (math.sin(ph_boom) * 0.92 + lo_n[i] * 0.62) * boom_att * math.exp(-t / 0.118)

        # Obsidian / metal scatter tings
        shards = 0.0
        for dt_s, f_d, amp, tau in obsidian_shards:
            if t >= dt_s:
                td = t - dt_s
                if td < tau * 5.0:
                    shards += (math.sin(TWO_PI * f_d * td) * 0.62 + math.sin(TWO_PI * f_d * 1.47 * td) * 0.38) * amp * math.exp(-td / tau)

        out[i] = tanh_clip(shatter + glitch + implo_mid + boom + shards, 1.72)

    with tempfile.TemporaryDirectory() as td:
        rw = Path(td) / "raw.wav"
        write_wav_f32_to_i16(rw, out, 1, SR)
        af = ",".join([
            "highpass=f=36",
            "lowpass=f=10500",
            "equalizer=f=92:t=q:w=1.2:g=3.2",
            "equalizer=f=2400:t=q:w=1.4:g=1.5",
            "aecho=0.86:0.70:24|52:0.20|0.11",
            "acompressor=threshold=-16dB:ratio=3.0:attack=3:release=115:makeup=2.2",
            "atrim=0:0.380",
        ])
        ffmpeg_master_wav(rw, out_wav, af, target_peak_dbfs=-3.6, fade_out_s=0.032)


def analyze_asset_with_limits(
    rel_path: str,
    expect_ext: str,
    expect_ch: int,
    is_loop: bool,
    max_peak_dbfs: float = MAX_PEAK_DBFS,
    max_loop_delta: float = 0.04,
) -> Dict[str, object]:
    m = analyze_asset(rel_path, expect_ext, expect_ch, is_loop)
    issues: List[str] = []
    ok = True
    if m["sample_rate_hz"] != SR:
        ok = False; issues.append(f"sr={m['sample_rate_hz']}!={SR}")
    if m["channels"] != expect_ch:
        ok = False; issues.append(f"ch={m['channels']}!={expect_ch}")
    if expect_ext == "ogg" and m["codec"] != "vorbis":
        ok = False; issues.append(f"codec={m['codec']}!=vorbis")
    if expect_ext == "wav" and m["codec"] != "pcm_s16le":
        ok = False; issues.append(f"codec={m['codec']}!=pcm_s16le")
    if m["peak_dbfs"] > max_peak_dbfs:
        ok = False; issues.append(f"peak={m['peak_dbfs']:.2f}dBFS>{max_peak_dbfs}")
    if m["clip_count"] > 0:
        ok = False; issues.append(f"clips={m['clip_count']}")
    if is_loop and m["loop_boundary_delta"] is not None and m["loop_boundary_delta"] > max_loop_delta:
        ok = False; issues.append(f"loop_delta={m['loop_boundary_delta']}>{max_loop_delta}")
    m["verified"] = ok
    m["issues"] = issues
    return m


def write_gate0_cyber_manifest(metrics: Dict[str, Dict[str, object]]) -> None:
    manifest = {
        "schema_version": "2.1.0-gate0-cyber",
        "task_id": "CY-05",
        "direction": "Electro-Mechanical Cyber",
        "generator": "tools/audio_forge/build_audio.py --scope gate0_cyber",
        "license": "Original/Self-Authored (100% procedural Python + ffmpeg DSP)",
        "notes": (
            "Wave 1 Gate 0 Electro-Mechanical Cyber audio slice ready for PM merge into assets/MANIFEST.json. "
            "Adds bgm_menu_theme.ogg & upgrades bgm_industrial_calm.ogg (legacy .wav untouched) + 6 hero Cyber SFX WAVs."
        ),
        "legacy_kept_temporarily": [
            "assets/audio/bgm/bgm_menu_theme.wav",
            "assets/audio/bgm/bgm_industrial_calm.wav",
        ],
        "bgm": [
            {
                "id": "bgm_menu_theme",
                "path": "assets/audio/bgm/bgm_menu_theme.ogg",
                "milestone": "M1",
                "bus": "Ambience",
                "loop": True,
                "bpm": 88,
                "key": "D minor / Dorian",
                "format": "ogg_vorbis",
                "license": "Original/Self-Authored",
                "metrics": metrics["bgm_menu_theme"],
            },
            {
                "id": "bgm_industrial_calm",
                "path": "assets/audio/bgm/bgm_industrial_calm.ogg",
                "milestone": "M1",
                "bus": "Ambience",
                "loop": True,
                "bpm": 96,
                "key": "D Dorian",
                "format": "ogg_vorbis",
                "license": "Original/Self-Authored",
                "metrics": metrics["bgm_industrial_calm"],
            },
        ],
        "sfx": [
            {
                "id": "ui_hover",
                "path": "assets/audio/sfx/ui_hover.wav",
                "milestone": "M1",
                "bus": "UI",
                "category": "ui",
                "cooldown_ms": 50,
                "max_polyphony": 2,
                "distance_attenuation_px": 0,
                "loop": False,
                "format": "wav_pcm_s16le",
                "license": "Original/Self-Authored",
                "metrics": metrics["ui_hover"],
            },
            {
                "id": "ui_click",
                "path": "assets/audio/sfx/ui_click.wav",
                "milestone": "M1",
                "bus": "UI",
                "category": "ui",
                "cooldown_ms": 40,
                "max_polyphony": 3,
                "distance_attenuation_px": 0,
                "loop": False,
                "format": "wav_pcm_s16le",
                "license": "Original/Self-Authored",
                "metrics": metrics["ui_click"],
            },
            {
                "id": "build_place",
                "path": "assets/audio/sfx/build_place.wav",
                "milestone": "M1",
                "bus": "SFX",
                "category": "construction",
                "cooldown_ms": 45,
                "max_polyphony": 4,
                "distance_attenuation_px": 1400,
                "loop": False,
                "format": "wav_pcm_s16le",
                "license": "Original/Self-Authored",
                "metrics": metrics["build_place"],
            },
            {
                "id": "drill_hum_loop",
                "path": "assets/audio/sfx/drill_hum_loop.wav",
                "milestone": "M1",
                "bus": "Ambience",
                "category": "machinery_loop",
                "cooldown_ms": 0,
                "max_polyphony": 3,
                "distance_attenuation_px": 950,
                "loop": True,
                "format": "wav_pcm_s16le",
                "license": "Original/Self-Authored",
                "metrics": metrics["drill_hum_loop"],
            },
            {
                "id": "turret_w1_fire",
                "path": "assets/audio/sfx/turret_w1_fire.wav",
                "milestone": "M1",
                "bus": "SFX",
                "category": "weapon",
                "cooldown_ms": 90,
                "max_polyphony": 4,
                "distance_attenuation_px": 1200,
                "loop": False,
                "format": "wav_pcm_s16le",
                "license": "Original/Self-Authored",
                "metrics": metrics["turret_w1_fire"],
            },
            {
                "id": "enemy_death_small",
                "path": "assets/audio/sfx/enemy_death_small.wav",
                "milestone": "M1",
                "bus": "SFX",
                "category": "combat",
                "cooldown_ms": 70,
                "max_polyphony": 5,
                "distance_attenuation_px": 1300,
                "loop": False,
                "format": "wav_pcm_s16le",
                "license": "Original/Self-Authored",
                "metrics": metrics["enemy_death_small"],
            },
        ],
    }
    CYBER_MANIFEST_OUT.parent.mkdir(parents=True, exist_ok=True)
    CYBER_MANIFEST_OUT.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def run_gate0_cyber(verify_only: bool) -> int:
    # (id, rel_path, ext, channels, is_loop, max_peak_dbfs, max_loop_delta)
    targets = [
        ("bgm_menu_theme", "assets/audio/bgm/bgm_menu_theme.ogg", "ogg", 2, True, -3.0, 0.015),
        ("bgm_industrial_calm", "assets/audio/bgm/bgm_industrial_calm.ogg", "ogg", 2, True, -3.0, 0.015),
        ("ui_hover", "assets/audio/sfx/ui_hover.wav", "wav", 1, False, -8.0, 0.0),
        ("ui_click", "assets/audio/sfx/ui_click.wav", "wav", 1, False, -4.0, 0.0),
        ("build_place", "assets/audio/sfx/build_place.wav", "wav", 1, False, -3.5, 0.0),
        ("drill_hum_loop", "assets/audio/sfx/drill_hum_loop.wav", "wav", 1, True, -5.5, 0.01),
        ("turret_w1_fire", "assets/audio/sfx/turret_w1_fire.wav", "wav", 1, False, -3.5, 0.0),
        ("enemy_death_small", "assets/audio/sfx/enemy_death_small.wav", "wav", 1, False, -3.5, 0.0),
    ]

    if not verify_only:
        print("=== Building Gate 0 Electro-Mechanical Cyber Audio (CY-05) ===")
        build_cyber_bgm_menu_theme(ROOT / targets[0][1])
        build_cyber_bgm_industrial_calm(ROOT / targets[1][1])
        build_cyber_ui_hover(ROOT / targets[2][1])
        build_cyber_ui_click(ROOT / targets[3][1])
        build_cyber_build_place(ROOT / targets[4][1])
        build_cyber_drill_hum_loop(ROOT / targets[5][1])
        build_cyber_turret_w1_fire(ROOT / targets[6][1])
        build_cyber_enemy_death_small(ROOT / targets[7][1])

    print("\n=== Verifying Gate 0 Cyber Audio Assets (CY-05) ===")
    metrics: Dict[str, Dict[str, object]] = {}
    all_ok = True
    for aid, rel, ext, ch, is_loop, pk_lim, ld_lim in targets:
        m = analyze_asset_with_limits(rel, ext, ch, is_loop, max_peak_dbfs=pk_lim, max_loop_delta=ld_lim)
        metrics[aid] = m
        status = "PASS" if m["verified"] else f"FAIL ({', '.join(m['issues'])})"
        if not m["verified"]:
            all_ok = False
        delta_str = f" loop_delta={m['loop_boundary_delta']}" if is_loop else ""
        br_str = f" br={m['bit_rate_bps'] // 1000}kbps" if ext == "ogg" else ""
        print(
            f"  [{status}] {aid}: {m['codec']} {m['channels']}ch {m['sample_rate_hz']}Hz "
            f"dur={m['duration_s']:.3f}s size={m['size_bytes']}B{br_str} "
            f"peak={m['peak_dbfs']:.2f}dBFS rms={m['rms_dbfs']:.2f}dBFS clips={m['clip_count']}{delta_str}"
        )

    write_gate0_cyber_manifest(metrics)
    print(f"\nWrote manifest: {CYBER_MANIFEST_OUT.relative_to(ROOT)}")
    return 0 if all_ok else 1


def _earthy_track_specs() -> Tuple[List[Dict[str, object]], List[Dict[str, object]]]:
    """Exact 58-track specification matching assets/MANIFEST.json & GDD v1.1 (Task ED-09)."""
    bgm_specs = [
        {"id": "bgm_menu_theme", "path": "assets/audio/bgm/bgm_menu_theme.ogg", "milestone": "M1", "bus": "Ambience", "loop": True, "bpm": 88, "key": "D Dorian"},
        {"id": "bgm_industrial_calm", "path": "assets/audio/bgm/bgm_industrial_calm.ogg", "milestone": "M1", "bus": "Ambience", "loop": True, "bpm": 96, "key": "D Dorian"},
        {"id": "bgm_expansion_frontier", "path": "assets/audio/bgm/bgm_expansion_frontier.ogg", "milestone": "M2", "bus": "Ambience", "loop": True, "bpm": 106, "key": "E Dorian"},
        {"id": "bgm_combat_wave", "path": "assets/audio/bgm/bgm_combat_wave.ogg", "milestone": "M1", "bus": "Ambience", "loop": True, "bpm": 124, "key": "D Minor"},
        {"id": "bgm_boss_siege", "path": "assets/audio/bgm/bgm_boss_siege.ogg", "milestone": "M3", "bus": "Ambience", "loop": True, "bpm": 136, "key": "D Phrygian"},
    ]
    sfx_specs = [
        # 10 Machine & Drone Loops (.ogg, mono 44.1kHz, 2.5-4.0s, <= -5.0 dBFS, loop_delta <= 0.01)
        {"id": "drone_mine_loop", "path": "assets/audio/sfx/drone_mine_loop.ogg", "milestone": "M1", "bus": "SFX", "category": "player_drone", "cooldown_ms": 0, "max_polyphony": 1, "distance_attenuation_px": 900, "loop": True},
        {"id": "drone_weld_loop", "path": "assets/audio/sfx/drone_weld_loop.ogg", "milestone": "M1", "bus": "SFX", "category": "player_drone", "cooldown_ms": 0, "max_polyphony": 1, "distance_attenuation_px": 900, "loop": True},
        {"id": "belt_hum_loop", "path": "assets/audio/sfx/belt_hum_loop.ogg", "milestone": "M1", "bus": "Ambience", "category": "machinery_loop", "cooldown_ms": 0, "max_polyphony": 2, "distance_attenuation_px": 700, "loop": True},
        {"id": "pipe_flow_loop", "path": "assets/audio/sfx/pipe_flow_loop.ogg", "milestone": "M1", "bus": "Ambience", "category": "machinery_loop", "cooldown_ms": 0, "max_polyphony": 2, "distance_attenuation_px": 650, "loop": True},
        {"id": "drill_hum_loop", "path": "assets/audio/sfx/drill_hum_loop.ogg", "milestone": "M1", "bus": "Ambience", "category": "machinery_loop", "cooldown_ms": 0, "max_polyphony": 3, "distance_attenuation_px": 950, "loop": True},
        {"id": "crafter_kiln_loop", "path": "assets/audio/sfx/crafter_kiln_loop.ogg", "milestone": "M1", "bus": "Ambience", "category": "machinery_loop", "cooldown_ms": 0, "max_polyphony": 3, "distance_attenuation_px": 950, "loop": True},
        {"id": "crafter_heavy_loop", "path": "assets/audio/sfx/crafter_heavy_loop.ogg", "milestone": "M2", "bus": "Ambience", "category": "machinery_loop", "cooldown_ms": 0, "max_polyphony": 3, "distance_attenuation_px": 1050, "loop": True},
        {"id": "generator_steam_loop", "path": "assets/audio/sfx/generator_steam_loop.ogg", "milestone": "M1", "bus": "Ambience", "category": "machinery_loop", "cooldown_ms": 0, "max_polyphony": 2, "distance_attenuation_px": 1000, "loop": True},
        {"id": "generator_turbine_loop", "path": "assets/audio/sfx/generator_turbine_loop.ogg", "milestone": "M2", "bus": "Ambience", "category": "machinery_loop", "cooldown_ms": 0, "max_polyphony": 2, "distance_attenuation_px": 1100, "loop": True},
        {"id": "reactor_core_loop", "path": "assets/audio/sfx/reactor_core_loop.ogg", "milestone": "M3", "bus": "Ambience", "category": "machinery_loop", "cooldown_ms": 0, "max_polyphony": 2, "distance_attenuation_px": 1300, "loop": True},
        # 43 Oneshots (.wav, pcm_s16le mono 44.1kHz, <= -3.5 dBFS)
        {"id": "build_place", "path": "assets/audio/sfx/build_place.wav", "milestone": "M1", "bus": "SFX", "category": "construction", "cooldown_ms": 45, "max_polyphony": 4, "distance_attenuation_px": 1400, "loop": False},
        {"id": "build_complete", "path": "assets/audio/sfx/build_complete.wav", "milestone": "M1", "bus": "SFX", "category": "construction", "cooldown_ms": 60, "max_polyphony": 4, "distance_attenuation_px": 1400, "loop": False},
        {"id": "deconstruct_start", "path": "assets/audio/sfx/deconstruct_start.wav", "milestone": "M1", "bus": "SFX", "category": "construction", "cooldown_ms": 50, "max_polyphony": 4, "distance_attenuation_px": 1400, "loop": False},
        {"id": "deconstruct_refund", "path": "assets/audio/sfx/deconstruct_refund.wav", "milestone": "M1", "bus": "SFX", "category": "construction", "cooldown_ms": 60, "max_polyphony": 3, "distance_attenuation_px": 1400, "loop": False},
        {"id": "alarm_brownout", "path": "assets/audio/sfx/alarm_brownout.wav", "milestone": "M1", "bus": "UI", "category": "alarm", "cooldown_ms": 4000, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
        {"id": "alarm_no_power", "path": "assets/audio/sfx/alarm_no_power.wav", "milestone": "M1", "bus": "UI", "category": "alarm", "cooldown_ms": 3500, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
        {"id": "alarm_no_water", "path": "assets/audio/sfx/alarm_no_water.wav", "milestone": "M1", "bus": "UI", "category": "alarm", "cooldown_ms": 3500, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
        {"id": "alarm_no_fuel", "path": "assets/audio/sfx/alarm_no_fuel.wav", "milestone": "M1", "bus": "UI", "category": "alarm", "cooldown_ms": 3500, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
        {"id": "alarm_output_full", "path": "assets/audio/sfx/alarm_output_full.wav", "milestone": "M1", "bus": "UI", "category": "alarm", "cooldown_ms": 4000, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
        {"id": "alarm_overheat", "path": "assets/audio/sfx/alarm_overheat.wav", "milestone": "M3", "bus": "UI", "category": "alarm", "cooldown_ms": 1000, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
        {"id": "alarm_acid_damage", "path": "assets/audio/sfx/alarm_acid_damage.wav", "milestone": "M1", "bus": "UI", "category": "alarm", "cooldown_ms": 2500, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
        {"id": "reactor_meltdown_explosion", "path": "assets/audio/sfx/reactor_meltdown_explosion.wav", "milestone": "M3", "bus": "SFX", "category": "alarm", "cooldown_ms": 500, "max_polyphony": 2, "distance_attenuation_px": 2400, "loop": False},
        {"id": "turret_w1_fire", "path": "assets/audio/sfx/turret_w1_fire.wav", "milestone": "M1", "bus": "SFX", "category": "weapon", "cooldown_ms": 90, "max_polyphony": 4, "distance_attenuation_px": 1200, "loop": False},
        {"id": "turret_w2_relay", "path": "assets/audio/sfx/turret_w2_relay.wav", "milestone": "M1", "bus": "SFX", "category": "weapon", "cooldown_ms": 120, "max_polyphony": 2, "distance_attenuation_px": 800, "loop": False},
        {"id": "turret_w3_fire", "path": "assets/audio/sfx/turret_w3_fire.wav", "milestone": "M1", "bus": "SFX", "category": "weapon", "cooldown_ms": 75, "max_polyphony": 4, "distance_attenuation_px": 1250, "loop": False},
        {"id": "turret_w4_fire", "path": "assets/audio/sfx/turret_w4_fire.wav", "milestone": "M1", "bus": "SFX", "category": "weapon", "cooldown_ms": 110, "max_polyphony": 4, "distance_attenuation_px": 1400, "loop": False},
        {"id": "turret_w5_fire", "path": "assets/audio/sfx/turret_w5_fire.wav", "milestone": "M2", "bus": "SFX", "category": "weapon", "cooldown_ms": 140, "max_polyphony": 3, "distance_attenuation_px": 1200, "loop": False},
        {"id": "turret_w6_fire", "path": "assets/audio/sfx/turret_w6_fire.wav", "milestone": "M2", "bus": "SFX", "category": "weapon", "cooldown_ms": 160, "max_polyphony": 4, "distance_attenuation_px": 1600, "loop": False},
        {"id": "turret_w7_fire", "path": "assets/audio/sfx/turret_w7_fire.wav", "milestone": "M2", "bus": "SFX", "category": "weapon", "cooldown_ms": 110, "max_polyphony": 4, "distance_attenuation_px": 1400, "loop": False},
        {"id": "turret_w8_fire", "path": "assets/audio/sfx/turret_w8_fire.wav", "milestone": "M2", "bus": "SFX", "category": "weapon", "cooldown_ms": 140, "max_polyphony": 3, "distance_attenuation_px": 1500, "loop": False},
        {"id": "turret_w9_fire", "path": "assets/audio/sfx/turret_w9_fire.wav", "milestone": "M3", "bus": "SFX", "category": "weapon", "cooldown_ms": 250, "max_polyphony": 3, "distance_attenuation_px": 2000, "loop": False},
        {"id": "enemy_hit", "path": "assets/audio/sfx/enemy_hit.wav", "milestone": "M1", "bus": "SFX", "category": "combat", "cooldown_ms": 65, "max_polyphony": 5, "distance_attenuation_px": 1200, "loop": False},
        {"id": "enemy_death_small", "path": "assets/audio/sfx/enemy_death_small.wav", "milestone": "M1", "bus": "SFX", "category": "combat", "cooldown_ms": 70, "max_polyphony": 5, "distance_attenuation_px": 1300, "loop": False},
        {"id": "enemy_death_heavy", "path": "assets/audio/sfx/enemy_death_heavy.wav", "milestone": "M2", "bus": "SFX", "category": "combat", "cooldown_ms": 120, "max_polyphony": 4, "distance_attenuation_px": 1600, "loop": False},
        {"id": "boss_spawn_roar", "path": "assets/audio/sfx/boss_spawn_roar.wav", "milestone": "M3", "bus": "SFX", "category": "combat", "cooldown_ms": 1000, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
        {"id": "boss_death_explosion", "path": "assets/audio/sfx/boss_death_explosion.wav", "milestone": "M3", "bus": "SFX", "category": "combat", "cooldown_ms": 1000, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
        {"id": "landmine_explode", "path": "assets/audio/sfx/landmine_explode.wav", "milestone": "M2", "bus": "SFX", "category": "combat", "cooldown_ms": 90, "max_polyphony": 4, "distance_attenuation_px": 1400, "loop": False},
        {"id": "shield_absorb", "path": "assets/audio/sfx/shield_absorb.wav", "milestone": "M3", "bus": "SFX", "category": "combat", "cooldown_ms": 80, "max_polyphony": 4, "distance_attenuation_px": 1400, "loop": False},
        {"id": "building_destroyed", "path": "assets/audio/sfx/building_destroyed.wav", "milestone": "M1", "bus": "SFX", "category": "combat", "cooldown_ms": 120, "max_polyphony": 4, "distance_attenuation_px": 1500, "loop": False},
        {"id": "wave_warning_horn", "path": "assets/audio/sfx/wave_warning_horn.wav", "milestone": "M1", "bus": "UI", "category": "wave", "cooldown_ms": 3000, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
        {"id": "rts_select", "path": "assets/audio/sfx/rts_select.wav", "milestone": "M1", "bus": "UI", "category": "rts", "cooldown_ms": 60, "max_polyphony": 2, "distance_attenuation_px": 0, "loop": False},
        {"id": "rts_order_move", "path": "assets/audio/sfx/rts_order_move.wav", "milestone": "M1", "bus": "UI", "category": "rts", "cooldown_ms": 80, "max_polyphony": 2, "distance_attenuation_px": 0, "loop": False},
        {"id": "rts_order_attack", "path": "assets/audio/sfx/rts_order_attack.wav", "milestone": "M1", "bus": "UI", "category": "rts", "cooldown_ms": 80, "max_polyphony": 2, "distance_attenuation_px": 0, "loop": False},
        {"id": "rts_order_hold", "path": "assets/audio/sfx/rts_order_hold.wav", "milestone": "M1", "bus": "UI", "category": "rts", "cooldown_ms": 80, "max_polyphony": 2, "distance_attenuation_px": 0, "loop": False},
        {"id": "ui_click", "path": "assets/audio/sfx/ui_click.wav", "milestone": "M1", "bus": "UI", "category": "ui", "cooldown_ms": 40, "max_polyphony": 3, "distance_attenuation_px": 0, "loop": False},
        {"id": "ui_hover", "path": "assets/audio/sfx/ui_hover.wav", "milestone": "M1", "bus": "UI", "category": "ui", "cooldown_ms": 50, "max_polyphony": 2, "distance_attenuation_px": 0, "loop": False},
        {"id": "ui_rotate_toggle", "path": "assets/audio/sfx/ui_rotate_toggle.wav", "milestone": "M1", "bus": "UI", "category": "ui", "cooldown_ms": 40, "max_polyphony": 2, "distance_attenuation_px": 0, "loop": False},
        {"id": "ui_xray_toggle", "path": "assets/audio/sfx/ui_xray_toggle.wav", "milestone": "M1", "bus": "UI", "category": "ui", "cooldown_ms": 80, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
        {"id": "ui_error", "path": "assets/audio/sfx/ui_error.wav", "milestone": "M1", "bus": "UI", "category": "ui", "cooldown_ms": 150, "max_polyphony": 2, "distance_attenuation_px": 0, "loop": False},
        {"id": "tech_reveal_ping", "path": "assets/audio/sfx/tech_reveal_ping.wav", "milestone": "M1", "bus": "UI", "category": "progression", "cooldown_ms": 250, "max_polyphony": 2, "distance_attenuation_px": 0, "loop": False},
        {"id": "tech_unlock_chime", "path": "assets/audio/sfx/tech_unlock_chime.wav", "milestone": "M1", "bus": "UI", "category": "progression", "cooldown_ms": 250, "max_polyphony": 2, "distance_attenuation_px": 0, "loop": False},
        {"id": "victory_fanfare", "path": "assets/audio/sfx/victory_fanfare.wav", "milestone": "M3", "bus": "UI", "category": "outcome", "cooldown_ms": 1000, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
        {"id": "defeat_stinger", "path": "assets/audio/sfx/defeat_stinger.wav", "milestone": "M1", "bus": "UI", "category": "outcome", "cooldown_ms": 1000, "max_polyphony": 1, "distance_attenuation_px": 0, "loop": False},
    ]
    return bgm_specs, sfx_specs


def run_earthy_all(verify_only: bool) -> int:
    # Ensure sibling modules under tools/audio_forge/ are importable regardless of cwd
    forge_dir = str(Path(__file__).resolve().parent)
    if forge_dir not in sys.path:
        sys.path.insert(0, forge_dir)

    from earthy_bgm import BGM_BUILDERS
    from earthy_dsp import analyze_earthy_asset
    from earthy_sfx import LOOP_BUILDERS, ONESHOT_BUILDERS

    bgm_specs, sfx_specs = _earthy_track_specs()

    if not verify_only:
        print("=== Building 58 Warm Earthy Electro-Mechanical Audio Tracks (ED-09) ===")
        for spec in bgm_specs:
            bid = str(spec["id"])
            BGM_BUILDERS[bid](ROOT / str(spec["path"]))
        for spec in sfx_specs:
            sid = str(spec["id"])
            out_p = ROOT / str(spec["path"])
            if spec["loop"]:
                LOOP_BUILDERS[sid](out_p)
            else:
                ONESHOT_BUILDERS[sid](out_p)
        print("  [43/43] Synthesized all oneshot SFX WAVs.")

    print("\n=== Verifying 58 Warm Earthy Audio Tracks (ED-09) ===")
    bgm_entries: List[Dict[str, object]] = []
    sfx_entries: List[Dict[str, object]] = []
    all_ok = True
    peaks: List[float] = []
    loop_deltas: List[float] = []
    total_earthy_bytes = 0

    for spec in bgm_specs:
        bid = str(spec["id"])
        rel = str(spec["path"])
        m = analyze_earthy_asset(
            rel, expect_ext="ogg", expect_ch=2, is_loop=True,
            max_peak_dbfs=-3.0, max_loop_delta=0.015, min_dur_s=60.0, max_dur_s=90.0,
        )
        peaks.append(float(m["peak_dbfs"]))
        loop_deltas.append(float(m["loop_boundary_delta"]))
        total_earthy_bytes += int(m["size_bytes"])
        status = "PASS" if m["verified"] else f"FAIL ({', '.join(m['issues'])})"
        if not m["verified"]:
            all_ok = False
        print(
            f"  [{status}] {bid}: {m['codec']} {m['channels']}ch {m['sample_rate_hz']}Hz "
            f"dur={m['duration_s']:.3f}s br={int(m['bit_rate_bps']) // 1000}kbps "
            f"peak={m['peak_dbfs']:.2f}dBFS clips={m['clip_count']} loop_delta={m['loop_boundary_delta']}"
        )
        bgm_entries.append({
            **spec,
            "format": "ogg_vorbis",
            "duration_s": m["duration_s"],
            "peak_dbfs": m["peak_dbfs"],
            "rms_dbfs": m["rms_dbfs"],
            "clip_count": m["clip_count"],
            "loop_boundary_delta": m["loop_boundary_delta"],
            "bit_rate_bps": m["bit_rate_bps"],
            "size_bytes": m["size_bytes"],
            "sha256": m["sha256"],
            "license": "Original/Self-Authored",
            "verified": m["verified"],
        })

    for spec in sfx_specs:
        sid = str(spec["id"])
        rel = str(spec["path"])
        is_loop = bool(spec["loop"])
        ext = "ogg" if is_loop else "wav"
        pk_lim = -5.0 if is_loop else -3.5
        ld_lim = 0.010 if is_loop else 0.0
        min_d = 2.5 if is_loop else 0.02
        max_d = 4.0 if is_loop else 5.0
        m = analyze_earthy_asset(
            rel, expect_ext=ext, expect_ch=1, is_loop=is_loop,
            max_peak_dbfs=pk_lim, max_loop_delta=ld_lim, min_dur_s=min_d, max_dur_s=max_d,
        )
        peaks.append(float(m["peak_dbfs"]))
        if is_loop and m["loop_boundary_delta"] is not None:
            loop_deltas.append(float(m["loop_boundary_delta"]))
        total_earthy_bytes += int(m["size_bytes"])
        status = "PASS" if m["verified"] else f"FAIL ({', '.join(m['issues'])})"
        if not m["verified"]:
            all_ok = False
        delta_str = f" loop_delta={m['loop_boundary_delta']}" if is_loop else ""
        print(
            f"  [{status}] {sid}: {m['codec']} {m['channels']}ch {m['sample_rate_hz']}Hz "
            f"dur={m['duration_s']:.3f}s size={m['size_bytes']}B "
            f"peak={m['peak_dbfs']:.2f}dBFS clips={m['clip_count']}{delta_str}"
        )
        sfx_entries.append({
            **spec,
            "format": "ogg_vorbis" if is_loop else "wav_pcm_s16le",
            "duration_s": m["duration_s"],
            "peak_dbfs": m["peak_dbfs"],
            "rms_dbfs": m["rms_dbfs"],
            "clip_count": m["clip_count"],
            "loop_boundary_delta": m["loop_boundary_delta"],
            "size_bytes": m["size_bytes"],
            "sha256": m["sha256"],
            "license": "Original/Self-Authored",
            "verified": m["verified"],
        })

    # Compute total assets/audio/ directory size (including preserved Trap R4 .wav files)
    audio_dir = ROOT / "assets" / "audio"
    audio_dir_bytes = sum(
        p.stat().st_size for p in audio_dir.rglob("*")
        if p.is_file() and not p.name.endswith(".import")
    )

    legacy_wavs_preserved = sorted(
        str(p.relative_to(ROOT)).replace("\\", "/")
        for p in (
            list((audio_dir / "bgm").glob("*.wav"))
            + list((audio_dir / "sfx").glob("*_loop.wav"))
        )
        if p.is_file()
    )

    manifest = {
        "schema_version": "3.0.0-earthy",
        "task_id": "ED-09",
        "direction": "Warm Earthy Electro-Mechanical",
        "generator": "tools/audio_forge/build_audio.py --scope earthy_all",
        "license": "Original/Self-Authored (100% procedural Python 3.12 + ffmpeg DSP)",
        "summary": {
            "total_tracks": len(bgm_entries) + len(sfx_entries),
            "bgm_count": len(bgm_entries),
            "sfx_loop_count": sum(1 for x in sfx_entries if x["loop"]),
            "sfx_oneshot_count": sum(1 for x in sfx_entries if not x["loop"]),
            "peak_dbfs_min": round(min(peaks), 2) if peaks else None,
            "peak_dbfs_max": round(max(peaks), 2) if peaks else None,
            "max_loop_boundary_delta": round(max(loop_deltas), 6) if loop_deltas else None,
            "earthy_tracks_mb": round(total_earthy_bytes / (1024 * 1024), 3),
            "audio_dir_mb_with_legacy_r4": round(audio_dir_bytes / (1024 * 1024), 3),
            "all_verified": all_ok,
        },
        "legacy_wavs_preserved_r4": legacy_wavs_preserved,
        "bgm": bgm_entries,
        "sfx": sfx_entries,
    }
    EARTHY_MANIFEST_OUT.parent.mkdir(parents=True, exist_ok=True)
    EARTHY_MANIFEST_OUT.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(
        f"\nSummary: {manifest['summary']['total_tracks']} tracks | "
        f"peak=[{manifest['summary']['peak_dbfs_min']}, {manifest['summary']['peak_dbfs_max']}] dBFS | "
        f"max_loop_delta={manifest['summary']['max_loop_boundary_delta']} | "
        f"earthy={manifest['summary']['earthy_tracks_mb']} MB | "
        f"audio_dir={manifest['summary']['audio_dir_mb_with_legacy_r4']} MB | "
        f"R4_legacy_wavs={len(legacy_wavs_preserved)}"
    )
    print(f"Wrote manifest: {EARTHY_MANIFEST_OUT.relative_to(ROOT)}")
    return 0 if all_ok else 1


def main() -> int:
    verify_only = "--verify-only" in sys.argv
    scope = "earthy_all"
    if "--scope" in sys.argv:
        idx = sys.argv.index("--scope")
        if idx + 1 >= len(sys.argv):
            raise SystemExit("Missing value for --scope (expected: earthy_all | gate0_hd | gate0_cyber)")
        scope = sys.argv[idx + 1].strip()
    elif any(a.startswith("--scope=") for a in sys.argv):
        for a in sys.argv:
            if a.startswith("--scope="):
                scope = a.split("=", 1)[1].strip()
                break

    if scope == "earthy_all":
        return run_earthy_all(verify_only)
    if scope == "gate0_cyber":
        return run_gate0_cyber(verify_only)
    if scope != "gate0_hd":
        raise SystemExit(f"Unknown --scope '{scope}' (expected: earthy_all | gate0_hd | gate0_cyber)")

    targets = [
        ("bgm_industrial_calm", "assets/audio/bgm/bgm_industrial_calm.ogg", "ogg", 2, True),
        ("ui_click", "assets/audio/sfx/ui_click.wav", "wav", 1, False),
        ("build_place", "assets/audio/sfx/build_place.wav", "wav", 1, False),
        ("drill_hum_loop", "assets/audio/sfx/drill_hum_loop.wav", "wav", 1, True),
        ("turret_w1_fire", "assets/audio/sfx/turret_w1_fire.wav", "wav", 1, False),
        ("enemy_death_small", "assets/audio/sfx/enemy_death_small.wav", "wav", 1, False),
    ]

    if not verify_only:
        print("=== Building Gate 0 Industrial Audio (HD-05) ===")
        build_bgm_industrial_calm(ROOT / targets[0][1])
        build_ui_click(ROOT / targets[1][1])
        build_build_place(ROOT / targets[2][1])
        build_drill_hum_loop(ROOT / targets[3][1])
        build_turret_w1_fire(ROOT / targets[4][1])
        build_enemy_death_small(ROOT / targets[5][1])

    print("\n=== Verifying Gate 0 Audio Assets ===")
    metrics: Dict[str, Dict[str, object]] = {}
    all_ok = True
    for aid, rel, ext, ch, is_loop in targets:
        m = analyze_asset(rel, ext, ch, is_loop)
        metrics[aid] = m
        status = "PASS" if m["verified"] else f"FAIL ({', '.join(m['issues'])})"
        if not m["verified"]:
            all_ok = False
        delta_str = f" loop_delta={m['loop_boundary_delta']}" if is_loop else ""
        br_str = f" br={m['bit_rate_bps'] // 1000}kbps" if ext == "ogg" else ""
        print(
            f"  [{status}] {aid}: {m['codec']} {m['channels']}ch {m['sample_rate_hz']}Hz "
            f"dur={m['duration_s']:.3f}s size={m['size_bytes']}B{br_str} "
            f"peak={m['peak_dbfs']:.2f}dBFS rms={m['rms_dbfs']:.2f}dBFS clips={m['clip_count']}{delta_str}"
        )

    write_gate0_manifest(metrics)
    print(f"\nWrote manifest: {MANIFEST_OUT.relative_to(ROOT)}")
    return 0 if all_ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
