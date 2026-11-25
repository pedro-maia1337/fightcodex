"""Sintetiza as trilhas de luta (rock épico) das quatro fases de chefe.

Uso (a partir de Codigo/Game):
    python -I tools/battle_music/gen_rock_music.py            # todas
    python -I tools/battle_music/gen_rock_music.py logica     # só uma fase

Precisa do ``ffmpeg`` no PATH. Determinístico (seed fixa por faixa).
Sobrescreve os loops de ato de cada fase (mesmos nomes de arquivo, então o
código do jogo não muda):

* ``logica``      — ré menor, ``act1_condicao`` / ``act2_repeticao`` / ``act3_laco``
* ``linked_list`` — mi menor (galope de trem), ``phase1_caldeira`` / ...
* ``binary_tree`` — dó menor (frígio, fogo), ``act1_despertar`` / ...
* ``grafos``      — lá menor (cadência andaluza), ``act1_vertices`` / ...

Cada fase tem tema, riff e harmonia próprios; os três atos de uma fase
usam o mesmo material, então o crossfade entre atos soa como a mesma
música ficando mais pesada:

* Ato I   — meio-tempo, acordes abertos deixados soar, coro ao fundo,
  o tema na guitarra solo; épico mas ainda contido.
* Ato II  — banda inteira: backbeat, chugs em colcheias, baixo
  galopando, coro e cordas, pratos a cada frase, andamento maior.
* Ato III — metal sinfônico: bumbo duplo em semicolcheias, chugs em
  semicolcheias, solo harmonizado em terças, metais e tímpanos nas
  trocas de acorde, coro forte e o andamento mais alto.

Forma de cada loop (24 compassos): riff de abertura (8) → tema A (8) →
refrão/tema B (8). O loop não tem emenda: tudo que passa do fim (caudas,
reverb, delay) volta para o começo, e os filtros rodam de forma circular.
"""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy import signal

SR = 44100
PHASES_ROOT = Path("assets/phases")
rng = np.random.default_rng(0)

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------


def sos(kind, f, order=2):
    return signal.butter(order, f, btype=kind, fs=SR, output="sos")


def circ(x, fn, pad_s=1.5):
    """Aplica [fn] (um filtro) de forma circular: o fim do loop alimenta o
    começo, então não há clique na emenda."""
    k = min(len(x), int(SR * pad_s))
    y = fn(np.concatenate([x[-k:], x]))
    return y[k:]


def lp(x, f, order=2, loop=False):
    s = sos("low", f, order)
    return circ(x, lambda v: signal.sosfilt(s, v)) if loop else signal.sosfilt(s, x)


def hp(x, f, order=2, loop=False):
    s = sos("high", f, order)
    return circ(x, lambda v: signal.sosfilt(s, v)) if loop else signal.sosfilt(s, x)


def bp(x, lo, hi, order=2, loop=False):
    s = sos("band", [lo, min(hi, SR / 2 - 200)], order)
    return circ(x, lambda v: signal.sosfilt(s, v)) if loop else signal.sosfilt(s, x)


def peak_eq(x, f, q, gain_db, loop=False):
    """Filtro peaking (RBJ)."""
    a = 10 ** (gain_db / 40)
    w = 2 * np.pi * f / SR
    alpha = np.sin(w) / (2 * q)
    b = [1 + alpha * a, -2 * np.cos(w), 1 - alpha * a]
    den = [1 + alpha / a, -2 * np.cos(w), 1 - alpha / a]
    s = signal.tf2sos(b, den)
    return circ(x, lambda v: signal.sosfilt(s, v)) if loop else signal.sosfilt(s, x)


def t_axis(n):
    return np.arange(n) / SR


def noise(n):
    return rng.uniform(-1, 1, n)


def decay(n, tau):
    return np.exp(-t_axis(n) / tau)


def adsr(n, a, d, s, r):
    total = n / SR
    hold = max(a + d, total - r)
    return np.interp(t_axis(n), [0, a, a + d, hold, total], [0, 1, s, s, 0])


def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def place(dst, src, at):
    """Soma [src] em [dst] a partir de [at] s; o que passa do fim volta."""
    i = int(round(at * SR)) % len(dst)
    rest = src
    while len(rest):
        k = min(len(rest), len(dst) - i)
        dst[i:i + k] += rest[:k]
        rest = rest[k:]
        i = 0
    return dst


def saw(f, n, phase=0.0):
    ph = phase + np.cumsum(np.full(n, f) if np.isscalar(f) else f) / SR
    return 2 * (ph % 1.0) - 1


def reverb(x, seconds, mix, seed):
    """Reverb por convolução circular com ruído decaindo."""
    r = np.random.default_rng(seed)
    n = int(SR * seconds)
    ir = signal.sosfilt(sos("low", 6000), r.uniform(-1, 1, n)) * decay(n, seconds / 6)
    ir[: int(SR * 0.012)] = 0  # pré-delay
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    wet = np.real(np.fft.ifft(np.fft.fft(x) * np.fft.fft(ir, len(x))))
    return x + wet * mix


def delay(x, secs, fb, mix):
    out = np.zeros_like(x)
    tap = x.copy()
    for _ in range(5):
        tap = np.roll(tap, int(SR * secs)) * fb
        out += tap
    return x + out * mix


# ---------------------------------------------------------------------------
# Instrumentos
# ---------------------------------------------------------------------------


def power_chord(root_midi, dur, muted, vel, detune):
    """Power chord limpo (fundamental, quinta, oitava) antes da distorção."""
    n = int(SR * dur)
    out = np.zeros(n)
    for k, iv in enumerate((0, 7, 12)):
        f = mtof(root_midi + iv) * (1 + detune * (k - 1) * 0.6)
        out += saw(f, n, rng.random()) * (1.0, 0.8, 0.55)[k]
    if muted:
        env = np.exp(-t_axis(n) / 0.07) * adsr(n, 0.002, 0.01, 1, 0.01)
    else:
        env = adsr(n, 0.004, 0.25, 0.75, min(0.06, dur * 0.3)) * np.exp(-t_axis(n) / 3.0)
    return out * env * vel


def distort(x, gain, loop=True):
    x = hp(x, 110, loop=loop)
    x = peak_eq(x, 900, 0.8, 6, loop=loop)
    y = np.tanh(gain * x + 0.15) - np.tanh(0.15)
    y = np.tanh(1.6 * y)
    # "Caixa" 4x12: corta graves embolados e o chiado de cima.
    y = hp(y, 90, loop=loop)
    y = peak_eq(y, 450, 1.0, -1.5, loop=loop)
    y = peak_eq(y, 2200, 1.2, 4, loop=loop)
    y = lp(y, 5200, 4, loop=loop)
    return y


def lead_note(midi, dur, vel=1.0):
    n = int(SR * (dur + 0.05))
    t = t_axis(n)
    vib_depth = np.clip((t - 0.25) / 0.4, 0, 1) * 0.012 * (dur > 0.45)
    f = mtof(midi) * (1 + vib_depth * np.sin(2 * np.pi * 5.6 * t))
    # Leve "pick slide" para cima no ataque.
    f *= 1 - 0.03 * np.exp(-t / 0.015)
    tone = saw(f, n) + 0.15 * np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR))
    env = adsr(n, 0.006, 0.15, 0.85, 0.06)
    return tone * env * vel


def bass_note(midi, dur, drive, vel=1.0):
    n = int(SR * dur)
    f = mtof(midi)
    t = t_axis(n)
    body = 0.55 * np.sin(2 * np.pi * f * t) + 0.6 * saw(f, n, rng.random())
    body = np.tanh(body * drive) / np.tanh(drive)
    env = adsr(n, 0.004, 0.08, 0.7, min(0.04, dur * 0.3))
    return body * env * vel


def choir_voice(midi, dur, vel=1.0):
    n = int(SR * dur)
    t = t_axis(n)
    out = np.zeros(n)
    for d in (-0.006, -0.002, 0.003, 0.007):
        vib = 1 + 0.004 * np.sin(2 * np.pi * (5.0 + d * 100) * t + rng.random() * 6)
        out += saw(mtof(midi) * (1 + d) * vib, n, rng.random())
    env = adsr(n, min(0.35, dur * 0.3), 0.2, 0.9, min(0.5, dur * 0.3))
    return out * env * vel


def formant_aah(x):
    """Filtra o barramento do coro como a vogal "á"."""
    y = (bp(x, 600, 850, loop=True) * 1.0 + bp(x, 1050, 1350, loop=True) * 0.6
         + bp(x, 2400, 2800, loop=True) * 0.25)
    return y


def brass_stab(midis, dur, vel=1.0):
    n = int(SR * dur)
    t = t_axis(n)
    out = np.zeros(n)
    for m in midis:
        for d in (-0.004, 0.004):
            out += saw(mtof(m) * (1 + d), n, rng.random())
    cutoff = 600 + 3400 * np.exp(-t / 0.18)
    # Filtro varrendo: aproxima com blocos.
    y = np.zeros(n)
    blk = 512
    zi = None
    for i in range(0, n, blk):
        s = sos("low", float(cutoff[i]))
        if zi is None:
            zi = signal.sosfilt_zi(s) * 0
        y[i:i + blk], zi = signal.sosfilt(s, out[i:i + blk], zi=zi)
    return np.tanh(y * 1.5) * adsr(n, 0.01, 0.15, 0.6, 0.15) * vel


def timpani(midi, vel=1.0, dur=1.6):
    n = int(SR * dur)
    t = t_axis(n)
    f = mtof(midi)
    out = (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 1.5 * t)
           * decay(n, 0.3) + 0.3 * np.sin(2 * np.pi * f * 1.98 * t) * decay(n, 0.2))
    hit = lp(noise(n), 900) * decay(n, 0.02) * 0.6
    return (out * decay(n, 0.55) + hit) * vel


# --- bateria -----------------------------------------------------------------


def kick(vel=1.0, punch=1.0):
    n = int(SR * 0.4)
    t = t_axis(n)
    f = 48 + 130 * np.exp(-t / 0.025)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * decay(n, 0.11)
    click = hp(noise(n), 2500) * decay(n, 0.004) * 0.6 * punch
    return np.tanh((body + click) * 1.6) * vel


def snare(vel=1.0):
    n = int(SR * 0.45)
    t = t_axis(n)
    tone = (np.sin(2 * np.pi * 185 * t) + 0.5 * np.sin(2 * np.pi * 330 * t)) * decay(n, 0.06)
    wires = bp(noise(n), 1200, 9000) * decay(n, 0.14)
    crack = hp(noise(n), 3000) * decay(n, 0.01)
    return np.tanh((tone * 0.7 + wires * 1.3 + crack * 0.6) * 1.4) * vel


def metallic(n):
    t = t_axis(n)
    out = np.zeros(n)
    for f in (205.3, 304.4, 369.6, 522.7, 540.0, 800.0):
        out += np.sign(np.sin(2 * np.pi * f * t + rng.random() * 6))
    return out


def hat(open_=False, vel=1.0):
    n = int(SR * (0.35 if open_ else 0.07))
    x = hp(metallic(n) * 0.5 + noise(n), 7500, 2)
    return x * decay(n, 0.12 if open_ else 0.018) * vel * 0.5


def cymbal(kind="crash", vel=1.0):
    dur = {"crash": 2.8, "china": 1.6, "ride": 1.2}[kind]
    n = int(SR * dur)
    x = metallic(n) * 0.6 + noise(n)
    if kind == "ride":
        x = hp(x, 4500) * decay(n, 0.5) * 0.4 + hp(metallic(n), 2500) * decay(n, 0.08) * 0.25
    elif kind == "china":
        x = bp(x, 2500, 9000) * decay(n, 0.35) * 1.2
        x = np.tanh(x * 2)
    else:
        x = hp(x, 4000) * decay(n, 0.9) * adsr(n, 0.002, 0.02, 1, 0.3)
    return x * vel * 0.45


def tom(midi_f, vel=1.0):
    n = int(SR * 0.5)
    t = t_axis(n)
    f = midi_f * (1 + 0.5 * np.exp(-t / 0.05))
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * decay(n, 0.2)
    return np.tanh((body + lp(noise(n), 3000) * decay(n, 0.01) * 0.4) * 1.3) * vel


def riser(dur):
    n = int(SR * dur)
    base = noise(n)
    out = np.zeros(n)
    steps = 24
    seg = n // steps
    for k in range(steps):
        f = 400 * (14 ** (k / (steps - 1)))
        part = bp(base, f * 0.7, f * 1.4)
        out[k * seg:(k + 1) * seg] = part[k * seg:(k + 1) * seg]
    return out * np.linspace(0, 1, n) ** 2


# ---------------------------------------------------------------------------
# Material de cada fase
# ---------------------------------------------------------------------------
# Graus em semitons a partir da tônica. Acorde = (grau, "m"|"M").
# Riff: 16 colcheias (2 compassos) sobre a tônica: "m" = chug abafado na
# tônica, "G" = galope (duas semicolcheias abafadas), número = power chord
# aberto naquele grau, "-" = segura o anterior, "." = pausa.

PHASES = {
    "logica": {
        "root": 38,  # Ré
        "bpm": 112,
        "files": ["act1_condicao", "act2_repeticao", "act3_laco"],
        "lufs": -17.6,
        "riff": ["m", "m", 0, "m", "m", 3, "m", "m", "m", "m", 0, "m", -2, "-", -4, "-"],
        "prog_a": [(0, "m"), (8, "M"), (3, "M"), (10, "M")],
        "prog_b": [(8, "M"), (10, "M"), (0, "m"), (0, "m"),
                   (8, "M"), (10, "M"), (7, "M"), (7, "M")],
        "theme_a": [(7, 1), (12, 1), (14, 1), (15, 1), (14, 3), (12, 1),
                    (15, 1.5), (14, .5), (15, 1), (17, 1), (20, 3), (19, 1),
                    (19, 1), (17, 1), (15, 1), (12, 1), (15, 2), (19, 2),
                    (22, 2), (19, 1), (17, 1), (14, 3), (None, 1)],
        "theme_b": [(20, 3), (19, 1), (17, 2), (19, 1), (22, 1), (24, 3), (22, 1),
                    (19, 4), (20, 2), (22, 1), (20, 1), (19, 2), (22, 2),
                    (23, 3), (19, 1), (19, 4)],
    },
    "linked_list": {
        "root": 40,  # Mi
        "bpm": 120,
        "files": ["phase1_caldeira", "phase2_pressao", "phase3_descarrilho"],
        "lufs": -14.8,
        "riff": ["m", "G", "m", "G", 0, "-", "m", "G", "m", "G", 3, "-", 5, "-", -2, "-"],
        "prog_a": [(0, "m"), (8, "M"), (10, "M"), (7, "m")],
        "prog_b": [(0, "m"), (5, "m"), (8, "M"), (7, "M"),
                   (0, "m"), (5, "m"), (10, "M"), (7, "M")],
        "theme_a": [(12, .5), (12, .5), (15, 1), (19, 1), (17, .5), (15, .5), (19, 3), (None, 1),
                    (20, .5), (20, .5), (19, 1), (15, 1), (12, 1), (15, 3), (None, 1),
                    (17, .5), (17, .5), (19, 1), (22, 1), (19, .5), (17, .5), (14, 3), (None, 1),
                    (19, 1), (22, 1), (24, 1), (22, 1), (19, 4)],
        "theme_b": [(24, 2), (22, 1), (19, 1), (20, 2), (17, 1), (20, 1),
                    (19, 1.5), (20, .5), (19, 1), (15, 1), (19, 2), (23, 2),
                    (24, 3), (22, 1), (20, 2), (24, 2), (22, 2), (17, 2), (23, 3), (None, 1)],
    },
    "binary_tree": {
        "root": 36,  # Dó
        "bpm": 124,
        "files": ["act1_despertar", "act2_furia", "act3_colapso"],
        "lufs": -14.0,
        "riff": ["m", "m", 0, "-", "m", 1, "-", "m", "m", "m", 0, "-", -4, "-", -5, "-"],
        "prog_a": [(0, "m"), (8, "M"), (5, "m"), (7, "M")],
        "prog_b": [(8, "M"), (10, "M"), (3, "M"), (7, "M"),
                   (8, "M"), (10, "M"), (0, "m"), (7, "M")],
        "theme_a": [(12, 1.5), (15, .5), (19, 2), (24, 1), (22, 1), (19, 2),
                    (20, 1.5), (19, .5), (20, 1), (24, 1), (15, 4),
                    (17, 1.5), (20, .5), (24, 2), (22, 1), (20, 1), (17, 2),
                    (19, 1), (23, 1), (26, 2), (23, 3), (None, 1)],
        "theme_b": [(24, 3), (22, 1), (22, 2), (17, 1), (22, 1), (19, 2), (22, 2),
                    (23, 4), (24, 2), (27, 2), (26, 3), (22, 1), (24, 4), (23, 2), (19, 2)],
    },
    "grafos": {
        "root": 45,  # Lá
        "bpm": 116,
        "files": ["act1_vertices", "act2_mao_unica", "act3_peso"],
        "lufs": -18.0,
        "riff": ["m", 0, "m", "m", 3, "m", "m", 5, "m", -2, "-", "m", -4, "-", -5, "-"],
        "prog_a": [(0, "m"), (10, "M"), (8, "M"), (7, "M")],
        "prog_b": [(5, "m"), (10, "M"), (3, "M"), (8, "M"),
                   (5, "m"), (7, "M"), (0, "m"), (0, "m")],
        "theme_a": [(12, 1), (15, 1), (19, 2), (17, 1), (15, 1), (12, 2),
                    (14, 2), (17, 1), (19, 1), (22, 3), (None, 1),
                    (20, 2), (19, 1), (17, 1), (15, 3), (12, 1),
                    (14, 1), (11, 1), (14, 1), (17, 1), (19, 4)],
        "theme_b": [(24, 3), (22, 1), (22, 2), (19, 1), (17, 1), (19, 3), (15, 1),
                    (20, 2), (24, 2), (24, 2), (27, 2), (26, 3), (23, 1),
                    (24, 4), (None, 4)],
    },
}

SCALE = [0, 2, 3, 5, 7, 8, 10]  # menor natural


def third_above(off):
    pc, octv = off % 12, off // 12
    if pc in SCALE:
        i = SCALE.index(pc) + 2
        return SCALE[i % 7] + 12 * (octv + i // 7)
    return off + 3


def chord_tones(deg, q):
    return [deg, deg + (3 if q == "m" else 4), deg + 7]


def lead_base(root):
    b = root
    while b < 56:
        b += 12
    return b


# ---------------------------------------------------------------------------
# Arranjo
# ---------------------------------------------------------------------------

INTRO, VERSE, CHORUS = 0, 8, 16
BARS = 24


def render_act(ph, level, seed):
    global rng
    rng = np.random.default_rng(seed)
    bpm = ph["bpm"] + (0, 14, 30)[level]
    beat = 60 / bpm
    bar = 4 * beat
    n = int(SR * BARS * bar)
    root = ph["root"]
    lb = lead_base(root)

    gtr_l, gtr_r = np.zeros(n), np.zeros(n)
    mute_l, mute_r = np.zeros(n), np.zeros(n)
    bass = np.zeros(n)
    lead, lead_h = np.zeros(n), np.zeros(n)
    choir = np.zeros(n)
    orch = np.zeros(n)
    kick_b, snare_b, hats, cym, toms = (np.zeros(n) for _ in range(5))

    def chord_at(b):
        """(grau, qualidade) que soa no compasso [b]."""
        if b < VERSE:
            return (0, "m")
        if b < CHORUS:
            return ph["prog_a"][((b - VERSE) // 2) % 4]
        return ph["prog_b"][(b - CHORUS) % 8]

    def gtr(deg, at, dur, muted=False, vel=1.0):
        # Dobra L/R: duas "tomadas" com afinação e tempo levemente diferentes.
        m = root + deg
        while m > root + 7:
            m -= 12
        while m < root - 5:
            m += 12
        for buf_o, buf_m, det, dt in ((gtr_l, mute_l, 0.0018, 0.0),
                                      (gtr_r, mute_r, -0.0022, 0.009)):
            x = power_chord(m, dur, muted, vel * (0.97 + 0.06 * rng.random()), det)
            place(buf_m if muted else buf_o, x, at + dt + rng.random() * 0.003)
        return m

    def bass_hit(deg, at, dur, vel=1.0):
        m = root + deg - 12
        while m > root - 5:
            m -= 12
        while m < 28:
            m += 12
        place(bass, bass_note(m, dur, 1.6 + 0.6 * level, vel), at)

    # --- Guitarras base e baixo -------------------------------------------
    for b in range(BARS):
        s = b * bar
        deg, q = chord_at(b)
        if b < VERSE:
            # Abertura: o riff da fase. No Ato I sobe de abafado para cheio.
            riff = ph["riff"]
            step = bar / 8
            for k in range(8):
                ev = riff[(b % 2) * 8 + k]
                at = s + k * step
                if ev == "-" or ev == ".":
                    continue
                # duração até o próximo evento
                j = k + 1
                while j < 8 and riff[(b % 2) * 8 + j] == "-":
                    j += 1
                dur = (j - k) * step
                if ev == "m":
                    if level == 2:
                        gtr(0, at, step / 2 * 0.9, True)
                        gtr(0, at + step / 2, step / 2 * 0.9, True, 0.85)
                    else:
                        gtr(0, at, step * 0.9, True)
                    bass_hit(0, at, step * 0.9, 0.9)
                elif ev == "G":
                    gtr(0, at, step / 2 * 0.9, True, 0.8)
                    gtr(0, at + step / 2, step / 2 * 0.9, True, 0.9)
                    bass_hit(0, at, step * 0.9, 0.8)
                else:
                    gtr(ev, at, dur * 0.97, False, 1.0)
                    bass_hit(ev, at, dur * 0.95)
            continue

        in_chorus = b >= CHORUS
        if level == 0:
            # Acordes deixados soar; no refrão, mínimas.
            hits = [0, 2] if in_chorus else [0]
            if not in_chorus and (b - VERSE) % 2 == 1:
                hits = [0, 2.5]  # um "push" no fim do par de compassos
            for h in hits:
                d = (2 if in_chorus else {0: 4 if len(hits) == 1 else 2.5, 2.5: 1.5}[h]) * beat
                gtr(deg, s + h * beat, d * 0.98, False, 0.9)
                bass_hit(deg, s + h * beat, d * 0.95)
        elif level == 1:
            if in_chorus:
                # Acorde aberto na cabeça, colcheias abafadas no resto.
                gtr(deg, s, 2 * beat * 0.98)
                for k in range(4, 8):
                    gtr(deg, s + k * beat / 2, beat / 2 * 0.9, True, 0.85)
                for k in range(8):
                    bass_hit(deg, s + k * beat / 2, beat / 2 * 0.9, 1.0 if k % 2 == 0 else 0.8)
            else:
                pat = [1, 0, 0, 1, 0, 0, 1, 0]  # acentos 3-3-2
                for k in range(8):
                    if pat[k]:
                        gtr(deg, s + k * beat / 2, beat / 2 * 1.4, False, 0.95)
                    else:
                        gtr(deg, s + k * beat / 2, beat / 2 * 0.9, True, 0.85)
                    bass_hit(deg, s + k * beat / 2, beat / 2 * 0.9)
        else:
            if in_chorus:
                gtr(deg, s, 2 * beat * 0.98)
                gtr(deg, s + 2 * beat, 2 * beat * 0.98, False, 0.95)
                for k in range(16):
                    bass_hit(deg, s + k * beat / 4, beat / 4 * 0.9, 1.0 if k % 4 == 0 else 0.75)
            else:
                pat = [1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0]
                for k in range(16):
                    if pat[k]:
                        gtr(deg, s + k * beat / 4, beat / 4 * 2.6, False, 1.0)
                    else:
                        gtr(deg, s + k * beat / 4, beat / 4 * 0.9, True, 0.8 + 0.1 * (k % 2 == 0))
                    bass_hit(deg, s + k * beat / 4, beat / 4 * 0.9, 0.9)

    # --- Coro e orquestra ---------------------------------------------------
    for b in range(BARS):
        s = b * bar
        deg, q = chord_at(b)
        if b < VERSE and level == 0 and b < 4:
            continue
        prev = chord_at(b - 1) if b > 0 else chord_at(BARS - 1)
        if b >= VERSE and b < CHORUS and (b - VERSE) % 2 == 1:
            continue  # acorde do verso dura 2 compassos
        length = bar * (2 if VERSE <= b < CHORUS else 1)
        tones = chord_tones(deg, q)
        vel = (0.5, 0.75, 1.0)[level] * (1.25 if b >= CHORUS else 1.0)
        for tt in tones:
            m = lb - 12 + tt
            while m > lb + 4:
                m -= 12
            place(choir, choir_voice(m, length + 0.4, vel), s)
            if level == 2 and b >= CHORUS:
                place(choir, choir_voice(m + 12, length + 0.4, vel * 0.6), s)
        # Ato III: metais e tímpanos a cada troca de acorde.
        if level == 2 and b >= VERSE and ((deg, q) != prev or b == CHORUS):
            ms = [lb - 12 + t for t in tones]
            place(orch, brass_stab(ms, beat * 1.5, 1.0), s)
            place(orch, timpani(root + deg - 12 if root + deg - 12 > 36 else root + deg, 1.2), s)
        if level == 1 and b in (VERSE, CHORUS):
            place(orch, timpani(root, 1.0), s)

    # Rufo de tímpano no fim do loop (Atos II/III) para o retorno ao riff.
    if level >= 1:
        s = (BARS - 1) * bar + 2 * beat
        steps = 8 if level == 1 else 16
        for k in range(steps):
            v = 0.3 + 0.7 * k / steps
            place(orch, timpani(root, v * 0.8, 0.6), s + k * (2 * beat) / steps)

    # --- Guitarra solo (tema) ----------------------------------------------
    def play_theme(theme, at, gain, harm):
        for off, beats in theme:
            if off is not None:
                d = beats * beat * 0.97
                place(lead, lead_note(lb + off, d) * gain, at)
                if harm:
                    place(lead_h, lead_note(lb + third_above(off), d) * gain * 0.7, at)
            at += beats * beat

    if level == 0:
        play_theme(ph["theme_a"], VERSE * bar, 0.8, False)
        play_theme(ph["theme_b"], CHORUS * bar, 0.9, False)
    elif level == 1:
        play_theme(ph["theme_a"], VERSE * bar, 1.0, False)
        play_theme(ph["theme_b"], CHORUS * bar, 1.0, True)
    else:
        play_theme(ph["theme_b"], INTRO * bar, 0.85, True)  # tema já na abertura
        play_theme(ph["theme_a"], VERSE * bar, 1.0, True)
        play_theme(ph["theme_b"], CHORUS * bar, 1.05, True)

    # --- Bateria -------------------------------------------------------------
    for b in range(BARS):
        s = b * bar
        section_start = b in (INTRO, VERSE, CHORUS)
        if level == 0:
            if b < 4:
                # Abertura do Ato I: só tons em meio-tempo crescendo.
                for k in (0, 2.5):
                    place(toms, tom(90, 0.6 + 0.1 * b), s + k * beat)
                place(kick_b, kick(0.8), s)
                if b == 3:
                    for k, f in enumerate((180, 150, 120, 100, 90, 80)):
                        place(toms, tom(f, 0.8), s + 2.5 * beat + k * beat / 4)
                continue
            place(kick_b, kick(), s)
            place(kick_b, kick(0.8), s + 2.5 * beat)
            place(snare_b, snare(), s + 2 * beat)
            for k in range(8):
                place(hats, hat(False, 0.8 if k % 2 == 0 else 0.5), s + k * beat / 2)
            if b >= CHORUS:
                place(kick_b, kick(0.7), s + 1.5 * beat)
                place(cym, cymbal("ride", 0.7), s + beat)
                place(cym, cymbal("ride", 0.7), s + 3 * beat)
        elif level == 1:
            for k in (0, 1.5, 2.5):
                place(kick_b, kick(1.0 if k == 0 else 0.85), s + k * beat)
            for k in (1, 3):
                place(snare_b, snare(), s + k * beat)
            if b >= CHORUS:
                for k in range(4):
                    place(cym, cymbal("ride", 0.8), s + k * beat)
                place(kick_b, kick(0.8), s + 3.5 * beat)
            else:
                for k in range(8):
                    place(hats, hat(k % 2 == 1, 0.8), s + k * beat / 2)
            if b % 4 == 0:
                place(cym, cymbal("crash"), s)
        else:
            for k in range(16):
                place(kick_b, kick(0.85 if k % 2 else 1.0, 1.4), s + k * beat / 4)
            for k in (1, 3):
                place(snare_b, snare(1.1), s + k * beat)
            if b >= CHORUS:
                for k in range(4):
                    place(cym, cymbal("china" if k % 2 else "crash", 0.7), s + k * beat)
            else:
                for k in range(8):
                    place(hats, hat(k % 2 == 1, 0.9), s + k * beat / 2)
                if b % 2 == 0:
                    place(cym, cymbal("crash"), s)
        if section_start and not (level == 0 and b == INTRO):
            place(cym, cymbal("crash", 1.1), s)
            if level == 2:
                place(cym, cymbal("china", 0.8), s + 0.01)

        # Viradas no fim de cada seção.
        if b in (VERSE - 1, CHORUS - 1, BARS - 1) and not (level == 0 and b < 4):
            fill_start = s + (2 if level >= 1 else 3) * beat
            hits = 8 if level >= 1 else 4
            span = (2 if level >= 1 else 1) * beat
            fs = (260, 230, 200, 170, 150, 130, 110, 95)
            for k in range(hits):
                at = fill_start + k * span / hits
                if level == 2 and k % 2 == 0:
                    place(snare_b, snare(0.8 + 0.2 * k / hits), at)
                else:
                    place(toms, tom(fs[k * 8 // hits], 0.9), at)
    # Riser de ruído antes do refrão e antes do retorno ao começo.
    for b in (CHORUS - 1, BARS - 1):
        if level >= 1:
            place(cym, riser(bar) * (0.15 if level == 1 else 0.22), b * bar)

    # --- Mixagem -------------------------------------------------------------
    gain = (9, 13, 16)[level]
    mute_l = lp(mute_l, 800, loop=True)
    mute_r = lp(mute_r, 800, loop=True)
    gl = distort(gtr_l + mute_l * 1.6, gain)
    gr = distort(gtr_r + mute_r * 1.6, gain)

    bass_m = lp(bass, 1800, loop=True) + 0.25 * hp(np.tanh(bass * 3), 700, loop=True)

    ld = distort(lead * 0.9, 7)
    ld = lp(ld, 3000, 4, loop=True)
    ldh = lp(distort(lead_h * 0.9, 7), 3000, 4, loop=True) if level >= 1 else np.zeros(n)
    ld = delay(ld, beat * 0.75, 0.35, 0.28)
    ldh = delay(ldh, beat * 0.75, 0.35, 0.28)

    ch = formant_aah(choir)
    ch = lp(ch, 4500, loop=True)

    def norm(x):
        return x / (np.max(np.abs(x)) + 1e-9)

    gl, gr = norm(gl), norm(gr)
    bass_m = norm(bass_m)
    ld, ldh = norm(ld), norm(ldh) if level >= 1 else ldh
    ch = norm(ch) if np.any(ch) else ch
    orch_n = norm(orch) if np.any(orch) else orch

    drums_c = kick_b * 1.0 + snare_b * 0.9
    drums_c = norm(drums_c)
    hats_n, cym_n, toms_n = (norm(x) if np.any(x) else x for x in (hats, cym, toms))

    gtr_lvl = (0.5, 0.58, 0.6)[level]
    lead_lvl = (0.22, 0.24, 0.24)[level]
    choir_lvl = (0.16, 0.2, 0.26)[level]

    left = (gl * gtr_lvl + gr * gtr_lvl * 0.25 + bass_m * 0.3 + ld * lead_lvl
            + ldh * lead_lvl * 0.55 + ch * choir_lvl + orch_n * 0.22
            + drums_c * 0.55 + hats_n * 0.12 + cym_n * 0.18 + toms_n * 0.32)
    right = (gr * gtr_lvl + gl * gtr_lvl * 0.25 + bass_m * 0.3 + ld * lead_lvl
             + ldh * lead_lvl * 0.75 + ch * choir_lvl + orch_n * 0.22
             + drums_c * 0.55 + hats_n * 0.18 + cym_n * 0.22 + toms_n * 0.28)

    # Reverb de sala (circular, estéreo descorrelacionado).
    left = reverb(left, 1.8, 0.10, seed + 1)
    right = reverb(right, 1.8, 0.10, seed + 2)
    left, right = hp(left, 35, 2, loop=True), hp(right, 35, 2, loop=True)
    # Leve "cola" de barramento.
    st = np.stack([left, right], axis=1)
    st /= np.max(np.abs(st)) + 1e-9
    st = np.tanh(st * 1.8) / np.tanh(1.8)
    return st


# ---------------------------------------------------------------------------
# Saída
# ---------------------------------------------------------------------------


def write_wav_stereo(path, st):
    pcm = np.clip(st * 32767, -32768, 32767).astype(np.int16)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def measure_lufs(path):
    r = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128",
         "-f", "null", "-"],
        capture_output=True, text=True,
    )
    lines = [ln for ln in r.stderr.splitlines() if ln.strip().startswith("I:")]
    return float(lines[-1].split()[1])


def write_mp3(path, st, target_lufs):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = Path(tmp) / "tmp.wav"
        write_wav_stereo(wav_path, st * 0.9)
        cur = measure_lufs(wav_path)
        g = 10 ** ((target_lufs - cur) / 20) * 0.9
        y = st * g
        # Limitador suave a -1 dBFS.
        ceil = 10 ** (-1 / 20)
        y = np.where(np.abs(y) > ceil * 0.8,
                     np.sign(y) * (ceil * 0.8 + ceil * 0.2 * np.tanh((np.abs(y) - ceil * 0.8) / (ceil * 0.2))),
                     y)
        write_wav_stereo(wav_path, y)
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path),
             "-codec:a", "libmp3lame", "-b:a", "160k", str(path)],
            check=True,
        )
        return measure_lufs(path)


def main():
    only = sys.argv[1:] or list(PHASES)
    unknown = [p for p in only if p not in PHASES]
    if unknown:
        raise SystemExit(f"fases desconhecidas: {unknown} (use {list(PHASES)})")
    for pi, name in enumerate(PHASES):
        if name not in only:
            continue
        ph = PHASES[name]
        for level, fname in enumerate(ph["files"]):
            st = render_act(ph, level, seed=1000 * (pi + 1) + level)
            target = ph["lufs"] + (-0.8, 0.0, 0.8)[level]
            out = PHASES_ROOT / name / "audio" / "music" / f"{fname}.mp3"
            got = write_mp3(out, st, target)
            print(f"{name}: {fname}.mp3  {len(st) / SR:.1f}s  {got:.1f} LUFS")


if __name__ == "__main__":
    main()
