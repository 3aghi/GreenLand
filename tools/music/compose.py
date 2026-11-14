"""Tiny music-as-code language: melodies, chord progressions, bass/arpeggio/pad/stab/drum patterns."""
from __future__ import annotations

import re
from functools import partial

from genesis import Lane, render_track

NAME_PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
SHARP_NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
SCALES = {
    "major": [0, 2, 4, 5, 7, 9, 11], "minor": [0, 2, 3, 5, 7, 8, 10], "harmonic": [0, 2, 3, 5, 7, 8, 11],
    "dorian": [0, 2, 3, 5, 7, 9, 10], "mixolydian": [0, 2, 4, 5, 7, 9, 10], "lydian": [0, 2, 4, 6, 7, 9, 11],
    "phrygian": [0, 1, 3, 5, 7, 8, 10], "dominant": [0, 1, 4, 5, 7, 8, 10],
}
QUAL = {
    "": [0, 4, 7], "m": [0, 3, 7], "dim": [0, 3, 6], "aug": [0, 4, 8], "sus4": [0, 5, 7], "sus2": [0, 2, 7],
    "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "maj7": [0, 4, 7, 11], "m7b5": [0, 3, 6, 10], "dim7": [0, 3, 6, 9],
    "add9": [0, 4, 7, 14], "madd9": [0, 3, 7, 14], "6": [0, 4, 7, 9], "m6": [0, 3, 7, 9], "9": [0, 4, 7, 10, 14],
    "5": [0, 7, 12],
}


def pc_of(name: str) -> int:
    m = re.match(r"^([A-G])([#b]*)$", name)
    pc = NAME_PC[m.group(1)]
    for c in m.group(2):
        pc += 1 if c == "#" else -1
    return pc % 12


def midi(name: str) -> int:
    m = re.match(r"^([A-G])([#b]*)(-?\d)$", name)
    if not m:
        raise ValueError("bad note " + name)
    base = NAME_PC[m.group(1)]
    for c in m.group(2):
        base += 1 if c == "#" else -1
    return 12 * (int(m.group(3)) + 1) + base


def note_name(m: int) -> str:
    return "%s%d" % (SHARP_NAMES[m % 12], m // 12 - 1)


def transpose(text: str, semis: int) -> str:
    out = []
    for tok in text.split():
        if tok == "|" or tok.startswith("r="):
            out.append(tok)
            continue
        n, d = tok.split("=")
        out.append("%s=%s" % (note_name(midi(n) + semis), d))
    return " ".join(out)


def parse_chord(sym: str):
    bass = None
    if "/" in sym:
        sym, b = sym.split("/")
        bass = pc_of(b)
    m = re.match(r"^([A-G][#b]*)(.*)$", sym)
    root = pc_of(m.group(1))
    q = m.group(2)
    if q not in QUAL:
        raise ValueError("unknown chord quality %r in %r" % (q, sym))
    return root, QUAL[q], (root if bass is None else bass)


def ladder(sym: str, octv: int):
    root, iv, _ = parse_chord(sym)
    base = 12 * (octv + 1) + root
    n = len(iv)
    return lambda i: base + iv[i % n] + 12 * (i // n)


class Ctx:
    def __init__(self, segs, start, bars, bar_beats):
        self.segs, self.start, self.bars, self.bar_beats = segs, start, bars, bar_beats


def parse_prog(text: str, bars: int, bar_beats: float, start: float):
    bar_chords = [b.split() for b in text.split("|")]
    segs = []
    for b in range(bars):
        cs = bar_chords[b % len(bar_chords)]
        L = bar_beats / len(cs)
        for k, c in enumerate(cs):
            segs.append((c, start + b * bar_beats + k * L, L))
    return segs


# ---- pattern generators (each returns fn(ctx)->events) ----------------------------------------
def bass(pat: str, res: float = .5, octv: int = 2, vel: float = .9, gate: float = .88):
    pat = pat.replace(" ", "")

    def fn(ctx: Ctx):
        ev = []
        for sym, s, L in ctx.segs:
            root, iv, bpc = parse_chord(sym)
            low = 12 * (octv + 1) + bpc
            third, fifth = iv[1] if len(iv) > 1 else 7, iv[2] if len(iv) > 2 else 7
            sev = iv[3] if len(iv) > 3 else fifth
            table = {"r": low, "t": low + third, "f": low + fifth, "s": low + sev, "o": low + 12, "l": low + fifth - 12,
                     "u": low + 2, "d": low - 2, "n": low - 1}
            n = int(round(L / res))
            cur = None
            for i in range(n):
                ch = pat[i % len(pat)]
                if ch == ".":
                    cur = None
                    continue
                if ch == "-":
                    if cur is not None:
                        cur[1] += 1
                    continue
                acc = 1.12 if ch.isupper() else 1.0
                cur = [s + i * res, 1, table[ch.lower()], vel * acc]
                ev.append(cur)
        return [(b, c * res * gate, m, min(1.0, v)) for b, c, m, v in ev]
    return fn


def arp(pat: str, res: float = .25, octv: int = 4, vel: float = .8, gate: float = .9):
    pat = pat.replace(" ", "")

    def fn(ctx: Ctx):
        ev = []
        for sym, s, L in ctx.segs:
            lad = ladder(sym, octv)
            n = int(round(L / res))
            cur = None
            for i in range(n):
                ch = pat[i % len(pat)]
                if ch == ".":
                    cur = None
                    continue
                if ch == "-":
                    if cur is not None:
                        cur[1] += 1
                    continue
                cur = [s + i * res, 1, lad(int(ch, 16)), vel]
                ev.append(cur)
        return [(b, c * res * gate, m, v) for b, c, m, v in ev]
    return fn


def pad(octv: int = 3, vel: float = .6, voices=(0, 1, 2, 3), gate: float = 1.0):
    def fn(ctx: Ctx):
        ev = []
        for sym, s, L in ctx.segs:
            lad = ladder(sym, octv)
            for v in voices:
                ev.append((s, L * gate, lad(v), vel))
        return ev
    return fn


def stab(pat: str, res: float = .5, octv: int = 3, vel: float = .8, gate: float = .8, voices=(0, 1, 2)):
    pat = pat.replace(" ", "")

    def fn(ctx: Ctx):
        ev = []
        for sym, s, L in ctx.segs:
            lad = ladder(sym, octv)
            n = int(round(L / res))
            cur = []
            for i in range(n):
                ch = pat[i % len(pat)]
                if ch == "-":
                    for c in cur:
                        c[1] += 1
                    continue
                cur = []
                if ch == ".":
                    continue
                acc = 1.12 if ch == "X" else 1.0
                for v in voices:
                    c = [s + i * res, 1, lad(v), vel * acc]
                    cur.append(c)
                    ev.append(c)
        return [(b, c * res * gate, m, min(1.0, v)) for b, c, m, v in ev]
    return fn


def drums(res: float = .25, fill=None, fill_every: int = 0, **layers):
    """layers: K,S,h,H,T,L,C,R -> pattern string for one bar (x hit, X accent, g ghost)."""
    def bar_events(bar_start, spec):
        ev = []
        for code, pat in spec.items():
            pat = pat.replace(" ", "")
            for i, ch in enumerate(pat):
                if ch == ".":
                    continue
                vel = {"x": .85, "X": 1.0, "g": .45}[ch]
                ev.append((bar_start + i * res, res, code, vel))
        return ev

    def fn(ctx: Ctx):
        ev = []
        for b in range(ctx.bars):
            use = layers
            if fill and ((fill_every and (b + 1) % fill_every == 0) or (not fill_every and b == ctx.bars - 1)):
                use = fill
            ev += bar_events(ctx.start + b * ctx.bar_beats, use)
        return ev
    return fn


def crash(vel: float = .8):
    return lambda ctx: [(ctx.start, 1.6, "C", vel)]


def mel(text: str, vel: float = .92, gate: float = .94, shift: int = 0):
    return ("mel", text, vel, gate, shift)


def noise_hits(spec):
    """spec: list of (beat_in_section, dur, vel) -> noise lane events (pitch unused)."""
    def fn(ctx: Ctx):
        return [(ctx.start + b, d, 0, v) for b, d, v in spec]
    return fn


class Track:
    def __init__(self, name: str, bpm: float, bar_beats: float, lanes: dict, key=("C", "major")):
        self.name, self.bpm, self.bar_beats, self.lanes, self.key = name, bpm, bar_beats, lanes, key
        self.cursor = 0.0
        self.segs = []
        self.melody_lanes = set()

    def section(self, bars: int, chords: str, **parts):
        start = self.cursor
        segs = parse_prog(chords, bars, self.bar_beats, start)
        self.segs += segs
        ctx = Ctx(segs, start, bars, self.bar_beats)
        for lane, part in parts.items():
            if lane not in self.lanes:
                raise KeyError("lane %s not defined in track %s" % (lane, self.name))
            for p in (part if isinstance(part, list) else [part]):
                if isinstance(p, tuple) and p and p[0] == "mel":
                    _, text, vel, gate, shift = p
                    self.lanes[lane].events += self._mel(text, start, vel, gate, shift, bars)
                    self.melody_lanes.add(lane)
                else:
                    self.lanes[lane].events += p(ctx)
        self.cursor += bars * self.bar_beats
        return self

    def _mel(self, text, start, vel, gate, shift, bars):
        t, ev, n_bars = start, [], 0
        for tok in text.split():
            if tok == "|":
                rel = (t - start) / self.bar_beats
                if abs(rel - round(rel)) > 1e-6:
                    raise ValueError("%s: bar misaligned at beat %.3f (bar %.3f) in melody %r" % (self.name, t - start, rel, text[:40]))
                continue
            n, d = tok.split("=")
            d = float(d)
            if n != "r":
                ev.append((t, d * gate, midi(n) + shift, vel))
            t += d
        rel = (t - start) / self.bar_beats
        if abs(rel - bars) > 1e-6:
            raise ValueError("%s: melody length %.3f bars, section has %d: %r" % (self.name, rel, bars, text[:40]))
        return ev

    def chord_at(self, beat):
        for sym, s, L in self.segs:
            if s - 1e-6 <= beat < s + L - 1e-6:
                return sym
        return None

    def audit(self):
        """Warn about melody notes outside the key *and* outside the current chord (typo catcher)."""
        root, mode = self.key
        scale = {(pc_of(root) + i) % 12 for i in SCALES[mode]}
        bad = []
        for lane in self.melody_lanes:
            for beat, _d, m, _v in self.lanes[lane].events:
                sym = self.chord_at(beat)
                chord_pcs = set()
                if sym:
                    r, iv, _ = parse_chord(sym)
                    chord_pcs = {(r + i) % 12 for i in iv}
                if m % 12 not in scale and m % 12 not in chord_pcs:
                    bad.append((lane, beat / self.bar_beats + 1, note_name(m), sym))
        return bad

    def render(self, seed=1):
        return render_track(self.lanes, self.bpm, self.cursor, seed=seed)
