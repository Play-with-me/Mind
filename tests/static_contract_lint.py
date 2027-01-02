#!/usr/bin/env python3
"""Static contract linter for c:\\MInd GDScript <-> JSON interfaces.

Scans:
1. Dynamic string-based method/signal references in src/**/*.gd:
   - has_method("..."), .call("..."), .call_deferred("...")
   - .connect("..."), .is_connected("...")
   Compares against all declared `func` / `signal` symbols across src/
   plus curated Godot 4 built-in methods/signals.
2. JSON schema type cross-checks across data/*.json vs .gd casts/typed gets:
   - Detects `as Dictionary` / `: Dictionary =` vs JSON `list`
   - Detects `as Array` / `: Array =` vs JSON `dict`

Exit code:
  0 = no HIGH findings
  1 = one or more HIGH findings
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass, asdict
from pathlib import Path
from typing import Dict, List, Set, Tuple

ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = ROOT / "src"
DATA_DIR = ROOT / "data"

DATA_JSON_FILES = [
    "robots.json",
    "buildings.json",
    "recipes.json",
    "combat.json",
    "resources.json",
    "tech_tree.json",
    "waves.json",
    "biomes.json",
]

# Curated Godot 4 built-in methods commonly invoked dynamically or guarded via has_method
GODOT_BUILTIN_METHODS: Set[str] = {
    # Object / Node
    "get", "set", "has_method", "call", "call_deferred", "callv",
    "connect", "disconnect", "is_connected", "emit_signal",
    "add_child", "remove_child", "queue_free", "free", "is_inside_tree",
    "get_parent", "get_child", "get_children", "get_node", "get_node_or_null",
    "get_tree", "get_viewport", "get_window", "set_process", "set_physics_process",
    "set_process_input", "set_process_unhandled_input", "set_deferred",
    "notify_property_list_changed", "duplicate", "tr", "notification",
    # CanvasItem / Node2D / Control
    "queue_redraw", "show", "hide", "set_visible", "grab_focus", "release_focus",
    "set_anchors_preset", "set_offsets_preset", "reset_size", "set_size",
    "set_position", "set_global_position", "get_global_rect", "get_rect",
    "get_combined_minimum_size", "add_theme_color_override",
    "add_theme_constant_override", "add_theme_font_size_override",
    "add_theme_stylebox_override", "remove_theme_color_override",
    "remove_theme_stylebox_override", "set_custom_minimum_size",
    "set_modulate", "set_self_modulate", "set_material", "get_material",
    "accept_event", "get_theme_stylebox", "get_theme_color", "get_theme_font",
    # Container / Label / Button / ScrollContainer / RichTextLabel / OptionButton
    "set_text", "get_text", "clear", "add_item", "select", "set_pressed",
    "set_pressed_no_signal", "set_value", "set_value_no_signal",
    "ensure_control_visible", "get_v_scroll_bar", "get_h_scroll_bar",
    "append_text", "push_color", "pop", "set_disabled", "set_tooltip_text",
    "popup", "popup_centered", "hide_popup", "move_to_front",
    # Timer / Audio / Viewport / ShaderMaterial / SceneTree / DisplayServer
    "start", "stop", "play", "seek", "set_paused", "is_stopped",
    "set_shader_parameter", "get_shader_parameter", "set_input_as_handled",
    "quit", "change_scene_to_file", "change_scene_to_packed", "reload_current_scene",
    "create_tween", "create_timer", "set_volume_db", "set_pitch_scale",
    "get_visible_rect", "warp_mouse", "set_default_cursor_shape",
    "window_set_mode", "window_set_size", "set_stream",
    "get_screen_center_position", "get_canvas_transform", "get_camera_2d",
    # Animation / Physics / Misc
    "look_at", "rotate", "translate", "to_local", "to_global",
    "set_meta", "get_meta", "has_meta", "remove_meta",
}

# Curated Godot 4 built-in signals
GODOT_BUILTIN_SIGNALS: Set[str] = {
    "ready", "tree_entered", "tree_exiting", "tree_exited", "renamed",
    "visibility_changed", "draw", "item_rect_changed", "hidden",
    "resized", "minimum_size_changed", "size_flags_changed",
    "gui_input", "mouse_entered", "mouse_exited", "focus_entered", "focus_exited",
    "pressed", "button_down", "button_up", "toggled",
    "value_changed", "changed", "drag_started", "drag_ended",
    "text_changed", "text_submitted", "text_set",
    "item_selected", "item_activated", "multi_selected", "nothing_selected",
    "meta_clicked", "meta_hover_started", "meta_hover_ended",
    "timeout", "finished", "animation_finished", "animation_started",
    "size_changed", "close_requested", "go_back_requested",
    "confirmed", "canceled", "popup_hide", "id_pressed", "index_pressed",
    "scroll_started", "scroll_ended", "scrolling",
    "tab_changed", "tab_clicked", "tab_selected",
    "color_changed", "popup_closed",
}

RE_FUNC_DECL = re.compile(r"^\s*(?:static\s+)?func\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(", re.MULTILINE)
RE_SIGNAL_DECL = re.compile(r"^\s*signal\s+([A-Za-z_][A-Za-z0-9_]*)\b", re.MULTILINE)

RE_CALL_STR = re.compile(r'\b(call|call_deferred|has_method)\s*\(\s*"([A-Za-z_][A-Za-z0-9_]*)"')
RE_CONN_STR = re.compile(r'\b(connect|is_connected)\s*\(\s*"([A-Za-z_][A-Za-z0-9_]*)"')

# JSON access patterns in GDScript
RE_AS_CAST = re.compile(
    r'\.get\s*\(\s*"([A-Za-z_][A-Za-z0-9_]*)"[^)\n]*\)\s+as\s+(Dictionary|Array)\b'
    r'|\[\s*"([A-Za-z_][A-Za-z0-9_]*)"\s*\]\s+as\s+(Dictionary|Array)\b'
)
RE_TYPED_GET = re.compile(
    r'\bvar\s+[A-Za-z_][A-Za-z0-9_]*\s*:\s*(Dictionary|Array)(?:\[[^\]]+\])?\s*=\s*[^\n]*?\.get\s*\(\s*"([A-Za-z_][A-Za-z0-9_]*)"'
)
RE_JSON_KEY_SUB = re.compile(r'([A-Za-z_][A-Za-z0-9_]*)\s*=\s*[^\n]*?([A-Za-z_][A-Za-z0-9_]*\.json)')
RE_GET_META_DEFAULT = re.compile(r'\bget_meta\s*\(\s*([^,\n\)]+?)\s*,')


@dataclass
class Finding:
    severity: str  # HIGH | MED | INFO
    category: str
    file: str
    line: int
    symbol: str
    message: str


def strip_comment(line: str) -> str:
    """Strip GDScript # comments while preserving strings."""
    in_quote = ""
    escaped = False
    for idx, ch in enumerate(line):
        if escaped:
            escaped = False
            continue
        if ch == "\\":
            escaped = True
            continue
        if in_quote:
            if ch == in_quote:
                in_quote = ""
        else:
            if ch in ('"', "'"):
                in_quote = ch
            elif ch == "#":
                return line[:idx]
    return line


def collect_gd_symbols(gd_files: List[Path]) -> Tuple[Set[str], Set[str]]:
    funcs: Set[str] = set()
    signals: Set[str] = set()
    for p in gd_files:
        text = p.read_text(encoding="utf-8", errors="replace")
        for m in RE_FUNC_DECL.finditer(text):
            funcs.add(m.group(1))
        for m in RE_SIGNAL_DECL.finditer(text):
            signals.add(m.group(1))
    return funcs, signals


def _collect_json_key_types(obj: object, out: Dict[str, Set[str]], depth: int = 0) -> None:
    if depth > 6:
        return
    if isinstance(obj, dict):
        for k, v in obj.items():
            if isinstance(v, list):
                out.setdefault(k, set()).add("list")
                for elem in v[:20]:
                    _collect_json_key_types(elem, out, depth + 1)
            elif isinstance(v, dict):
                out.setdefault(k, set()).add("dict")
                _collect_json_key_types(v, out, depth + 1)
    elif isinstance(obj, list):
        for elem in obj[:20]:
            _collect_json_key_types(elem, out, depth + 1)


def collect_data_schemas() -> Tuple[Dict[str, Dict[str, Set[str]]], Dict[str, Set[str]]]:
    per_file: Dict[str, Dict[str, Set[str]]] = {}
    aggregate: Dict[str, Set[str]] = {}
    for fname in DATA_JSON_FILES:
        fpath = DATA_DIR / fname
        if not fpath.exists():
            continue
        try:
            payload = json.loads(fpath.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            continue
        ftypes: Dict[str, Set[str]] = {}
        _collect_json_key_types(payload, ftypes)
        per_file[fname] = ftypes
        for k, tset in ftypes.items():
            aggregate.setdefault(k, set()).update(tset)
    return per_file, aggregate


def lint_dynamic_calls(
    gd_files: List[Path],
    declared_funcs: Set[str],
    declared_signals: Set[str],
) -> List[Finding]:
    findings: List[Finding] = []
    # Pre-scan all .call/.call_deferred names so a paired has_method("x") + call("x") escalates accurately
    called_targets: Set[str] = set()
    for p in gd_files:
        for raw_line in p.read_text(encoding="utf-8", errors="replace").splitlines():
            code = strip_comment(raw_line)
            for m in RE_CALL_STR.finditer(code):
                if m.group(1) in ("call", "call_deferred"):
                    called_targets.add(m.group(2))

    for p in gd_files:
        rel = str(p.relative_to(ROOT)).replace("\\", "/")
        lines = p.read_text(encoding="utf-8", errors="replace").splitlines()
        for lineno, raw_line in enumerate(lines, start=1):
            code = strip_comment(raw_line)
            if not code.strip():
                continue

            for m in RE_CALL_STR.finditer(code):
                op, name = m.group(1), m.group(2)
                if name in declared_funcs or name in GODOT_BUILTIN_METHODS:
                    continue
                if op in ("call", "call_deferred"):
                    findings.append(Finding(
                        severity="HIGH",
                        category="missing_dynamic_method",
                        file=rel,
                        line=lineno,
                        symbol=name,
                        message=f'.{op}("{name}") targets a method not declared in src/ and not in built-in allowlist.',
                    ))
                else:
                    # has_method("name") where name doesn't exist anywhere
                    sev = "HIGH" if name in called_targets else "MED"
                    findings.append(Finding(
                        severity=sev,
                        category="missing_has_method_target",
                        file=rel,
                        line=lineno,
                        symbol=name,
                        message=f'has_method("{name}") checks a method not declared in src/ (dead guard or typo).',
                    ))

            for m in RE_CONN_STR.finditer(code):
                op, name = m.group(1), m.group(2)
                if name in declared_signals or name in GODOT_BUILTIN_SIGNALS:
                    continue
                findings.append(Finding(
                    severity="HIGH",
                    category="missing_signal",
                    file=rel,
                    line=lineno,
                    symbol=name,
                    message=f'.{op}("{name}") references a signal not declared in src/ and not in built-in allowlist.',
                ))
    return findings


def _infer_file_json_hints(text: str) -> Set[str]:
    hints: Set[str] = set()
    for fname in DATA_JSON_FILES:
        if fname in text:
            hints.add(fname)
    return hints


def lint_json_type_contracts(
    gd_files: List[Path],
    per_file: Dict[str, Dict[str, Set[str]]],
    aggregate: Dict[str, Set[str]],
) -> List[Finding]:
    findings: List[Finding] = []
    # Restrict checks to keys that only appear as dict OR only as list across ALL loaded JSONs,
    # excluding generic container/UI keys that often live in ad-hoc dictionaries too.
    ambiguous_local_keys = {
        "data", "items", "entries", "children", "meta", "extra", "tags", "groups",
        "size", "position", "color", "colors", "config", "state", "params",
        "options", "values", "list", "map", "result", "results", "warnings",
        "notes", "info", "stats", "effects", "filters", "slots", "layers",
        "blocked_tiles", "tiles", "inputs", "outputs", "cost",
    }

    for p in gd_files:
        rel = str(p.relative_to(ROOT)).replace("\\", "/")
        text = p.read_text(encoding="utf-8", errors="replace")
        hints = _infer_file_json_hints(text)
        lines = text.splitlines()
        in_import_state = False

        for lineno, raw_line in enumerate(lines, start=1):
            code = strip_comment(raw_line)
            if not code.strip():
                continue
            if RE_FUNC_DECL.match(code):
                in_import_state = bool(re.match(r"^\s*func\s+(import_state|load_state|_restore_)", code))
            if in_import_state or "_get_cost_dict(" in code or "state.get(" in code or "robot_mgr.get(" in code:
                continue

            checks: List[Tuple[str, str]] = []
            for m in RE_AS_CAST.finditer(code):
                key = m.group(1) or m.group(3)
                cast_t = m.group(2) or m.group(4)
                checks.append((key, cast_t))
            for m in RE_TYPED_GET.finditer(code):
                cast_t = m.group(1)
                key = m.group(2)
                checks.append((key, cast_t))

            seen_line: Set[Tuple[str, str]] = set()
            for key, cast_t in checks:
                if (key, cast_t) in seen_line:
                    continue
                seen_line.add((key, cast_t))
                if key in ambiguous_local_keys:
                    continue
                expected_json_type = "dict" if cast_t == "Dictionary" else "list"

                # Prefer scoped JSON schema when this .gd file references specific JSON files
                scoped_types: Set[str] = set()
                scoped_sources: List[str] = []
                for fname in sorted(hints):
                    tset = per_file.get(fname, {}).get(key)
                    if tset:
                        scoped_types.update(tset)
                        scoped_sources.append(f"{fname}:{sorted(tset)}")

                agg_types = aggregate.get(key)
                if not agg_types:
                    continue

                if scoped_types and expected_json_type not in scoped_types:
                    findings.append(Finding(
                        severity="HIGH",
                        category="json_type_mismatch",
                        file=rel,
                        line=lineno,
                        symbol=key,
                        message=(
                            f'Key "{key}" accessed as {cast_t} ({expected_json_type}), '
                            f'but referenced JSON schema defines {scoped_sources}.'
                        ),
                    ))
                elif not scoped_types and len(agg_types) == 1 and expected_json_type not in agg_types:
                    # Only flag MED when file doesn't directly name that JSON file (might be passed via Dict)
                    sources = [f for f, schema in per_file.items() if key in schema]
                    findings.append(Finding(
                        severity="MED",
                        category="json_type_mismatch_indirect",
                        file=rel,
                        line=lineno,
                        symbol=key,
                        message=(
                            f'Key "{key}" accessed as {cast_t} ({expected_json_type}), '
                            f'but data/{sources} only defines {sorted(agg_types)}.'
                        ),
                    ))
    return findings


def lint_unsafe_get_meta_default(gd_files: List[Path]) -> List[Finding]:
    """Flag get_meta(key, default) without a nearby has_meta(key) guard (noisy Godot 4.8 error)."""
    findings: List[Finding] = []
    for p in gd_files:
        rel = str(p.relative_to(ROOT)).replace("\\", "/")
        raw_lines = p.read_text(encoding="utf-8", errors="replace").splitlines()
        code_lines = [strip_comment(ln) for ln in raw_lines]
        for idx, code in enumerate(code_lines):
            if "get_meta" not in code:
                continue
            for m in RE_GET_META_DEFAULT.finditer(code):
                key_expr = m.group(1).strip()
                guard_re = re.compile(r'\bhas_meta\s*\(\s*' + re.escape(key_expr) + r'\s*\)')
                win_start = max(0, idx - 3)
                win_end = min(len(code_lines), idx + 4)
                window_text = "\n".join(code_lines[win_start:win_end])
                if not guard_re.search(window_text):
                    findings.append(Finding(
                        severity="HIGH",
                        category="unsafe_get_meta_default",
                        file=rel,
                        line=idx + 1,
                        symbol=key_expr,
                        message=(
                            f'get_meta({key_expr}, default) lacks a has_meta({key_expr}) guard '
                            'on the same line or surrounding 3 lines (causes Godot 4.8 error when unset).'
                        ),
                    ))
    return findings


def main() -> int:
    parser = argparse.ArgumentParser(description="Static contract linter for c:\\MInd")
    parser.add_argument("--json", action="store_true", help="Emit JSON output")
    parser.add_argument("--show-info", action="store_true", help="Include INFO findings in summary")
    args = parser.parse_args()

    gd_files = sorted(SRC_DIR.rglob("*.gd"))
    declared_funcs, declared_signals = collect_gd_symbols(gd_files)
    per_file, aggregate = collect_data_schemas()

    findings: List[Finding] = []
    findings.extend(lint_dynamic_calls(gd_files, declared_funcs, declared_signals))
    findings.extend(lint_json_type_contracts(gd_files, per_file, aggregate))
    findings.extend(lint_unsafe_get_meta_default(gd_files))

    sev_rank = {"HIGH": 0, "MED": 1, "INFO": 2}
    findings.sort(key=lambda f: (sev_rank.get(f.severity, 9), f.file, f.line, f.symbol))

    high_cnt = sum(1 for f in findings if f.severity == "HIGH")
    med_cnt = sum(1 for f in findings if f.severity == "MED")
    info_cnt = sum(1 for f in findings if f.severity == "INFO")

    if args.json:
        payload = {
            "files_scanned": len(gd_files),
            "declared_funcs": len(declared_funcs),
            "declared_signals": len(declared_signals),
            "json_files_scanned": sorted(per_file.keys()),
            "counts": {"HIGH": high_cnt, "MED": med_cnt, "INFO": info_cnt},
            "findings": [asdict(f) for f in findings],
        }
        print(json.dumps(payload, indent=2, ensure_ascii=False))
    else:
        print(
            f"[STATIC CONTRACT LINT] scanned {len(gd_files)} .gd files, "
            f"{len(per_file)} .json files | {len(declared_funcs)} funcs, {len(declared_signals)} signals"
        )
        print(f"Summary: HIGH={high_cnt}  MED={med_cnt}  INFO={info_cnt}")
        for f in findings:
            if f.severity == "INFO" and not args.show_info:
                continue
            print(f"  [{f.severity}] {f.file}:{f.line} ({f.category}) `{f.symbol}` — {f.message}")
        if high_cnt == 0 and med_cnt == 0:
            print("  CLEAN: No contract mismatches found.")

    return 1 if high_cnt > 0 else 0


if __name__ == "__main__":
    sys.exit(main())
