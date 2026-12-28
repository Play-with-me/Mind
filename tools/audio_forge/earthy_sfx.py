#!/usr/bin/env python3
"""
tools/audio_forge/earthy_sfx.py — 10 Machine Loop OGGs + 43 Oneshot WAVs (Task ED-09)

Aesthetic: Warm Earthy Electro-Mechanical (wood, stone, weathered iron, brass,
steam/pneumatic hiss, mechanical gears/relays — zero harsh sci-fi sawtooths/lasers).
"""

from __future__ import annotations

import array
import math
import random
import tempfile
from pathlib import Path
from typing import Callable, Dict, List, Tuple

from earthy_dsp import (
    SR,
    TWO_PI,
    clamp,
    encode_seamless_vorbis_loop,
    ffmpeg_master_wav,
    make_biquad_bandpass,
    make_circular_pink_noise,
    make_warm_brass_table,
    midi_to_hz,
    one_pole_hp,
    one_pole_lp,
    tanh_clip,
    write_wav_f32_to_i16,
)

BRASS_TBL = make_warm_brass_table(4096)
MASK = 4095


def _render_master_wav(
    out_wav: Path,
    samples: array.array,
    af_chain: str,
    target_peak_dbfs: float,
    fade_in_s: float = 0.0005,
    fade_out_s: float = 0.012,
) -> None:
    with tempfile.TemporaryDirectory() as td:
        rw = Path(td) / "raw.wav"
        write_wav_f32_to_i16(rw, samples, 1, SR)
        ffmpeg_master_wav(
            rw, out_wav, af_chain,
            target_peak_dbfs=target_peak_dbfs,
            fade_in_s=fade_in_s,
            fade_out_s=fade_out_s,
        )


def _render_loop_ogg(
    out_ogg: Path,
    loop_s: float,
    raw_cycle_fn: Callable[[int, int], array.array],
    af_chain: str,
    target_db: float = -5.8,
) -> None:
    """Render 2x + overhang of a circular cycle, filter in ffmpeg, fold cycle 2 seamlessly to OGG."""
    loop_frames = int(round(loop_s * SR))
    xf_frames = int(round(0.090 * SR))
    total_frames = loop_frames * 2 + xf_frames
    raw = raw_cycle_fn(loop_frames, total_frames)
    encode_seamless_vorbis_loop(
        raw,
        loop_frames=loop_frames,
        channels=1,
        crossfade_s=0.090,
        af_master=af_chain,
        out_ogg=out_ogg,
        max_peak_dbfs=-5.0,
        max_loop_delta=0.010,
        initial_target_db=target_db,
        seam_blend_s=0.014,
        vorbis_q="4",
        pre_slice_offset_frames=loop_frames,
    )


# ===========================================================================
# PART A: 10 SFX MACHINE & DRONE LOOPS (.ogg, mono 44.1kHz, 2.5-4.0s, <=-5dBFS)
# ===========================================================================

def build_loop_drone_mine(out_ogg: Path) -> None:
    print("  [Loop 1/10] drone_mine_loop.ogg (3.0s)...")
    def gen(lf: int, tf: int) -> array.array:
        rng = random.Random(40101)
        n0 = make_circular_pink_noise(lf, rng)
        grit_lo = make_biquad_bandpass(n0, 460.0, 2.2, SR, circular=True)
        grit_hi = make_biquad_bandpass(n0, 1950.0, 2.6, SR, circular=True)
        out = array.array("d", [0.0] * tf)
        inv_sr = 1.0 / SR
        chisel_p = lf / 24.0  # 8 Hz chisel tap
        for i in range(tf):
            li = i % lf
            t = li * inv_sr
            motor = math.sin(TWO_PI * 55.0 * t) * 0.24 + math.sin(TWO_PI * 110.0 * t) * 0.26 + math.sin(TWO_PI * 165.0 * t) * 0.14
            rot = 0.72 + 0.28 * math.sin(TWO_PI * 8.0 * t)
            c_pos = (li % chisel_p) * inv_sr
            tap = (math.sin(TWO_PI * (340.0 + 420.0 * math.exp(-c_pos / 0.008)) * c_pos) * 0.22 + grit_hi[li] * 0.55) * math.exp(-c_pos / 0.018)
            out[i] = tanh_clip(motor * rot + grit_lo[li] * 0.55 + tap, 1.45)
        return out
    _render_loop_ogg(out_ogg, 3.0, gen, "highpass=f=42,lowpass=f=3800,acompressor=threshold=-16dB:ratio=2.2:attack=12:release=120:makeup=1.5", -5.8)


def build_loop_drone_weld(out_ogg: Path) -> None:
    print("  [Loop 2/10] drone_weld_loop.ogg (3.0s)...")
    def gen(lf: int, tf: int) -> array.array:
        rng = random.Random(40102)
        n0 = make_circular_pink_noise(lf, rng)
        torch_air = make_biquad_bandpass(n0, 1250.0, 1.6, SR, circular=True)
        spark_hi = make_biquad_bandpass(n0, 3400.0, 2.4, SR, circular=True)
        crackle = array.array("d", [rng.uniform(-1.0, 1.0) if rng.random() < 0.025 else 0.0 for _ in range(lf)])
        crackle_lp = one_pole_lp(crackle, 3200.0, SR, circular=True)
        out = array.array("d", [0.0] * tf)
        inv_sr = 1.0 / SR
        for i in range(tf):
            li = i % lf
            t = li * inv_sr
            xfmr = math.sin(TWO_PI * 120.0 * t) * 0.24 + math.sin(TWO_PI * 240.0 * t) * 0.14
            pulse = 0.60 + 0.40 * math.sin(TWO_PI * 10.0 * t + 0.6 * math.sin(TWO_PI * 2.0 * t))
            out[i] = tanh_clip(xfmr + (torch_air[li] * 0.65 + spark_hi[li] * 0.48) * pulse + crackle_lp[li] * 1.15, 1.50)
        return out
    _render_loop_ogg(out_ogg, 3.0, gen, "highpass=f=60,lowpass=f=4500,acompressor=threshold=-16dB:ratio=2.4:attack=10:release=110:makeup=1.6", -5.8)


def build_loop_belt_hum(out_ogg: Path) -> None:
    print("  [Loop 3/10] belt_hum_loop.ogg (3.2s)...")
    def gen(lf: int, tf: int) -> array.array:
        rng = random.Random(40103)
        n0 = make_circular_pink_noise(lf, rng)
        rub = make_biquad_bandpass(n0, 380.0, 1.9, SR, circular=True)
        tick_n = make_biquad_bandpass(n0, 1400.0, 2.5, SR, circular=True)
        out = array.array("d", [0.0] * tf)
        inv_sr = 1.0 / SR
        roller_p = lf / 20.0  # 6.25 Hz gentle roller click
        for i in range(tf):
            li = i % lf
            t = li * inv_sr
            bed = math.sin(TWO_PI * 62.5 * t) * 0.26 + math.sin(TWO_PI * 125.0 * t) * 0.14
            r_pos = (li % roller_p) * inv_sr
            roller = (math.sin(TWO_PI * 240.0 * r_pos) * 0.16 + tick_n[li] * 0.32) * math.exp(-r_pos / 0.022)
            sw = 0.85 + 0.15 * math.sin(TWO_PI * (1.0 / 3.2) * t)
            out[i] = tanh_clip((bed + rub[li] * 0.52 + roller) * sw, 1.35)
        return out
    _render_loop_ogg(out_ogg, 3.2, gen, "highpass=f=36,lowpass=f=2200,acompressor=threshold=-18dB:ratio=2.0:attack=15:release=140:makeup=1.4", -6.0)


def build_loop_pipe_flow(out_ogg: Path) -> None:
    print("  [Loop 4/10] pipe_flow_loop.ogg (3.2s)...")
    def gen(lf: int, tf: int) -> array.array:
        rng = random.Random(40104)
        n0 = make_circular_pink_noise(lf, rng)
        flow_lo = make_biquad_bandpass(n0, 290.0, 2.1, SR, circular=True)
        flow_mid = make_biquad_bandpass(n0, 680.0, 2.4, SR, circular=True)
        bub = make_biquad_bandpass(n0, 1280.0, 3.6, SR, circular=True)
        out = array.array("d", [0.0] * tf)
        inv_sr = 1.0 / SR
        for i in range(tf):
            li = i % lf
            t = li * inv_sr
            surge = 0.68 + 0.32 * math.sin(TWO_PI * (2.0 / 3.2) * t)
            swirl = 0.55 + 0.45 * math.sin(TWO_PI * (5.0 / 3.2) * t + 0.9)
            pipe_res = math.sin(TWO_PI * 90.0 * t) * 0.12
            out[i] = tanh_clip(pipe_res + flow_lo[li] * 0.68 * surge + flow_mid[li] * 0.62 * swirl + bub[li] * 0.34 * surge, 1.32)
        return out
    _render_loop_ogg(out_ogg, 3.2, gen, "highpass=f=55,lowpass=f=2400,acompressor=threshold=-18dB:ratio=2.0:attack=18:release=150:makeup=1.5", -6.0)


def build_loop_drill_hum(out_ogg: Path) -> None:
    print("  [Loop 5/10] drill_hum_loop.ogg (3.0s)...")
    def gen(lf: int, tf: int) -> array.array:
        rng = random.Random(40105)
        n0 = make_circular_pink_noise(lf, rng)
        rock_lo = make_biquad_bandpass(n0, 240.0, 2.0, SR, circular=True)
        rock_mid = make_biquad_bandpass(n0, 820.0, 2.4, SR, circular=True)
        rock_hi = make_biquad_bandpass(n0, 1780.0, 2.8, SR, circular=True)
        out = array.array("d", [0.0] * tf)
        inv_sr = 1.0 / SR
        chug_p = lf / 12.0  # 4 Hz auger chug
        for i in range(tf):
            li = i % lf
            t = li * inv_sr
            chug_lfo = 0.72 + 0.28 * math.sin(TWO_PI * 4.0 * t)
            sub = math.sin(TWO_PI * 40.0 * t) * 0.28 + math.sin(TWO_PI * 60.0 * t) * 0.30 + math.sin(TWO_PI * 120.0 * t) * 0.16
            growl = tanh_clip(math.sin(TWO_PI * 60.0 * t) * 0.5 + math.sin(TWO_PI * (541.0 / 3.0) * t) * 0.24, 1.8) * 0.18 * chug_lfo
            c_pos = (li % chug_p) * inv_sr
            impact = (math.sin(TWO_PI * (82.0 + 58.0 * math.exp(-c_pos / 0.015)) * c_pos) * 0.22 + rock_mid[li] * 0.85) * math.exp(-c_pos / 0.042)
            grind = rock_lo[li] * 0.62 * chug_lfo + rock_mid[li] * 0.60 + rock_hi[li] * 0.42
            out[i] = tanh_clip((sub + growl + impact + grind) * 0.85, 1.50)
        return out
    _render_loop_ogg(out_ogg, 3.0, gen, "highpass=f=32,lowpass=f=2800,equalizer=f=110:t=q:w=1.2:g=1.6,acompressor=threshold=-16dB:ratio=2.2:attack=15:release=140:makeup=1.5", -5.8)


def build_loop_crafter_kiln(out_ogg: Path) -> None:
    print("  [Loop 6/10] crafter_kiln_loop.ogg (3.5s)...")
    def gen(lf: int, tf: int) -> array.array:
        rng = random.Random(40106)
        n0 = make_circular_pink_noise(lf, rng)
        hearth = make_biquad_bandpass(n0, 185.0, 1.7, SR, circular=True)
        roar = make_biquad_bandpass(n0, 520.0, 1.5, SR, circular=True)
        ember = array.array("d", [rng.uniform(-1.0, 1.0) if rng.random() < 0.014 else 0.0 for _ in range(lf)])
        ember_bp = make_biquad_bandpass(ember, 2400.0, 2.0, SR, circular=True)
        out = array.array("d", [0.0] * tf)
        inv_sr = 1.0 / SR
        bellows_f = 4.0 / 3.5  # 4 bellows puffs per 3.5s
        for i in range(tf):
            li = i % lf
            t = li * inv_sr
            puff = 0.62 + 0.38 * math.sin(TWO_PI * bellows_f * t)
            brick_hum = math.sin(TWO_PI * 70.0 * t) * 0.16 + math.sin(TWO_PI * 140.0 * t) * 0.10
            out[i] = tanh_clip(brick_hum + hearth[li] * 0.85 * puff + roar[li] * 0.58 * puff + ember_bp[li] * 1.25, 1.42)
        return out
    _render_loop_ogg(out_ogg, 3.5, gen, "highpass=f=38,lowpass=f=3200,acompressor=threshold=-16dB:ratio=2.2:attack=16:release=140:makeup=1.6", -5.8)


def build_loop_crafter_heavy(out_ogg: Path) -> None:
    print("  [Loop 7/10] crafter_heavy_loop.ogg (3.6s)...")
    def gen(lf: int, tf: int) -> array.array:
        rng = random.Random(40107)
        n0 = make_circular_pink_noise(lf, rng)
        steam = make_biquad_bandpass(n0, 1650.0, 1.8, SR, circular=True)
        gear_n = make_biquad_bandpass(n0, 480.0, 2.3, SR, circular=True)
        out = array.array("d", [0.0] * tf)
        inv_sr = 1.0 / SR
        stamp_p = lf / 6.0  # 6 heavy hydraulic strokes per 3.6s
        for i in range(tf):
            li = i % lf
            t = li * inv_sr
            drive = math.sin(TWO_PI * 50.0 * t) * 0.28 + math.sin(TWO_PI * 100.0 * t) * 0.18 + math.sin(TWO_PI * 150.0 * t) * 0.10
            s_pos = (li % stamp_p) * inv_sr
            piston = math.sin(TWO_PI * (54.0 + 70.0 * math.exp(-s_pos / 0.02)) * s_pos) * math.exp(-s_pos / 0.075) * 0.34
            exhaust = steam[li] * max(0.0, math.sin(TWO_PI * (s_pos / 0.24))) * (1.0 if s_pos < 0.24 else 0.0) * 0.45
            out[i] = tanh_clip(drive + gear_n[li] * 0.48 + piston + exhaust, 1.50)
        return out
    _render_loop_ogg(out_ogg, 3.6, gen, "highpass=f=32,lowpass=f=3400,acompressor=threshold=-16dB:ratio=2.4:attack=12:release=120:makeup=1.6", -5.8)


def build_loop_generator_steam(out_ogg: Path) -> None:
    print("  [Loop 8/10] generator_steam_loop.ogg (3.2s)...")
    def gen(lf: int, tf: int) -> array.array:
        rng = random.Random(40108)
        n0 = make_circular_pink_noise(lf, rng)
        hiss_hi = make_biquad_bandpass(n0, 2200.0, 1.5, SR, circular=True)
        hiss_lo = make_biquad_bandpass(n0, 740.0, 1.7, SR, circular=True)
        out = array.array("d", [0.0] * tf)
        inv_sr = 1.0 / SR
        chuff_f = 10.0 / 3.2  # 3.125 Hz steam chuff
        for i in range(tf):
            li = i % lf
            t = li * inv_sr
            boiler = math.sin(TWO_PI * 100.0 * t) * 0.22 + math.sin(TWO_PI * 50.0 * t) * 0.20 + math.sin(TWO_PI * 200.0 * t) * 0.09
            chuff = 0.55 + 0.45 * math.sin(TWO_PI * chuff_f * t)
            out[i] = tanh_clip(boiler + hiss_lo[li] * 0.58 * chuff + hiss_hi[li] * 0.46 * (0.7 + 0.3 * chuff), 1.40)
        return out
    _render_loop_ogg(out_ogg, 3.2, gen, "highpass=f=38,lowpass=f=4200,acompressor=threshold=-16dB:ratio=2.2:attack=14:release=130:makeup=1.5", -5.8)


def build_loop_generator_turbine(out_ogg: Path) -> None:
    print("  [Loop 9/10] generator_turbine_loop.ogg (3.0s)...")
    def gen(lf: int, tf: int) -> array.array:
        rng = random.Random(40109)
        n0 = make_circular_pink_noise(lf, rng)
        rush = make_biquad_bandpass(n0, 1050.0, 1.8, SR, circular=True)
        air = make_biquad_bandpass(n0, 2600.0, 2.2, SR, circular=True)
        out = array.array("d", [0.0] * tf)
        inv_sr = 1.0 / SR
        for i in range(tf):
            li = i % lf
            t = li * inv_sr
            spin = (
                math.sin(TWO_PI * 65.0 * t) * 0.22
                + math.sin(TWO_PI * 130.0 * t) * 0.24
                + math.sin(TWO_PI * 260.0 * t) * 0.14
                + math.sin(TWO_PI * 390.0 * t) * 0.06
            )
            wob = 0.84 + 0.16 * math.sin(TWO_PI * 2.0 * t)
            out[i] = tanh_clip(spin * wob + rush[li] * 0.58 + air[li] * 0.34, 1.38)
        return out
    _render_loop_ogg(out_ogg, 3.0, gen, "highpass=f=36,lowpass=f=4400,acompressor=threshold=-16dB:ratio=2.2:attack=14:release=130:makeup=1.5", -5.8)


def build_loop_reactor_core(out_ogg: Path) -> None:
    print("  [Loop 10/10] reactor_core_loop.ogg (4.0s)...")
    def gen(lf: int, tf: int) -> array.array:
        rng = random.Random(40110)
        n0 = make_circular_pink_noise(lf, rng)
        coolant = make_biquad_bandpass(n0, 420.0, 2.2, SR, circular=True)
        coil_air = make_biquad_bandpass(n0, 1550.0, 3.0, SR, circular=True)
        out = array.array("d", [0.0] * tf)
        inv_sr = 1.0 / SR
        for i in range(tf):
            li = i % lf
            t = li * inv_sr
            swell = 0.76 + 0.24 * math.sin(TWO_PI * 0.5 * t)
            pulse = 0.86 + 0.14 * math.sin(TWO_PI * 3.0 * t)
            core = (
                math.sin(TWO_PI * 45.0 * t) * 0.32
                + math.sin(TWO_PI * 90.0 * t) * 0.25
                + math.sin(TWO_PI * 135.0 * t) * 0.14
                + math.sin(TWO_PI * 180.25 * t) * 0.08  # exact 721 cycles / 4.0s warm beat!
            )
            out[i] = tanh_clip(core * swell * pulse + coolant[li] * 0.52 + coil_air[li] * 0.28 * swell, 1.44)
        return out
    _render_loop_ogg(out_ogg, 4.0, gen, "highpass=f=30,lowpass=f=3000,acompressor=threshold=-16dB:ratio=2.2:attack=16:release=150:makeup=1.6", -5.8)


# ===========================================================================
# PART B: 43 SFX ONESHOTS (.wav, pcm_s16le mono 44.1kHz, <= -3.5 dBFS)
# ===========================================================================

def _build_tone_chime_wav(
    out_wav: Path,
    seed: int,
    notes: List[Tuple[float, float, float, float]],  # (start_s, freq_hz, dur_s, vel)
    total_dur_s: float,
    target_peak_db: float = -4.2,
    harmonic_mode: str = "brass",
    af_extra: str = "",
) -> None:
    rng = random.Random(seed)
    n = int(round(total_dur_s * SR))
    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    click_noise = make_biquad_bandpass(array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)]), 1800.0, 1.8, SR)

    for st_s, f0, dur_s, vel in notes:
        pos = int(round(st_s * SR))
        n_len = min(n - pos, int(round(dur_s * SR)))
        if n_len <= 0:
            continue
        ph = 0.0
        d_ph = f0 * 4096 * inv_sr
        for j in range(n_len):
            t = j * inv_sr
            att = min(1.0, t / 0.008)
            env = att * math.exp(-t / max(dur_s * 0.36, 0.02))
            if harmonic_mode == "brass":
                s = BRASS_TBL[int(ph) & MASK] * 0.72 + math.sin(TWO_PI * f0 * t) * 0.32
            elif harmonic_mode == "bell":
                s = math.sin(TWO_PI * f0 * t) * 0.68 + math.sin(TWO_PI * f0 * 2.0 * t) * 0.24 * math.exp(-t / 0.08) + math.sin(TWO_PI * f0 * 3.0 * t) * 0.12 * math.exp(-t / 0.04)
            elif harmonic_mode == "wood":
                s = math.sin(TWO_PI * f0 * t) * 0.78 + math.sin(TWO_PI * f0 * 3.98 * t) * 0.24 * math.exp(-t / 0.025)
            else:  # relay
                s = math.sin(TWO_PI * f0 * t) * 0.65 + click_noise[(pos + j) % n] * 0.45 * math.exp(-t / 0.005)
            ph += d_ph
            out[pos + j] += s * env * vel

    for i in range(n):
        out[i] = tanh_clip(out[i], 1.45)

    af = "highpass=f=45,lowpass=f=9500"
    if af_extra:
        af += "," + af_extra
    _render_master_wav(out_wav, out, af, target_peak_db, fade_out_s=0.014)


def _build_impact_wav(
    out_wav: Path,
    seed: int,
    dur_s: float,
    f_start: float,
    f_end: float,
    sub_tau: float,
    noise_hz: float,
    latch_s: float | None = None,
    latch_hz: float = 920.0,
    shrapnel_count: int = 0,
    target_peak_db: float = -3.8,
    reverb: bool = True,
) -> None:
    rng = random.Random(seed)
    n = int(round(dur_s * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    n_lo = make_biquad_bandpass(noise, max(120.0, noise_hz * 0.45), 1.0, SR)
    n_mid = make_biquad_bandpass(noise, noise_hz, 1.2, SR)
    n_hi = one_pole_hp(noise, max(1800.0, noise_hz * 2.2), SR)

    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    ph = 0.0
    latch_i = int(round(latch_s * SR)) if latch_s is not None else -1

    debris: List[Tuple[float, float, float]] = []
    for k in range(shrapnel_count):
        debris.append((0.03 + k * (dur_s * 0.55 / max(shrapnel_count, 1)), 900.0 + rng.uniform(0.0, 1900.0), 0.14 * (0.85 ** k)))

    for i in range(n):
        t = i * inv_sr
        f_inst = f_end + (f_start - f_end) * math.exp(-t / max(sub_tau * 0.42, 0.012))
        ph += TWO_PI * f_inst * inv_sr
        sub = math.sin(ph) * math.exp(-t / sub_tau) * 0.92
        blast = (
            n_lo[i] * math.exp(-t / (sub_tau * 1.3)) * 0.72
            + n_mid[i] * math.exp(-t / (sub_tau * 0.85)) * 0.68
            + n_hi[i] * math.exp(-t / 0.012) * 0.55
        )
        latch = 0.0
        if latch_i >= 0 and i >= latch_i:
            tl = (i - latch_i) * inv_sr
            latch = (math.sin(TWO_PI * latch_hz * tl) * 0.25 + n_hi[i] * 0.30) * math.exp(-tl / 0.012)
        shrap = 0.0
        for dt_s, fd, amp in debris:
            if t >= dt_s:
                td = t - dt_s
                if td < 0.06:
                    shrap += (math.sin(TWO_PI * fd * td) * 0.6 + math.sin(TWO_PI * fd * 1.43 * td) * 0.4) * amp * math.exp(-td / 0.012)
        out[i] = tanh_clip(sub + blast + latch + shrap, 1.75)

    af_parts = [
        "highpass=f=34",
        "lowpass=f=9500",
        "equalizer=f=105:t=q:w=1.2:g=2.4",
    ]
    if reverb:
        af_parts.append("aecho=0.86:0.70:18|38:0.18|0.09")
    af_parts.append("acompressor=threshold=-15dB:ratio=3.0:attack=3:release=90:makeup=2.2")
    _render_master_wav(out_wav, out, ",".join(af_parts), target_peak_db, fade_out_s=min(0.028, dur_s * 0.14))


# --- Construction (4) ---

def build_sfx_build_place(p: Path) -> None:
    # Heavy timber & iron frame seating + brass latch + stone gravel settle
    _build_impact_wav(p, 50101, 0.240, 146.0, 46.0, 0.056, 1250.0, latch_s=0.054, latch_hz=860.0, shrapnel_count=3, target_peak_db=-3.7)

def build_sfx_build_complete(p: Path) -> None:
    # Pneumatic lock puff + warm brass/bell confirmation chord
    _build_tone_chime_wav(p, 50102, [(0.0, 440.0, 0.09, 0.35), (0.035, 587.33, 0.14, 0.55), (0.070, 880.0, 0.18, 0.48)], 0.250, -4.0, "bell", "aecho=0.88:0.72:22:0.14")

def build_sfx_deconstruct_start(p: Path) -> None:
    # Unlatching wrench spin + descending wood/iron thud
    _build_tone_chime_wav(p, 50103, [(0.0, 520.0, 0.06, 0.45), (0.04, 340.0, 0.08, 0.45), (0.08, 220.0, 0.10, 0.40)], 0.180, -4.2, "relay")

def build_sfx_deconstruct_refund(p: Path) -> None:
    # Clinking salvaged iron/copper ingots
    _build_tone_chime_wav(p, 50104, [(0.0, 880.0, 0.08, 0.42), (0.045, 1174.66, 0.10, 0.48), (0.095, 1318.51, 0.12, 0.40)], 0.220, -4.2, "bell")


# --- Alarms (8) ---

def build_sfx_alarm_brownout(p: Path) -> None:
    # Sagging dynamo drop + muted brass warning
    _build_tone_chime_wav(p, 50201, [(0.0, 440.0, 0.15, 0.50), (0.14, 293.66, 0.24, 0.55)], 0.380, -4.0, "brass")

def build_sfx_alarm_no_power(p: Path) -> None:
    # Relay breaker trip + low 2-note power-down
    _build_tone_chime_wav(p, 50202, [(0.0, 349.23, 0.11, 0.52), (0.10, 220.0, 0.17, 0.55)], 0.280, -4.0, "relay")

def build_sfx_alarm_no_water(p: Path) -> None:
    # Dry wooden pipe knock + hollow double tone
    _build_tone_chime_wav(p, 50203, [(0.0, 480.0, 0.08, 0.52), (0.10, 480.0, 0.09, 0.48)], 0.220, -4.2, "wood")

def build_sfx_alarm_no_fuel(p: Path) -> None:
    # Low hearth dying tone
    _build_tone_chime_wav(p, 50204, [(0.0, 392.0, 0.10, 0.50), (0.095, 293.66, 0.14, 0.52)], 0.240, -4.2, "brass")

def build_sfx_alarm_output_full(p: Path) -> None:
    # Jammed wooden/brass double ping
    _build_tone_chime_wav(p, 50205, [(0.0, 659.25, 0.08, 0.50), (0.09, 659.25, 0.09, 0.50)], 0.200, -4.2, "wood")

def build_sfx_alarm_overheat(p: Path) -> None:
    # Urgent alternating pressurized steam whistle
    _build_tone_chime_wav(p, 50206, [(0.0, 880.0, 0.10, 0.52), (0.10, 1174.66, 0.10, 0.55), (0.20, 880.0, 0.11, 0.52)], 0.320, -3.8, "brass")

def build_sfx_alarm_acid_damage(p: Path) -> None:
    rng = random.Random(50207)
    dur = 0.240
    n = int(round(dur * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    sizzle = make_biquad_bandpass(noise, 3200.0, 1.6, SR)
    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    for i in range(n):
        t = i * inv_sr
        ping = math.sin(TWO_PI * 740.0 * t) * math.exp(-t / 0.065) * 0.45
        sz = sizzle[i] * math.exp(-t / 0.095) * 0.65
        out[i] = tanh_clip(ping + sz, 1.5)
    _render_master_wav(p, out, "highpass=f=120,lowpass=f=8500", -4.0, fade_out_s=0.018)

def build_sfx_reactor_meltdown_explosion(p: Path) -> None:
    _build_impact_wav(p, 50208, 1.350, 130.0, 32.0, 0.360, 520.0, latch_s=0.140, latch_hz=310.0, shrapnel_count=14, target_peak_db=-3.6)


# --- Weapons W1..W9 (9) ---

def build_sfx_turret_w1_fire(p: Path) -> None:
    # Spring-loaded iron autocannon punch + bolt return
    _build_impact_wav(p, 50301, 0.190, 185.0, 48.0, 0.036, 980.0, latch_s=0.092, latch_hz=1240.0, shrapnel_count=1, target_peak_db=-3.7)

def build_sfx_turret_w2_relay(p: Path) -> None:
    # Crisp light mechanical ammo-feed belt click-clack
    _build_tone_chime_wav(p, 50302, [(0.0, 1180.0, 0.022, 0.45), (0.018, 860.0, 0.026, 0.35)], 0.052, -5.8, "relay")

def build_sfx_turret_w3_fire(p: Path) -> None:
    # Tight twin-barrel brass machinegun bark
    _build_impact_wav(p, 50303, 0.125, 240.0, 68.0, 0.024, 1550.0, latch_s=0.045, latch_hz=1620.0, shrapnel_count=0, target_peak_db=-3.8, reverb=False)

def build_sfx_turret_w4_fire(p: Path) -> None:
    # Heavy flak cannon thump + airburst crack
    _build_impact_wav(p, 50304, 0.210, 175.0, 46.0, 0.048, 820.0, latch_s=0.068, latch_hz=680.0, shrapnel_count=3, target_peak_db=-3.7)

def build_sfx_turret_w5_fire(p: Path) -> None:
    # Pressurized oil-flame thrower whoosh & combustion roar
    rng = random.Random(50305)
    dur = 0.240
    n = int(round(dur * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    roar_lo = make_biquad_bandpass(noise, 340.0, 0.9, SR)
    roar_mid = make_biquad_bandpass(noise, 1100.0, 0.95, SR)
    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    for i in range(n):
        t = i * inv_sr
        att = min(1.0, t / 0.014)
        env = att * math.exp(-t / 0.085)
        pop = math.sin(TWO_PI * (140.0 * math.exp(-t / 0.015) + 55.0) * t) * math.exp(-t / 0.024) * 0.48
        out[i] = tanh_clip(pop + (roar_lo[i] * 0.8 + roar_mid[i] * 0.72) * env, 1.6)
    _render_master_wav(p, out, "highpass=f=45,lowpass=f=6500,acompressor=threshold=-15dB:ratio=2.8:attack=3:release=80:makeup=2.0", -3.8, fade_out_s=0.025)

def build_sfx_turret_w6_fire(p: Path) -> None:
    # Deep heavy mortar / howitzer boom + breech ring
    _build_impact_wav(p, 50306, 0.310, 125.0, 38.0, 0.075, 580.0, latch_s=0.115, latch_hz=540.0, shrapnel_count=2, target_peak_db=-3.7)

def build_sfx_turret_w7_fire(p: Path) -> None:
    # Earthy brass Tesla/arc-coil discharge (transformer hum + crackle snap, no sci-fi laser!)
    rng = random.Random(50307)
    dur = 0.175
    n = int(round(dur * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    arc = make_biquad_bandpass(noise, 2400.0, 1.3, SR)
    snap = one_pole_hp(noise, 3600.0, SR)
    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    for i in range(n):
        t = i * inv_sr
        hum = (math.sin(TWO_PI * 180.0 * t) * 0.45 + math.sin(TWO_PI * 360.0 * t) * 0.25) * math.exp(-t / 0.048)
        crackle = (arc[i] * 0.85 + snap[i] * 0.55) * math.exp(-t / 0.024)
        out[i] = tanh_clip(hum + crackle, 1.75)
    _render_master_wav(p, out, "highpass=f=70,lowpass=f=8500,aecho=0.86:0.65:14:0.15", -3.8, fade_out_s=0.016)

def build_sfx_turret_w8_fire(p: Path) -> None:
    # Pneumatic rocket tube launch (pop + black-powder thruster hiss)
    rng = random.Random(50308)
    dur = 0.215
    n = int(round(dur * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    thrust = make_biquad_bandpass(noise, 1450.0, 1.0, SR)
    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    for i in range(n):
        t = i * inv_sr
        tube_pop = math.sin(TWO_PI * (220.0 * math.exp(-t / 0.016) + 75.0) * t) * math.exp(-t / 0.032) * 0.78
        whoosh = thrust[i] * min(1.0, t / 0.012) * math.exp(-t / 0.078) * 0.82
        out[i] = tanh_clip(tube_pop + whoosh, 1.6)
    _render_master_wav(p, out, "highpass=f=50,lowpass=f=7500,aecho=0.86:0.68:16:0.14", -3.8, fade_out_s=0.020)

def build_sfx_turret_w9_fire(p: Path) -> None:
    # Colossal siege cannon blast
    _build_impact_wav(p, 50309, 0.420, 110.0, 32.0, 0.110, 460.0, latch_s=0.165, latch_hz=420.0, shrapnel_count=4, target_peak_db=-3.6)


# --- Combat & Wave (9) ---

def build_sfx_enemy_hit(p: Path) -> None:
    _build_impact_wav(p, 50401, 0.070, 260.0, 95.0, 0.016, 1400.0, shrapnel_count=1, target_peak_db=-4.2, reverb=False)

def build_sfx_enemy_death_small(p: Path) -> None:
    _build_impact_wav(p, 50402, 0.360, 135.0, 35.0, 0.088, 1050.0, shrapnel_count=7, target_peak_db=-3.7)

def build_sfx_enemy_death_heavy(p: Path) -> None:
    _build_impact_wav(p, 50403, 0.480, 115.0, 30.0, 0.125, 680.0, latch_s=0.09, latch_hz=480.0, shrapnel_count=10, target_peak_db=-3.6)

def build_sfx_boss_spawn_roar(p: Path) -> None:
    # Deep industrial brass war-horn + low tremor
    rng = random.Random(50404)
    dur = 1.250
    n = int(round(dur * SR))
    noise = make_biquad_bandpass(array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)]), 260.0, 1.4, SR)
    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    for i in range(n):
        t = i * inv_sr
        att = min(1.0, t / 0.14)
        env = att * math.exp(-max(0.0, t - 0.55) / 0.35)
        f0 = 55.0 - 5.0 * min(1.0, t / 1.1)
        horn = (
            BRASS_TBL[int(f0 * 4096 * t) & MASK] * 0.55
            + BRASS_TBL[int((f0 * 1.498) * 4096 * t) & MASK] * 0.35
            + math.sin(TWO_PI * f0 * t) * 0.45
        )
        out[i] = tanh_clip((horn + noise[i] * 0.42) * env, 1.65)
    _render_master_wav(p, out, "highpass=f=32,lowpass=f=3500,aecho=0.84:0.75:60|120:0.22|0.12", -3.7, fade_out_s=0.060)

def build_sfx_boss_death_explosion(p: Path) -> None:
    _build_impact_wav(p, 50405, 1.500, 120.0, 28.0, 0.420, 480.0, latch_s=0.220, latch_hz=280.0, shrapnel_count=16, target_peak_db=-3.6)

def build_sfx_landmine_explode(p: Path) -> None:
    _build_impact_wav(p, 50406, 0.250, 150.0, 42.0, 0.058, 950.0, shrapnel_count=5, target_peak_db=-3.7)

def build_sfx_shield_absorb(p: Path) -> None:
    # Warm bronze gong deflection + brief shimmer
    _build_tone_chime_wav(p, 50407, [(0.0, 520.0, 0.14, 0.55), (0.015, 780.0, 0.11, 0.35)], 0.160, -4.2, "bell", "aecho=0.88:0.72:18:0.15")

def build_sfx_building_destroyed(p: Path) -> None:
    _build_impact_wav(p, 50408, 0.340, 118.0, 36.0, 0.088, 720.0, latch_s=0.06, latch_hz=420.0, shrapnel_count=8, target_peak_db=-3.7)

def build_sfx_wave_warning_horn(p: Path) -> None:
    # Classic warm two-blast brass/steam horn
    _build_tone_chime_wav(
        p, 50409,
        [(0.0, 220.0, 0.26, 0.55), (0.0, 330.0, 0.26, 0.32), (0.28, 277.18, 0.36, 0.60), (0.28, 415.30, 0.36, 0.35)],
        0.660, -3.8, "brass", "aecho=0.85:0.74:45|90:0.18|0.10",
    )


# --- RTS (4) ---

def build_sfx_rts_select(p: Path) -> None:
    _build_tone_chime_wav(p, 50501, [(0.0, 620.0, 0.045, 0.50), (0.028, 930.0, 0.055, 0.45)], 0.085, -4.5, "relay")

def build_sfx_rts_order_move(p: Path) -> None:
    _build_tone_chime_wav(p, 50502, [(0.0, 520.0, 0.05, 0.48), (0.042, 780.0, 0.06, 0.50)], 0.105, -4.5, "wood")

def build_sfx_rts_order_attack(p: Path) -> None:
    _build_tone_chime_wav(p, 50503, [(0.0, 740.0, 0.055, 0.52), (0.045, 587.33, 0.070, 0.50)], 0.120, -4.2, "brass")

def build_sfx_rts_order_hold(p: Path) -> None:
    _build_tone_chime_wav(p, 50504, [(0.0, 440.0, 0.045, 0.52), (0.048, 440.0, 0.055, 0.48)], 0.105, -4.4, "wood")


# --- UI (5) ---

def build_sfx_ui_click(p: Path) -> None:
    # Tactile wood/brass microswitch click (~56ms)
    rng = random.Random(50601)
    dur = 0.056
    n = int(round(dur * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    snap = make_biquad_bandpass(noise, 2900.0, 1.6, SR)
    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    ph_b = 0.0
    bounce_i = int(round(0.015 * SR))
    for i in range(n):
        t = i * inv_sr
        det = snap[i] * math.exp(-t / 0.0022) * 0.85
        f_b = 250.0 + 250.0 * math.exp(-t / 0.0045)
        ph_b += TWO_PI * f_b * inv_sr
        body = math.sin(ph_b) * math.exp(-t / 0.0080) * 0.72
        brass = math.sin(TWO_PI * 1680.0 * t) * math.exp(-t / 0.0055) * 0.22
        bnc = (snap[i] * 0.28 + math.sin(TWO_PI * 1340.0 * (t - 0.015)) * 0.12) * math.exp(-(t - 0.015) / 0.0025) if i >= bounce_i else 0.0
        out[i] = tanh_clip(det + body + brass + bnc, 1.40)
    _render_master_wav(p, out, "highpass=f=150,equalizer=f=420:t=q:w=1.3:g=1.6,atrim=0:0.056", -4.2, fade_out_s=0.007)

def build_sfx_ui_hover(p: Path) -> None:
    # Subtle soft parchment / wood brush tick (~35ms, -9.0 dBFS)
    rng = random.Random(50602)
    dur = 0.035
    n = int(round(dur * SR))
    noise = array.array("d", [rng.uniform(-1.0, 1.0) for _ in range(n)])
    brush = make_biquad_bandpass(noise, 3400.0, 1.8, SR)
    out = array.array("d", [0.0] * n)
    inv_sr = 1.0 / SR
    for i in range(n):
        t = i * inv_sr
        wood = math.sin(TWO_PI * 1450.0 * t) * math.exp(-t / 0.0045) * 0.50
        air = brush[i] * math.exp(-t / 0.0020) * 0.55
        out[i] = tanh_clip(wood + air, 1.15)
    _render_master_wav(p, out, "highpass=f=360,lowpass=f=6500,atrim=0:0.035", -9.0, fade_out_s=0.008)

def build_sfx_ui_rotate_toggle(p: Path) -> None:
    _build_tone_chime_wav(p, 50603, [(0.0, 720.0, 0.025, 0.48), (0.018, 920.0, 0.032, 0.45)], 0.055, -4.6, "relay")

def build_sfx_ui_xray_toggle(p: Path) -> None:
    # Mechanical shutter / lens slide
    _build_tone_chime_wav(p, 50604, [(0.0, 460.0, 0.055, 0.44), (0.035, 760.0, 0.075, 0.42)], 0.115, -4.8, "bell")

def build_sfx_ui_error(p: Path) -> None:
    # Dull wooden/iron clunk buzz
    _build_tone_chime_wav(p, 50605, [(0.0, 196.0, 0.075, 0.56), (0.065, 155.56, 0.095, 0.54)], 0.165, -4.2, "brass")


# --- Progression & Outcome (4) ---

def build_sfx_tech_reveal_ping(p: Path) -> None:
    _build_tone_chime_wav(p, 50701, [(0.0, 659.25, 0.12, 0.48), (0.08, 987.77, 0.18, 0.52)], 0.270, -4.2, "bell", "aecho=0.86:0.72:30:0.16")

def build_sfx_tech_unlock_chime(p: Path) -> None:
    _build_tone_chime_wav(
        p, 50702,
        [(0.0, 523.25, 0.16, 0.44), (0.075, 659.25, 0.18, 0.46), (0.15, 783.99, 0.20, 0.48), (0.225, 1046.50, 0.26, 0.54)],
        0.500, -4.0, "bell", "aecho=0.86:0.74:36|72:0.18|0.10",
    )

def build_sfx_victory_fanfare(p: Path) -> None:
    _build_tone_chime_wav(
        p, 50703,
        [
            (0.0, 293.66, 0.30, 0.42), (0.0, 440.0, 0.30, 0.35),
            (0.24, 369.99, 0.28, 0.42), (0.24, 587.33, 0.28, 0.36),
            (0.48, 440.0, 0.30, 0.45), (0.48, 659.25, 0.30, 0.36),
            (0.74, 587.33, 0.95, 0.52), (0.74, 880.0, 0.95, 0.42),
        ],
        1.750, -3.7, "brass", "aecho=0.85:0.76:55|110:0.22|0.12",
    )

def build_sfx_defeat_stinger(p: Path) -> None:
    _build_tone_chime_wav(
        p, 50704,
        [
            (0.0, 293.66, 0.42, 0.48),
            (0.32, 261.63, 0.42, 0.46),
            (0.64, 220.0, 0.45, 0.44),
            (0.96, 146.83, 0.60, 0.52),
        ],
        1.600, -3.8, "brass", "aecho=0.85:0.76:65|130:0.24|0.14",
    )


LOOP_BUILDERS: Dict[str, Callable[[Path], None]] = {
    "drone_mine_loop": build_loop_drone_mine,
    "drone_weld_loop": build_loop_drone_weld,
    "belt_hum_loop": build_loop_belt_hum,
    "pipe_flow_loop": build_loop_pipe_flow,
    "drill_hum_loop": build_loop_drill_hum,
    "crafter_kiln_loop": build_loop_crafter_kiln,
    "crafter_heavy_loop": build_loop_crafter_heavy,
    "generator_steam_loop": build_loop_generator_steam,
    "generator_turbine_loop": build_loop_generator_turbine,
    "reactor_core_loop": build_loop_reactor_core,
}

ONESHOT_BUILDERS: Dict[str, Callable[[Path], None]] = {
    "build_place": build_sfx_build_place,
    "build_complete": build_sfx_build_complete,
    "deconstruct_start": build_sfx_deconstruct_start,
    "deconstruct_refund": build_sfx_deconstruct_refund,
    "alarm_brownout": build_sfx_alarm_brownout,
    "alarm_no_power": build_sfx_alarm_no_power,
    "alarm_no_water": build_sfx_alarm_no_water,
    "alarm_no_fuel": build_sfx_alarm_no_fuel,
    "alarm_output_full": build_sfx_alarm_output_full,
    "alarm_overheat": build_sfx_alarm_overheat,
    "alarm_acid_damage": build_sfx_alarm_acid_damage,
    "reactor_meltdown_explosion": build_sfx_reactor_meltdown_explosion,
    "turret_w1_fire": build_sfx_turret_w1_fire,
    "turret_w2_relay": build_sfx_turret_w2_relay,
    "turret_w3_fire": build_sfx_turret_w3_fire,
    "turret_w4_fire": build_sfx_turret_w4_fire,
    "turret_w5_fire": build_sfx_turret_w5_fire,
    "turret_w6_fire": build_sfx_turret_w6_fire,
    "turret_w7_fire": build_sfx_turret_w7_fire,
    "turret_w8_fire": build_sfx_turret_w8_fire,
    "turret_w9_fire": build_sfx_turret_w9_fire,
    "enemy_hit": build_sfx_enemy_hit,
    "enemy_death_small": build_sfx_enemy_death_small,
    "enemy_death_heavy": build_sfx_enemy_death_heavy,
    "boss_spawn_roar": build_sfx_boss_spawn_roar,
    "boss_death_explosion": build_sfx_boss_death_explosion,
    "landmine_explode": build_sfx_landmine_explode,
    "shield_absorb": build_sfx_shield_absorb,
    "building_destroyed": build_sfx_building_destroyed,
    "wave_warning_horn": build_sfx_wave_warning_horn,
    "rts_select": build_sfx_rts_select,
    "rts_order_move": build_sfx_rts_order_move,
    "rts_order_attack": build_sfx_rts_order_attack,
    "rts_order_hold": build_sfx_rts_order_hold,
    "ui_click": build_sfx_ui_click,
    "ui_hover": build_sfx_ui_hover,
    "ui_rotate_toggle": build_sfx_ui_rotate_toggle,
    "ui_xray_toggle": build_sfx_ui_xray_toggle,
    "ui_error": build_sfx_ui_error,
    "tech_reveal_ping": build_sfx_tech_reveal_ping,
    "tech_unlock_chime": build_sfx_tech_unlock_chime,
    "victory_fanfare": build_sfx_victory_fanfare,
    "defeat_stinger": build_sfx_defeat_stinger,
}
