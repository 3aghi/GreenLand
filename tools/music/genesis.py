"""Mega-Drive style synth: 4-operator FM (YM2612 algorithms), PSG (SN76489-like) and 8-bit DAC drums.

Everything is original code. Music is *written as code* in compose.py / tracks.py and rendered here.
Offline renderer (numpy/scipy). The game only ships the resulting .ogg loops.
"""
from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np
from scipy import signal

SR = 44100
TWO_PI = 2.0 * np.pi
BETA = 4.0  # phase-modulation depth for modulator level 1.0 (radians)


def hz(midi: float) -> float:
    return 440.0 * 2.0 ** ((midi - 69.0) / 12.0)


# ----------------------------------------------------------------------------------------------
# FM
# ----------------------------------------------------------------------------------------------
@dataclass
class Op:
    mul: float = 1.0      # frequency multiple
    det: float = 0.0      # detune in cents
    tl: float = 1.0       # level 0..1 (modulator => modulation depth, carrier => loudness)
    ar: float = 0.004     # attack seconds
    d1: float = 0.25      # first decay time-constant (s) toward sustain level
    sl: float = 0.5       # sustain level (fraction)
    d2: float = 4.0       # second decay time-constant (s)
    rr: float = 0.10      # release seconds


@dataclass
class FM:
    alg: int
    ops: list
    fb: float = 0.0       # op1 self feedback 0..1
    vib: float = 0.0      # vibrato depth, cents
    vib_rate: float = 5.6
    vib_delay: float = 0.25
    ks: float = 0.0       # key scaling: envelopes get shorter with pitch
    gain: float = 1.0
    name: str = ""


# YM2612 connection algorithms. mods[i] = operators feeding op i; out = audible carriers.
ALGS = {
    0: ({2: [1], 3: [2], 4: [3]}, [4]),
    1: ({3: [1, 2], 4: [3]}, [4]),
    2: ({3: [2], 4: [1, 3]}, [4]),
    3: ({2: [1], 4: [2, 3]}, [4]),
    4: ({2: [1], 4: [3]}, [2, 4]),
    5: ({2: [1], 3: [1], 4: [1]}, [2, 3, 4]),
    6: ({2: [1]}, [2, 3, 4]),
    7: ({}, [1, 2, 3, 4]),
}


def _env(op: Op, n: int, n_on: int, ks_scale: float) -> np.ndarray:
    t = np.arange(n) / SR
    ar = max(op.ar, 0.0005)
    a = 1.0 - np.exp(-t / (ar / 3.0))
    d1 = max(op.d1 * ks_scale, 0.005)
    d2 = max(op.d2 * ks_scale, 0.05)
    lvl = a * (op.sl + (1.0 - op.sl) * np.exp(-t / d1)) * np.exp(-t / d2)
    toff = n_on / SR
    rel = np.where(t > toff, np.exp(-(t - toff) / (max(op.rr, 0.004) / 3.0)), 1.0)
    return lvl * rel


_FM_CACHE: dict = {}


def render_fm(p: FM, midi: float, dur: float, vel: float = 1.0) -> np.ndarray:
    key = (id(p), round(midi, 2), round(dur, 3), round(vel, 2))
    hit = _FM_CACHE.get(key)
    if hit is not None:
        return hit
    n_on = max(1, int(dur * SR))
    max_rr = max(o.rr for o in p.ops)
    n = n_on + int(1.5 * max_rr * SR) + 1
    t = np.arange(n) / SR
    f0 = hz(midi)
    if p.vib:
        ramp = np.clip((t - p.vib_delay) / 0.3, 0.0, 1.0)
        ratio = 2.0 ** (p.vib * ramp * np.sin(TWO_PI * p.vib_rate * t) / 1200.0)
    else:
        ratio = 1.0
    ks_scale = 2.0 ** (-p.ks * (midi - 60.0) / 12.0)
    mods, outs = ALGS[p.alg]
    vscale = 0.7 + 0.3 * vel
    sig: dict[int, np.ndarray] = {}
    for i in (1, 2, 3, 4):
        o = p.ops[i - 1]
        freq = f0 * o.mul * 2.0 ** (o.det / 1200.0) * ratio
        ph = TWO_PI * np.cumsum(freq * np.ones(n)) / SR
        level = o.tl * (vscale if i not in outs else 1.0)   # velocity brightens modulators
        e = _env(o, n, n_on, ks_scale) * level
        if i == 1 and p.fb > 0.0:
            g = min(p.fb * 2.6, 2.6)
            y = e * np.sin(ph)
            for _ in range(5):
                prev = np.concatenate(([0.0], y[:-1]))
                y = e * np.sin(ph + g * prev)
            sig[i] = y
        else:
            m = np.zeros(n)
            for src in mods.get(i, []):
                m += sig[src]
            sig[i] = e * np.sin(ph + BETA * m)
    out = np.zeros(n)
    for c in outs:
        out += sig[c]
    out *= vel * p.gain / np.sqrt(len(outs))
    out[-64:] *= np.linspace(1.0, 0.0, 64)
    if len(_FM_CACHE) > 6000:
        _FM_CACHE.clear()
    _FM_CACHE[key] = out
    return out


# ----------------------------------------------------------------------------------------------
# PSG (3 square + noise) with the chip's 2 dB volume steps
# ----------------------------------------------------------------------------------------------
_PSG_DB = np.array([10.0 ** (-2.0 * k / 20.0) for k in range(15)] + [0.0])


def _psg_quant(amp: np.ndarray) -> np.ndarray:
    a = np.clip(amp, 1e-4, 1.0)
    k = np.clip(np.round(-20.0 * np.log10(a) / 2.0), 0, 15).astype(int)
    return _PSG_DB[k]


def render_psg(midi: float, dur: float, vel: float = 1.0, duty: float = 0.5, decay: float = 0.0,
               vib: float = 0.0, vib_rate: float = 5.5, vib_delay: float = 0.2) -> np.ndarray:
    os_ = 4
    n_on = max(1, int(dur * SR))
    n = n_on + int(0.03 * SR)
    t4 = np.arange(n * os_) / (SR * os_)
    f = hz(midi)
    if vib:
        ramp = np.clip((t4 - vib_delay) / 0.25, 0.0, 1.0)
        f = f * 2.0 ** (vib * ramp * np.sin(TWO_PI * vib_rate * t4) / 1200.0)
    phase = np.cumsum(f * np.ones(n * os_)) / (SR * os_)
    sq = np.where((phase % 1.0) < duty, 1.0, -1.0)
    x = signal.resample_poly(sq, 1, os_)[:n]
    t = np.arange(n) / SR
    amp = np.exp(-t / decay) if decay > 0 else np.ones(n)
    amp = _psg_quant(amp * vel)
    rel = np.where(np.arange(n) >= n_on, np.exp(-(np.arange(n) - n_on) / (0.008 * SR)), 1.0)
    return 0.5 * x * amp * rel


def _lfsr(white: bool = True) -> np.ndarray:
    reg, out = 0x8000, np.empty(65535)
    for i in range(65535):
        out[i] = reg & 1
        fb = (bin(reg & 0x0009).count("1") & 1) if white else (reg & 1)
        reg = (reg >> 1) | (fb << 15)
    return out * 2.0 - 1.0


_NOISE = {True: None, False: None}


def render_noise(dur: float, rate: float = 8000.0, vel: float = 1.0, decay: float = 0.08, white: bool = True) -> np.ndarray:
    if _NOISE[white] is None:
        _NOISE[white] = _lfsr(white)
    bits = _NOISE[white]
    n = max(1, int(dur * SR))
    idx = (np.arange(n) * rate / SR).astype(int) % len(bits)
    t = np.arange(n) / SR
    amp = _psg_quant(np.exp(-t / max(decay, 1e-3)) * vel)
    out = 0.45 * bits[idx] * amp
    out[-32:] *= np.linspace(1, 0, 32)
    return out


# ----------------------------------------------------------------------------------------------
# DAC drums: synthesized once, then crushed to 8-bit / low sample rate like Genesis PCM samples
# ----------------------------------------------------------------------------------------------
def _crush(x: np.ndarray, rate: int = 14000, bits: int = 8) -> np.ndarray:
    k = max(1, SR // rate)
    held = np.repeat(x[::k], k)[: len(x)]
    q = 2 ** (bits - 1) - 1
    return np.round(np.clip(held, -1, 1) * q) / q


def _make_drums() -> dict:
    rng = np.random.default_rng(7)
    d = {}
    t = np.arange(int(0.32 * SR)) / SR
    f = 46.0 + 130.0 * np.exp(-t / 0.035)
    kick = np.sin(TWO_PI * np.cumsum(f) / SR) * np.exp(-t / 0.11)
    kick += 0.35 * rng.standard_normal(len(t)) * np.exp(-t / 0.004)
    d["K"] = _crush(kick * 1.1, 16000, 8)
    t = np.arange(int(0.26 * SR)) / SR
    noise = rng.standard_normal(len(t))
    b, a = signal.butter(2, [1400 / (SR / 2), 9000 / (SR / 2)], "band")
    sn = signal.lfilter(b, a, noise) * np.exp(-t / 0.075) * 1.6 + 0.55 * np.sin(TWO_PI * 196 * t) * np.exp(-t / 0.05)
    d["S"] = _crush(sn * 0.8, 13000, 8)
    t = np.arange(int(0.07 * SR)) / SR
    b, a = signal.butter(2, 6500 / (SR / 2), "high")
    d["h"] = _crush(signal.lfilter(b, a, rng.standard_normal(len(t))) * np.exp(-t / 0.014) * 0.9, 22000, 6)
    t = np.arange(int(0.35 * SR)) / SR
    d["H"] = _crush(signal.lfilter(b, a, rng.standard_normal(len(t))) * np.exp(-t / 0.10) * 0.8, 22000, 6)
    t = np.arange(int(0.30 * SR)) / SR
    ft = 90.0 + 110.0 * np.exp(-t / 0.07)
    d["T"] = _crush(np.sin(TWO_PI * np.cumsum(ft) / SR) * np.exp(-t / 0.13), 14000, 8)   # tom (high)
    ft = 62.0 + 80.0 * np.exp(-t / 0.08)
    d["L"] = _crush(np.sin(TWO_PI * np.cumsum(ft) / SR) * np.exp(-t / 0.16), 14000, 8)   # tom (low)
    t = np.arange(int(1.6 * SR)) / SR
    b, a = signal.butter(2, 4200 / (SR / 2), "high")
    d["C"] = _crush(signal.lfilter(b, a, rng.standard_normal(len(t))) * np.exp(-t / 0.55) * 0.8, 20000, 7)
    t = np.arange(int(0.05 * SR)) / SR
    d["R"] = _crush(np.sin(TWO_PI * 1700 * t) * np.exp(-t / 0.008) * 0.8, 22000, 7)       # rim / click
    return d


DRUMS = _make_drums()


def render_drum(code: str, vel: float = 1.0) -> np.ndarray:
    return DRUMS[code] * vel


# ----------------------------------------------------------------------------------------------
# Mixer
# ----------------------------------------------------------------------------------------------
@dataclass
class Lane:
    kind: str                 # 'fm' | 'psg' | 'noise' | 'drum'
    patch: object = None      # FM patch, or dict of psg args
    level: float = 0.5
    pan: float = 0.0          # -1 .. 1
    echo: tuple | None = None  # (delay_beats, feedback, mix)
    human: float = 0.0        # timing jitter ms
    events: list = field(default_factory=list)  # (beat, dur_beats, pitch|code, vel)


def _place(buf: np.ndarray, start: int, mono: np.ndarray, pan: float, level: float) -> None:
    if start >= len(buf):
        return
    th = (pan + 1.0) * np.pi / 4.0
    seg = mono[: len(buf) - start] * level
    buf[start:start + len(seg), 0] += seg * np.cos(th)
    buf[start:start + len(seg), 1] += seg * np.sin(th)


def render_track(lanes: dict, bpm: float, total_beats: float, seed: int = 1, reverb: float = 0.11) -> np.ndarray:
    rng = np.random.default_rng(seed)
    spb = 60.0 / bpm
    loop_len = int(round(total_beats * spb * SR))
    tail = int(4.5 * SR)
    mix = np.zeros((loop_len + tail, 2))
    for name, lane in lanes.items():
        buf = np.zeros_like(mix)
        for beat, dur_b, pitch, vel in lane.events:
            jitter = rng.normal(0, lane.human / 1000.0) if lane.human else 0.0
            start = max(0, int((beat * spb + jitter) * SR))
            dur = dur_b * spb
            if lane.kind == "fm":
                m = render_fm(lane.patch, pitch, dur, vel)
            elif lane.kind == "psg":
                m = render_psg(pitch, dur, vel, **lane.patch)
            elif lane.kind == "noise":
                m = render_noise(dur, vel=vel, **lane.patch)
            else:
                m = render_drum(pitch, vel)
            _place(buf, start, m, lane.pan, lane.level)
        if lane.echo:
            d_b, fbk, wet = lane.echo
            d = int(d_b * spb * SR)
            out = buf.copy()
            for k in range(1, 5):
                g = wet * fbk ** (k - 1)
                sh = np.zeros_like(buf)
                sh[k * d:] = buf[: len(buf) - k * d] * g
                if k % 2:   # ping-pong
                    sh = sh[:, ::-1]
                out += sh
            buf = out
        mix += buf
    if reverb > 0:
        t = np.arange(int(1.4 * SR)) / SR
        wet = np.zeros_like(mix)
        for ch in range(2):
            ir = rng.standard_normal(len(t)) * np.exp(-t / 0.33)
            ir[:int(0.012 * SR)] *= np.linspace(0, 1, int(0.012 * SR))
            ir /= np.sqrt(np.sum(ir ** 2))
            src = mix[:, ch] * 0.6 + mix[:, 1 - ch] * 0.4
            wet[:, ch] = signal.fftconvolve(src, ir)[: len(mix)]
        mix = mix + reverb * wet
    # fold the tail back onto the start => seamless loop
    out = mix[:loop_len].copy()
    ex = mix[loop_len:]
    k = 0
    while k < len(ex):
        seg = ex[k:k + loop_len]
        out[: len(seg)] += seg
        k += loop_len
    # console-ish output stage
    sos = signal.butter(2, 15000 / (SR / 2), "low", output="sos")
    out = signal.sosfilt(sos, out, axis=0)
    sos = signal.butter(2, 28 / (SR / 2), "high", output="sos")
    out = signal.sosfilt(sos, out, axis=0)
    out = np.tanh(out * 1.15) / np.tanh(1.15)
    peak = np.max(np.abs(out))
    return out * (0.89 / peak) if peak > 0 else out


def write_wav(path: str, x: np.ndarray) -> None:
    import wave
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
