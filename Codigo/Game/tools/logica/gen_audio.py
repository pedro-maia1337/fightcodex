"""Sintetiza o áudio da fase de Lógica (a Sentinela do Fluxo).

Uso (a partir de Codigo/Game):
    python -I tools/logica/gen_audio.py

Precisa do ``ffmpeg`` no PATH (a trilha sai em MP3, como a das outras
fases). Determinístico (seed fixa). Usa o motor de síntese dos Grafos
(``tools/grafos/gen_audio.py``: os instrumentos, a reverb e o arranjo por
ato) com a harmonia, os temas e os efeitos desta fase. Gera em
``assets/phases/logica/audio/``:

* ``sfx/*.wav`` — efeitos, WAV mono 16-bit 32 kHz;
* ``sfx/temple_ambience.wav`` — o templo de fundo, em loop;
* ``music/act{1,2,3}_*.mp3`` — um loop por ato, em ré dórico, a 92, 110 e
  128 BPM e com mais camadas a cada ato (o crossfade entre os atos soa
  como a mesma música ficando mais tensa);
* ``music/stinger_{act,victory,defeat}.mp3``.

O ``for`` sobe uma nota por volta (``for_tick_0..4``), o bug do ``=`` é um
erro de compilação desafinado e o fim do laço estilhaça.
"""
import importlib.util
from pathlib import Path

import numpy as np

_spec = importlib.util.spec_from_file_location(
    "grafos_audio", Path(__file__).parent.parent / "grafos" / "gen_audio.py"
)
g = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(g)

ROOT = Path("assets/phases/logica/audio")
SFX = ROOT / "sfx"
MUSIC = ROOT / "music"
SR = g.SR
MSR = g.MSR
hz = g.hz


def seed(n):
    """Refaz o gerador de ruído do motor (cada efeito sai igual sozinho)."""
    g.rng = np.random.default_rng(n)


# ---------------------------------------------------------------------------
# Efeitos (32 kHz)
# ---------------------------------------------------------------------------


def silence(seconds):
    return np.zeros(int(SR * seconds))


def blip(f, dur, square=True, gain=0.4):
    n = int(SR * dur)
    t = g.t_axis(n, SR)
    wave_ = np.sign(np.sin(2 * np.pi * f * t)) if square else np.sin(2 * np.pi * f * t)
    return g.lowpass(wave_, 4000, SR) * g.env(n, SR, 0.002, 0.02, 0.6, dur * 0.4) * gain


def sfx_announce():
    out = silence(0.7)
    for k, nn in enumerate(["D5", "A5", "D6"]):
        g.place(out, g.bell(hz(nn), 0.5, tau=0.25) * 0.35, k * 0.07, SR)
    return out


def sfx_crystal():
    out = silence(1.2)
    for k, nn in enumerate(["A5", "E6", "A6", "C#7"]):
        g.place(out, g.bell(hz(nn), 1.0, tau=0.35) * 0.3, k * 0.04, SR)
    g.place(out, g.metal(2400, 0.4, tau=0.1) * 0.25, 0, SR)
    return out


def sfx_code_type():
    out = silence(0.25)
    for k, f in enumerate((1800, 2300, 2050)):
        n = int(SR * 0.02)
        click = g.bandpass(g.noise(n), f * 0.8, f * 1.2, SR) * g.decay(n, SR, 0.006)
        g.place(out, click * 0.9, k * 0.06, SR)
    return out


def sfx_side_reveal():
    n = int(SR * 0.4)
    out = g.chirp(500, 1200, 0.4, SR) * g.env(n, SR, 0.01, 0.1, 0.5, 0.2) * 0.25
    g.place(out, g.bell(hz("E6"), 0.35, tau=0.15) * 0.3, 0.05, SR)
    return out


def sfx_hammer_windup():
    n = int(SR * 1.2)
    out = g.whoosh(1.2, 150, 900) * 0.6
    rumble = g.lowpass(g.noise(n), 180, SR) * np.linspace(0.2, 1, n) * 0.6
    return out + rumble


def sfx_hammer_impact():
    out = g.thump(120, 32, 1.1, 0.35) * 1.0
    n = len(out)
    out += g.lowpass(g.noise(n), 700, SR) * g.decay(n, SR, 0.18) * 0.8
    g.place(out, g.metal(320, 0.6, tau=0.2) * 0.35, 0, SR)
    return out


def sfx_equals_bug():
    """Erro de compilação: dois bipes desafinados e um ruído digital."""
    out = silence(0.9)
    for k, (f1, f2) in enumerate(((440, 466), (330, 349))):
        n = int(SR * 0.22)
        t = g.t_axis(n, SR)
        tone = np.sign(np.sin(2 * np.pi * f1 * t)) + np.sign(np.sin(2 * np.pi * f2 * t))
        g.place(out, g.lowpass(tone, 3000, SR) * g.decay(n, SR, 0.12) * 0.25, k * 0.25, SR)
    n = int(SR * 0.3)
    crush = np.repeat(g.noise(n // 40), 40)[:n]
    g.place(out, g.bandpass(crush, 600, 5000, SR) * g.decay(n, SR, 0.1) * 0.5, 0.5, SR)
    return out


def sfx_rune_hit():
    out = g.metal(1300, 0.45, tau=0.12) * 0.6
    g.place(out, g.bell(hz("A5"), 0.4, tau=0.15) * 0.35, 0.01, SR)
    return out


def sfx_rune_solved():
    out = silence(1.1)
    for k, nn in enumerate(["D5", "F#5", "A5", "D6"]):
        g.place(out, g.bell(hz(nn), 0.8, tau=0.3) * 0.32, k * 0.08, SR)
    return out


def sfx_for_tick(i):
    nn = ["D5", "E5", "F5", "G5", "A5"][i]
    out = g.bell(hz(nn), 0.4, tau=0.12) * 0.5
    g.place(out, blip(hz(nn) * 2, 0.06, gain=0.15), 0, SR)
    return out


def sfx_orb_ignite():
    n = int(SR * 0.5)
    out = g.chirp(300, 900, 0.5, SR) * g.env(n, SR, 0.02, 0.1, 0.6, 0.3) * 0.25
    out += g.bandpass(g.noise(n), 1500, 6000, SR) * np.linspace(0.1, 0.6, n) * 0.4
    return out


def sfx_orb_explode():
    out = g.thump(160, 45, 0.9, 0.25)
    n = len(out)
    out += g.bandpass(g.noise(n), 300, 3500, SR) * g.decay(n, SR, 0.15) * 0.9
    g.place(out, g.bell(hz("D6"), 0.5, tau=0.15) * 0.2, 0.02, SR)
    return out


def sfx_while_windup():
    n = int(SR * 1.4)
    t = g.t_axis(n, SR)
    hum = np.sin(2 * np.pi * 110 * t) + 0.5 * np.sin(2 * np.pi * 165 * t)
    hum *= 0.5 + 0.5 * np.sin(2 * np.pi * (2 + 6 * t / 1.4) * t)
    out = g.lowpass(hum, 900, SR) * g.env(n, SR, 0.3, 0.2, 0.8, 0.4) * 0.3
    return out + g.whoosh(1.4, 300, 2500) * 0.3


def sfx_bolt_shot():
    n = int(SR * 0.3)
    out = g.chirp(1400, 400, 0.3, SR) * g.decay(n, SR, 0.1) * 0.35
    out += g.bandpass(g.noise(n), 1000, 5000, SR) * g.decay(n, SR, 0.06) * 0.5
    return out


def sfx_bolt_hit():
    out = g.thump(200, 70, 0.4, 0.1) * 0.8
    n = len(out)
    out += g.bandpass(g.noise(n), 800, 4000, SR) * g.decay(n, SR, 0.08) * 0.6
    return out


def sfx_shield_break():
    out = silence(1.6)
    n = int(SR * 1.2)
    glass = g.highpass(g.noise(n), 2500, SR) * g.decay(n, SR, 0.25)
    g.place(out, glass * 0.6, 0, SR)
    for k, nn in enumerate(["A6", "E6", "C#6", "A5", "E5"]):
        g.place(out, g.bell(hz(nn), 0.6, tau=0.2) * 0.25, k * 0.06, SR)
    g.place(out, g.thump(140, 50, 0.8, 0.2) * 0.6, 0, SR)
    return out


def sfx_exposed():
    out = silence(1.0)
    for k, nn in enumerate(["D5", "A5"]):
        g.place(out, g.bell(hz(nn), 0.8, tau=0.3) * 0.4, k * 0.1, SR)
    return out


def sfx_enrage():
    n = int(SR * 2.4)
    out = g.lowpass(g.noise(n), 220, SR) * g.env(n, SR, 0.4, 0.2, 0.8, 0.8) * 0.9
    out += g.whoosh(2.4, 80, 1200) * 0.4
    g.place(out, g.thump(90, 30, 1.2, 0.4), 1.0, SR)
    return out


def sfx_death_crack():
    out = g.metal(700, 0.6, tau=0.15) * 0.4
    n = len(out)
    out += g.highpass(g.noise(n), 1800, SR) * g.decay(n, SR, 0.05) * 0.6
    return out


def sfx_death_final():
    out = silence(4.8)
    g.place(out, g.thump(80, 25, 2.5, 0.8), 0, SR)
    n = int(SR * 4.0)
    g.place(out, g.lowpass(g.noise(n), 400, SR) * g.decay(n, SR, 1.0) * 0.8, 0, SR)
    for k, nn in enumerate(["D6", "A5", "F5", "D5", "A4"]):
        g.place(out, g.bell(hz(nn), 1.6, tau=0.6) * 0.2, 0.3 + k * 0.25, SR)
    return out


def temple_ambience():
    """16 s em loop: um zumbido grave do templo e ar passando nos arcos."""
    seconds = 16
    n = int(SR * seconds)
    t = g.t_axis(n, SR)
    drone = np.sin(2 * np.pi * hz("D2") * t) + 0.6 * np.sin(2 * np.pi * hz("A2") * t)
    drone *= 0.75 + 0.25 * np.sin(2 * np.pi * t / seconds)
    air = g.bandpass(g.noise(n), 250, 1400, SR)
    air *= 0.5 + 0.5 * np.sin(2 * np.pi * 2 * t / seconds + 1)
    out = g.lowpass(drone, 400, SR) * 0.25 + air * 0.35
    return g.reverb(out, SR, 2.5, 0.3, circular=True)


SFX_TABLE = {
    "jump": g.sfx_jump,
    "double_jump": g.sfx_double_jump,
    "land": g.sfx_land,
    "dash": g.sfx_dash,
    "sword_swing_1": lambda: g.sfx_swing(0.9),
    "sword_swing_2": lambda: g.sfx_swing(1.1),
    "sword_hit": g.sfx_sword_hit,
    "deflect": g.sfx_deflect,
    "player_hurt": g.sfx_player_hurt,
    "announce": sfx_announce,
    "crystal": sfx_crystal,
    "code_type": sfx_code_type,
    "side_reveal": sfx_side_reveal,
    "hammer_windup": sfx_hammer_windup,
    "hammer_impact": sfx_hammer_impact,
    "equals_bug": sfx_equals_bug,
    "rune_hit": sfx_rune_hit,
    "rune_solved": sfx_rune_solved,
    "orb_ignite": sfx_orb_ignite,
    "orb_explode": sfx_orb_explode,
    "while_windup": sfx_while_windup,
    "bolt_shot": sfx_bolt_shot,
    "bolt_hit": sfx_bolt_hit,
    "shield_break": sfx_shield_break,
    "exposed": sfx_exposed,
    "enrage": sfx_enrage,
    "death_crack": sfx_death_crack,
    "death_final": sfx_death_final,
}
for _i in range(5):
    SFX_TABLE[f"for_tick_{_i}"] = (lambda i=_i: sfx_for_tick(i))


# ---------------------------------------------------------------------------
# Trilha (44.1 kHz): o arranjo dos Grafos com a harmonia desta fase
# ---------------------------------------------------------------------------

# Ré dórico, dois compassos por acorde. Parte A: Dm G Dm C Dm G Am C.
# Parte B: F C Dm Dm G Am Am C. O loop tem 32 compassos.
CHORDS = {
    "Dm": ("D2", ["D4", "F4", "A4", "D5"]),
    "G": ("G2", ["G3", "B3", "D4", "G4"]),
    "C": ("C2", ["C4", "E4", "G4", "C5"]),
    "Am": ("A2", ["A3", "C4", "E4", "A4"]),
    "F": ("F2", ["F3", "A3", "C4", "F4"]),
}
PROGRESSION = [
    "Dm", "G", "Dm", "C", "Dm", "G", "Am", "C",
    "F", "C", "Dm", "Dm", "G", "Am", "Am", "C",
]

# O tema (nota, batidas), 8 compassos: sobe pela escala como um laço que
# testa e repete.
THEME = [
    ("A4", 1), ("D5", 1), ("E5", 1), ("F5", 1),
    ("E5", 2), ("D5", 1), ("C5", 1),
    ("D5", 1), ("F5", 1), ("A5", 1.5), ("G5", 0.5),
    ("F5", 3), (None, 1),
    ("A5", 1), ("G5", 1), ("F5", 1), ("C5", 1),
    ("F5", 2), ("E5", 1), ("C5", 1),
    ("E5", 1), ("G5", 1), ("B5", 1.5), ("A5", 0.5),
    ("A5", 3), (None, 1),
]

# Tema da parte B (16 compassos).
THEME_B = [
    ("D5", 1), ("F5", 1), ("A5", 2), ("G5", 1), ("F5", 1), ("D5", 2),
    ("E5", 1), ("G5", 1), ("C6", 2), ("B5", 1), ("G5", 1), ("E5", 2),
    ("F5", 2), ("A5", 2), ("D6", 3), (None, 1),
    ("C6", 1), ("A5", 1), ("F5", 1), ("D5", 1), ("A4", 4),
    ("B4", 1), ("D5", 1), ("G5", 2), ("F5", 1), ("D5", 1), ("B4", 2),
    ("C5", 1), ("E5", 1), ("A5", 2), ("C6", 1), ("A5", 1), ("E5", 2),
    ("F5", 2), ("E5", 2), ("D5", 2), ("E5", 2),
    ("A5", 3), (None, 1), ("E5", 1), ("G5", 1), ("C6", 2),
]


def render_act(level, bpm):
    g.CHORDS = CHORDS
    g.PROGRESSION = PROGRESSION
    g.THEME = THEME
    g.THEME_B = THEME_B
    return g.render_act(level, bpm)


def stinger(kind):
    """Vinhetas de 6–9 s: o acorde de ré, a cabeça do tema e uma cauda."""
    seconds = {"act": 6.0, "victory": 9.0, "defeat": 6.5}[kind]
    out = np.zeros(int(MSR * seconds))
    if kind == "act":
        g.place(out, g.whoosh_m(1.2) * 0.4, 0, MSR)
        for k, nn in enumerate(["D4", "A4", "D5", "F5", "A5", "D6"]):
            g.place(out, g.bell(hz(nn), 1.8, sr=MSR, tau=0.5) * 0.3, k * 0.07, MSR)
        g.place(out, g.thump(90, 40, 0.8, 0.25, sr=MSR) * 0.5, 0.0, MSR)
        g.place(out, g.pad(hz("D3"), 4.6) * 4, 0.1, MSR)
        g.place(out, g.pad(hz("A3"), 4.2) * 3, 0.5, MSR)
        at = 1.1
        for nn, dur in [("A4", 0.35), ("D5", 0.35), ("E5", 0.35), ("F5", 1.6)]:
            g.place(out, g.flute(hz(nn), dur * 0.95) * 2.0, at, MSR)
            at += dur
    elif kind == "victory":
        for k, nn in enumerate(["D4", "F#4", "A4", "D5", "F#5", "A5", "D6"]):
            g.place(out, g.bell(hz(nn), 2.2, sr=MSR, tau=0.7) * 0.28, k * 0.1, MSR)
        for nn in ["D3", "F#3", "A3"]:
            g.place(out, g.pad(hz(nn), 7.5) * 4, 0.6, MSR)
        # O tema em ré maior: o fluxo encerrado.
        at = 1.2
        for nn, dur in [
            ("A4", 0.4), ("D5", 0.4), ("E5", 0.4), ("F#5", 0.4),
            ("E5", 0.8), ("D5", 0.4), ("C#5", 0.4),
            ("D5", 0.4), ("F#5", 0.4), ("A5", 0.6), ("B5", 0.2),
            ("A5", 2.2),
        ]:
            g.place(out, g.flute(hz(nn), dur * 0.95) * 2.2, at, MSR)
            at += dur
        for k, nn in enumerate(["D5", "F#5", "A5", "D6"]):
            g.place(out, g.bell(hz(nn), 2.6, sr=MSR, tau=0.9) * 0.22, at - 2.0 + k * 0.12, MSR)
    else:
        for k, nn in enumerate(["A4", "F4", "D4", "C#4", "D4", "A#3", "A3"]):
            g.place(out, g.flute(hz(nn), 0.6) * 2.2, k * 0.55, MSR)
        for nn in ["D3", "F3", "A3"]:
            g.place(out, g.pad(hz(nn), 5.5) * 3.5, 0.2, MSR)
        g.place(out, g.pad(hz("A#2"), 2.5) * 3, 2.6, MSR)
    return g.reverb(out, MSR, 2.4, 0.3)


def main():
    SFX.mkdir(parents=True, exist_ok=True)
    MUSIC.mkdir(parents=True, exist_ok=True)
    for k, (name, make) in enumerate(SFX_TABLE.items()):
        seed(4000 + k)
        g.write_wav(SFX / f"{name}.wav", make(), SR)
        print("sfx:", name)
    seed(3999)
    g.write_wav(SFX / "temple_ambience.wav", temple_ambience(), SR, peak_db=-3, loop=True)
    print("sfx: temple_ambience")

    seed(5000)
    acts = [("act1_condicao", 92), ("act2_repeticao", 110), ("act3_laco", 128)]
    for level, (name, bpm) in enumerate(acts):
        g.write_mp3(MUSIC / f"{name}.mp3", render_act(level, bpm), MSR, peak_db=-1.5, loop=True)
        print("music:", name)
    for kind in ("act", "victory", "defeat"):
        g.write_mp3(MUSIC / f"stinger_{kind}.mp3", stinger(kind), MSR, peak_db=-1.5)
        print("stinger:", kind)


if __name__ == "__main__":
    main()
