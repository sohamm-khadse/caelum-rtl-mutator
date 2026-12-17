#!/usr/bin/env python3
"""Starter SymbiYosys (sby) mutation scorer for caelum-rtl-mutator.

Reads manifest.json, generates a BMC .sby harness per mutant using yices,
runs `sby -f`, and writes summary results to scores.json and scores.csv.
"""

from __future__ import annotations

import csv
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

MANIFEST_PATH = Path("manifest.json")
SCORES_JSON = Path("scores.json")
SCORES_CSV = Path("scores.csv")
DEFAULT_DEPTH = int(os.environ.get("SBY_DEPTH", "20"))
DEFAULT_TIMEOUT = int(os.environ.get("SBY_TIMEOUT", "60"))


def load_mutants(manifest_path: Path) -> list[dict[str, Any]]:
    """Load mutant entries from manifest.json."""
    if not manifest_path.exists():
        print(f"[score_mutants] {manifest_path} not found. Run rtl_mutator.py first.")
        return []

    with manifest_path.open("r", encoding="utf-8") as f:
        data = json.load(f)

    if isinstance(data, list):
        return data
    if isinstance(data, dict):
        return data.get("mutants", [])
    return []


def infer_top_module(sv_path: Path, entry: dict[str, Any]) -> str:
    """Use explicit top/module from manifest if present, otherwise stem of original file."""
    for key in ("top", "module", "top_module"):
        if entry.get(key):
            return str(entry[key])
    orig = entry.get("source") or entry.get("original") or ""
    if orig:
        return Path(orig).stem
    return sv_path.stem


def write_sby(
    sby_path: Path,
    sv_path: Path,
    top_module: str,
    depth: int,
    tb_or_props: Path | None = None,
) -> None:
    """Write a minimal SymbiYosys BMC config using yices."""
    files = [sv_path.resolve()]
    if tb_or_props and tb_or_props.exists():
        files.append(tb_or_props.resolve())

    read_lines = "\n".join(f"read -formal {p.name}" for p in files)
    file_lines = "\n".join(str(p) for p in files)

    sby_text = f"""[options]
mode bmc
depth {depth}

[engines]
smtbmc yices

[script]
{read_lines}
prep -top {top_module}

[files]
{file_lines}
"""
    sby_path.write_text(sby_text, encoding="utf-8")


def score_mutant(entry: dict[str, Any], workdir: Path) -> dict[str, Any]:
    """Run SymbiYosys on a single mutant and classify as KILLED / SURVIVED / ERROR."""
    mutant_id = str(entry.get("id") or entry.get("mutant_id") or "unknown")
    mut_file_raw = entry.get("mutant_file") or entry.get("file") or entry.get("path")
    mut_class = str(entry.get("class") or entry.get("category") or "UNKNOWN")

    result = {
        "id": mutant_id,
        "class": mut_class,
        "file": mut_file_raw or "",
        "status": "ERROR",
        "detail": "",
    }

    if not mut_file_raw:
        result["detail"] = "missing mutant file path in manifest"
        return result

    sv_path = Path(mut_file_raw)
    if not sv_path.exists():
        result["detail"] = f"file not found: {sv_path}"
        return result

    top_module = infer_top_module(sv_path, entry)
    props_raw = entry.get("props_file") or entry.get("sva_file")
    props_path = Path(props_raw) if props_raw else None

    sby_path = workdir / f"{mutant_id}.sby"
    write_sby(sby_path, sv_path, top_module, DEFAULT_DEPTH, props_path)

    try:
        proc = subprocess.run(
            ["sby", "-f", str(sby_path)],
            cwd=str(workdir),
            capture_output=True,
            text=True,
            timeout=DEFAULT_TIMEOUT,
        )
    except subprocess.TimeoutExpired:
        result["status"] = "TIMEOUT"
        result["detail"] = f"exceeded {DEFAULT_TIMEOUT}s"
        return result

    # SymbiYosys exit codes: 0 = PASS (survived), 2 = FAIL (killed), others = ERROR
    if proc.returncode == 0:
        result["status"] = "SURVIVED"
    elif proc.returncode == 2:
        result["status"] = "KILLED"
    else:
        result["status"] = "ERROR"
        tail = (proc.stderr or proc.stdout).strip().splitlines()[-1:] or ["sby error"]
        result["detail"] = tail[0]

    return result


def main() -> int:
    if shutil.which("sby") is None:
        print("[score_mutants] `sby` not found on PATH.", file=sys.stderr)
        return 1

    mutants = load_mutants(MANIFEST_PATH)
    if not mutants:
        print("[score_mutants] No mutants to score.")
        SCORES_JSON.write_text(json.dumps({"summary": {}, "results": []}, indent=2))
        return 0

    results: list[dict[str, Any]] = []
    with tempfile.TemporaryDirectory(prefix="sby_score_") as tmp:
        workdir = Path(tmp)
        for entry in mutants:
            res = score_mutant(entry, workdir)
            results.append(res)
            print(f"  [{res['status']:8}] {res['id']} ({res['class']})")

    killed = sum(1 for r in results if r["status"] == "KILLED")
    survived = sum(1 for r in results if r["status"] == "SURVIVED")
    errors = sum(1 for r in results if r["status"] in ("ERROR", "TIMEOUT"))
    scorable = killed + survived
    kill_rate = (killed / scorable * 100.0) if scorable else 0.0

    summary = {
        "total": len(results),
        "killed": killed,
        "survived": survived,
        "errors_or_timeouts": errors,
        "kill_rate_pct": round(kill_rate, 2),
    }

    SCORES_JSON.write_text(
        json.dumps({"summary": summary, "results": results}, indent=2),
        encoding="utf-8",
    )

    with SCORES_CSV.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=["id", "class", "file", "status", "detail"])
        writer.writeheader()
        writer.writerows(results)

    print("\n--- Formal Kill Summary ---")
    print(f"Total: {summary['total']} | Killed: {killed} | Survived: {survived} | Errors: {errors}")
    print(f"Kill Rate: {summary['kill_rate_pct']}%")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
