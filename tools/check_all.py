#!/usr/bin/env python3
"""Runs every static check. Run this before producing a handoff zip.

1. fix_indent (report), 2. lint_gd, 3. validate_data, 4. progress (rewrites docs/PROGRESS.md).
Exit code 1 if lint or data validation fails.
"""
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def run(name, *args):
    print(f"\n--- {name} ---")
    return subprocess.run([sys.executable, str(HERE / name), *args]).returncode


def main():
    rc = 0
    run("fix_indent.py")
    rc |= run("lint_gd.py", "--quiet")
    rc |= run("validate_data.py")
    rc |= run("check_language.py")
    rc |= run("progression_audit.py", "--strict")
    run("progress.py")
    print("\ncheck_all:", "FAILED - fix the errors above" if rc else "OK")
    return 1 if rc else 0


if __name__ == "__main__":
    sys.exit(main())
