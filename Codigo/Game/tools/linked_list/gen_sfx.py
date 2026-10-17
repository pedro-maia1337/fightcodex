"""Sintetiza os SFX da fase linked_list (Vagoneiro).

Uso: python -I gen_sfx.py <pasta_de_saida>
Gera WAV mono 16-bit 32kHz. Determinístico (seed fixa).
"""
import sys
import wave
from pathlib import Path

import numpy as np
from scipy import signal

SR = 32000
rng = np.random.default_rng(1337)


def t_axis(dur):
    return np.arange(int(SR * dur)) / SR


def env_adsr(n, a=0.005, d=0.05, s=0.6, r=0.1, hold=None):
    total = n / SR
    hold = total - a - d - r if hold is None else hold
    hold = max(hold, 0)
    pts_t = [0, a, a + d, a + d + hold, a + d + hold + r]
    pts_v = [0, 1, s, s, 0]
    tt = np.arange(n) / SR
    return np.interp(tt, pts_t, pts_v)


def exp_decay(n, tau):
    return np.exp(-np.arange(n) / SR / tau)


def bandpass(x, lo, hi, order=2):
    sos = signal.butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lowpass(x, f, order=2):
    sos = signal.butter(order, f, btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def highpass(x, f, order=2):
    sos = signal.butter(order, f, btype="high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def noise(n):
    return rng.uniform(-1, 1, n)


def brown(n):
    b = np.cumsum(rng.normal(0, 1, n))
    b = highpass(b, 15)
    return b / (np.max(np.abs(b)) + 1e-9)


def place(dst, src, at):
    i = int(at * SR)
    j = min(len(dst), i + len(src))
    dst[i:j] += src[: j - i]
    return dst


def metal_hit(dur, base, partials=(1.0, 2.76, 5.40, 8.93), tau=0.25, bright=1.0):
    """Impacto metálico: parciais inarmônicas com decaimento próprio."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k, p in enumerate(partials):
        f = base * p * (1 + rng.uniform(-0.004, 0.004))
        amp = (0.8 ** k) * (bright if k > 0 else 1)
        out += amp * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * exp_decay(n, tau / (1 + 0.5 * k))
    click = highpass(noise(n), 2500) * exp_decay(n, 0.004)
    return out + 0.6 * click


def thump(dur, f0, f1, tau):
    n = int(SR * dur)
    t = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-t / 0.05)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * exp_decay(n, tau)


def whistle_tone(dur, freqs=(523.0, 659.0, 784.0), scoop=0.06, breath=0.18, pitch_drop=0.0):
    """Apito a vapor: acorde de tons com harmônicos + sopro."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    bend = 1 - scoop * np.exp(-t / 0.05) - pitch_drop * (t / dur) ** 1.5
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t)
    for f in freqs:
        ph = 2 * np.pi * np.cumsum(f * bend * vib) / SR
        out += np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.12 * np.sin(3 * ph)
    out /= len(freqs)
    b = bandpass(noise(n), 900, 4200) * breath
    e = env_adsr(n, a=0.04, d=0.05, s=0.9, r=min(0.12, dur * 0.3))
    return (out + b) * e


def normalize(x, peak_db=-1.0):
    x = x - np.mean(x)
    peak = np.max(np.abs(x)) + 1e-9
    return x / peak * (10 ** (peak_db / 20))


def fade_edges(x, fin=0.002, fout=0.02):
    a, b = int(SR * fin), int(SR * fout)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def write(path, x, peak_db=-1.0, loop=False):
    x = normalize(x, peak_db)
    if not loop:
        x = fade_edges(x)
    pcm = np.clip(x * 32767, -32768, 32767).astype(np.int16)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


# ---------------------------------------------------------------------------
# Efeitos
# ---------------------------------------------------------------------------

def sfx_whistle():
    out = np.zeros(int(SR * 1.45))
    place(out, whistle_tone(0.42), 0.0)
    place(out, whistle_tone(0.85), 0.52)
    return lowpass(out, 6000)


def sfx_aim():
    # Duplo "ping" de mira: o boss escolhendo o nó.
    out = np.zeros(int(SR * 0.5))
    place(out, metal_hit(0.3, 1320, partials=(1.0, 2.0, 3.01), tau=0.12), 0.0)
    place(out, 0.8 * metal_hit(0.3, 1760, partials=(1.0, 2.0, 3.01), tau=0.14), 0.11)
    return out


def sfx_wagon_tremor():
    dur = 1.2
    n = int(SR * dur)
    out = np.zeros(n)
    tt = 0.0
    while tt < dur - 0.05:
        hit = metal_hit(0.08, rng.uniform(700, 1500), tau=0.03, bright=0.6)
        place(out, hit * rng.uniform(0.25, 0.7), tt)
        tt += rng.uniform(0.025, 0.06)
    creak_t = np.arange(n) / SR
    creak_f = 140 + 40 * np.sin(2 * np.pi * 1.7 * creak_t)
    creak = signal.sawtooth(2 * np.pi * np.cumsum(creak_f) / SR) * 0.25
    creak = bandpass(creak, 200, 1400) * env_adsr(n, a=0.1, d=0.1, s=0.7, r=0.2)
    return out + creak


def sfx_chain_snap():
    n = int(SR * 0.7)
    out = np.zeros(n)
    crack = highpass(noise(int(SR * 0.03)), 1800) * exp_decay(int(SR * 0.03), 0.006)
    place(out, crack * 1.6, 0.0)
    place(out, metal_hit(0.6, 1180, partials=(1.0, 2.32, 3.48, 5.1), tau=0.22), 0.0)
    for k in range(5):
        place(out, metal_hit(0.1, rng.uniform(1800, 3200), tau=0.03) * 0.3, 0.12 + k * rng.uniform(0.04, 0.07))
    return out


def sfx_wagon_fall():
    n = int(SR * 1.6)
    out = np.zeros(n)
    wn = int(SR * 0.7)
    tw = np.arange(wn) / SR
    whoosh = bandpass(noise(wn), 300, 1500) * np.sin(np.pi * tw / 0.7) ** 2 * 0.5
    place(out, whoosh, 0.0)
    crash_n = int(SR * 0.9)
    crash = lowpass(noise(crash_n), 1800) * exp_decay(crash_n, 0.18)
    place(out, crash * 0.8, 0.65)
    place(out, thump(0.6, 120, 45, 0.25) * 0.9, 0.65)
    for k in range(7):
        place(out, metal_hit(0.12, rng.uniform(600, 1400), tau=0.04) * 0.18, 0.7 + rng.uniform(0, 0.6))
    return lowpass(out, 5000)  # distante


def sfx_wagon_spawn():
    n = int(SR * 0.7)
    out = np.zeros(n)
    place(out, thump(0.4, 160, 60, 0.12) * 0.9, 0.0)
    place(out, metal_hit(0.3, 820, tau=0.1) * 0.6, 0.0)
    place(out, metal_hit(0.25, 1450, partials=(1.0, 2.1, 3.3), tau=0.06) * 0.5, 0.16)
    dn = int(SR * 0.4)
    place(out, lowpass(noise(dn), 1200) * exp_decay(dn, 0.1) * 0.3, 0.02)
    return out


def sfx_train_shove():
    n = int(SR * 1.1)
    out = np.zeros(n)
    place(out, thump(0.8, 110, 38, 0.3) * 1.2, 0.0)
    place(out, metal_hit(0.9, 310, partials=(1.0, 2.41, 3.87, 6.2), tau=0.35), 0.0)
    sn = int(SR * 0.8)
    ts = np.arange(sn) / SR
    sweep = 2600 - 900 * ts / 0.8
    sq = np.sin(2 * np.pi * np.cumsum(sweep) / SR + 3 * np.sin(2 * np.pi * 37 * ts))
    sq = bandpass(sq, 1500, 3500) * env_adsr(sn, a=0.03, d=0.1, s=0.5, r=0.3) * 0.35
    place(out, sq, 0.05)
    return out


def sfx_boss_hit():
    n = int(SR * 0.5)
    out = np.zeros(n)
    place(out, thump(0.3, 220, 70, 0.08) * 1.2, 0.0)
    bn = int(SR * 0.08)
    place(out, bandpass(noise(bn), 400, 4000) * exp_decay(bn, 0.02), 0.0)
    place(out, metal_hit(0.45, 640, partials=(1.0, 1.5, 2.98, 4.2), tau=0.16) * 0.55, 0.005)
    return out


def sfx_deflect():
    n = int(SR * 0.4)
    out = np.zeros(n)
    place(out, metal_hit(0.4, 2100, partials=(1.0, 2.7, 4.1), tau=0.09), 0.0)
    return out * 0.8


def sfx_boiler_hiss():
    dur = 1.6
    n = int(SR * dur)
    t = np.arange(n) / SR
    hiss = highpass(noise(n), 3000) * env_adsr(n, a=0.15, d=0.2, s=0.7, r=0.5)
    hiss *= 1 + 0.15 * np.sin(2 * np.pi * 9 * t)
    rumble = lowpass(brown(n), 140) * 0.8 * env_adsr(n, a=0.3, d=0.1, s=0.8, r=0.4)
    out = hiss * 0.7 + rumble
    place(out, metal_hit(0.3, 960, partials=(1.0, 2.0), tau=0.1) * 0.25, 0.0)
    return out


def sfx_lava_splash():
    n = int(SR * 1.1)
    out = np.zeros(n)
    place(out, thump(0.35, 260, 70, 0.1) * 0.9, 0.0)
    sz = int(SR * 1.0)
    crackle = np.zeros(sz)
    idx = rng.choice(sz, size=380, replace=False)
    crackle[idx] = rng.uniform(-1, 1, len(idx))
    crackle = highpass(crackle, 2000) * 3 + bandpass(noise(sz), 2500, 7000) * 0.35
    crackle *= env_adsr(sz, a=0.02, d=0.2, s=0.5, r=0.5)
    place(out, crackle, 0.05)
    for k in range(4):
        bt = int(SR * 0.12)
        tb = np.arange(bt) / SR
        f = rng.uniform(180, 320) * (1 + 2.5 * tb / 0.12)
        b = np.sin(2 * np.pi * np.cumsum(f) / SR) * exp_decay(bt, 0.04)
        place(out, b * 0.35, 0.15 + k * rng.uniform(0.1, 0.2))
    return out


# ---------------------------------------------------------------------------
# Stingers e ambiente
# ---------------------------------------------------------------------------

def brass(dur, freqs, cutoff=1800, a=0.05):
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for f in freqs:
        for det in (-0.003, 0.003):
            out += signal.sawtooth(2 * np.pi * f * (1 + det) * t)
    out = lowpass(out / (2 * len(freqs)), cutoff)
    return out * env_adsr(n, a=a, d=0.2, s=0.7, r=min(0.6, dur * 0.4))


def train_bell(dur, base=880):
    return metal_hit(dur, base, partials=(1.0, 2.0, 2.76, 4.07, 5.4), tau=0.8)


def stinger_phase():
    n = int(SR * 2.6)
    out = np.zeros(n)
    place(out, whistle_tone(0.9, freqs=(466, 587, 698)) * 0.8, 0.0)
    place(out, thump(1.2, 90, 32, 0.5) * 1.3, 0.85)
    place(out, brass(1.6, (73.4, 110, 146.8, 174.6)) * 1.1, 0.85)
    cn = int(SR * 0.4)
    place(out, lowpass(noise(cn), 3000) * exp_decay(cn, 0.08) * 0.6, 0.85)
    return out


def stinger_victory():
    n = int(SR * 3.6)
    out = np.zeros(n)
    notes = [261.6, 329.6, 392.0, 523.2]
    for k, f in enumerate(notes):
        place(out, brass(0.5 if k < 3 else 1.9, (f, f * 1.5), cutoff=2600) * 0.8, k * 0.16)
    place(out, brass(2.0, (130.8, 196.0, 261.6, 329.6), cutoff=2200) * 0.6, 0.48)
    place(out, train_bell(2.0, 1046) * 0.35, 0.48)
    hn = int(SR * 1.8)
    place(out, highpass(noise(hn), 3500) * env_adsr(hn, a=0.3, d=0.2, s=0.5, r=1.0) * 0.25, 1.2)
    return out


def stinger_defeat():
    n = int(SR * 3.2)
    out = np.zeros(n)
    place(out, whistle_tone(2.2, freqs=(440, 523, 622), pitch_drop=0.35, breath=0.25) * 0.7, 0.0)
    place(out, brass(2.8, (110, 130.8, 155.6), cutoff=900, a=0.2) * 0.9, 0.3)
    return out


def cave_ambience():
    dur = 16.0
    n = int(SR * dur)
    rumble = lowpass(brown(n), 120) * 0.9
    rumble += lowpass(noise(n), 400) * 0.05
    out = rumble
    for _ in range(26):
        bt = int(SR * 0.18)
        tb = np.arange(bt) / SR
        f = rng.uniform(70, 150) * (1 + 1.8 * tb / 0.18)
        b = np.sin(2 * np.pi * np.cumsum(f) / SR) * exp_decay(bt, 0.06) * rng.uniform(0.15, 0.35)
        place(out, b, rng.uniform(0, dur - 0.3))
    for _ in range(7):
        dt_ = int(SR * 0.25)
        td = np.arange(dt_) / SR
        f = rng.uniform(1400, 2200) * (1 + 0.6 * td / 0.25)
        d = np.sin(2 * np.pi * np.cumsum(f) / SR) * exp_decay(dt_, 0.035) * 0.12
        place(out, d, rng.uniform(0, dur - 0.4))
    # Loop sem emenda: crossfade do fim sobre o começo.
    xf = int(SR * 1.5)
    head = out[:xf].copy()
    tail = out[-xf:].copy()
    ramp = np.linspace(0, 1, xf)
    out = out[:-xf]
    out[:xf] = head * ramp + tail * (1 - ramp)
    return out


SFX = {
    "sfx/whistle.wav": (sfx_whistle, -2),
    "sfx/aim.wav": (sfx_aim, -4),
    "sfx/wagon_tremor.wav": (sfx_wagon_tremor, -4),
    "sfx/chain_snap.wav": (sfx_chain_snap, -2),
    "sfx/wagon_fall.wav": (sfx_wagon_fall, -3),
    "sfx/wagon_spawn.wav": (sfx_wagon_spawn, -4),
    "sfx/train_shove.wav": (sfx_train_shove, -1),
    "sfx/boss_hit.wav": (sfx_boss_hit, -1),
    "sfx/deflect.wav": (sfx_deflect, -5),
    "sfx/boiler_hiss.wav": (sfx_boiler_hiss, -4),
    "sfx/lava_splash.wav": (sfx_lava_splash, -2),
    "music/stinger_phase.wav": (stinger_phase, -1),
    "music/stinger_victory.wav": (stinger_victory, -1),
    "music/stinger_defeat.wav": (stinger_defeat, -1),
}


def main():
    root = Path(sys.argv[1])
    for rel, (fn, peak) in SFX.items():
        p = root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        write(p, fn(), peak)
        print("wrote", p)
    p = root / "sfx/cave_ambience.wav"
    write(p, cave_ambience(), -3, loop=True)
    print("wrote", p)


if __name__ == "__main__":
    main()
