"""Sintetiza o áudio da fase de grafos (o Cartógrafo Perdido).

Uso (a partir de Codigo/Game):
    python -I tools/grafos/gen_audio.py

Precisa do ``ffmpeg`` no PATH (a trilha sai em MP3, como a da Árvore e a da
Lista). Determinístico (seed fixa). Gera em ``assets/phases/grafos/audio/``:

* ``sfx/*.wav`` — efeitos, WAV mono 16-bit 32 kHz (sem o atraso do MP3);
* ``sfx/wind_ambience.wav`` — vento de fundo em loop;
* ``music/act{1,2,3}_*.mp3`` — um loop por ato. Os três usam a mesma
  harmonia (mi menor: Em C G D) e o mesmo tema, com andamento crescente
  (92, 108, 124 BPM) e mais camadas, para o crossfade entre atos soar como
  a mesma música ficando mais tensa;
* ``music/stinger_{act,victory,defeat}.mp3``.

Loop sem emenda: o que passa do fim (caudas e reverb) volta para o começo.

Só os efeitos dos golpes novos (sem precisar do ``ffmpeg``):
    python -I tools/grafos/gen_audio.py shard_fire bomb_whistle route_step recalc
"""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy import signal

ROOT = Path("assets/phases/grafos/audio")
SFX = ROOT / "sfx"
MUSIC = ROOT / "music"
rng = np.random.default_rng(4242)

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------


def sos(kind, f, sr, order=2):
    return signal.butter(order, f, btype=kind, fs=sr, output="sos")


def lowpass(x, f, sr, order=2):
    return signal.sosfilt(sos("low", f, sr, order), x)


def highpass(x, f, sr, order=2):
    return signal.sosfilt(sos("high", f, sr, order), x)


def bandpass(x, lo, hi, sr, order=2):
    return signal.sosfilt(sos("band", [lo, hi], sr, order), x)


def t_axis(n, sr):
    return np.arange(n) / sr


def env(n, sr, a, d, s, r):
    total = n / sr
    hold_end = max(a + d, total - r)
    return np.interp(t_axis(n, sr), [0, a, a + d, hold_end, total], [0, 1, s, s, 0])


def decay(n, sr, tau):
    return np.exp(-t_axis(n, sr) / tau)


def noise(n):
    return rng.uniform(-1, 1, n)


def chirp(f0, f1, dur, sr, curve=1.0):
    n = int(sr * dur)
    t = t_axis(n, sr) / max(dur, 1e-9)
    f = f0 + (f1 - f0) * t**curve
    return np.sin(2 * np.pi * np.cumsum(f) / sr)


def place(dst, src, at, sr):
    i = int(at * sr)
    j = min(len(dst), i + len(src))
    if i < len(dst):
        dst[i:j] += src[: j - i]
    return dst


def place_wrap(dst, src, at, sr):
    """Soma [src] em [dst] a partir de [at]; o que passa do fim volta."""
    i = int(at * sr) % len(dst)
    n = len(src)
    end = i + n
    if end <= len(dst):
        dst[i:end] += src
    else:
        first = len(dst) - i
        dst[i:] += src[:first]
        rest = src[first:]
        while len(rest):
            k = min(len(rest), len(dst))
            dst[:k] += rest[:k]
            rest = rest[k:]
    return dst


def normalize(x, peak_db=-1.0):
    x = x - np.mean(x)
    peak = np.max(np.abs(x)) + 1e-9
    return x / peak * (10 ** (peak_db / 20))


def fade_edges(x, sr, fin=0.002, fout=0.02):
    a, b = int(sr * fin), int(sr * fout)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def write_wav(path, x, sr, peak_db=-1.0, loop=False):
    x = normalize(x, peak_db)
    if not loop:
        x = fade_edges(x, sr)
    pcm = np.clip(x * 32767, -32768, 32767).astype(np.int16)
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())


def write_mp3(path, x, sr, peak_db=-1.0, loop=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = Path(tmp) / "tmp.wav"
        write_wav(wav_path, x, sr, peak_db, loop)
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path),
             "-codec:a", "libmp3lame", "-b:a", "112k", str(path)],
            check=True,
        )


def reverb(x, sr, seconds=1.6, mix=0.25, circular=False):
    """Reverb por convolução com ruído decaindo (circular para loops)."""
    n = int(sr * seconds)
    ir = lowpass(noise(n), 5000, sr) * decay(n, sr, seconds / 5)
    ir /= np.sqrt(np.sum(ir**2)) + 1e-9
    if circular:
        size = len(x)
        wet = np.real(np.fft.ifft(np.fft.fft(x) * np.fft.fft(ir, size)))
    else:
        wet = signal.fftconvolve(x, ir)[: len(x)]
    return x * (1 - mix) + wet * mix * 3


# ---------------------------------------------------------------------------
# Efeitos (32 kHz)
# ---------------------------------------------------------------------------

SR = 32000


def bell(f, dur, sr=SR, tau=0.6, bright=1.0):
    n = int(sr * dur)
    t = t_axis(n, sr)
    out = np.zeros(n)
    for ratio, amp, k in [(1, 1, 1), (2.0, 0.5, 0.7), (3.0, 0.25, 0.5),
                          (4.2, 0.15 * bright, 0.35), (5.4, 0.08 * bright, 0.25)]:
        if f * ratio < sr / 2 - 200:
            out += amp * np.sin(2 * np.pi * f * ratio * t) * decay(n, sr, tau * k)
    attack = np.clip(t / 0.003, 0, 1)
    return out * attack


def metal(f, dur, tau=0.25, sr=SR):
    n = int(sr * dur)
    t = t_axis(n, sr)
    out = np.zeros(n)
    for k, p in enumerate((1.0, 2.76, 5.40, 8.93)):
        out += (0.8**k) * np.sin(2 * np.pi * f * p * t) * decay(n, sr, tau / (1 + 0.5 * k))
    click = highpass(noise(n), 2500, sr) * decay(n, sr, 0.004)
    return out + 0.6 * click


def thump(f0, f1, dur, tau, sr=SR):
    n = int(sr * dur)
    t = t_axis(n, sr)
    f = f1 + (f0 - f1) * np.exp(-t / 0.05)
    return np.sin(2 * np.pi * np.cumsum(f) / sr) * decay(n, sr, tau)


def whoosh(dur, lo, hi, sr=SR, rise=True):
    n = int(sr * dur)
    out = np.zeros(n)
    steps = 24
    seg = n // steps
    base = noise(n)
    for k in range(steps):
        frac = k / (steps - 1)
        frac = frac if rise else 1 - frac
        f = lo * (hi / lo) ** frac
        part = bandpass(base, f * 0.7, min(f * 1.4, sr / 2 - 100), sr)
        out[k * seg:(k + 1) * seg] = part[k * seg:(k + 1) * seg]
    return out * np.sin(np.pi * t_axis(n, sr) / dur) ** 2


def hz(name):
    names = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6,
             "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
    pitch, octave = name[:-1], int(name[-1])
    midi = 12 * (octave + 1) + names[pitch]
    return 440.0 * 2 ** ((midi - 69) / 12)


def sfx_jump():
    n = int(SR * 0.16)
    out = chirp(320, 760, 0.16, SR, 0.6) * env(n, SR, 0.005, 0.03, 0.5, 0.08) * 0.6
    out += bandpass(noise(n), 800, 3000, SR) * decay(n, SR, 0.03) * 0.4
    return out


def sfx_double_jump():
    out = np.zeros(int(SR * 0.3))
    place(out, sfx_jump() * 0.7, 0, SR)
    place(out, chirp(600, 1300, 0.14, SR) * decay(int(SR * 0.14), SR, 0.05), 0.06, SR)
    place(out, bell(2600, 0.2, tau=0.08) * 0.3, 0.08, SR)
    return out


def sfx_land():
    out = thump(150, 55, 0.25, 0.06)
    n = len(out)
    out += lowpass(noise(n), 900, SR) * decay(n, SR, 0.04) * 0.6
    return out


def sfx_dash():
    return whoosh(0.28, 500, 3500)


def sfx_swing(bright):
    dur = 0.2 if bright < 1 else 0.26
    return whoosh(dur, 900 * bright, 5200 * bright)


def sfx_sword_hit():
    out = metal(900, 0.4, tau=0.15)
    n = len(out)
    out += thump(220, 90, 0.4, 0.05)[:n] * 0.8
    return out


def sfx_deflect():
    out = metal(1850, 0.45, tau=0.2) * 0.8
    out += bell(2900, 0.45, tau=0.15) * 0.4
    return out


def sfx_player_hurt():
    n = int(SR * 0.3)
    sq = np.sign(chirp(420, 140, 0.3, SR))
    out = lowpass(sq, 2200, SR) * env(n, SR, 0.002, 0.05, 0.5, 0.1) * 0.5
    out += bandpass(noise(n), 400, 2500, SR) * decay(n, SR, 0.05) * 0.6
    return out


def sfx_ink_throw():
    n = int(SR * 0.25)
    out = chirp(650, 180, 0.25, SR, 0.5) * env(n, SR, 0.003, 0.05, 0.4, 0.1) * 0.7
    out += bandpass(noise(n), 300, 1400, SR) * env(n, SR, 0.01, 0.05, 0.3, 0.1) * 0.5
    return out


def sfx_ink_pop():
    n = int(SR * 0.12)
    out = chirp(950, 260, 0.12, SR, 0.4) * decay(n, SR, 0.03)
    out += highpass(noise(n), 3000, SR) * decay(n, SR, 0.004) * 0.6
    return out


def sfx_map_freeze():
    dur = 1.1
    out = np.zeros(int(SR * dur))
    notes = [hz(x) for x in ["B6", "G6", "E6", "D6", "B5", "G5", "E5"]]
    for k, f in enumerate(notes):
        place(out, bell(f, 0.8, tau=0.35, bright=0.5) * 0.4, k * 0.07, SR)
    n = len(out)
    out += highpass(noise(n), 6000, SR) * env(n, SR, 0.05, 0.2, 0.3, 0.6) * 0.15
    return reverb(out, SR, 1.0, 0.3)


def sfx_found():
    out = np.zeros(int(SR * 1.4))
    for k, name in enumerate(["E5", "G#5", "B5", "E6"]):
        place(out, bell(hz(name), 1.0, tau=0.45) * 0.5, k * 0.08, SR)
    return reverb(out, SR, 1.2, 0.3)


def sfx_teleport():
    n = int(SR * 0.4)
    out = whoosh(0.4, 4000, 600, rise=False) * 0.6
    out += chirp(1400, 300, 0.4, SR, 0.4) * env(n, SR, 0.02, 0.1, 0.4, 0.2) * 0.3
    return out


def sfx_escape():
    out = np.zeros(int(SR * 0.9))
    n = int(SR * 0.6)
    place(out, lowpass(noise(n), 1500, SR) * decay(n, SR, 0.12), 0, SR)
    for k in range(5):
        place(out, sfx_ink_throw() * 0.5, 0.03 + k * 0.05, SR)
    return out


def sfx_boss_break():
    out = np.zeros(int(SR * 1.6))
    place(out, thump(120, 40, 1.0, 0.35) * 1.0, 0, SR)
    place(out, metal(600, 1.2, tau=0.5) * 0.5, 0, SR)
    for k, name in enumerate(["E6", "B5", "G5", "E5", "B4"]):
        place(out, bell(hz(name), 1.0, tau=0.4) * 0.3, 0.05 + k * 0.06, SR)
    return reverb(out, SR, 1.5, 0.3)


def sfx_critical():
    out = np.zeros(int(SR * 0.7))
    place(out, metal(1300, 0.6, tau=0.25), 0, SR)
    place(out, bell(hz("B6"), 0.6, tau=0.25) * 0.5, 0.02, SR)
    place(out, thump(200, 60, 0.4, 0.1) * 0.9, 0, SR)
    return out


def sfx_announce():
    out = np.zeros(int(SR * 0.6))
    place(out, bell(hz("B5"), 0.5, tau=0.2) * 0.5, 0, SR)
    place(out, bell(hz("E6"), 0.5, tau=0.25) * 0.5, 0.1, SR)
    return out


def sfx_search_ping(depth):
    f = hz(["E5", "G5", "B5", "D6"][depth])
    return bell(f, 0.5, tau=0.18, bright=0.7)


def sfx_stain_warning():
    dur = 1.4
    out = np.zeros(int(SR * dur))
    for k in range(9):
        f = rng.uniform(180, 420)
        drop = chirp(f * 2, f, 0.09, SR, 0.5) * decay(int(SR * 0.09), SR, 0.03)
        place(out, drop * 0.6, k * 0.15 + rng.uniform(0, 0.05), SR)
    n = len(out)
    out += chirp(90, 180, dur, SR) * env(n, SR, 0.3, 0.2, 0.8, 0.2) * 0.4
    return out


def sfx_stain_rain():
    dur = 1.3
    out = np.zeros(int(SR * dur))
    for _ in range(70):
        m = int(SR * 0.03)
        splat = bandpass(noise(m), 600, 2500, SR) * decay(m, SR, 0.008)
        place(out, splat * rng.uniform(0.2, 0.7), rng.uniform(0, dur - 0.05), SR)
    n = len(out)
    out += lowpass(noise(n), 500, SR) * env(n, SR, 0.05, 0.1, 0.6, 0.3) * 0.4
    return out


def sfx_gust():
    out = whoosh(0.9, 250, 1800) * 1.0
    n = len(out)
    out += whoosh(0.9, 1600, 300, rise=False) * 0.5
    return out * env(n, SR, 0.05, 0.1, 0.9, 0.3)


def sfx_prompt():
    out = np.zeros(int(SR * 0.5))
    place(out, bell(hz("E5"), 0.3, tau=0.12) * 0.6, 0, SR)
    place(out, bell(hz("B5"), 0.4, tau=0.18) * 0.6, 0.14, SR)
    return out


def sfx_right():
    out = np.zeros(int(SR * 0.8))
    for k, name in enumerate(["E5", "G#5", "B5", "E6", "G#6"]):
        place(out, bell(hz(name), 0.5, tau=0.2) * 0.45, k * 0.05, SR)
    return out


def sfx_wrong():
    out = np.zeros(int(SR * 0.6))
    for k, f in enumerate((233, 220)):
        n = int(SR * 0.22)
        tone = lowpass(signal.sawtooth(2 * np.pi * f * t_axis(n, SR)), 1500, SR)
        place(out, tone * env(n, SR, 0.005, 0.05, 0.6, 0.06) * 0.5, k * 0.2, SR)
    return out


def sfx_lightning_charge():
    dur = 0.85
    n = int(SR * dur)
    t = t_axis(n, SR)
    buzz = lowpass(signal.sawtooth(2 * np.pi * 110 * t), 1800, SR)
    out = buzz * (t / dur) ** 2 * 0.4
    for _ in range(40):
        m = int(SR * 0.006)
        c = highpass(noise(m), 3000, SR)
        place(out, c * rng.uniform(0.2, 0.8), dur * rng.random() ** 0.5, SR)
    return out


def sfx_lightning_strike():
    dur = 1.6
    out = np.zeros(int(SR * dur))
    m = int(SR * 0.08)
    place(out, highpass(noise(m), 1500, SR) * decay(m, SR, 0.02) * 1.5, 0, SR)
    n = len(out)
    rumble = lowpass(noise(n), 220, SR, order=3) * env(n, SR, 0.02, 0.2, 0.6, 1.0)
    out += rumble * 3
    place(out, thump(90, 35, 0.8, 0.3) * 0.8, 0, SR)
    return out


def sfx_crumble():
    dur = 1.0
    out = np.zeros(int(SR * dur))
    for _ in range(14):
        m = int(SR * 0.08)
        chunk = lowpass(noise(m), rng.uniform(600, 1600), SR) * decay(m, SR, 0.025)
        place(out, chunk * rng.uniform(0.3, 0.9), rng.uniform(0, dur - 0.1), SR)
    place(out, thump(110, 45, 0.6, 0.2) * 0.8, 0.05, SR)
    return out


def sfx_strike_charge():
    """Carga do golpe: um zumbido subindo com sinos invertidos."""
    dur = 1.6
    n = int(SR * dur)
    t = t_axis(n, SR)
    rise = chirp(70, 260, dur, SR, 1.6) * (t / dur) ** 1.5 * 0.6
    rise = np.tanh(rise * 2)
    out = rise + whoosh(dur, 200, 3000) * 0.4
    for k, name in enumerate(["E4", "B4", "E5", "G5"]):
        place(out, bell(hz(name), 0.6, tau=0.3)[::-1] * 0.25, 0.3 + k * 0.25, SR)
    return reverb(out, SR, 1.2, 0.25)


def sfx_geyser():
    """Erupção de tinta: estouro grave + jato borbulhando."""
    dur = 0.9
    out = np.zeros(int(SR * dur))
    place(out, thump(160, 50, 0.5, 0.15), 0, SR)
    n = int(SR * 0.8)
    jet = bandpass(noise(n), 250, 1600, SR) * env(n, SR, 0.01, 0.1, 0.6, 0.5)
    place(out, jet * 0.8, 0.02, SR)
    for _ in range(10):
        place(out, sfx_ink_pop() * 0.25, rng.uniform(0.05, 0.6), SR)
    return out


def sfx_dive_dash():
    n = int(SR * 0.4)
    out = whoosh(0.4, 3000, 400, rise=False) * 0.9
    out += chirp(500, 150, 0.4, SR, 0.5) * env(n, SR, 0.01, 0.1, 0.5, 0.2) * 0.4
    return out


def sfx_shock():
    """Liberação do golpe: estrondo com anel metálico."""
    dur = 1.4
    out = np.zeros(int(SR * dur))
    place(out, thump(110, 32, 1.0, 0.35) * 1.2, 0, SR)
    n = int(SR * 1.2)
    place(out, lowpass(noise(n), 400, SR) * decay(n, SR, 0.3) * 0.8, 0, SR)
    place(out, metal(320, 1.2, tau=0.6) * 0.35, 0.01, SR)
    return reverb(out, SR, 1.4, 0.3)


def sfx_edge_cut():
    """Tesoura de tinta: dois cortes e o estalo da aresta partindo."""
    out = np.zeros(int(SR * 0.7))
    for k in range(2):
        m = int(SR * 0.08)
        snip = highpass(noise(m), 3500, SR) * decay(m, SR, 0.015)
        place(out, snip + metal(2400, 0.08, tau=0.03) * 0.4, k * 0.12, SR)
    place(out, metal(700, 0.5, tau=0.18) * 0.6, 0.26, SR)
    place(out, sfx_ink_pop() * 0.6, 0.28, SR)
    return out


def sfx_go():
    out = np.zeros(int(SR * 0.7))
    for k, name in enumerate(["B4", "E5", "B5"]):
        place(out, bell(hz(name), 0.5, tau=0.2) * 0.5, k * 0.06, SR)
    place(out, whoosh(0.4, 800, 4000) * 0.3, 0, SR)
    return out


# --- Golpes novos -----------------------------------------------------------
# O gerador global é refeito antes de cada um (``write_new_sfx``), então
# gerar só eles (``python gen_audio.py shard_fire ...``) dá o mesmo arquivo
# que a geração completa.


def sfx_shard_fire():
    """Estilhaço de tinta disparado: um assobio curto e um estalo molhado."""
    out = np.zeros(int(SR * 0.35))
    place(out, whoosh(0.25, 900, 4200) * 0.7, 0, SR)
    place(out, sfx_ink_pop() * 0.45, 0.0, SR)
    return out


def sfx_bomb_whistle():
    """Bomba de tempestade caindo: assobio descendo e um zumbido elétrico."""
    dur = 0.9
    n = int(SR * dur)
    t = t_axis(n, SR)
    whistle = chirp(1800, 700, dur, SR, 1.3) * env(n, SR, 0.05, 0.1, 0.8, 0.15) * 0.35
    buzz = lowpass(signal.sawtooth(2 * np.pi * 95 * t), 1200, SR) * (t / dur) * 0.25
    return whistle + buzz + whoosh(dur, 400, 1600, rise=False) * 0.3

def sfx_route_step():
    """Pisou na próxima ilha da rota: um sino curto e claro."""
    out = np.zeros(int(SR * 0.45))
    place(out, bell(hz("B5"), 0.4, tau=0.12) * 0.55, 0, SR)
    place(out, bell(hz("E6"), 0.35, tau=0.1) * 0.35, 0.05, SR)
    return out


def sfx_recalc():
    """Rota refeita: arpejo rápido descendo e subindo (a busca rodando
    de novo)."""
    out = np.zeros(int(SR * 0.6))
    for k, name in enumerate(["E6", "B5", "G5", "B5", "E6"]):
        place(out, bell(hz(name), 0.25, tau=0.07) * 0.35, k * 0.055, SR)
    return out


NEW_SFX = {
    "shard_fire": sfx_shard_fire,
    "bomb_whistle": sfx_bomb_whistle,
    "route_step": sfx_route_step,
    "recalc": sfx_recalc,
}


def wind_ambience():
    dur = 8.0
    n = int(SR * dur)
    t = t_axis(n, SR)
    base = noise(n)
    # Filtro com o corte variando devagar; o loop fecha porque a modulação é
    # periódica no tamanho do arquivo e o ruído é filtrado em círculo.
    low = np.real(np.fft.ifft(np.fft.fft(base) * np.fft.fft(
        signal.firwin(801, [200, 900], fs=SR, pass_zero=False), n)))
    high = np.real(np.fft.ifft(np.fft.fft(base) * np.fft.fft(
        signal.firwin(801, [700, 2200], fs=SR, pass_zero=False), n)))
    mod = 0.5 + 0.5 * np.sin(2 * np.pi * t / dur * 2)
    gust = 0.5 + 0.5 * np.sin(2 * np.pi * t / dur * 3 + 1.2)
    return low * (0.6 + 0.4 * mod) + high * 0.35 * gust


SFX_TABLE = {
    "jump": sfx_jump,
    "double_jump": sfx_double_jump,
    "land": sfx_land,
    "dash": sfx_dash,
    "sword_swing_1": lambda: sfx_swing(0.8),
    "sword_swing_2": lambda: sfx_swing(1.0),
    "sword_hit": sfx_sword_hit,
    "deflect": sfx_deflect,
    "player_hurt": sfx_player_hurt,
    "ink_throw": sfx_ink_throw,
    "ink_pop": sfx_ink_pop,
    "map_freeze": sfx_map_freeze,
    "found": sfx_found,
    "teleport": sfx_teleport,
    "escape": sfx_escape,
    "boss_break": sfx_boss_break,
    "critical": sfx_critical,
    "announce": sfx_announce,
    "stain_warning": sfx_stain_warning,
    "stain_rain": sfx_stain_rain,
    "gust": sfx_gust,
    "anticipate_prompt": sfx_prompt,
    "anticipate_right": sfx_right,
    "anticipate_wrong": sfx_wrong,
    "lightning_charge": sfx_lightning_charge,
    "lightning_strike": sfx_lightning_strike,
    "crumble": sfx_crumble,
    "strike_charge": sfx_strike_charge,
    "geyser": sfx_geyser,
    "dive_dash": sfx_dive_dash,
    "shock": sfx_shock,
    "edge_cut": sfx_edge_cut,
    "go": sfx_go,
}
for _d in range(4):
    SFX_TABLE[f"search_ping_{_d}"] = (lambda d=_d: sfx_search_ping(d))


# ---------------------------------------------------------------------------
# Trilha (44.1 kHz)
# ---------------------------------------------------------------------------

MSR = 44100

# Mi menor, dois compassos por acorde. Parte A: Em C G D, duas vezes (16
# compassos). Parte B: C D Em Em Am C D D (16 compassos), com um tema
# próprio — o loop tem 32 compassos (60–80 s, como as trilhas da Árvore e
# da Lista) e volta à parte A pelo D.
CHORDS = {
    "Em": ("E2", ["E4", "G4", "B4", "E5"]),
    "C": ("C2", ["C4", "E4", "G4", "C5"]),
    "G": ("G2", ["G3", "B3", "D4", "G4"]),
    "D": ("D2", ["D4", "F#4", "A4", "D5"]),
    "Am": ("A2", ["A3", "C4", "E4", "A4"]),
}
PROGRESSION = [
    "Em", "C", "G", "D", "Em", "C", "G", "D",
    "C", "D", "Em", "Em", "Am", "C", "D", "D",
]
BARS = 32
HALF = 16

# Tema da parte B (16 compassos, 2 por acorde).
THEME_B = [
    ("E5", 1), ("G5", 1), ("C6", 2), ("B5", 1), ("G5", 1), ("E5", 2),
    ("F#5", 1), ("A5", 1), ("D6", 2), ("C6", 1), ("A5", 1), ("F#5", 2),
    ("G5", 2), ("B5", 2), ("E6", 3), (None, 1),
    ("D6", 1), ("B5", 1), ("G5", 1), ("E5", 1), ("B4", 4),
    ("C5", 1), ("E5", 1), ("A5", 2), ("G5", 1), ("E5", 1), ("C5", 2),
    ("E5", 1), ("G5", 1), ("C6", 2), ("D6", 1), ("C6", 1), ("G5", 2),
    ("A5", 2), ("F#5", 2), ("D5", 2), ("F#5", 2),
    ("A5", 3), (None, 1), ("F#5", 1), ("A5", 1), ("D6", 2),
]

# O tema (nota, batidas), 8 compassos; repete nos outros 8.
THEME = [
    ("B4", 1), ("E5", 1), ("F#5", 1), ("G5", 1),
    ("F#5", 2), ("E5", 1), ("D5", 1),
    ("E5", 1), ("G5", 1), ("C6", 1.5), ("B5", 0.5),
    ("G5", 3), (None, 1),
    ("B5", 1), ("A5", 1), ("G5", 1), ("D5", 1),
    ("G5", 2), ("F#5", 1), ("D5", 1),
    ("F#5", 1), ("A5", 1), ("D6", 1.5), ("C#6", 0.5),
    ("D6", 3), (None, 1),
]


def pad(f, dur):
    n = int(MSR * dur)
    t = t_axis(n, MSR)
    out = np.zeros(n)
    for detune in (-0.004, 0, 0.0045):
        out += signal.sawtooth(2 * np.pi * f * (1 + detune) * t)
    out = lowpass(out, 1400, MSR)
    return out * env(n, MSR, 0.6, 0.3, 0.8, 1.0) * 0.05


def pluck(f, dur=0.6):
    return bell(f, dur, sr=MSR, tau=0.22, bright=0.4) * 0.13


def bass(f, dur, drive=1.4):
    n = int(MSR * dur)
    t = t_axis(n, MSR)
    body = np.sin(2 * np.pi * f * t) + 0.35 * signal.sawtooth(2 * np.pi * f * t)
    body = lowpass(body, 600, MSR)
    body = np.tanh(body * drive) / np.tanh(drive)
    return body * env(n, MSR, 0.005, 0.1, 0.6, 0.05) * 0.32


def flute(f, dur):
    n = int(MSR * dur)
    t = t_axis(n, MSR)
    depth = np.clip(t / 0.3, 0, 1) * 0.005
    ph = 2 * np.pi * np.cumsum(f * (1 + depth * np.sin(2 * np.pi * 5 * t))) / MSR
    tone = np.sin(ph) + 0.12 * np.sin(2 * ph)
    breath = bandpass(noise(n), f * 0.9, min(f * 1.3, MSR / 2 - 500), MSR) * 0.15
    return (tone + breath) * env(n, MSR, 0.05, 0.1, 0.8, 0.12) * 0.11


def kick():
    n = int(MSR * 0.35)
    t = t_axis(n, MSR)
    f = 45 + 110 * np.exp(-t / 0.03)
    return np.sin(2 * np.pi * np.cumsum(f) / MSR) * decay(n, MSR, 0.12) * 0.5


def clap():
    n = int(MSR * 0.2)
    return bandpass(noise(n), 900, 3500, MSR) * decay(n, MSR, 0.05) * 0.22


def hat(open_=False):
    n = int(MSR * (0.18 if open_ else 0.05))
    return highpass(noise(n), 7000, MSR) * decay(n, MSR, 0.06 if open_ else 0.012) * 0.12


def tom(f):
    n = int(MSR * 0.3)
    t = t_axis(n, MSR)
    fr = f + f * 0.6 * np.exp(-t / 0.04)
    return np.sin(2 * np.pi * np.cumsum(fr) / MSR) * decay(n, MSR, 0.12) * 0.3


def render_act(level, bpm):
    beat = 60 / bpm
    bar = 4 * beat
    total = BARS * bar
    out = np.zeros(int(MSR * total))

    for i in range(BARS // 2):
        name = PROGRESSION[i % len(PROGRESSION)]
        root, notes = CHORDS[name]
        start = i * 2 * bar
        for nn in notes[:3]:
            place_wrap(out, pad(hz(nn), 2 * bar + 0.8), start, MSR)
        # Arpejo: "visita" as notas do acorde como uma busca no grafo.
        step = beat / 2 if level == 0 else beat / 4
        count = int(2 * bar / step)
        order = [0, 1, 2, 3, 2, 1] if level < 2 else [0, 2, 1, 3, 1, 2, 3, 0]
        for k in range(count):
            nn = notes[order[k % len(order)]]
            octave_up = level == 2 and k % 8 == 7
            f = hz(nn) * (2 if octave_up else 1)
            place_wrap(out, pluck(f) * (1.0 if k % 2 == 0 else 0.7), start + k * step, MSR)
        # Baixo.
        if level >= 1:
            pattern = [0, 1.5, 2, 3.5] if level == 1 else [0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5]
            for b in range(2):
                for p in pattern:
                    place_wrap(out, bass(hz(root), beat * 0.45, 1.3 + 0.4 * level),
                               start + b * bar + p * beat, MSR)
        else:
            place_wrap(out, bass(hz(root), 2 * bar * 0.9, 1.0) * 0.7, start, MSR)

    def melody(theme, at, gain=1.0):
        for nn, beats in theme:
            if nn is not None:
                f = hz(nn)
                place_wrap(out, flute(f, beats * beat * 0.95) * gain, at, MSR)
                if level == 2:
                    place_wrap(out, flute(f / 2, beats * beat * 0.95) * 0.6 * gain, at, MSR)
            at += beats * beat

    # Tema A: no Ato I só na segunda metade da parte A; nos outros, inteiro.
    for half in range(2):
        if level == 0 and half == 0:
            continue
        melody(THEME, half * 8 * bar)
    # Tema B na parte B (no Ato I mais baixo: a trilha respira).
    melody(THEME_B, HALF * bar, 0.75 if level == 0 else 1.0)

    # Bateria.
    for b in range(BARS):
        s = b * bar
        if level == 0:
            place_wrap(out, kick() * 0.6, s, MSR)
            for k in range(8):
                place_wrap(out, hat() * 0.5, s + k * beat / 2, MSR)
        elif level == 1:
            for k in (0, 2):
                place_wrap(out, kick(), s + k * beat, MSR)
            for k in (1, 3):
                place_wrap(out, clap(), s + k * beat, MSR)
            for k in range(8):
                place_wrap(out, hat(k % 2 == 1) * 0.8, s + k * beat / 2, MSR)
        else:
            for k in range(4):
                place_wrap(out, kick(), s + k * beat, MSR)
            for k in (1, 3):
                place_wrap(out, clap() * 1.2, s + k * beat, MSR)
            for k in range(16):
                place_wrap(out, hat(k % 4 == 2) * 0.7, s + k * beat / 4, MSR)
            if b % 4 == 3:
                for k, f in enumerate((220, 180, 150, 120)):
                    place_wrap(out, tom(f), s + 3 * beat + k * beat / 4, MSR)
        # Virada antes da parte B e antes de voltar à A.
        if level >= 1 and b in (HALF - 1, BARS - 1):
            for k, f in enumerate((260, 220, 180, 150, 120, 100)):
                place_wrap(out, tom(f) * 0.9, s + 2.5 * beat + k * beat / 4, MSR)

    return reverb(out, MSR, 2.2, 0.22, circular=True)


def stinger(kind):
    """Vinhetas de 6–9 s (as da Árvore e da Lista têm 8–14 s): o acorde,
    a cabeça do tema na flauta e uma cauda longa."""
    seconds = {"act": 6.0, "victory": 9.0, "defeat": 6.5}[kind]
    out = np.zeros(int(MSR * seconds))
    if kind == "act":
        place(out, whoosh_m(1.2) * 0.4, 0, MSR)
        for k, nn in enumerate(["E4", "B4", "E5", "G5", "B5", "E6"]):
            place(out, bell(hz(nn), 1.8, sr=MSR, tau=0.5) * 0.3, k * 0.07, MSR)
        place(out, thump(90, 40, 0.8, 0.25, sr=MSR) * 0.5, 0.0, MSR)
        place(out, pad(hz("E3"), 4.6) * 4, 0.1, MSR)
        place(out, pad(hz("B3"), 4.2) * 3, 0.5, MSR)
        # A cabeça do tema, que a trilha do ato vai retomar.
        at = 1.1
        for nn, dur in [("B4", 0.35), ("E5", 0.35), ("F#5", 0.35), ("G5", 1.6)]:
            place(out, flute(hz(nn), dur * 0.95) * 2.0, at, MSR)
            at += dur
    elif kind == "victory":
        for k, nn in enumerate(["E4", "G#4", "B4", "E5", "G#5", "B5", "E6"]):
            place(out, bell(hz(nn), 2.2, sr=MSR, tau=0.7) * 0.28, k * 0.1, MSR)
        for nn in ["E3", "G#3", "B3"]:
            place(out, pad(hz(nn), 7.5) * 4, 0.6, MSR)
        # O tema em mi maior: o mapa completo.
        at = 1.2
        for nn, dur in [
            ("B4", 0.4), ("E5", 0.4), ("F#5", 0.4), ("G#5", 0.4),
            ("F#5", 0.8), ("E5", 0.4), ("D#5", 0.4),
            ("E5", 0.4), ("G#5", 0.4), ("B5", 0.6), ("C#6", 0.2),
            ("B5", 2.2),
        ]:
            place(out, flute(hz(nn), dur * 0.95) * 2.2, at, MSR)
            at += dur
        for k, nn in enumerate(["E5", "G#5", "B5", "E6"]):
            place(out, bell(hz(nn), 2.6, sr=MSR, tau=0.9) * 0.22, at - 2.0 + k * 0.12, MSR)
    else:
        for k, nn in enumerate(["B4", "G4", "E4", "D#4", "E4", "C4", "B3"]):
            place(out, flute(hz(nn), 0.6) * 2.2, k * 0.55, MSR)
        for nn in ["E3", "G3", "B3"]:
            place(out, pad(hz(nn), 5.5) * 3.5, 0.2, MSR)
        place(out, pad(hz("C3"), 2.5) * 3, 2.6, MSR)
    return reverb(out, MSR, 2.4, 0.3)


def whoosh_m(dur):
    n = int(MSR * dur)
    base = noise(n)
    out = np.zeros(n)
    steps = 20
    seg = n // steps
    for k in range(steps):
        f = 300 * (12 ** (k / (steps - 1)))
        part = bandpass(base, f * 0.7, min(f * 1.4, MSR / 2 - 100), MSR)
        out[k * seg:(k + 1) * seg] = part[k * seg:(k + 1) * seg]
    return out * np.sin(np.pi * t_axis(n, MSR) / dur) ** 2


def write_new_sfx(names):
    """Os efeitos dos golpes novos. O gerador global é refeito antes de
    cada um (``whoosh`` e ``metal`` usam ``noise``), então o arquivo não
    depende do que foi gerado antes."""
    global rng
    for seed, (name, make) in enumerate(NEW_SFX.items()):
        if name not in names:
            continue
        rng = np.random.default_rng(9000 + seed)
        write_wav(SFX / f"{name}.wav", make(), SR)
        print("sfx:", name)


def main():
    import sys
    only = sys.argv[1:]
    if only:
        unknown = [n for n in only if n not in NEW_SFX]
        if unknown:
            raise SystemExit(f"so os efeitos novos podem ser gerados sozinhos: {unknown}")
        write_new_sfx(only)
        return
    for name, make in SFX_TABLE.items():
        write_wav(SFX / f"{name}.wav", make(), SR)
        print("sfx:", name)
    write_wav(SFX / "wind_ambience.wav", wind_ambience(), SR, peak_db=-3, loop=True)
    print("sfx: wind_ambience")

    acts = [("act1_vertices", 92), ("act2_mao_unica", 108), ("act3_peso", 124)]
    for level, (name, bpm) in enumerate(acts):
        write_mp3(MUSIC / f"{name}.mp3", render_act(level, bpm), MSR, peak_db=-1.5, loop=True)
        print("music:", name)
    for kind in ("act", "victory", "defeat"):
        write_mp3(MUSIC / f"stinger_{kind}.mp3", stinger(kind), MSR, peak_db=-1.5)
        print("stinger:", kind)
    # Por último: refazem o gerador global, e o resto não pode mudar.
    write_new_sfx(NEW_SFX.keys())


if __name__ == "__main__":
    main()
