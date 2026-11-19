#!/usr/bin/env python3
"""Builds manifest.json for the model viewer from git-tracked .glb/.gltf/.vrm files.
usage: build_manifest.py [--base ../../] [--only-prefix assets/] [--out manifest.json]"""
import argparse, json, os, subprocess
ap = argparse.ArgumentParser()
ap.add_argument("--base", default="../../")
ap.add_argument("--only-prefix", default="")
ap.add_argument("--suffix", default="")
ap.add_argument("--encoding", default="")
ap.add_argument("--max-size", type=int, default=0)
ap.add_argument("--out", default="manifest.json")
a = ap.parse_args()
root = subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip()
files = subprocess.check_output(["git", "-C", root, "ls-files"], text=True).splitlines()
models = []
for p in files:
    if not p.lower().endswith((".glb", ".gltf", ".vrm")) or not p.startswith(a.only_prefix):
        continue
    if a.max_size and os.path.getsize(os.path.join(root, p)) > a.max_size:
        continue
    parts = p.split("/")
    group = "بازی" if parts[0] == "assets" else "کتابخانه"
    cat = parts[2] if parts[0] == "assets" and len(parts) > 3 else (parts[2] if len(parts) > 2 else parts[0])
    models.append({"path": p, "name": os.path.splitext(parts[-1])[0], "group": group, "cat": cat,
                   "size": os.path.getsize(os.path.join(root, p))})
models.sort(key=lambda m: (m["group"], m["cat"], m["name"]))
json.dump({"base": a.base, "suffix": a.suffix, "encoding": a.encoding, "models": models}, open(a.out, "w"), ensure_ascii=False)
print(len(models), "models ->", a.out)
