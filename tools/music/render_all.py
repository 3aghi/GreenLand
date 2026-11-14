"""Render the soundtrack: python3 tools/music/render_all.py [track_id ...]

Writes assets/audio/music/<id>.ogg (+ catalog.json) and prints a quality report per track.
Requires numpy, scipy and ffmpeg (libvorbis). Output is deterministic.
"""
import json
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np  # noqa: E402

from genesis import SR, write_wav  # noqa: E402
from tracks import TITLES, TRACKS  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "assets", "audio", "music")
TMP = os.environ.get("MUSIC_TMP", "/tmp")


def report(tid: str, t, x: np.ndarray) -> dict:
    dur = len(x) / SR
    seam = float(np.abs(x[0] - x[-1]).max())            # sample jump across the loop point
    mono = x.mean(axis=1)
    rms = float(np.sqrt((mono ** 2).mean()))
    spec = np.abs(np.fft.rfft(mono[: SR * 10]))
    freqs = np.fft.rfftfreq(len(mono[: SR * 10]), 1 / SR)
    cent = float((spec * freqs).sum() / spec.sum())
    return {"id": tid, "title": TITLES[tid], "bpm": t.bpm, "bars": round(t.cursor / t.bar_beats), "seconds": round(dur, 1),
            "peak": round(float(np.abs(x).max()), 3), "rms_db": round(20 * np.log10(rms + 1e-9), 1),
            "centroid_hz": round(cent), "seam_jump": round(seam, 4), "key": "%s %s" % t.key}


def main(ids):
    os.makedirs(OUT, exist_ok=True)
    rows = []
    for tid in ids or TRACKS:
        t0 = time.time()
        t = TRACKS[tid]()
        bad = t.audit()
        if bad:
            print("  [audit] %s: %d out-of-key notes, e.g. %s" % (tid, len(bad), bad[:4]))
        x = t.render(seed=hash(tid) % 1000 if False else 1)
        wav = os.path.join(TMP, tid + ".wav")
        write_wav(wav, x)
        ogg = os.path.join(OUT, tid + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "3", ogg], check=True)
        os.remove(wav)
        r = report(tid, t, x)
        r["kb"] = os.path.getsize(ogg) // 1024
        rows.append(r)
        print("%-8s %-22s %-14s %3dbpm %3d bars %5.1fs peak %.2f rms %5.1fdB cent %4dHz seam %.4f  %4dKB  (%.1fs)" % (
            tid, r["title"], r["key"], r["bpm"], r["bars"], r["seconds"], r["peak"], r["rms_db"], r["centroid_hz"], r["seam_jump"], r["kb"], time.time() - t0))
    if not ids:
        cat_path = os.path.join(ROOT, "assets", "audio", "catalog.json")
        cat = {"sfx": {}, "music": {r["id"]: "res://assets/audio/music/%s.ogg" % r["id"] for r in rows}}
        with open(cat_path, "w", encoding="utf-8") as f:
            json.dump(cat, f, indent=2)
        with open(os.path.join(OUT, "tracks.json"), "w", encoding="utf-8") as f:
            json.dump(rows, f, indent=2, ensure_ascii=False)
    total = sum(r["kb"] for r in rows)
    print("total %d KB, %d tracks" % (total, len(rows)))


if __name__ == "__main__":
    main(sys.argv[1:])
