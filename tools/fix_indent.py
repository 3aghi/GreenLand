#!/usr/bin/env python3
"""Converts leading 4-space indentation to tabs in every .gd file under src/ and tests/.

Usage: python tools/fix_indent.py          # report only
       python tools/fix_indent.py --write  # rewrite files
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def convert(text):
    out = []
    for line in text.split("\n"):
        m = re.match(r"^( +)(?=\S)", line)
        if m and len(m.group(1)) % 4 == 0 and not line.lstrip().startswith("#"):
            line = "\t" * (len(m.group(1)) // 4) + line[len(m.group(1)):]
        out.append(line)
    return "\n".join(out)


def main():
    write = "--write" in sys.argv
    changed = 0
    for d in ("src", "tests"):
        for path in sorted((ROOT / d).rglob("*.gd")):
            text = path.read_text(encoding="utf-8")
            new = convert(text)
            if new != text:
                changed += 1
                print(("fixed " if write else "needs fix ") + str(path.relative_to(ROOT)))
                if write:
                    path.write_text(new, encoding="utf-8")
    print(f"fix_indent: {changed} files {'rewritten' if write else 'need changes'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
