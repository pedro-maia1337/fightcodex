"""Compõe e sintetiza a trilha da fase linked_list (o Vagoneiro).

Uso (a partir de Codigo/Game):
    python -I tools/linked_list/gen_music.py

Precisa do ``ffmpeg`` no PATH (codifica em MP3, como a trilha da Árvore).
Determinístico (seed fixa). Gera três loops, um por fase do boss, em
``assets/phases/linked_list/audio/music/``:

* ``phase1_caldeira.mp3``   — 104 BPM: órgão, baixo em mínimas, o vapor da
  locomotiva espaçado; o tema do apito só aparece duas vezes.
* ``phase2_pressao.mp3``    — 120 BPM: entra a bateria, o vapor vira
  semicolcheia, um arpejo "salta de nó em nó" pelos acordes e o tema toca
  inteiro, com a variação na parte B.
* ``phase3_descarrilho.mp3``— 136 BPM: coro, baixo saturado, bumbo dobrado,
  correntes sacudindo a cada 4 compassos e o tema dobrado em oitava.

As três usam a mesma harmonia (ré menor, 32 compassos) e o mesmo tema, para
o crossfade entre fases soar como a mesma música acelerando, não como uma
troca de faixa.

Loop sem emenda: tudo o que passa do fim (caudas de notas e o reverb, que é
uma convolução circular) volta para o começo do arquivo.
"""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy import signal

SR = 44100
OUT = Path("assets/phases/linked_list/audio/music")
rng = np.random.default_rng(2026)

# ---------------------------------------------------------------------------
# Notas
# ---------------------------------------------------------------------------

_NAMES = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5,
          "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10,
          "Bb": 10, "B": 11}


def hz(name):
    """'D4' -> frequência (A4 = 440)."""
    pitch, octave = name[:-1], int(name[-1])
    midi = 12 * (octave + 1) + _NAMES[pitch]
    return 440.0 * 2 ** ((midi - 69) / 12)


# Acordes (fundamental do baixo, notas do órgão), dois compassos cada.
CHORDS = {
    "Dm": ("D2", ["D3", "F3", "A3", "D4"]),
    "Bb": ("Bb1", ["Bb2", "D3", "F3", "Bb3"]),
    "Gm": ("G1", ["G2", "Bb2", "D3", "G3"]),
    "A": ("A1", ["A2", "C#3", "E3", "A3"]),
    "C": ("C2", ["C3", "E3", "G3", "C4"]),
    "Eb": ("Eb2", ["Eb3", "G3", "Bb3", "Eb4"]),
}

# 16 acordes x 2 compassos = 32 compassos. A (1-16) e B (17-32).
PROGRESSION = [
    "Dm", "Bb", "Gm", "A", "Dm", "Bb", "C", "A",
    "Bb", "C", "Dm", "Dm", "Gm", "Eb", "A", "A",
]
BARS = 32

# O tema do apito: (nota, batidas); None = pausa. 8 compassos.
THEME = [
    ("D5", 1), ("F5", .5), ("E5", .5), ("D5", 1), ("A4", 1),
    ("Bb4", 1.5), ("A4", .5), ("G4", 1), ("A4", 1),
    ("F5", 1), ("G5", .5), ("F5", .5), ("E5", 1), ("D5", 1),
    ("F5", 2), (None, 2),
    ("G5", 1), ("Bb5", .5), ("A5", .5), ("G5", 1), ("F5", 1),
    ("E5", 1.5), ("D5", .5), ("E5", 1), ("C#5", 1),
    ("E5", 2), ("C#5", 1), ("A4", 1),
    (None, 4),
]

# Variação da parte B (sobre Bb C Dm Dm Gm Eb A A): sobe e quebra.
THEME_B = [
    ("F5", 1), ("D5", .5), ("F5", .5), ("Bb5", 1.5), ("A5", .5),
    ("G5", 1), ("E5", 1), ("C5", 1), ("E5", 1),
    ("D5", .5), ("E5", .5), ("F5", .5), ("A5", .5), ("D6", 2),
    ("C6", 1), ("A5", 1), ("F5", 1), ("D5", 1),
    ("G5", 1), ("D5", .5), ("G5", .5), ("Bb5", 2),
    ("Bb5", 1), ("G5", 1), ("Eb5", 1), ("G5", 1),
    ("E5", 1.5), ("F5", .5), ("E5", 1), ("C#5", 1),
    ("A4", 3), (None, 1),
]


# ---------------------------------------------------------------------------
# Utilidades de síntese
# ---------------------------------------------------------------------------

def sos(kind, f, order=2):
    return signal.butter(order, f, btype=kind, fs=SR, output="sos")


def lowpass(x, f, order=2):
    return signal.sosfilt(sos("low", f, order), x)


def highpass(x, f, order=2):
    return signal.sosfilt(sos("high", f, order), x)


def bandpass(x, lo, hi, order=2):
    return signal.sosfilt(sos("band", [lo, hi], order), x)


def t_axis(n):
    return np.arange(n) / SR


def adsr(n, a, d, s, r):
    """Envelope com sustain até ``n - r``; ``r`` cai depois disso."""
    tt = t_axis(n)
    total = n / SR
    hold_end = max(a + d, total - r)
    return np.interp(tt, [0, a, a + d, hold_end, total], [0, 1, s, s, 0])


def decay(n, tau):
    return np.exp(-t_axis(n) / tau)


def additive(f, n, partials, phase_jitter=True):
    tt = t_axis(n)
    out = np.zeros(n)
    for k, amp in partials:
        fk = f * k
        if fk >= SR / 2 - 200:
            break
        ph = rng.uniform(0, 2 * np.pi) if phase_jitter else 0
        out += amp * np.sin(2 * np.pi * fk * tt + ph)
    return out


def saw(f, n, top=6000):
    count = int(min(top, SR / 2 - 200) // f)
    return additive(f, n, [(k, 1 / k) for k in range(1, count + 1)], False)


def pulse(f, n, top=5000):
    count = int(min(top, SR / 2 - 200) // f)
    return additive(f, n, [(k, 1 / k) for k in range(1, count + 1, 2)], False)


def noise(n):
    return rng.uniform(-1, 1, n)


# ---------------------------------------------------------------------------
# Instrumentos (mono; o mixer posiciona no estéreo)
# ---------------------------------------------------------------------------

def organ(f, dur):
    """Órgão de tubos: registros 8', 4', 2 2/3', 2', com coro leve."""
    n = int(dur * SR)
    stops = [(1, 1.0), (2, 0.55), (3, 0.3), (4, 0.28), (6, 0.12), (8, 0.08)]
    out = additive(f, n, stops) + 0.6 * additive(f * 1.003, n, stops)
    out = lowpass(out, 2600)
    return out * adsr(n, 0.35, 0.3, 0.85, 0.9) * 0.16


def bass(f, dur, drive=1.6):
    n = int(dur * SR)
    tt = t_axis(n)
    body = saw(f, n, 2400) * 0.7 + np.sin(2 * np.pi * f * tt) * 0.9
    body = lowpass(body, 700 + 500 * (drive - 1))
    body = np.tanh(body * drive) / np.tanh(drive)
    return body * adsr(n, 0.005, 0.12, 0.55, 0.06) * 0.42


def whistle(f, dur, vib=5.5):
    """Apito de vapor: senoide com vibrato e sopro na mesma altura."""
    n = int(dur * SR)
    tt = t_axis(n)
    depth = np.clip(tt / 0.25, 0, 1) * 0.006
    phase = 2 * np.pi * np.cumsum(f * (1 + depth * np.sin(2 * np.pi * vib * tt))) / SR
    tone = np.sin(phase) + 0.18 * np.sin(2 * phase) + 0.06 * np.sin(3 * phase)
    breath = bandpass(noise(n), f * 0.85, min(f * 1.25, SR / 2 - 500)) * 0.35
    return (tone + breath) * adsr(n, 0.04, 0.1, 0.8, 0.09) * 0.2


def bell(f, dur=4.0):
    """Sino de igreja: parciais inarmônicos com decaimento longo."""
    n = int(dur * SR)
    tt = t_axis(n)
    out = np.zeros(n)
    for ratio, amp, tau in [(0.5, 0.6, 2.8), (1, 1, 2.2), (1.19, 0.5, 1.6),
                            (1.56, 0.45, 1.2), (2.0, 0.35, 0.9),
                            (2.51, 0.25, 0.7), (3.01, 0.15, 0.5)]:
        out += amp * np.sin(2 * np.pi * f * ratio * tt) * decay(n, tau)
    return out * 0.16


def arp_note(f, dur):
    """O arpejo dos "nós": um pulso curto e brilhante."""
    n = int(dur * SR)
    out = lowpass(pulse(f, n, 4000), 3200)
    return out * adsr(n, 0.002, 0.08, 0.25, 0.04) * 0.09


def choir(f, dur):
    """Coro em "ah": dente de serra por três formantes."""
    n = int(dur * SR)
    src = saw(f, n, 5000) + saw(f * 1.004, n, 5000) + saw(f * 0.996, n, 5000)
    out = (bandpass(src, 600, 820) * 1.0 + bandpass(src, 1100, 1350) * 0.5
           + bandpass(src, 2400, 2800) * 0.25)
    return out * adsr(n, 0.5, 0.3, 0.9, 1.0) * 0.12


def chuff(accent=1.0):
    """Um "tchu" da locomotiva: vapor saindo pela chaminé."""
    n = int(0.18 * SR)
    body = bandpass(noise(n), 350, 2600) * decay(n, 0.05)
    hiss = highpass(noise(n), 3500) * decay(n, 0.025) * 0.4
    return (body + hiss) * 0.22 * accent


def kick():
    n = int(0.35 * SR)
    tt = t_axis(n)
    f = 45 + 85 * np.exp(-tt / 0.04)
    phase = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(phase) * decay(n, 0.12) * 0.7


def steam_snare():
    """Caixa de vapor: estalo + chiado curto."""
    n = int(0.25 * SR)
    tt = t_axis(n)
    tone = np.sin(2 * np.pi * 190 * tt) * decay(n, 0.04) * 0.4
    hiss = bandpass(noise(n), 1500, 9000) * decay(n, 0.09) * 0.55
    return (tone + hiss) * 0.5


def clank(base=310.0):
    """Martelo na bigorna / engate de vagão."""
    n = int(0.6 * SR)
    tt = t_axis(n)
    out = np.zeros(n)
    for k, p in enumerate((1.0, 2.76, 5.40, 8.93)):
        out += (0.7 ** k) * np.sin(2 * np.pi * base * p * tt) * decay(n, 0.22 / (1 + 0.6 * k))
    out += highpass(noise(n), 3000) * decay(n, 0.004) * 0.6
    return out * 0.13


def chain_rattle(dur=0.9):
    """Corrente sacudindo: vários elos batendo em sequência."""
    n = int(dur * SR)
    out = np.zeros(n)
    t = 0.0
    while t < dur - 0.05:
        hit = clank(rng.uniform(900, 1700)) * rng.uniform(0.25, 0.6)
        i = int(t * SR)
        j = min(n, i + len(hit))
        out[i:j] += hit[: j - i]
        t += rng.uniform(0.025, 0.07)
    return out * np.linspace(1, 0.3, n)


def steam_swell(dur):
    """Pressão subindo: chiado filtrado que abre."""
    n = int(dur * SR)
    x = noise(n)
    out = np.zeros(n)
    steps = 16
    for s in range(steps):
        a, b = s * n // steps, (s + 1) * n // steps
        lo = 400 + 3000 * s / steps
        out[a:b] = bandpass(x[a:b], lo, min(lo * 2.5, 15000))
    return out * np.linspace(0, 1, n) ** 2 * 0.12


# ---------------------------------------------------------------------------
# Mixer
# ---------------------------------------------------------------------------

class Track:
    def __init__(self, bpm):
        self.bpm = bpm
        self.beat = 60.0 / bpm
        self.bar = self.beat * 4
        self.length = int(round(BARS * self.bar * SR))
        tail = int(6 * SR)
        self.dry = np.zeros((2, self.length + tail))
        self.send = np.zeros((2, self.length + tail))

    def place(self, sound, beat, pan=0.0, gain=1.0, reverb=0.25):
        """Toca ``sound`` na batida ``beat`` (contada do início)."""
        i = int(round(beat * self.beat * SR))
        if i >= self.length:
            return
        j = min(self.dry.shape[1], i + len(sound))
        left = np.cos((pan + 1) * np.pi / 4)
        right = np.sin((pan + 1) * np.pi / 4)
        chunk = sound[: j - i] * gain
        for ch, g in ((0, left), (1, right)):
            self.dry[ch, i:j] += chunk * g
            self.send[ch, i:j] += chunk * g * reverb

    def render(self, wet=0.9):
        n = self.length
        # Caudas que passam do fim voltam para o começo: loop sem emenda.
        dry = self.dry[:, :n].copy()
        send = self.send[:, :n].copy()
        rest = self.dry.shape[1] - n
        dry[:, :rest] += self.dry[:, n:]
        send[:, :rest] += self.send[:, n:]

        # Reverb de catedral: convolução **circular** (o eco do fim cai no
        # começo do loop), resposta de ruído decaindo ~2.4s, escura.
        ir_len = int(2.6 * SR)
        out = dry.copy()
        for ch in range(2):
            ir = noise(ir_len) * decay(ir_len, 0.55)
            ir = lowpass(ir, 3800)
            ir[: int(0.02 * SR)] = 0  # pré-atraso
            ir /= np.sqrt(np.sum(ir ** 2))
            spec = np.fft.rfft(send[ch]) * np.fft.rfft(ir, n)
            out[ch] += np.fft.irfft(spec, n) * wet
        return highpass(out, 28)


def chord_at(bar):
    return CHORDS[PROGRESSION[(bar // 2) % len(PROGRESSION)]]


def play_melody(track, notes, start_bar, instrument, pan=0.0, gain=1.0,
                octave_up=False, reverb=0.35):
    beat = start_bar * 4
    for name, length in notes:
        if name is not None:
            dur = length * track.beat * 0.95
            f = hz(name)
            track.place(instrument(f, dur), beat, pan, gain, reverb)
            if octave_up:
                track.place(instrument(f * 2, dur), beat, -pan, gain * 0.45, reverb)
        beat += length


def organ_pad(track, gain=1.0):
    for bar in range(0, BARS, 2):
        _, notes = chord_at(bar)
        dur = track.bar * 2
        for k, name in enumerate(notes):
            track.place(organ(hz(name), dur + 0.4), bar * 4,
                        pan=(-0.5 + k / 3), gain=gain, reverb=0.5)


def bells(track, every=8, gain=1.0):
    for bar in range(0, BARS, every):
        root, _ = chord_at(bar)
        track.place(bell(hz(root) * 8), bar * 4, pan=0.35, gain=gain, reverb=0.6)


# ---------------------------------------------------------------------------
# As três fases
# ---------------------------------------------------------------------------

def phase1():
    tr = Track(104)
    organ_pad(tr, gain=0.9)
    bells(tr, every=8)
    for bar in range(BARS):
        root, _ = chord_at(bar)
        f = hz(root)
        for half in (0, 2):
            tr.place(bass(f, tr.beat * 1.9, drive=1.2), bar * 4 + half, gain=0.8, reverb=0.1)
        tr.place(kick(), bar * 4, gain=0.55, reverb=0.05)
        # A locomotiva parada, respirando: dois "tchus" por compasso.
        tr.place(chuff(0.9), bar * 4 + 1, pan=0.2, reverb=0.3)
        tr.place(chuff(0.6), bar * 4 + 3, pan=0.2, reverb=0.3)
        if bar % 4 == 3:
            tr.place(clank(), bar * 4 + 3.5, pan=-0.4, gain=0.8, reverb=0.5)
    play_melody(tr, THEME, 8, whistle, pan=-0.15, gain=0.9)
    play_melody(tr, THEME_B, 24, whistle, pan=-0.15, gain=0.8)
    return tr


def drums(tr, bar, double_kick=False):
    b = bar * 4
    for k in ((0, 1.5, 2, 3.5) if double_kick else (0, 2)):
        tr.place(kick(), b + k, gain=0.75, reverb=0.05)
    for s in (1, 3):
        tr.place(steam_snare(), b + s, pan=0.05, gain=0.8, reverb=0.3)
    # O trem andando: semicolcheias, acento no tempo (tchu-ca-tchu-ca).
    for i in range(16):
        accent = 1.0 if i % 4 == 0 else (0.7 if i % 2 == 0 else 0.45)
        tr.place(chuff(accent), b + i * 0.25, pan=0.25 * (1 if i % 2 else -1),
                 gain=0.85, reverb=0.15)


def arpeggio(tr, bar, gain=1.0, octave=2):
    """Salta de nó em nó: os quatro sons do acorde, subindo e descendo."""
    _, notes = chord_at(bar)
    order = [0, 1, 2, 3, 2, 1, 2, 3] * 2
    for i, k in enumerate(order):
        f = hz(notes[k]) * octave
        tr.place(arp_note(f, tr.beat * 0.24), bar * 4 + i * 0.25,
                 pan=0.5 * np.sin(i * 0.8), gain=gain, reverb=0.3)


def phase2():
    tr = Track(120)
    organ_pad(tr, gain=0.75)
    bells(tr, every=8, gain=0.8)
    for bar in range(BARS):
        root, _ = chord_at(bar)
        f = hz(root)
        for e in range(8):
            octave = 2 if e in (3, 7) else 1
            tr.place(bass(f * octave, tr.beat * 0.45, drive=1.6), bar * 4 + e * 0.5,
                     gain=0.8, reverb=0.08)
        drums(tr, bar)
        arpeggio(tr, bar, gain=0.9)
        if bar % 2 == 1:
            tr.place(clank(), bar * 4 + 3.75, pan=-0.45, gain=0.9, reverb=0.45)
    play_melody(tr, THEME, 0, whistle, pan=-0.1)
    play_melody(tr, THEME, 8, whistle, pan=-0.1, gain=0.85)
    play_melody(tr, THEME_B, 16, whistle, pan=-0.1)
    play_melody(tr, THEME_B, 24, whistle, pan=-0.1, octave_up=True, gain=0.85)
    # Pressão subindo para a volta do loop.
    tr.place(steam_swell(tr.bar * 2), (BARS - 2) * 4, gain=0.9, reverb=0.2)
    return tr


def phase3():
    tr = Track(136)
    organ_pad(tr, gain=0.6)
    bells(tr, every=4, gain=0.9)
    for bar in range(0, BARS, 2):
        _, notes = chord_at(bar)
        for k, name in enumerate(notes[1:]):
            tr.place(choir(hz(name) * 2, tr.bar * 2 + 0.3), bar * 4,
                     pan=(-0.6 + 0.6 * k), gain=0.9, reverb=0.6)
    for bar in range(BARS):
        root, _ = chord_at(bar)
        f = hz(root)
        for e in range(8):
            octave = 2 if e % 2 else 1
            tr.place(bass(f * octave, tr.beat * 0.45, drive=2.6), bar * 4 + e * 0.5,
                     gain=0.85, reverb=0.06)
        drums(tr, bar, double_kick=True)
        arpeggio(tr, bar, gain=1.0, octave=4 if bar % 4 >= 2 else 2)
        for c in (1.75, 3.75):
            tr.place(clank(260 if c < 2 else 330), bar * 4 + c, pan=-0.5, gain=0.9, reverb=0.4)
        if bar % 4 == 3:
            tr.place(chain_rattle(tr.beat * 2), bar * 4 + 2, pan=0.55, gain=0.9, reverb=0.35)
    play_melody(tr, THEME, 0, whistle, pan=-0.1, octave_up=True)
    play_melody(tr, THEME, 8, whistle, pan=-0.1, octave_up=True)
    play_melody(tr, THEME_B, 16, whistle, pan=-0.1, octave_up=True)
    play_melody(tr, THEME_B, 24, whistle, pan=-0.1, octave_up=True)
    tr.place(steam_swell(tr.bar * 2), (BARS - 2) * 4, gain=1.0, reverb=0.2)
    return tr


# ---------------------------------------------------------------------------
# Saída
# ---------------------------------------------------------------------------

def _write_wav(stereo, path):
    pcm = (np.clip(stereo, -1, 1).T * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def _loudness(path):
    """Loudness integrada (LUFS, EBU R128) medida pelo ffmpeg."""
    result = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-i", str(path),
         "-af", "ebur128", "-f", "null", "-"],
        capture_output=True, text=True, check=True,
    )
    lines = [l for l in result.stderr.splitlines() if l.strip().startswith("I:")]
    return float(lines[-1].split()[1])


def _limit(x, knee=0.8, ceiling=0.89):
    """Limitador só nos picos: linear até ``knee``, curva suave até o teto."""
    a = np.abs(x)
    over = a > knee
    y = x.copy()
    room = ceiling - knee
    y[over] = np.sign(x[over]) * (knee + room * np.tanh((a[over] - knee) / room))
    return y


def master(stereo, target_lufs):
    """Leva a faixa à loudness da trilha da Árvore (-12 a -15 LUFS), sem
    esmagar a dinâmica: ganho linear medido + limitador só nos picos."""
    stereo = stereo / np.max(np.abs(stereo)) * 0.5
    with tempfile.TemporaryDirectory() as tmp:
        probe = Path(tmp) / "probe.wav"
        for _ in range(3):
            _write_wav(stereo, probe)
            gain_db = target_lufs - _loudness(probe)
            if abs(gain_db) < 0.2:
                break
            stereo = _limit(stereo * 10 ** (gain_db / 20))
    return stereo


def write_mp3(stereo, path, bitrate="128k"):
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = Path(tmp) / "track.wav"
        _write_wav(stereo, wav_path)
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path),
             "-codec:a", "libmp3lame", "-b:a", bitrate, str(path)],
            check=True,
        )
    seconds = stereo.shape[1] / SR
    print(f"{path.name}: {seconds:.1f}s, {path.stat().st_size / 1e6:.2f} MB")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    # Alvos acompanham a trilha da Árvore: ato 1 -14, ato 3 -12.4 LUFS.
    for name, build, lufs in (("phase1_caldeira", phase1, -15.0),
                              ("phase2_pressao", phase2, -14.0),
                              ("phase3_descarrilho", phase3, -12.5)):
        write_mp3(master(build().render(), lufs), OUT / f"{name}.mp3")


if __name__ == "__main__":
    main()
