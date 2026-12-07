"""Procedural hair-card texture: many fine strands (alpha cut-out), dark roots to warm tips, subtle highlights. Writes out/hair_strands.png."""
import math, random, os
from PIL import Image, ImageDraw, ImageFilter

def make(path, w=512, h=1024, seed=7, root=(0x66, 0x42, 0x28), mid=(0x7c, 0x52, 0x30), tip=(0x98, 0x68, 0x3e)):
    rnd = random.Random(seed)
    S = 2
    img = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    def lerp(a, b, t): return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))
    def colour(t, k):
        c = lerp(root, mid, min(1.0, t * 1.6)) if t < 0.62 else lerp(mid, tip, (t - 0.62) / 0.38)
        hl = 1.0 + 0.22 * math.exp(-((t - 0.35) / 0.12) ** 2)        # soft highlight band
        return tuple(max(0, min(255, int(c[i] * hl * k))) for i in range(3))
    n = 150
    for s in range(n):
        x0 = rnd.uniform(0.02, 0.98) * w * S
        wid = rnd.uniform(1.6, 3.4) * S
        end = rnd.uniform(0.55, 1.0) if s % 3 else rnd.uniform(0.85, 1.0)
        fr = rnd.uniform(1.5, 4.0); ph = rnd.uniform(0, 6.28); amp = rnd.uniform(1.5, 6.0) * S
        shade = rnd.uniform(0.8, 1.2)
        steps = 90
        pts = []
        start = rnd.uniform(0.0, 0.1) if s % 2 else rnd.uniform(0.0, 0.03)
        for i in range(steps + 1):
            t = i / steps
            if t < start: continue
            if t > end: break
            y = t * h * S
            x = x0 + amp * math.sin(t * fr * math.pi + ph) * (0.3 + t)
            pts.append((x, y, t))
        for (xa, ya, ta), (xb, yb, tb) in zip(pts, pts[1:]):
            ww = wid * (1.0 - 0.8 * (tb / end) ** 3) + 0.6
            d.line([(xa, ya), (xb, yb)], fill=colour(tb, shade) + (255,), width=max(1, int(ww)))
    img = img.resize((w, h), Image.LANCZOS)
    a = img.getchannel("A").point(lambda v: 255 if v > 90 else int(v * 2.8))
    img.putalpha(a)
    img.save(path)

def make_solid(path, w=512, h=1024, seed=11):
    """Opaque, seamless (horizontally) strand texture for the one-piece hair surface; v = root(top) -> tip(bottom). Feathered start and ragged tip only."""
    rnd = random.Random(seed); S = 2
    root, mid, tip = (0x56, 0x37, 0x22), (0x70, 0x47, 0x2a), (0x84, 0x58, 0x34)
    W, H = w * S, h * S
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    def lerp(a, b, t): return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))
    def colour(t, k):
        c = lerp(root, mid, min(1.0, t * 2.2)) if t < 0.45 else lerp(mid, tip, (t - 0.45) / 0.55)
        hl = 1.0 + 0.16 * math.exp(-((t - 0.3) / 0.1) ** 2)
        return tuple(max(0, min(255, int(c[i] * hl * k))) for i in range(3))
    y0, y1 = int(0.014 * H), int(0.9 * H)
    for y in range(y0, y1):
        t = y / H; c = colour(t, 0.9)
        d.line([(0, y), (W, y)], fill=c + (255,), width=1)
    n = 1500
    for s in range(n):
        x0 = rnd.uniform(0, W); wid = rnd.uniform(0.7, 1.7) * S
        start = rnd.uniform(0.0, 0.012); end = rnd.uniform(0.9, 1.0)
        fr = rnd.uniform(0.8, 2.4); ph = rnd.uniform(0, 6.28); amp = rnd.uniform(1.0, 5.0) * S
        shade = rnd.uniform(0.86, 1.14) * (0.88 + 0.24 * (0.5 + 0.5 * math.sin(x0 / W * 2 * math.pi * 7 + 1.3 * math.sin(x0 / W * 2 * math.pi * 3)))) * (1.22 if rnd.random() < 0.06 else 1.0)
        steps = 120; pts = []
        for i in range(steps + 1):
            t = start + (end - start) * i / steps
            pts.append((x0 + amp * math.sin(t * fr * math.pi * 2 + ph), t * H, t))
        for (xa, ya, ta), (xb, yb, tb) in zip(pts, pts[1:]):
            ww = max(1, int(wid * (1.0 - 0.6 * ((tb - 0.8) / 0.2) ** 2 if tb > 0.8 else wid)))
            for dx in (-W, 0, W):
                d.line([(xa + dx, ya), (xb + dx, yb)], fill=colour(tb, shade) + (255,), width=max(1, int(ww)))
    img = img.resize((w, h), Image.LANCZOS)
    a = img.getchannel("A").point(lambda v: 255 if v > 110 else int(v * 2.0))
    img.putalpha(a); img.save(path)

if __name__ == "__main__":
    out = os.path.join(os.path.dirname(__file__), "out"); os.makedirs(out, exist_ok=True)
    make(os.path.join(out, "hair_strands.png"))
