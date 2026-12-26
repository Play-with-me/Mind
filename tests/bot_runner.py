#!/usr/bin/env python3
"""
Black-Box Real-Window Player Bot Runner (Phòng 6 · QA & Verification)
Drives tests/player_bot_bridge.gd on a real Vulkan Godot 4.8 window (NO --headless),
captures STDOUT/STDERR logs, generates 64px coordinate ruler PNGs (*_ruler.png),
computes Pillow RMS pixel-diff, flags [SUSPECT_DEAD_CLICK], and records replayable traces.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import subprocess
import sys
import threading
import time
from pathlib import Path
from typing import Any

from PIL import Image, ImageChops, ImageDraw, ImageFont

PROJECT_ROOT = Path(r"c:\MInd")
GODOT_CONSOLE_EXE = Path(
    r"C:\Users\kyuu4\AppData\Local\Programs\Godot\Godot_v4.8-stable_win64_console.exe"
)
GODOT_CMD = Path(r"C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd")
BRIDGE_SCRIPT = "res://tests/player_bot_bridge.gd"

INTERACTIVE_ACTION_TYPES = {"click", "hold_mouse", "drag", "key_tap", "key_hold"}


def get_godot_executable() -> list[str]:
    if GODOT_CONSOLE_EXE.exists():
        return [str(GODOT_CONSOLE_EXE)]
    if GODOT_CMD.exists():
        return [str(GODOT_CMD)]
    return ["godot"]


def atomic_write_json(path: Path, data: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + ".tmp")
    tmp.write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding="utf-8")
    os.replace(tmp, path)


def read_json_safe(path: Path) -> Any | None:
    if not path.exists():
        return None
    try:
        txt = path.read_text(encoding="utf-8")
        if not txt.strip():
            return None
        return json.loads(txt)
    except Exception:
        return None


def _get_font(size: int = 11) -> ImageFont.ImageFont | ImageFont.FreeTypeFont:
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


def generate_ruler_png(src_png: Path, dst_ruler_png: Path | None = None) -> Path:
    if dst_ruler_png is None:
        dst_ruler_png = src_png.with_name(f"{src_png.stem}_ruler.png")
    with Image.open(src_png) as raw:
        base = raw.convert("RGBA")
    w, h = base.size
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    font = _get_font(11)

    for x in range(0, w, 64):
        is_major = (x % 256 == 0)
        color = (0, 235, 255, 130) if is_major else (0, 210, 255, 70)
        draw.line([(x, 0), (x, h)], fill=color, width=1)

    for y in range(0, h, 64):
        is_major = (y % 256 == 0)
        color = (0, 235, 255, 130) if is_major else (0, 210, 255, 70)
        draw.line([(0, y), (w, y)], fill=color, width=1)

    for x in range(0, w, 64):
        label = str(x)
        bx0 = x + 2
        by0 = 2
        bx1 = min(w - 1, bx0 + max(16, len(label) * 7 + 4))
        by1 = by0 + 14
        draw.rectangle([bx0, by0, bx1, by1], fill=(8, 12, 20, 195))
        draw.text((bx0 + 2, by0 + 1), label, fill=(255, 240, 120, 245), font=font)

    for y in range(64, h, 64):
        label = str(y)
        bx0 = 2
        by0 = y + 2
        bx1 = bx0 + max(20, len(label) * 7 + 4)
        by1 = min(h - 1, by0 + 14)
        draw.rectangle([bx0, by0, bx1, by1], fill=(8, 12, 20, 195))
        draw.text((bx0 + 2, by0 + 1), label, fill=(140, 245, 255, 245), font=font)

    for y in range(256, h, 256):
        for x in range(256, w, 256):
            label = f"{x},{y}"
            bx0 = x + 3
            by0 = y + 3
            bx1 = min(w - 1, bx0 + len(label) * 7 + 4)
            by1 = min(h - 1, by0 + 14)
            draw.ellipse([x - 3, y - 3, x + 3, y + 3], outline=(255, 220, 80, 220), width=1)
            draw.rectangle([bx0, by0, bx1, by1], fill=(10, 14, 24, 185))
            draw.text((bx0 + 2, by0 + 1), label, fill=(255, 230, 110, 235), font=font)

    composited = Image.alpha_composite(base, overlay).convert("RGB")
    composited.save(dst_ruler_png, format="PNG")
    return dst_ruler_png


def compute_rms_diff(prev_png: Path | None, curr_png: Path | None) -> float:
    if prev_png is None or curr_png is None or not prev_png.exists() or not curr_png.exists():
        return -1.0
    with Image.open(prev_png) as img_a, Image.open(curr_png) as img_b:
        a_rgb = img_a.convert("RGB")
        b_rgb = img_b.convert("RGB")
        if a_rgb.size != b_rgb.size:
            b_rgb = b_rgb.resize(a_rgb.size)
        diff = ImageChops.difference(a_rgb, b_rgb)
        hist = diff.histogram()
        w, h = a_rgb.size
        sq = sum(count * ((idx % 256) ** 2) for idx, count in enumerate(hist))
        return round(math.sqrt(sq / float(w * h * 3)), 4)


def has_interactive_action(actions: list[dict[str, Any]]) -> bool:
    for act in actions:
        if not isinstance(act, dict):
            continue
        kind = str(act.get("type", act.get("action", ""))).lower()
        if kind in INTERACTIVE_ACTION_TYPES:
            return True
    return False


def is_pid_alive(pid: int) -> bool:
    if pid <= 0:
        return False
    if os.name == "nt":
        try:
            res = subprocess.run(
                ["tasklist", "/FI", f"PID eq {pid}", "/NH"],
                capture_output=True,
                text=True,
                timeout=5,
            )
            return str(pid) in res.stdout
        except Exception:
            return True
    try:
        os.kill(pid, 0)
        return True
    except OSError:
        return False


def _pump_stream(stream: Any, log_path: Path) -> None:
    with log_path.open("a", encoding="utf-8", errors="replace") as fh:
        for line in iter(stream.readline, ""):
            fh.write(line)
            fh.flush()
    stream.close()


def cmd_host(args: argparse.Namespace) -> int:
    session_dir = Path(args.session).resolve()
    session_dir.mkdir(parents=True, exist_ok=True)

    for pattern in ("cmd_*.json", "result_*.json", "*.tmp"):
        for f in session_dir.glob(pattern):
            f.unlink(missing_ok=True)
    for name in ("status.json", "session_pid.txt", "godot_stdout.log", "godot_stderr.log"):
        (session_dir / name).unlink(missing_ok=True)

    stdout_log = session_dir / "godot_stdout.log"
    stderr_log = session_dir / "godot_stderr.log"
    stdout_log.write_text("", encoding="utf-8")
    stderr_log.write_text("", encoding="utf-8")

    trace_path = session_dir / "trace.json"
    atomic_write_json(trace_path, {"version": 1, "steps": []})

    godot_cmd = get_godot_executable() + [
        "--path",
        str(PROJECT_ROOT),
        "--script",
        BRIDGE_SCRIPT,
        "--",
        "--session",
        str(session_dir),
    ]

    proc = subprocess.Popen(
        godot_cmd,
        cwd=str(PROJECT_ROOT),
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        encoding="utf-8",
        errors="replace",
        bufsize=1,
    )
    (session_dir / "session_pid.txt").write_text(str(proc.pid), encoding="utf-8")

    t_out = threading.Thread(target=_pump_stream, args=(proc.stdout, stdout_log), daemon=True)
    t_err = threading.Thread(target=_pump_stream, args=(proc.stderr, stderr_log), daemon=True)
    t_out.start()
    t_err.start()

    status_path = session_dir / "status.json"
    deadline = time.monotonic() + float(args.ready_timeout)
    ready_status: dict[str, Any] | None = None
    while time.monotonic() < deadline:
        if proc.poll() is not None:
            print(
                f"[HOST ERROR] Godot exited early with code {proc.returncode}. Check {stderr_log}",
                file=sys.stderr,
                flush=True,
            )
            t_out.join(timeout=2)
            t_err.join(timeout=2)
            return proc.returncode or 1
        st = read_json_safe(status_path)
        if isinstance(st, dict) and st.get("state") == "ready":
            ready_status = st
            break
        time.sleep(0.1)

    if ready_status is None:
        print(f"[HOST ERROR] Timed out waiting for {status_path}", file=sys.stderr, flush=True)
        proc.terminate()
        return 1

    step0_png = session_dir / str(ready_status.get("png", "step_00.png"))
    ruler0 = generate_ruler_png(step0_png)
    print(
        f"[HOST] Ready pid={proc.pid} step=0 png={step0_png} ruler={ruler0} "
        f"size={ready_status.get('width')}x{ready_status.get('height')}",
        flush=True,
    )

    rc = proc.wait()
    t_out.join(timeout=3)
    t_err.join(timeout=3)
    print(f"[HOST] Godot exited cleanly (code={rc}).", flush=True)
    return rc


def _load_actions_arg(actions_arg: str) -> list[dict[str, Any]]:
    candidate = Path(actions_arg)
    if candidate.exists() and candidate.is_file():
        data = json.loads(candidate.read_text(encoding="utf-8"))
    else:
        data = json.loads(actions_arg)
    if isinstance(data, list):
        return data
    if isinstance(data, dict) and isinstance(data.get("actions"), list):
        return data["actions"]
    raise ValueError("--actions must be a JSON array or an object containing 'actions'")


def _get_session_pid(session_dir: Path) -> int:
    pid_file = session_dir / "session_pid.txt"
    if pid_file.exists():
        try:
            return int(pid_file.read_text(encoding="utf-8").strip())
        except Exception:
            pass
    st = read_json_safe(session_dir / "status.json")
    if isinstance(st, dict) and "pid" in st:
        return int(st["pid"])
    return -1


def cmd_step(args: argparse.Namespace) -> int:
    session_dir = Path(args.session).resolve()
    status_path = session_dir / "status.json"
    stderr_log = session_dir / "godot_stderr.log"

    deadline = time.monotonic() + 15.0
    status: dict[str, Any] | None = None
    while time.monotonic() < deadline:
        st = read_json_safe(status_path)
        if isinstance(st, dict) and st.get("state") == "ready":
            status = st
            break
        time.sleep(0.1)
    if status is None:
        print(f"[STEP ERROR] Session not ready at {session_dir}", file=sys.stderr)
        return 1

    actions = _load_actions_arg(args.actions)
    prev_step = int(status.get("step", 0))
    cmd_id = prev_step + 1
    prev_png_name = str(status.get("png", f"step_{prev_step:02d}.png"))
    prev_png = session_dir / prev_png_name if prev_png_name else None

    stderr_before = stderr_log.read_text(encoding="utf-8", errors="replace").splitlines() if stderr_log.exists() else []

    cmd_path = session_dir / f"cmd_{cmd_id:04d}.json"
    res_path = session_dir / f"result_{cmd_id:04d}.json"
    atomic_write_json(cmd_path, {"cmd_id": cmd_id, "actions": actions})

    pid = _get_session_pid(session_dir)
    wait_deadline = time.monotonic() + float(args.timeout)
    result: dict[str, Any] | None = None
    while time.monotonic() < wait_deadline:
        res = read_json_safe(res_path)
        if isinstance(res, dict) and int(res.get("cmd_id", -1)) == cmd_id:
            result = res
            break
        if pid > 0 and not is_pid_alive(pid):
            print(f"[STEP ERROR] Godot process {pid} terminated before result_{cmd_id:04d}.json", file=sys.stderr)
            return 1
        time.sleep(0.05)

    if result is None:
        print(f"[STEP ERROR] Timed out waiting for {res_path}", file=sys.stderr)
        return 1

    png_name = str(result.get("png", ""))
    curr_png = (session_dir / png_name) if png_name else None
    ruler_png: Path | None = None
    if curr_png is not None and curr_png.exists():
        ruler_png = generate_ruler_png(curr_png)

    extra_rulers: list[str] = []
    for shot_name in result.get("screenshots", []):
        shot_path = session_dir / str(shot_name)
        if shot_path.exists():
            extra_rulers.append(str(generate_ruler_png(shot_path)))

    rms_diff = compute_rms_diff(prev_png, curr_png)
    dead_click_flag = (
        has_interactive_action(actions)
        and rms_diff >= 0.0
        and rms_diff < 0.5
        and not bool(result.get("quitting", False))
    )

    stderr_after = stderr_log.read_text(encoding="utf-8", errors="replace").splitlines() if stderr_log.exists() else []
    new_stderr_lines = stderr_after[len(stderr_before):]

    trace_path = session_dir / "trace.json"
    trace_data = read_json_safe(trace_path)
    if not isinstance(trace_data, dict):
        trace_data = {"version": 1, "steps": []}
    steps_list: list[dict[str, Any]] = trace_data.setdefault("steps", [])
    step_record = {
        "cmd_id": cmd_id,
        "actions": actions,
        "png": png_name,
        "ruler_png": ruler_png.name if ruler_png else "",
        "screenshots": result.get("screenshots", []),
        "extra_rulers": extra_rulers,
        "rms_diff": rms_diff,
        "dead_click_flag": dead_click_flag,
        "frame_count": result.get("frame_count", 0),
        "frame_ms_p95": result.get("frame_ms_p95", 0.0),
        "new_stderr_lines": new_stderr_lines,
    }
    steps_list.append(step_record)
    atomic_write_json(trace_path, trace_data)

    flag_str = "[SUSPECT_DEAD_CLICK]" if dead_click_flag else "OK"
    print(
        f"step={cmd_id} png={curr_png} ruler_png={ruler_png} "
        f"rms_diff={rms_diff:.4f} dead_click_flag={flag_str} "
        f"frame_ms_p95={result.get('frame_ms_p95', 0.0)} "
        f"new_stderr_lines={len(new_stderr_lines)}"
    )
    if new_stderr_lines:
        for line in new_stderr_lines:
            print(f"  [STDERR] {line}")
    return 0


def cmd_stop(args: argparse.Namespace) -> int:
    session_dir = Path(args.session).resolve()
    status_path = session_dir / "status.json"
    stderr_log = session_dir / "godot_stderr.log"

    st = read_json_safe(status_path)
    pid = _get_session_pid(session_dir)
    next_id = int(st.get("step", 0)) + 1 if isinstance(st, dict) else 1

    if pid <= 0 or is_pid_alive(pid):
        cmd_path = session_dir / f"cmd_{next_id:04d}.json"
        res_path = session_dir / f"result_{next_id:04d}.json"
        atomic_write_json(cmd_path, {"cmd_id": next_id, "actions": [{"type": "quit"}]})
        deadline = time.monotonic() + 10.0
        while time.monotonic() < deadline:
            if res_path.exists():
                break
            if pid > 0 and not is_pid_alive(pid):
                break
            time.sleep(0.05)

    if pid > 0:
        exit_deadline = time.monotonic() + 10.0
        while time.monotonic() < exit_deadline and is_pid_alive(pid):
            time.sleep(0.1)
        if is_pid_alive(pid):
            print(f"[STOP WARN] Force killing Godot pid={pid}", file=sys.stderr)
            if os.name == "nt":
                subprocess.run(["taskkill", "/F", "/PID", str(pid)], capture_output=True)
            else:
                os.kill(pid, 9)

    trace_path = session_dir / "trace.json"
    trace_data = read_json_safe(trace_path)
    if not isinstance(trace_data, dict):
        trace_data = {"version": 1, "steps": []}

    stderr_lines = stderr_log.read_text(encoding="utf-8", errors="replace").splitlines() if stderr_log.exists() else []
    trace_data["stderr_line_count"] = len(stderr_lines)
    trace_data["stderr_lines"] = stderr_lines
    atomic_write_json(trace_path, trace_data)

    if args.save_trace:
        save_path = Path(args.save_trace).resolve()
        atomic_write_json(save_path, trace_data)
        print(f"[STOP] Trace saved to {save_path}")

    alive_after = is_pid_alive(pid) if pid > 0 else False
    print(
        f"[STOP] Session closed. steps={len(trace_data.get('steps', []))} "
        f"stderr_lines={len(stderr_lines)} process_alive={alive_after}"
    )
    if stderr_lines:
        for line in stderr_lines:
            print(f"  [STDERR] {line}")
    return 0


def cmd_replay(args: argparse.Namespace) -> int:
    trace_path = Path(args.trace).resolve()
    out_dir = Path(args.out).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    stdout_log = out_dir / "godot_stdout.log"
    stderr_log = out_dir / "godot_stderr.log"
    godot_cmd = get_godot_executable() + [
        "--path",
        str(PROJECT_ROOT),
        "--script",
        BRIDGE_SCRIPT,
        "--",
        "--trace",
        str(trace_path),
        "--out",
        str(out_dir),
    ]

    proc = subprocess.run(
        godot_cmd,
        cwd=str(PROJECT_ROOT),
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=int(args.timeout),
    )
    stdout_log.write_text(proc.stdout, encoding="utf-8")
    stderr_log.write_text(proc.stderr, encoding="utf-8")

    stderr_lines = [ln for ln in proc.stderr.splitlines() if ln.strip()]
    if proc.returncode != 0:
        print(f"[REPLAY ERROR] Godot exited with code {proc.returncode}", file=sys.stderr)
        if stderr_lines:
            print("\n".join(stderr_lines), file=sys.stderr)
        return proc.returncode

    res_path = out_dir / "replay_results.json"
    replay_res = read_json_safe(res_path)
    if not isinstance(replay_res, dict):
        print(f"[REPLAY ERROR] Missing {res_path}", file=sys.stderr)
        return 1

    trace_data = read_json_safe(trace_path)
    trace_steps = trace_data.get("steps", []) if isinstance(trace_data, dict) else []

    init_png = out_dir / str(replay_res.get("initial_png", "step_00.png"))
    prev_png: Path | None = init_png if init_png.exists() else None
    if prev_png is not None:
        generate_ruler_png(prev_png)

    summary_steps: list[dict[str, Any]] = []
    dead_click_count = 0
    for idx, st in enumerate(replay_res.get("steps", [])):
        cmd_id = int(st.get("cmd_id", idx + 1))
        png_name = str(st.get("png", ""))
        curr_png = (out_dir / png_name) if png_name else None
        ruler_png: Path | None = None
        if curr_png is not None and curr_png.exists():
            ruler_png = generate_ruler_png(curr_png)

        for shot_name in st.get("screenshots", []):
            shot_path = out_dir / str(shot_name)
            if shot_path.exists():
                generate_ruler_png(shot_path)

        rms = compute_rms_diff(prev_png, curr_png)
        actions = []
        if idx < len(trace_steps) and isinstance(trace_steps[idx], dict):
            actions = trace_steps[idx].get("actions", [])
        dead_flag = (
            has_interactive_action(actions)
            and rms >= 0.0
            and rms < 0.5
            and not bool(st.get("quitting", False))
        )
        if dead_flag:
            dead_click_count += 1

        summary_steps.append({
            "cmd_id": cmd_id,
            "png": png_name,
            "ruler_png": ruler_png.name if ruler_png else "",
            "rms_diff": rms,
            "dead_click_flag": dead_flag,
            "frame_ms_p95": st.get("frame_ms_p95", 0.0),
        })
        flag_str = "[SUSPECT_DEAD_CLICK]" if dead_flag else "OK"
        print(
            f"replay step={cmd_id} png={png_name} ruler={ruler_png.name if ruler_png else ''} "
            f"rms_diff={rms:.4f} dead_click={flag_str} frame_ms_p95={st.get('frame_ms_p95', 0.0)}"
        )
        if curr_png is not None and curr_png.exists():
            prev_png = curr_png

    summary = {
        "trace": str(trace_path),
        "out_dir": str(out_dir),
        "overall_frame_ms_p95": replay_res.get("overall_frame_ms_p95", 0.0),
        "dead_click_count": dead_click_count,
        "stderr_line_count": len(stderr_lines),
        "stderr_lines": stderr_lines,
        "steps": summary_steps,
    }
    atomic_write_json(out_dir / "replay_summary.json", summary)
    print(
        f"[REPLAY DONE] steps={len(summary_steps)} overall_frame_ms_p95={summary['overall_frame_ms_p95']} "
        f"dead_clicks={dead_click_count} stderr_lines={len(stderr_lines)}"
    )
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="MInd Black-Box Real-Window Player Bot Runner")
    sub = parser.add_subparsers(dest="subcommand", required=True)

    p_host = sub.add_parser("host", help="Launch persistent Godot Vulkan window in session mode")
    p_host.add_argument("--session", required=True, help="Session IPC directory")
    p_host.add_argument("--ready-timeout", type=float, default=20.0, help="Seconds to wait for step_00")

    p_step = sub.add_parser("step", help="Send a batch of player actions to running session")
    p_step.add_argument("--session", required=True, help="Session IPC directory")
    p_step.add_argument("--actions", required=True, help="JSON file path or inline JSON array")
    p_step.add_argument("--timeout", type=float, default=60.0, help="Seconds to wait for step result")

    p_stop = sub.add_parser("stop", help="Quit Godot cleanly and finalize trace.json")
    p_stop.add_argument("--session", required=True, help="Session IPC directory")
    p_stop.add_argument("--save-trace", default="", help="Optional path to copy final trace.json")

    p_replay = sub.add_parser("replay", help="Replay a saved trace.json on a fresh Vulkan window")
    p_replay.add_argument("--trace", required=True, help="Path to trace JSON file")
    p_replay.add_argument("--out", required=True, help="Output directory for replay screenshots & summary")
    p_replay.add_argument("--timeout", type=int, default=180, help="Max replay seconds")

    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()
    if args.subcommand == "host":
        return cmd_host(args)
    if args.subcommand == "step":
        return cmd_step(args)
    if args.subcommand == "stop":
        return cmd_stop(args)
    if args.subcommand == "replay":
        return cmd_replay(args)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
