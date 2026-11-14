#!/usr/bin/env python3
"""Creates the handoff zip: dist/GreenLand_handoff_NNN.zip and bumps docs/VERSION.txt.

Excludes .godot/, build/, dist/, caches, keystores and apk files.

PROMPT RULE: PROMPT.txt (the prompt for the next AI session) MUST be inside every zip, and its line
"CURRENT STATE (handoff NNN)" must name the number of the zip being made. If it does not, this tool
stops with an error and creates nothing. HANDOFF_LOG.txt must also end with an entry whose
"Zip out" names the same number.

Usage: python tools/make_zip.py
"""
import re
import shutil
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXCLUDE_DIRS = {".godot", ".import", "build", "dist", "__pycache__", ".git"}
EXCLUDE_SUFFIX = {".apk", ".aab", ".keystore", ".jks", ".pyc"}


def check_prompt_and_log(nxt):
    """Returns a list of problems; empty when PROMPT.txt and HANDOFF_LOG.txt are ready for zip nxt."""
    problems = []
    prompt = ROOT / "PROMPT.txt"
    if not prompt.exists():
        problems.append("PROMPT.txt is missing from the project root. Every zip must contain it.")
    else:
        m = re.search(r"CURRENT STATE \(handoff (\d+)\)", prompt.read_text(encoding="utf-8"))
        if not m:
            problems.append("PROMPT.txt has no line 'CURRENT STATE (handoff NNN)'.")
        elif int(m.group(1)) != nxt:
            problems.append(f"PROMPT.txt says handoff {m.group(1)} but this zip is {nxt:03d}. "
                            f"Update the CURRENT STATE section of PROMPT.txt for the next AI.")
    log = ROOT / "HANDOFF_LOG.txt"
    if log.exists():
        entries = re.findall(r"Zip out: GreenLand_handoff_(\d+)", log.read_text(encoding="utf-8"))
        if not entries or int(entries[-1]) != nxt:
            problems.append(f"The last HANDOFF_LOG.txt entry must say 'Zip out: GreenLand_handoff_{nxt:03d}'.")
    else:
        problems.append("HANDOFF_LOG.txt is missing.")
    return problems


def main():
    vfile = ROOT / "docs" / "VERSION.txt"
    cur = int(vfile.read_text().strip() or 0) if vfile.exists() else 0
    nxt = cur + 1
    problems = check_prompt_and_log(nxt)
    if problems:
        for p in problems:
            print("make_zip ERROR: " + p)
        print("make_zip: nothing was created. Fix the above and run again.")
        return 1
    vfile.write_text(f"{nxt:03d}\n")
    out_dir = ROOT / "dist"
    out_dir.mkdir(exist_ok=True)
    out = out_dir / f"GreenLand_handoff_{nxt:03d}.zip"
    count = 0
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for p in sorted(ROOT.rglob("*")):
            rel = p.relative_to(ROOT)
            if p.is_dir() or any(part in EXCLUDE_DIRS for part in rel.parts):
                continue
            if p.suffix in EXCLUDE_SUFFIX:
                continue
            z.write(p, Path("GreenLand") / rel)
            count += 1
    shutil.copyfile(ROOT / "PROMPT.txt", out_dir / f"PROMPT_for_next_AI_{nxt:03d}.txt")
    print(f"make_zip: {count} files -> {out.relative_to(ROOT)} ({out.stat().st_size // 1024} KB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
