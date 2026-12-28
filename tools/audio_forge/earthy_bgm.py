#!/usr/bin/env python3
"""
tools/audio_forge/earthy_bgm.py — 5 Warm Earthy Electro-Mechanical BGMs (Task ED-09)

Generates all 5 seamless stereo OGG Vorbis BGMs (60-90s, 44.1kHz, ~112-128kbps):
  1. bgm_menu_theme.ogg          (60.000s,  88 BPM, D Dorian)
  2. bgm_industrial_calm.ogg     (60.000s,  96 BPM, D Dorian)
  3. bgm_expansion_frontier.ogg  (63.396s, 106 BPM, E Dorian)
  4. bgm_combat_wave.ogg         (61.935s, 124 BPM, D Minor/Dorian)
  5. bgm_boss_siege.ogg          (63.529s, 136 BPM, D Phrygian)

Timbre palette: warm brass & reed pads, wooden marimba/kalimba FM plucks,
frame drums, steam-piston puffs, anvil/woodblock percussion, canyon wind.
Zero harsh sci-fi sawtooths or laser chirps.
"""

from __future__ import annotations

import array
import math
import random
from pathlib import Path
from typing import Dict, List, Sequence, Tuple

from earthy_dsp import (
    SR,
    TWO_PI,
    clamp,
    encode_seamless_vorbis_loop,
    make_biquad_bandpass,
    make_circular_pink_noise,
    make_tri_table,
    make_warm_brass_table,
    make_warm_reed_table,
    midi_to_hz,
    tanh_clip,
)

TBL_N = 4096
MASK = TBL_N - 1
SIN_TBL = [math.sin(TWO_PI * i / TBL_N) for i in range(TBL_N)]
TRI_TBL = make_tri_table(TBL_N)
BRASS_TBL = make_warm_brass_table(TBL_N)
REED_TBL = make_warm_reed_table(TBL_N)


def _add_wood_marimba(
    left: array.array,
    right: array.array,
    total_frames: int,
    pos: int,
    midi: float,
    vel: float,
    pan: float,
    decay_s: float = 0.24,
    bright: float = 1.0,
) -> None:
    """Warm wooden marimba / kalimba pluck with 1:4 overtone knock."""
    inv_sr = 1.0 / SR
    f0 = midi_to_hz(midi)
    n_len = min(total_frames - pos, int(round((decay_s * 4.5 + 0.04) * SR)))
    if n_len <= 0 or pos < 0:
        return
    gl = vel * math.cos((pan + 1.0) * math.pi * 0.25)
    gr = vel * math.sin((pan + 1.0) * math.pi * 0.25)
    ph1 = ph4 = 0.0
    d1 = f0 * TBL_N * inv_sr
    d4 = min(f0 * 3.98, 7200.0) * TBL_N * inv_sr
    inv_dec = 1.0 / max(decay_s, 0.03)
    inv_over = 1.0 / max(decay_s * 0.16, 0.008)
    sin_tbl = SIN_TBL
    mask = MASK
    for j in range(n_len):
        t = j * inv_sr
        att = 1.0 if t >= 0.0025 else (t / 0.0025)
        env = att * math.exp(-t * inv_dec)
        knock = math.exp(-t * inv_over) * 0.26 * bright
        ph1 += d1
        ph4 += d4
        s = (sin_tbl[int(ph1) & mask] + knock * sin_tbl[int(ph4) & mask]) * env
        idx = pos + j
        left[idx] += s * gl
        right[idx] += s * gr


def _add_brass_swell(
    left: array.array,
    right: array.array,
    total_frames: int,
    pos: int,
    midi: float,
    dur_s: float,
    vel: float,
    pan: float,
    attack_s: float = 0.14,
) -> None:
    """Warm mellow brass / horn note with smooth formant lowpass."""
    inv_sr = 1.0 / SR
    f0 = midi_to_hz(midi)
    n_len = min(total_frames - pos, int(round(dur_s * SR)))
    if n_len <= 0 or pos < 0:
        return
    gl = vel * math.cos((pan + 1.0) * math.pi * 0.25)
    gr = vel * math.sin((pan + 1.0) * math.pi * 0.25)
    ph = 0.0
    d_ph = f0 * TBL_N * inv_sr
    lp = 0.0
    rel_start = max(attack_s, dur_s * 0.68)
    rel_len = max(0.05, dur_s - rel_start)
    for j in range(n_len):
        t = j * inv_sr
        if t < attack_s:
            env = (t / attack_s) ** 1.3
        elif t > rel_start:
            env = max(0.0, 1.0 - (t - rel_start) / rel_len) ** 1.4
        else:
            env = 1.0
        raw = BRASS_TBL[int(ph) & MASK] * 0.80 + SIN_TBL[int(ph) & MASK] * 0.25
        ph += d_ph
        cf = 260.0 + 780.0 * env
        a = (TWO_PI * cf * inv_sr) / (1.0 + TWO_PI * cf * inv_sr)
        lp += a * (raw - lp)
        v = lp * env
        idx = pos + j
        left[idx] += v * gl
        right[idx] += v * gr


def _add_frame_drum(
    left: array.array,
    right: array.array,
    total_frames: int,
    pos: int,
    vel: float,
    base_hz: float = 48.0,
    punch_hz: float = 74.0,
    decay_s: float = 0.085,
) -> None:
    """Warm leather-skin frame drum / kettle thump."""
    inv_sr = 1.0 / SR
    n_len = min(total_frames - pos, int(round(decay_s * 4.2 * SR)))
    if n_len <= 0 or pos < 0:
        return
    ph = 0.0
    for j in range(n_len):
        t = j * inv_sr
        f = base_hz + punch_hz * math.exp(-t / 0.022)
        ph += TWO_PI * f * inv_sr
        v = math.sin(ph) * math.exp(-t / decay_s) * vel
        idx = pos + j
        left[idx] += v
        right[idx] += v


def _add_wood_rim(
    left: array.array,
    right: array.array,
    total_frames: int,
    pos: int,
    vel: float,
    pan: float,
    pitch_hz: float = 820.0,
    brush_buf: array.array | None = None,
) -> None:
    """Organic woodblock / muted anvil rim click."""
    inv_sr = 1.0 / SR
    n_len = min(total_frames - pos, int(round(0.055 * SR)))
    if n_len <= 0 or pos < 0:
        return
    gl = vel * (1.0 - pan * 0.45)
    gr = vel * (1.0 + pan * 0.45)
    for j in range(n_len):
        t = j * inv_sr
        tone = math.sin(TWO_PI * pitch_hz * t) * 0.65 + math.sin(TWO_PI * (pitch_hz * 1.58) * t) * 0.35
        n_part = brush_buf[j % len(brush_buf)] * 0.45 if brush_buf else 0.0
        s = (tone + n_part) * math.exp(-t / 0.011)
        idx = pos + j
        left[idx] += s * gl
        right[idx] += s * gr


def _render_warm_bed(
    left: array.array,
    right: array.array,
    total_frames: int,
    loop_frames: int,
    bar_s: float,
    loop_bars: int,
    progression: Sequence[Tuple[int, Sequence[int]]],
    air_freqs: Tuple[float, float, float],
    rng: random.Random,
    pad_gain: float = 0.058,
    sub_gain: float = 0.20,
    cutoff_base: float = 360.0,
    cutoff_span: float = 280.0,
    air_gain: float = 0.24,
) -> None:
    """Render warm detuned reed+brass pad bed, sub-bass drone, and circular wind/air."""
    inv_sr = 1.0 / SR
    loop_s = loop_bars * bar_s
    phrase_bars = max(1, loop_bars // len(progression))
    phrase_s = phrase_bars * bar_s

    air_base = make_circular_pink_noise(loop_frames, rng)
    air_lo = make_biquad_bandpass(air_base, air_freqs[0], 4.2, SR, circular=True)
    air_mid = make_biquad_bandpass(air_base, air_freqs[1], 5.0, SR, circular=True)
    air_hi = make_biquad_bandpass(air_base, air_freqs[2], 5.5, SR, circular=True)

    blk = 256
    sub_ph = sub_ph5 = 0.0
    n_voices = len(progression[0][1])
    pad_ph_l = [0.0] * n_voices
    pad_ph_r = [0.0] * n_voices
    lp1_l = lp2_l = lp1_r = lp2_r = 0.0
    cur_bass_hz = midi_to_hz(progression[0][0])
    cur_pad_hz = [midi_to_hz(m) for m in progression[0][1]]

    for start in range(0, total_frames, blk):
        end = min(total_frames, start + blk)
        t_mid = (start + 0.5 * (end - start)) * inv_sr
        t_mod = t_mid % loop_s
        cyc = t_mod / loop_s
        p_idx = min(len(progression) - 1, int(t_mod / phrase_s))
        bass_m, pad_midis = progression[p_idx]

        cur_bass_hz += (midi_to_hz(bass_m) - cur_bass_hz) * 0.036
        for vi in range(n_voices):
            cur_pad_hz[vi] += (midi_to_hz(pad_midis[vi]) - cur_pad_hz[vi]) * 0.028

        cf = cutoff_base + cutoff_span * (0.5 + 0.5 * math.sin(TWO_PI * cyc * 3.0 - 0.5))
        lp_a = (TWO_PI * cf * inv_sr) / (1.0 + TWO_PI * cf * inv_sr)
        swell = 0.78 + 0.22 * math.sin(math.pi * ((t_mod % phrase_s) / phrase_s))
        air_sw_l = 0.62 + 0.38 * math.sin(TWO_PI * cyc * 2.0)
        air_sw_r = 0.62 + 0.38 * math.sin(TWO_PI * cyc * 2.0 + 1.7)

        d_sub = cur_bass_hz * TBL_N * inv_sr
        d_sub5 = cur_bass_hz * 1.498307 * TBL_N * inv_sr
        d_pl = [hz * 0.9962 * TBL_N * inv_sr for hz in cur_pad_hz]
        d_pr = [hz * 1.0039 * TBL_N * inv_sr for hz in cur_pad_hz]

        for i in range(start, end):
            sub_v = (
                SIN_TBL[int(sub_ph) & MASK] * sub_gain
                + TRI_TBL[int(sub_ph) & MASK] * (sub_gain * 0.25)
                + SIN_TBL[int(sub_ph5) & MASK] * (sub_gain * 0.22)
            )
            sub_ph += d_sub
            sub_ph5 += d_sub5

            pl = pr = 0.0
            for vi in range(n_voices):
                pl += REED_TBL[int(pad_ph_l[vi]) & MASK] * 0.62 + BRASS_TBL[int(pad_ph_l[vi]) & MASK] * 0.38
                pr += REED_TBL[int(pad_ph_r[vi]) & MASK] * 0.62 + BRASS_TBL[int(pad_ph_r[vi]) & MASK] * 0.38
                pad_ph_l[vi] += d_pl[vi]
                pad_ph_r[vi] += d_pr[vi]
            pl *= pad_gain * swell
            pr *= pad_gain * swell

            lp1_l += lp_a * (pl - lp1_l)
            lp2_l += lp_a * (lp1_l - lp2_l)
            lp1_r += lp_a * (pr - lp1_r)
            lp2_r += lp_a * (lp1_r - lp2_r)

            ai = i % loop_frames
            a_l = (air_lo[ai] * 0.45 * air_sw_l + air_mid[ai] * 0.28 * air_sw_r + air_hi[ai] * 0.14) * air_gain
            a_r = (air_lo[ai] * 0.42 * air_sw_r + air_mid[ai] * 0.30 * air_sw_l + air_hi[(ai + 5120) % loop_frames] * 0.14) * air_gain

            left[i] += sub_v + lp2_l + a_l
            right[i] += sub_v + lp2_r + a_r


def _add_plucked_bassline(
    left: array.array,
    right: array.array,
    total_frames: int,
    bar_s: float,
    beat_s: float,
    total_bars: int,
    loop_bars: int,
    progression: Sequence[Tuple[int, Sequence[int]]],
    steps_pattern: Sequence[Tuple[float, int, float, float]],
    brightness_hz: float = 480.0,
) -> None:
    """Warm upright/analog plucked bassline."""
    inv_sr = 1.0 / SR
    phrase_bars = max(1, loop_bars // len(progression))
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        p_idx = min(len(progression) - 1, b_mod // phrase_bars)
        root_m = progression[p_idx][0]
        for beat_off, semi, dur_b, vel in steps_pattern:
            pos = int(round((bar_i * bar_s + beat_off * beat_s) * SR))
            n_len = min(total_frames - pos, int(round(dur_b * beat_s * SR)))
            if n_len <= 0:
                continue
            hz = midi_to_hz(root_m + semi)
            ph = 0.0
            d_ph = hz * TBL_N * inv_sr
            lp = 0.0
            for j in range(n_len):
                t = j * inv_sr
                att = 1.0 if t >= 0.004 else (t / 0.004)
                env = att * math.exp(-t / (dur_b * beat_s * 0.65))
                raw = BRASS_TBL[int(ph) & MASK] * 0.45 + SIN_TBL[int(ph) & MASK] * 0.55
                ph += d_ph
                cf = brightness_hz + 520.0 * math.exp(-t / 0.065)
                a = (TWO_PI * cf * inv_sr) / (1.0 + TWO_PI * cf * inv_sr)
                lp += a * (raw - lp)
                v = lp * env * vel
                idx = pos + j
                left[idx] += v
                right[idx] += v


# ---------------------------------------------------------------------------
# 1. bgm_menu_theme.ogg — 60.000s, 88 BPM, 22 bars, D Dorian (Frontier Survey)
# ---------------------------------------------------------------------------

def build_earthy_bgm_menu_theme(out_ogg: Path) -> None:
    print("  [BGM 1/5] bgm_menu_theme.ogg (60.0s, 88 BPM, Warm Frontier Survey)...")
    rng = random.Random(30101)
    beat_s = 60.0 / 88.0
    bar_s = 4.0 * beat_s
    loop_bars = 22  # 60.000s exact
    tail_bars = 3
    total_bars = loop_bars + tail_bars
    loop_frames = int(round(loop_bars * bar_s * SR))
    total_frames = int(round(total_bars * bar_s * SR))

    progression = [
        (38, [50, 53, 57, 62]),  # Dm9
        (34, [46, 50, 53, 57]),  # Bbmaj7
        (31, [43, 46, 50, 55]),  # Gm7/11
        (33, [45, 48, 52, 57]),  # Am7
        (36, [48, 52, 55, 62]),  # C6/9
        (33, [45, 50, 55, 57]),  # Asus4 -> Dm
    ]

    left = array.array("d", [0.0] * total_frames)
    right = array.array("d", [0.0] * total_frames)
    _render_warm_bed(
        left, right, total_frames, loop_frames, bar_s, loop_bars,
        progression, (146.83, 293.66, 660.0), rng,
        pad_gain=0.062, sub_gain=0.19, cutoff_base=340.0, cutoff_span=250.0, air_gain=0.26,
    )

    # Gentle wood-marimba melodic motif with warm stereo delay taps
    motif = {
        1: [(0.0, 69, 0.16, -0.35), (1.5, 64, 0.13, 0.30), (2.5, 62, 0.14, -0.20)],
        3: [(0.5, 65, 0.14, 0.35), (2.0, 64, 0.15, -0.30)],
        5: [(0.0, 69, 0.15, -0.30), (1.5, 72, 0.12, 0.38), (3.0, 64, 0.13, -0.20)],
        7: [(0.0, 67, 0.15, 0.25), (1.5, 62, 0.13, -0.35), (2.5, 65, 0.12, 0.30)],
        9: [(0.5, 69, 0.14, -0.32), (2.5, 62, 0.15, 0.28)],
        11: [(0.0, 67, 0.14, 0.32), (2.0, 60, 0.13, -0.25)],
        13: [(0.0, 64, 0.15, -0.35), (1.5, 69, 0.14, 0.35), (3.0, 67, 0.12, -0.15)],
        15: [(0.5, 62, 0.14, 0.30), (2.0, 64, 0.15, -0.30)],
        17: [(0.0, 74, 0.13, -0.25), (1.5, 69, 0.15, 0.32), (3.0, 65, 0.13, -0.20)],
        19: [(0.5, 64, 0.14, 0.35), (2.0, 62, 0.15, -0.30)],
        21: [(1.0, 64, 0.12, 0.20), (2.5, 57, 0.11, -0.20)],
    }
    echo_taps = [
        (0, 1.0, 1.0),
        (int(round(beat_s * 0.75 * SR)), 0.42, -1.0),
        (int(round(beat_s * 1.50 * SR)), 0.18, 1.0),
    ]
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        for beat, midi, vel, pan in motif.get(b_mod, ()):
            base_pos = int(round((bar_i * bar_s + beat * beat_s) * SR))
            for d_samp, eg, ps in echo_taps:
                _add_wood_marimba(left, right, total_frames, base_pos + d_samp, midi, vel * eg, pan * ps, decay_s=0.34, bright=0.85)

    # Warm French-horn swells every 4 bars
    for bar_i in range(0, total_bars, 4):
        b_mod = bar_i % loop_bars
        if b_mod in (4, 8, 12, 16):
            p_idx = min(len(progression) - 1, b_mod // 4)
            horn_m = progression[p_idx][1][1]
            pos = int(round(bar_i * bar_s * SR))
            _add_brass_swell(left, right, total_frames, pos, horn_m, bar_s * 2.6, vel=0.11, pan=-0.18, attack_s=0.45)

    # Gentle pendulum wood-tick & soft heartbeat frame drum
    brush = make_biquad_bandpass(array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(2400)]), 2100.0, 2.2, SR)
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        if b_mod % 2 == 0 and 2 <= b_mod <= 20:
            _add_frame_drum(left, right, total_frames, int(round(bar_i * bar_s * SR)), vel=0.11, base_hz=44.0, punch_hz=42.0, decay_s=0.14)
        if 4 <= b_mod <= 19:
            _add_wood_rim(left, right, total_frames, int(round((bar_i * bar_s + 2.0 * beat_s) * SR)), vel=0.032, pan=0.25, pitch_hz=680.0, brush_buf=brush)

    inter = array.array("d", [0.0] * (total_frames * 2))
    for i in range(total_frames):
        inter[2 * i] = tanh_clip(left[i] * 0.90, 1.25)
        inter[2 * i + 1] = tanh_clip(right[i] * 0.90, 1.25)

    af = ",".join([
        "highpass=f=28",
        "equalizer=f=110:t=q:w=1.1:g=1.5",
        "equalizer=f=320:t=q:w=1.3:g=-1.6",
        "equalizer=f=3400:t=q:w=1.3:g=-1.4",
        "lowpass=f=13200",
        "aecho=0.84:0.78:341|568:0.24|0.15",
        "chorus=0.45:0.86:42|58:0.22|0.16:0.20|0.28:1.4|1.1",
        "acompressor=threshold=-16dB:ratio=2.2:attack=24:release=220:makeup=2.0",
        "alimiter=limit=-3.3dB:attack=5:release=90:level=false",
    ])
    encode_seamless_vorbis_loop(
        inter, loop_frames, 2, bar_s, af, out_ogg,
        max_peak_dbfs=-3.0, max_loop_delta=0.015, initial_target_db=-3.9,
        seam_blend_s=0.016, vorbis_q="5.2",
    )


# ---------------------------------------------------------------------------
# 2. bgm_industrial_calm.ogg — 60.000s, 96 BPM, 24 bars (Warm Craft & Gear)
# ---------------------------------------------------------------------------

def build_earthy_bgm_industrial_calm(out_ogg: Path) -> None:
    print("  [BGM 2/5] bgm_industrial_calm.ogg (60.0s, 96 BPM, Warm Craft & Logistics)...")
    rng = random.Random(30102)
    bar_s = 2.5
    beat_s = 0.625
    loop_bars = 24  # 60.000s exact
    tail_bars = 4
    total_bars = loop_bars + tail_bars
    loop_frames = int(round(loop_bars * bar_s * SR))
    total_frames = int(round(total_bars * bar_s * SR))

    progression = [
        (38, [50, 53, 57, 60, 64]),  # Dm9
        (36, [48, 52, 55, 57, 62]),  # C6/9
        (34, [46, 50, 53, 57, 62]),  # Bbmaj9
        (31, [43, 46, 50, 53, 62]),  # Gm9
        (33, [45, 48, 52, 55, 62]),  # Am9
        (38, [50, 53, 57, 62, 64]),  # Dm11
    ]

    left = array.array("d", [0.0] * total_frames)
    right = array.array("d", [0.0] * total_frames)
    _render_warm_bed(
        left, right, total_frames, loop_frames, bar_s, loop_bars,
        progression, (146.83, 220.0, 520.0), rng,
        pad_gain=0.056, sub_gain=0.17, cutoff_base=380.0, cutoff_span=260.0, air_gain=0.22,
    )

    bass_steps = [
        (0.0, 0, 0.72, 0.21),
        (1.0, 0, 0.45, 0.14),
        (1.5, 12, 0.38, 0.11),
        (2.0, 0, 0.65, 0.19),
        (3.0, 7, 0.45, 0.14),
        (3.5, 0, 0.35, 0.12),
    ]
    _add_plucked_bassline(left, right, total_frames, bar_s, beat_s, total_bars, loop_bars, progression, bass_steps, brightness_hz=440.0)

    # Brushed wooden workshop percussion + soft steam piston pulse
    brush = make_biquad_bandpass(array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(2600)]), 2400.0, 2.0, SR)
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        k_beats = [0.0, 2.0] if b_mod >= 2 else [0.0]
        if 8 <= b_mod <= 20 and b_mod % 2 == 1:
            k_beats.append(3.5)
        for kb in k_beats:
            _add_frame_drum(left, right, total_frames, int(round((bar_i * bar_s + kb * beat_s) * SR)), vel=0.16 if kb in (0.0, 2.0) else 0.10, base_hz=46.0, punch_hz=64.0, decay_s=0.085)

        if 2 <= b_mod <= 22:
            for e_i in range(8):
                if b_mod < 4 and e_i % 2 == 0:
                    continue
                vel = 0.042 if e_i % 2 == 1 else 0.022
                pan = -0.32 if e_i % 2 == 0 else 0.32
                _add_wood_rim(left, right, total_frames, int(round((bar_i * bar_s + e_i * 0.5 * beat_s) * SR)), vel=vel, pan=pan, pitch_hz=920.0 if e_i % 2 == 1 else 740.0, brush_buf=brush)

    # Warm marimba / wooden-mallet groove ostinato
    arp_ord = [0, 2, 1, 3, 2, 4, 3, 1]
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        if b_mod < 2 or b_mod > 22:
            continue
        p_idx = min(len(progression) - 1, b_mod // 4)
        notes = progression[p_idx][1]
        gain = 0.085 + 0.035 * math.sin(math.pi * (b_mod / 23.0))
        for step in range(8):
            if b_mod in (2, 3, 21, 22) and step % 2 == 1:
                continue
            nm = notes[arp_ord[step] % len(notes)] + (12 if step == 5 and b_mod % 2 == 0 else 0)
            pan = -0.40 + 0.80 * ((step % 4) / 3.0)
            _add_wood_marimba(
                left, right, total_frames,
                int(round((bar_i * bar_s + step * 0.5 * beat_s) * SR)),
                nm, gain * (0.8 + 0.2 * ((step + 1) % 2)), pan,
                decay_s=0.22, bright=0.9,
            )

    inter = array.array("d", [0.0] * (total_frames * 2))
    for i in range(total_frames):
        inter[2 * i] = tanh_clip(left[i] * 0.90, 1.30)
        inter[2 * i + 1] = tanh_clip(right[i] * 0.90, 1.30)

    af = ",".join([
        "highpass=f=30",
        "equalizer=f=92:t=q:w=1.2:g=1.6",
        "equalizer=f=310:t=q:w=1.3:g=-1.6",
        "equalizer=f=3200:t=q:w=1.4:g=-1.4",
        "lowpass=f=13200",
        "aecho=0.84:0.74:187|375:0.20|0.12",
        "chorus=0.42:0.86:38|52:0.20|0.15:0.20|0.27:1.3|1.0",
        "acompressor=threshold=-16dB:ratio=2.3:attack=20:release=180:makeup=2.2",
        "alimiter=limit=-3.3dB:attack=5:release=80:level=false",
    ])
    encode_seamless_vorbis_loop(
        inter, loop_frames, 2, bar_s, af, out_ogg,
        max_peak_dbfs=-3.0, max_loop_delta=0.015, initial_target_db=-3.9,
        seam_blend_s=0.016, vorbis_q="5.2",
    )


# ---------------------------------------------------------------------------
# 3. bgm_expansion_frontier.ogg — 63.396s, 106 BPM, 28 bars (E Dorian)
# ---------------------------------------------------------------------------

def build_earthy_bgm_expansion_frontier(out_ogg: Path) -> None:
    print("  [BGM 3/5] bgm_expansion_frontier.ogg (63.4s, 106 BPM, E Dorian Frontier)...")
    rng = random.Random(30103)
    beat_s = 60.0 / 106.0
    bar_s = 4.0 * beat_s
    loop_bars = 28  # 28 * 2.26415s = 63.396s
    tail_bars = 4
    total_bars = loop_bars + tail_bars
    loop_frames = int(round(loop_bars * bar_s * SR))
    total_frames = int(round(total_bars * bar_s * SR))

    # 7 x 4-bar phrases in E Dorian
    progression = [
        (40, [52, 55, 59, 64, 66]),  # Em9
        (38, [50, 54, 57, 62, 66]),  # D6/9
        (36, [48, 52, 55, 59, 64]),  # Cmaj9
        (33, [45, 48, 52, 55, 62]),  # Am11
        (40, [52, 55, 59, 62, 66]),  # Em11
        (35, [47, 50, 54, 57, 64]),  # Bm7/11
        (38, [50, 55, 57, 62, 64]),  # Dsus4/G -> Em
    ]

    left = array.array("d", [0.0] * total_frames)
    right = array.array("d", [0.0] * total_frames)
    _render_warm_bed(
        left, right, total_frames, loop_frames, bar_s, loop_bars,
        progression, (164.81, 329.63, 740.0), rng,
        pad_gain=0.056, sub_gain=0.17, cutoff_base=400.0, cutoff_span=300.0, air_gain=0.22,
    )

    bass_steps = [
        (0.0, 0, 0.65, 0.21),
        (1.0, 7, 0.45, 0.14),
        (1.5, 12, 0.40, 0.13),
        (2.0, 0, 0.60, 0.19),
        (2.5, 5, 0.40, 0.14),
        (3.0, 7, 0.45, 0.15),
    ]
    _add_plucked_bassline(left, right, total_frames, bar_s, beat_s, total_bars, loop_bars, progression, bass_steps, brightness_hz=480.0)

    brush = make_biquad_bandpass(array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(2600)]), 2600.0, 1.9, SR)
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        for kb, kv in [(0.0, 0.18), (1.5, 0.11), (2.0, 0.16), (3.5, 0.10)]:
            if b_mod < 2 and kb in (1.5, 3.5):
                continue
            _add_frame_drum(left, right, total_frames, int(round((bar_i * bar_s + kb * beat_s) * SR)), vel=kv, base_hz=48.0, punch_hz=72.0, decay_s=0.08)

        if b_mod >= 2:
            for e_i in range(8):
                vel = 0.048 if e_i in (2, 6) else 0.025
                pan = -0.35 if e_i % 2 == 0 else 0.35
                _add_wood_rim(left, right, total_frames, int(round((bar_i * bar_s + e_i * 0.5 * beat_s) * SR)), vel=vel, pan=pan, pitch_hz=1040.0 if e_i in (2, 6) else 790.0, brush_buf=brush)

    # Rolling kalimba frontier arpeggio + brass fifth swells
    arp_ord = [0, 1, 3, 2, 4, 2, 3, 1]
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        p_idx = min(len(progression) - 1, b_mod // 4)
        notes = progression[p_idx][1]
        for step in range(8):
            if b_mod < 2 and step % 2 == 1:
                continue
            nm = notes[arp_ord[step] % len(notes)] + (12 if step in (4, 7) else 0)
            pan = -0.45 + 0.90 * (step / 7.0)
            _add_wood_marimba(
                left, right, total_frames,
                int(round((bar_i * bar_s + step * 0.5 * beat_s) * SR)),
                nm, 0.095 if step % 2 == 0 else 0.070, pan, decay_s=0.25, bright=1.05,
            )
        if b_mod % 4 == 0 and 4 <= b_mod <= 24:
            pos = int(round(bar_i * bar_s * SR))
            _add_brass_swell(left, right, total_frames, pos, notes[2], bar_s * 2.2, vel=0.10, pan=0.22, attack_s=0.35)

    inter = array.array("d", [0.0] * (total_frames * 2))
    for i in range(total_frames):
        inter[2 * i] = tanh_clip(left[i] * 0.90, 1.32)
        inter[2 * i + 1] = tanh_clip(right[i] * 0.90, 1.32)

    af = ",".join([
        "highpass=f=30",
        "equalizer=f=95:t=q:w=1.2:g=1.6",
        "equalizer=f=320:t=q:w=1.3:g=-1.5",
        "equalizer=f=3400:t=q:w=1.4:g=-1.3",
        "lowpass=f=13500",
        "aecho=0.84:0.74:170|340:0.18|0.11",
        "chorus=0.40:0.86:36|50:0.18|0.14:0.20|0.26:1.3|1.0",
        "acompressor=threshold=-15dB:ratio=2.4:attack=18:release=170:makeup=2.2",
        "alimiter=limit=-3.3dB:attack=5:release=80:level=false",
    ])
    encode_seamless_vorbis_loop(
        inter, loop_frames, 2, bar_s, af, out_ogg,
        max_peak_dbfs=-3.0, max_loop_delta=0.015, initial_target_db=-3.9,
        seam_blend_s=0.016, vorbis_q="5.2",
    )


# ---------------------------------------------------------------------------
# 4. bgm_combat_wave.ogg — 61.935s, 124 BPM, 32 bars (D Minor Tactical)
# ---------------------------------------------------------------------------

def build_earthy_bgm_combat_wave(out_ogg: Path) -> None:
    print("  [BGM 4/5] bgm_combat_wave.ogg (61.9s, 124 BPM, D Minor Tactical Defense)...")
    rng = random.Random(30104)
    beat_s = 60.0 / 124.0
    bar_s = 4.0 * beat_s
    loop_bars = 32  # 32 * 1.93548s = 61.935s
    tail_bars = 4
    total_bars = loop_bars + tail_bars
    loop_frames = int(round(loop_bars * bar_s * SR))
    total_frames = int(round(total_bars * bar_s * SR))

    # 8 x 4-bar phrases
    progression = [
        (38, [50, 53, 57, 62]),  # Dm
        (36, [48, 52, 55, 60]),  # C
        (34, [46, 50, 53, 58]),  # Bb
        (33, [45, 49, 52, 57]),  # A (tension)
        (38, [50, 53, 57, 60]),  # Dm7
        (31, [43, 46, 50, 55]),  # Gm7
        (34, [46, 50, 53, 57]),  # Bbmaj7
        (33, [45, 49, 55, 57]),  # A7 -> Dm
    ]

    left = array.array("d", [0.0] * total_frames)
    right = array.array("d", [0.0] * total_frames)
    _render_warm_bed(
        left, right, total_frames, loop_frames, bar_s, loop_bars,
        progression, (146.83, 293.66, 880.0), rng,
        pad_gain=0.050, sub_gain=0.16, cutoff_base=440.0, cutoff_span=320.0, air_gain=0.18,
    )

    # Driving 8th-note warm low-brass / bassline pulse
    bass_steps = [
        (0.0, 0, 0.42, 0.22),
        (0.5, 0, 0.35, 0.14),
        (1.0, 0, 0.42, 0.19),
        (1.5, 7, 0.35, 0.15),
        (2.0, 0, 0.42, 0.21),
        (2.5, 12, 0.35, 0.15),
        (3.0, 10, 0.38, 0.17),
        (3.5, 7, 0.35, 0.15),
    ]
    _add_plucked_bassline(left, right, total_frames, bar_s, beat_s, total_bars, loop_bars, progression, bass_steps, brightness_hz=540.0)

    brush = make_biquad_bandpass(array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(2400)]), 3000.0, 1.8, SR)
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        # Punchy tactical kick + snare-rim pattern
        for kb, kv in [(0.0, 0.22), (1.5, 0.13), (2.0, 0.20), (3.0, 0.16)]:
            _add_frame_drum(left, right, total_frames, int(round((bar_i * bar_s + kb * beat_s) * SR)), vel=kv, base_hz=50.0, punch_hz=86.0, decay_s=0.075)
        for rb, rv in [(1.0, 0.085), (3.0, 0.080)]:
            _add_wood_rim(left, right, total_frames, int(round((bar_i * bar_s + rb * beat_s) * SR)), vel=rv, pan=0.12 if rb < 2 else -0.12, pitch_hz=640.0, brush_buf=brush)
        for e_i in range(8):
            _add_wood_rim(left, right, total_frames, int(round((bar_i * bar_s + e_i * 0.5 * beat_s) * SR)), vel=0.036 if e_i % 2 == 1 else 0.020, pan=-0.38 if e_i % 2 == 0 else 0.38, pitch_hz=1450.0, brush_buf=brush)

        # Urgent marimba/steel-hammer ostinato + warm brass stabs
        p_idx = min(len(progression) - 1, b_mod // 4)
        notes = progression[p_idx][1]
        for step in range(8):
            nm = notes[step % len(notes)] + (12 if step in (2, 6) else 0)
            _add_wood_marimba(
                left, right, total_frames,
                int(round((bar_i * bar_s + step * 0.5 * beat_s) * SR)),
                nm, 0.095 if step % 2 == 0 else 0.072, -0.3 + 0.6 * (step / 7.0), decay_s=0.17, bright=1.15,
            )
        if b_mod % 2 == 0:
            _add_brass_swell(left, right, total_frames, int(round(bar_i * bar_s * SR)), notes[1], beat_s * 1.4, vel=0.13, pan=-0.20, attack_s=0.05)
            _add_brass_swell(left, right, total_frames, int(round((bar_i * bar_s + 2.5 * beat_s) * SR)), notes[2], beat_s * 1.1, vel=0.11, pan=0.22, attack_s=0.05)

    inter = array.array("d", [0.0] * (total_frames * 2))
    for i in range(total_frames):
        inter[2 * i] = tanh_clip(left[i] * 0.90, 1.38)
        inter[2 * i + 1] = tanh_clip(right[i] * 0.90, 1.38)

    af = ",".join([
        "highpass=f=32",
        "equalizer=f=95:t=q:w=1.2:g=2.0",
        "equalizer=f=330:t=q:w=1.3:g=-1.8",
        "equalizer=f=3300:t=q:w=1.4:g=-1.3",
        "lowpass=f=13500",
        "aecho=0.85:0.72:145|290:0.16|0.09",
        "acompressor=threshold=-15dB:ratio=2.6:attack=12:release=140:makeup=2.4",
        "alimiter=limit=-3.3dB:attack=4:release=70:level=false",
    ])
    encode_seamless_vorbis_loop(
        inter, loop_frames, 2, bar_s, af, out_ogg,
        max_peak_dbfs=-3.0, max_loop_delta=0.015, initial_target_db=-3.9,
        seam_blend_s=0.016, vorbis_q="5.0",
    )


# ---------------------------------------------------------------------------
# 5. bgm_boss_siege.ogg — 63.529s, 136 BPM, 36 bars (D Phrygian Heavy Siege)
# ---------------------------------------------------------------------------

def build_earthy_bgm_boss_siege(out_ogg: Path) -> None:
    print("  [BGM 5/5] bgm_boss_siege.ogg (63.5s, 136 BPM, D Phrygian Boss Siege)...")
    rng = random.Random(30105)
    beat_s = 60.0 / 136.0
    bar_s = 4.0 * beat_s
    loop_bars = 36  # 36 * 1.7647s = 63.529s
    tail_bars = 4
    total_bars = loop_bars + tail_bars
    loop_frames = int(round(loop_bars * bar_s * SR))
    total_frames = int(round(total_bars * bar_s * SR))

    # 9 x 4-bar phrases in heavy D Phrygian
    progression = [
        (38, [50, 57, 62, 65]),  # Dm
        (39, [51, 55, 58, 63]),  # Eb (Phrygian bII!)
        (38, [50, 57, 62, 65]),  # Dm
        (36, [48, 53, 55, 60]),  # Cm / Csus
        (38, [50, 57, 62, 65]),  # Dm
        (41, [53, 57, 60, 65]),  # F
        (39, [51, 55, 58, 63]),  # Eb
        (37, [49, 55, 57, 61]),  # A7/C# / dim tension
        (38, [50, 57, 62, 64]),  # Dm(add9) -> loop
    ]

    left = array.array("d", [0.0] * total_frames)
    right = array.array("d", [0.0] * total_frames)
    _render_warm_bed(
        left, right, total_frames, loop_frames, bar_s, loop_bars,
        progression, (110.0, 240.0, 720.0), rng,
        pad_gain=0.052, sub_gain=0.18, cutoff_base=420.0, cutoff_span=340.0, air_gain=0.16,
    )

    # Relentless siege bass pulse
    bass_steps = [
        (0.0, 0, 0.36, 0.24),
        (0.5, 0, 0.30, 0.16),
        (1.0, 0, 0.36, 0.22),
        (1.5, 1, 0.30, 0.17),
        (2.0, 0, 0.36, 0.23),
        (2.5, 7, 0.30, 0.17),
        (3.0, 0, 0.36, 0.21),
        (3.5, 12, 0.30, 0.16),
    ]
    _add_plucked_bassline(left, right, total_frames, bar_s, beat_s, total_bars, loop_bars, progression, bass_steps, brightness_hz=600.0)

    brush = make_biquad_bandpass(array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(2400)]), 2800.0, 1.7, SR)
    for bar_i in range(total_bars):
        b_mod = bar_i % loop_bars
        p_idx = min(len(progression) - 1, b_mod // 4)
        notes = progression[p_idx][1]

        # Heavy kettle war-drums + iron anvil strikes
        for kb, kv in [(0.0, 0.26), (1.0, 0.16), (2.0, 0.24), (2.5, 0.15), (3.0, 0.20)]:
            _add_frame_drum(left, right, total_frames, int(round((bar_i * bar_s + kb * beat_s) * SR)), vel=kv, base_hz=44.0, punch_hz=92.0, decay_s=0.082)
        for rb, rv in [(1.0, 0.105), (3.0, 0.100)]:
            _add_wood_rim(left, right, total_frames, int(round((bar_i * bar_s + rb * beat_s) * SR)), vel=rv, pan=-0.16 if rb < 2 else 0.16, pitch_hz=540.0, brush_buf=brush)
        for e_i in range(8):
            _add_wood_rim(left, right, total_frames, int(round((bar_i * bar_s + e_i * 0.5 * beat_s) * SR)), vel=0.038, pan=-0.42 if e_i % 2 == 0 else 0.42, pitch_hz=1380.0, brush_buf=brush)

        # Heavy brass horn blasts on phrase hits & syncopations
        if b_mod % 2 == 0:
            _add_brass_swell(left, right, total_frames, int(round(bar_i * bar_s * SR)), notes[0] - 12, beat_s * 1.8, vel=0.16, pan=-0.18, attack_s=0.04)
            _add_brass_swell(left, right, total_frames, int(round(bar_i * bar_s * SR)), notes[2], beat_s * 1.6, vel=0.13, pan=0.18, attack_s=0.04)
        else:
            _add_brass_swell(left, right, total_frames, int(round((bar_i * bar_s + 1.5 * beat_s) * SR)), notes[1], beat_s * 1.2, vel=0.13, pan=0.25, attack_s=0.04)

        # Urgent metallic-marimba counter-rhythm
        for step in range(8):
            nm = notes[step % len(notes)] + (12 if step % 3 == 1 else 0)
            _add_wood_marimba(
                left, right, total_frames,
                int(round((bar_i * bar_s + step * 0.5 * beat_s) * SR)),
                nm, 0.088 if step % 2 == 0 else 0.065, -0.35 + 0.7 * (step / 7.0), decay_s=0.15, bright=1.22,
            )

    inter = array.array("d", [0.0] * (total_frames * 2))
    for i in range(total_frames):
        inter[2 * i] = tanh_clip(left[i] * 0.88, 1.45)
        inter[2 * i + 1] = tanh_clip(right[i] * 0.88, 1.45)

    af = ",".join([
        "highpass=f=32",
        "equalizer=f=88:t=q:w=1.2:g=2.2",
        "equalizer=f=300:t=q:w=1.3:g=-2.0",
        "equalizer=f=3200:t=q:w=1.4:g=-1.4",
        "lowpass=f=13500",
        "aecho=0.85:0.72:132|264:0.17|0.10",
        "acompressor=threshold=-15dB:ratio=2.8:attack=10:release=120:makeup=2.5",
        "alimiter=limit=-3.3dB:attack=4:release=70:level=false",
    ])
    encode_seamless_vorbis_loop(
        inter, loop_frames, 2, bar_s, af, out_ogg,
        max_peak_dbfs=-3.0, max_loop_delta=0.015, initial_target_db=-3.9,
        seam_blend_s=0.016, vorbis_q="5.0",
    )


BGM_BUILDERS = {
    "bgm_menu_theme": build_earthy_bgm_menu_theme,
    "bgm_industrial_calm": build_earthy_bgm_industrial_calm,
    "bgm_expansion_frontier": build_earthy_bgm_expansion_frontier,
    "bgm_combat_wave": build_earthy_bgm_combat_wave,
    "bgm_boss_siege": build_earthy_bgm_boss_siege,
}
