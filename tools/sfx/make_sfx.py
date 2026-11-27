#!/usr/bin/env python3
"""Procedural CC0 sound effects (pure stdlib). Run from the repo root: python3 tools/sfx/make_sfx.py
Writes 16-bit mono 22.05 kHz WAVs into assets/audio/sfx/ (existing ui_click/footstep/hit/gather are left alone)."""
import math, random, struct, wave, os
SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'audio', 'sfx')
random.seed(7)

def write(name, samples):
    peak = max(1e-9, max(abs(s) for s in samples))
    data = b''.join(struct.pack('<h', int(max(-1, min(1, s / peak * 0.85)) * 32767)) for s in samples)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data)

def env(n, attack=0.005, decay=6.0):
    return [min(1.0, i / max(1, attack * SR)) * math.exp(-decay * i / SR) for i in range(n)]

def noise(n, lp=0.3):
    out, y = [], 0.0
    for _ in range(n):
        y += lp * (random.uniform(-1, 1) - y); out.append(y)
    return out

def tone(n, f0, f1=None, shape='sin'):
    f1 = f0 if f1 is None else f1
    out, ph = [], 0.0
    for i in range(n):
        f = f0 + (f1 - f0) * i / n
        ph += 2 * math.pi * f / SR
        s = math.sin(ph)
        out.append(s if shape == 'sin' else (1.0 if s > 0 else -1.0) * 0.5)
    return out

def mix(*parts):
    n = max(len(p) for p in parts)
    return [sum(p[i] for p in parts if i < len(p)) for i in range(n)]

def times(a, b): return [x * y for x, y in zip(a, b)]
def delay(a, sec): return [0.0] * int(sec * SR) + a

n = int(0.8 * SR)
write('cannon', mix(times(noise(n, 0.12), env(n, 0.002, 5.0)), times(tone(n, 90, 35), env(n, 0.002, 4.0)), times(noise(n, 0.7), env(n, 0.001, 30.0))))
n = int(0.2 * SR)
write('chop', mix(times(noise(n, 0.25), env(n, 0.001, 28.0)), times(tone(n, 200, 120), env(n, 0.001, 30.0))))
n = int(0.4 * SR)
write('break', mix(times(noise(n, 0.5), env(n, 0.002, 9.0)), times(tone(n, 140, 60), env(n, 0.002, 10.0))))
n = int(0.45 * SR)
write('death', mix(times(tone(n, 320, 70), env(n, 0.003, 6.0)), times(noise(n, 0.2), env(n, 0.002, 14.0))))
n = int(0.12 * SR)
blip = lambda f: times(tone(n, f, f * 1.5), env(n, 0.002, 18.0))
write('craft', mix(blip(520), delay(blip(780), 0.1), delay(blip(1040), 0.2)))
n = int(0.22 * SR)
note = lambda f: times(mix(tone(n, f), [0.4 * x for x in tone(n, f * 2)]), env(n, 0.004, 8.0))
write('level_up', mix(note(523), delay(note(659), 0.12), delay(note(784), 0.24), delay(note(1047), 0.36)))
n = int(0.28 * SR)
write('hurt', mix(times(tone(n, 150, 60), env(n, 0.002, 12.0)), times(noise(n, 0.3), env(n, 0.001, 20.0))))
n = int(0.12 * SR)
knock = times(mix(tone(n, 240, 150), noise(n, 0.3)), env(n, 0.001, 30.0))
write('build', mix(knock, delay(knock, 0.16)))
n = int(0.7 * SR)
chime = lambda f, d: delay(times(mix(tone(n, f), [0.3 * x for x in tone(n, f * 3)]), env(n, 0.003, 5.0)), d)
write('quest', mix(chime(784, 0), chime(988, 0.14), chime(1319, 0.28)))
n = int(1.1 * SR)
write('slam', mix(times(tone(n, 70, 28), env(n, 0.002, 3.5)), times(noise(n, 0.1), env(n, 0.002, 6.0))))
n = int(0.45 * SR)
write('splash', times(noise(n, 0.35), [math.sin(math.pi * i / n) ** 0.7 * math.exp(-4 * i / n) for i in range(n)]))
n = int(0.5 * SR)
fl = lambda f, d: delay(times(mix(tone(n, f, f * 1.01), [0.25 * x for x in tone(n, f * 2)], times(noise(n, 0.05), [0.04] * n)), [math.sin(math.pi * i / n) ** 0.6 for i in range(n)]), d)
write('flute', mix(fl(659, 0), fl(784, 0.28), fl(988, 0.56), fl(784, 0.84)))
n = int(0.35 * SR)
thump = lambda d, f: delay(times(mix(tone(n, f, f * 0.5), times(noise(n, 0.15), env(n, 0.001, 20.0))), env(n, 0.002, 7.0)), d)
write('drum', mix(thump(0, 110), thump(0.3, 110), thump(0.6, 95), thump(0.75, 95)))
n = int(0.4 * SR)
pluck = lambda f, d: delay(times(mix(tone(n, f), [0.5 * x for x in tone(n, f * 2)], [0.25 * x for x in tone(n, f * 3)]), env(n, 0.002, 9.0)), d)
write('lute', mix(pluck(392, 0), pluck(494, 0.18), pluck(587, 0.36), pluck(784, 0.54), pluck(587, 0.72)))
print('ok')
