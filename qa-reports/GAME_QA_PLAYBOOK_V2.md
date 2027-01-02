# Game QA Playbook v2 — `c:\MInd` (Option B)

> **Scope:** Repeatable, honest, non-cheating QA gates for `c:\MInd` (Godot 4.8 Typed GDScript). Keeps `src/`, `data/`, `assets/`, `project.godot`, `DESIGN.md`, and `tests/run_tests.gd` untouched unless a fix is explicitly approved.

---

## 1. Anti-Sycophancy Gate (Mandatory Before Every PASS)
1. **No shortcut injection in end-to-end tests:** Real-chain tests (e.g., `K7 → V13 → D6`) must NOT write `input_buffer` / `output_buffer` directly. If a chain does not flow, report `FAIL` with exact measured buffers/rates.
2. **Evidence-backed claims only:** Every `PASS` / `FAIL` cites exact script output, numeric metrics, or captured screenshot paths.
3. **Separate real-save state:** Automated soak, UI smoke, and bot runs use temp paths (`user://_qa_soak_tmp_save.json`) and never overwrite `user://savegame.json` or `user://settings.cfg`.
4. **Keep the regression baseline clean:** Existing `tests/run_tests.gd` (`278/278`) stays frozen as the baseline; new checks live in standalone scripts.
5. **Orphan & latency visibility:** Always log `Performance.OBJECT_ORPHAN_NODE_COUNT` and tick latency (`avg / p95 / p99 / max ms`).

---

## 2. Option B QA Upgrade Suite & Commands

| Upgrade | Script | Purpose | Command |
|---|---|---|---|
| **#1 · Static Contract Lint** | `tests/static_contract_lint.py` | Checks dynamic `.call()` / `.call_deferred()` / `has_method()` / `.connect()` strings against `src/` declarations + Godot allowlist, and cross-checks `data/*.json` `list`/`dict` types vs `.gd` casts. Exit `1` on `HIGH`. | `python c:\MInd\tests\static_contract_lint.py` (add `--json` for CI) |
| **#2 · Real-Chain Soak & Invariants** | `tests/soak_invariants_v2.gd` | Runs **A)** real `K7→V13→D6` + `K3→V8a→D6` (zero injection), **B)** 4-way mirrored `V5` fairness (N/E/S/W), **C)** 70% refund conservation + partial blueprint 100% cancel, **D)** coastal `R7` placement, **E)** 10,000-tick + Wave-20 + Heavy-Mode Save/Load every 1,000 ticks + latency percentiles. | `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/soak_invariants_v2.gd` |
| **#3 · All-90 UI Smoke** | `tests/smoke_all_90_ui.gd` | Boots `main.tscn` in Sandbox, audits `BuildBar` across all 8 tabs (`K,V,M,D,T,W,R,C`) at `1280×720` (`h<=132`, `V/R/C` X-drift `<=2px`), then inspects all 90 buildings at `100%/115%/130%` scale (non-empty title, HP bar visible, `height <= avail_h+2`, `+1/+5` width & padding). | `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/smoke_all_90_ui.gd` |
| **Baseline Regression** | `tests/run_tests.gd` | Existing 278-check deterministic suite (untouched). | `& "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd` |
| **Data Validation** | `tests/validate_data.ps1` | JSON schema & mutation integrity check. | `powershell -File c:\MInd\tests\validate_data.ps1 -RunMutationCheck` |

---

## 3. SBTM Charter Template (For Each Exploratory / Playtest Session)

```markdown
## SBTM Charter — <Session ID>
- **Charter:** Explore <subsystem/flow> using <input/constraints> to discover <risks/defects>.
- **Build / Branch / Commit:** <branch @ short-sha>
- **Timebox:** <e.g., 45 min> (Setup / Test / Bug Investigation / Reporting %)
- **Environment:** Godot 4.8 | <Headless | Vulkan 1280×720 | 1920×1080> | UI Scale <100%/115%/130%>
- **Seed & Save Isolation:** seed=<N> | save=`user://_qa_*` (real save untouched)
- **Pass Criteria:**
  - [ ] Zero GDScript errors / `HIGH` lint findings / `vulkan_stderr.log = 0 B`
  - [ ] All invariants hold (no NaN/INF/negative stock, exact refund/fluid conservation)
  - [ ] Screenshots / numeric metrics attached for every verdict
- **Findings Log:**
  | ID | Severity | Repro / Location | Expected vs Actual | Evidence |
  |---|---|---|---|---|
- **Verdict:** `PASS` / `PASS WITH RISKS` / `FAIL`
```

---

## 4. `c:\MInd` QA Execution Rules
1. **Headless first, Vulkan second:** Run `--check-only`, `static_contract_lint.py`, `soak_invariants_v2.gd`, and `smoke_all_90_ui.gd` headless before launching live Vulkan captures.
2. **Ownership discipline:** QA edits only `tests/*` and `qa-reports/*`. Never silently patch `src/` or `data/` to make a failing check turn green; report defects to PM/owning department.
3. **Log hygiene:** Stop Godot LSP (`tools/godot_lsp.ps1 -Action stop`) before `--import` or PNG overwrites to avoid `.godot/` locks on Windows.
4. **Known high-value checks:** Verify `D6` geothermal piped-lava acceptance (`SimPorts.get_accepted_inputs`), 4-way rotated junction symmetry, `R7` coastal vs inland/deep-ocean rejection, `C1` full-Core backpressure, and `BuildBar` tab X-drift across `V/R/C`.
