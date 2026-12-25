#!/usr/bin/env python3
"""Compone y sintetiza todo el audio en assets/audio. Requiere numpy y ffmpeg.

Uso: python3 tools/generate_audio.py [nombre...]

Cada ambientación tiene tres capas sincronizadas del mismo largo: `base`
(exploración), `chase` (persecución) y `home` (regreso con el tesoro). Las notas que
pasan el final siguen en el comienzo, así el bucle no tiene corte.
"""
import subprocess
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parent.parent / "assets/audio"
SR = 44100
BARS = 16


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def lowpass(x, cutoff):
    """Filtro suave por FFT; sirve para bucles porque es circular."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) / (1 + (f / cutoff) ** 4), len(x))


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


# --- Instrumentos: (frecuencia, duración) -> onda ---

def _t(d):
    return np.arange(int(SR * d)) / SR


def _env(t, d, attack, release):
    return np.minimum(1, t / attack) * np.clip((d - t) / release, 0, 1)


def harmonics(f, t, amps, vibrato=0.0):
    phase = 2 * np.pi * f * t + vibrato * np.sin(2 * np.pi * 5.2 * t) * np.minimum(1, t * 3)
    return sum(a * np.sin(phase * (i + 1)) for i, a in enumerate(amps) if a and f * (i + 1) < 14000)


def pluck(f, d):
    d = max(d, .9)
    t = _t(d)
    return sum(np.sin(2 * np.pi * f * k * t) * np.exp(-t * (2.6 + k * 1.5)) / k ** 1.15 for k in range(1, 9) if f * k < 14000) \
        * _env(t, d, .003, .08) * .7


def marimba(f, d):
    t = _t(.7)
    return (np.sin(2 * np.pi * f * t) * np.exp(-t * 6) + .35 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t * 18)) * _env(t, .7, .002, .05)


def bell(f, d):
    t = _t(1.8)
    return (np.sin(2 * np.pi * f * t + 1.3 * np.exp(-t * 5) * np.sin(2 * np.pi * f * 3.5 * t)) * np.exp(-t * 2.6)
            + .2 * np.sin(4 * np.pi * f * t) * np.exp(-t * 4)) * _env(t, 1.8, .003, .1) * .75


def flute(f, d):
    d += .08
    t = _t(d)
    return harmonics(f, t, (1, .28, .1, .03), .16) * _env(t, d, .045, .09) * .75


def reed(f, d):
    d += .05
    t = _t(d)
    return harmonics(f, t, (.8, .3, .5, .16, .25, .08, .12), .13) * _env(t, d, .025, .07) * .5


def brass(f, d):
    d += .06
    t = _t(d)
    bright = np.minimum(1, t * 14)
    return (harmonics(f, t, (.9, .5), .07) + bright * harmonics(f, t, (0, .15, .42, .28, .18, .1), .07)) * _env(t, d, .02, .08) * .5


def synth(f, d):
    d += .04
    t = _t(d)
    return harmonics(f, t, (.8, 0, .28, 0, .14, 0, .06)) * _env(t, d, .006, .05) * (.45 + .55 * np.exp(-t * 6)) * .7


def pad(f, d):
    d += .5
    t = _t(d)
    return sum(harmonics(f * k, t, (.6, .24, .12, .06)) for k in (.9965, 1.0035)) * _env(t, d, .35, .5) * .42


def bass(f, d):
    d += .03
    t = _t(d)
    return harmonics(f, t, (1, .45, .2, .08)) * _env(t, d, .008, .05) * np.exp(-t * 1.6) * .9


NOISE = np.random.default_rng(1).uniform(-1, 1, SR * 2)


def kick(v=1):
    t = _t(.26)
    return np.sin(2 * np.pi * (46 * t + 8 * (1 - np.exp(-t * 30)))) * np.exp(-t * 14) * v


def tom(f, v=1):
    t = _t(.32)
    return (np.sin(2 * np.pi * (f * t + f * .02 * (1 - np.exp(-t * 25)))) * np.exp(-t * 13) + NOISE[:len(t)] * np.exp(-t * 90) * .25) * v


def snare(v=1):
    t = _t(.2)
    return (highpass(NOISE[:len(t)], 1800) * np.exp(-t * 24) * .7 + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 28) * .5) * v


def hat(v=1, decay=60):
    t = _t(.12)
    return highpass(NOISE[5000:5000 + len(t)], 6500) * np.exp(-t * decay) * v


class Track:
    """Pista estéreo circular medida en pulsos."""

    def __init__(self, beats, bpm, loop=True, tail=0.0):
        self.spb = 60 / bpm
        self.n = int(round((beats * self.spb + tail) * SR))
        self.loop = loop
        self.buf = np.zeros((self.n, 2))

    def add(self, beat, wave, gain=1.0, pan=0.0):
        i = int(round(beat * self.spb * SR))
        stereo = wave[:, None] * gain * np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * 1.414
        if self.loop:
            np.add.at(self.buf, (np.arange(i, i + len(wave)) % self.n), stereo)
        else:
            end = min(self.n, i + len(wave))
            self.buf[i:end] += stereo[:end - i]

    def echo(self, beats=.75, amount=.22, times=3):
        dry = self.buf.copy()
        for k in range(1, times + 1):
            shift = int(beats * k * self.spb * SR)
            wet = np.roll(dry, shift, axis=0) * amount ** k * 2 ** (k - 1)
            if not self.loop:
                wet[:shift] = 0
            self.buf += wet[:, ::-1] if k % 2 else wet
        return self


# --- Composición ---

SCALES = {
    "major": (0, 2, 4, 5, 7, 9, 11), "minor": (0, 2, 3, 5, 7, 8, 10), "dorian": (0, 2, 3, 5, 7, 9, 10),
    "hijaz": (0, 1, 4, 5, 7, 8, 10), "lydian": (0, 2, 4, 6, 7, 9, 11), "harmonic": (0, 2, 3, 5, 7, 8, 11),
}
# Cada fila: tónica, escala, tempo, grados de los 8 acordes, instrumentos y percusión.
SONGS = {
    "castle": dict(key=62, scale="dorian", bpm=112, chords=(0, 6, 3, 0, 2, 6, 4, 0), arp=pluck, lead=flute, home=brass, kit="march"),
    "egypt": dict(key=64, scale="hijaz", bpm=104, chords=(0, 0, 1, 0, 3, 1, 6, 0), arp=pluck, lead=reed, home=reed, kit="darbuka"),
    "jungle": dict(key=57, scale="minor", bpm=118, chords=(0, 5, 2, 6, 0, 3, 5, 6), arp=marimba, lead=flute, home=marimba, kit="congas"),
    "ice": dict(key=62, scale="lydian", bpm=96, chords=(0, 1, 5, 4, 0, 1, 2, 4), arp=bell, lead=flute, home=bell, kit="sleigh"),
    "pirate": dict(key=57, scale="harmonic", bpm=126, chords=(0, 0, 3, 4, 5, 3, 4, 0), arp=pluck, lead=reed, home=reed, kit="stomp"),
    "space": dict(key=60, scale="minor", bpm=122, chords=(0, 5, 2, 6, 0, 5, 3, 4), arp=synth, lead=synth, home=synth, kit="electro"),
    "menu": dict(key=60, scale="major", bpm=116, chords=(0, 4, 5, 3, 0, 4, 3, 4), arp=pluck, lead=flute, home=brass, kit="march"),
    "ceremony": dict(key=62, scale="major", bpm=120, chords=(0, 3, 4, 0, 5, 3, 4, 0), arp=pluck, lead=brass, home=brass, kit="march"),
}
RHYTHMS = [(0, 1, 1.5, 2, 3), (0, .5, 1, 2, 2.5, 3), (0, 1.5, 2, 3), (0, 1, 2, 2.5, 3, 3.5)]


class Song:
    def __init__(self, name):
        self.__dict__.update(SONGS[name])
        self.name = name
        self.rng = np.random.default_rng(zlib.crc32(name.encode()))
        self.steps = SCALES[self.scale]

    def note(self, degree, octave=0):
        return self.key + self.steps[degree % 7] + 12 * (degree // 7 + octave)

    def track(self):
        return Track(BARS * 4, self.bpm)

    def chord(self, bar):
        return self.chords[bar % 8]

    def melody(self):
        """Motivo de dos compases que se repite variado: A A' B A'."""
        def phrase(rhythms, start):
            notes, degree = [], start
            for bar, r in enumerate(rhythms):
                for k, beat in enumerate(r):
                    end = r[k + 1] if k + 1 < len(r) else 4
                    notes.append((bar, beat, end - beat, degree if beat in (0, 2) else None, int(self.rng.choice((-1, 1)))))
                    degree += int(self.rng.choice((-2, -1, 1, 2)))
            return notes
        r = self.rng.permutation(len(RHYTHMS))
        a = phrase([RHYTHMS[r[0]], RHYTHMS[r[1]]], 4)
        b = phrase([RHYTHMS[r[2]], RHYTHMS[r[1]]], 7)
        out, last = [], 4
        for block in range(BARS // 2):
            for bar, beat, length, target, step in (b if block % 4 == 2 else a):
                at = block * 2 + bar
                root = self.chord(at)
                if target is None:
                    degree = last + step
                else:  # En los tiempos fuertes, la nota del acorde más cercana.
                    options = [root + t + 7 * o for t in (0, 2, 4) for o in (-1, 0, 1)]
                    degree = min((d for d in options if 1 <= d <= 11), key=lambda d: abs(d - target) + .3 * abs(d - last))
                degree = int(np.clip(degree, 0, 12))
                if block % 4 == 3 and bar == 1 and beat >= 2:
                    if beat > 2:
                        continue
                    degree, length = min((0, 7), key=lambda d: abs(d - last)), 2
                out.append((at * 4 + beat, degree, length))
                last = degree
        return out

    def base(self):
        t = self.track()
        for bar in range(BARS):
            root = self.chord(bar)
            for k in (0, 2, 4):
                t.add(bar * 4, pad(hz(self.note(root + k, -1)), 4 * t.spb), .17, (k - 2) * .25)
            t.add(bar * 4, bass(hz(self.note(root, -2)), 1.6 * t.spb), .5)
            t.add(bar * 4 + 2, bass(hz(self.note(root + (4 if bar % 2 else 0), -2)), 1.2 * t.spb), .36)
            for i, k in enumerate((0, 2, 4, 7, 4, 2, 4, 2)):
                if i % 2 == 0 or bar % 4 != 3:
                    t.add(bar * 4 + i * .5, self.arp(hz(self.note(root + k)), .45 * t.spb), .17 if i % 4 else .24, .35 if i % 2 else -.35)
        # La melodía entra en la segunda mitad para que explorar sea tranquilo.
        for beat, degree, length in self.melody():
            if beat >= 32:
                t.add(beat, self.lead(hz(self.note(degree, 0 if self.key >= 60 else 1)), length * t.spb * .92), .2, .1)
        t.echo()
        self.percussion(t, .5, False)
        return t.buf

    def chase(self):
        t = self.track()
        for bar in range(BARS):
            root = self.chord(bar)
            for i in range(8):
                k = (0, 0, 7, 0, 0, 4, 0, 7)[i]
                t.add(bar * 4 + i * .5, bass(hz(self.note(root + k, -2)), .4 * t.spb), .5)
            for beat in (0, 1.5, 3):
                for k in (0, 2, 4):
                    t.add(bar * 4 + beat, synth(hz(self.note(root + k)), .22 * t.spb), .11, (k - 2) * .3)
        self.percussion(t, 1.0, True)
        return t.buf

    def home_layer(self):
        t = self.track()
        for beat, degree, length in self.melody():
            f = hz(self.note(degree, 0 if self.key >= 60 else 1))
            t.add(beat, self.home(f, length * t.spb * .9), .34)
            t.add(beat, pluck(f * 2, length * t.spb), .1, .4)
        for bar in range(BARS):
            for beat in (1, 3):
                for k in (0, 2, 4):
                    t.add(bar * 4 + beat, self.arp(hz(self.note(self.chord(bar) + k)), .3), .14, -.3)
        t.echo(.5, .16, 2)
        self.percussion(t, .8, False)
        return t.buf

    def percussion(self, t, v, busy):
        r = np.random.default_rng(5)
        for bar in range(BARS):
            for i in range(16 if busy else 8):
                b = bar * 4 + i * (.25 if busy else .5)
                pos = i * (1 if busy else 2)
                human = v * r.uniform(.85, 1.0)
                if self.kit == "march":
                    if pos % 8 == 0:
                        t.add(b, tom(78), .5 * human)
                    if pos in (4, 12) or (busy and pos in (10, 14, 15)):
                        t.add(b, snare(), .26 * human)
                elif self.kit == "darbuka":
                    if pos in (0, 6, 8):
                        t.add(b, tom(92), .5 * human)
                    elif pos in (2, 12, 14) or busy:
                        t.add(b, tom(330), (.26 if pos % 2 == 0 else .13) * human, .3)
                elif self.kit == "congas":
                    if pos in (0, 6, 10) or (busy and pos % 4 == 2):
                        t.add(b, tom((150, 200, 120)[pos % 3]), .42 * human, -.25)
                    t.add(b, hat(1, 45), (.16 if pos % 4 else .24) * human, .4)
                elif self.kit == "sleigh":
                    t.add(b, hat(1, 30), (.12 if pos % 4 else .24) * human, .25)
                    if busy and pos in (0, 6, 8, 11):
                        t.add(b, tom(88), .5 * human)
                elif self.kit == "stomp":
                    if pos in (0, 8):
                        t.add(b, kick(), .55 * human)
                    if pos in (4, 12) or (busy and pos == 14):
                        t.add(b, snare(), .28 * human)
                    if busy and pos % 2 == 0:
                        t.add(b, hat(), .2 * human, .3)
                else:
                    if pos % 4 == 0 and (busy or pos % 8 == 0):
                        t.add(b, kick(), .6 * human)
                    if pos % 4 == 2:
                        t.add(b, hat(1, 35), .24 * human, .2)
                    if busy and pos in (4, 12):
                        t.add(b, snare(), .32 * human)


# --- Ambientes ---

def ambience(name):
    n = SR * 12
    rng = np.random.default_rng(zlib.crc32(name.encode()) + 1)
    t = np.arange(n) / SR
    noise = rng.normal(0, 1, n)
    cycle = lambda k, p=0.0: .5 + .5 * np.sin(2 * np.pi * k * t / 12 + p)
    out = np.zeros(n)

    def drop(at, wave, gain):
        i = int(at * SR)
        out[(np.arange(i, i + len(wave))) % n] += wave * gain

    def chirp(f0, f1, d, wobble=0.0):
        x = _t(d)
        f = f0 + (f1 - f0) * x / d + wobble * np.sin(2 * np.pi * 28 * x)
        return np.sin(2 * np.pi * np.cumsum(f) / SR) * _env(x, d, .01, d * .5)
    if name in ("castle", "egypt", "ice"):
        cut = {"castle": 420, "egypt": 700, "ice": 900}[name]
        out += lowpass(noise, cut) * (.25 + .75 * cycle(2) * cycle(3, 1)) * {"castle": .5, "egypt": 1.1, "ice": .8}[name]
    if name == "ice":
        for k in range(5):
            drop(rng.uniform(0, 11), bell(hz(rng.choice((86, 88, 91, 93))), 1), .12)
    if name in ("castle", "jungle"):
        for _ in range(7):
            at, f = rng.uniform(0, 11), rng.uniform(2300, 3600)
            for k in range(rng.integers(2, 5)):
                drop(at + k * .13, chirp(f, f * rng.uniform(1.05, 1.35), .09), .13)
    if name == "jungle":
        out += np.sin(2 * np.pi * 4300 * t) * (np.sin(2 * np.pi * 23 * t) > .2) * cycle(4) * .05
        out += lowpass(noise, 500) * .25
        for _ in range(3):
            drop(rng.uniform(0, 11), chirp(500, 760, .3, 40), .14)
    if name == "pirate":
        swell = cycle(2) ** 2
        out += lowpass(noise, 1500) * swell * .9 + lowpass(noise, 300) * .5
        for _ in range(3):
            at = rng.uniform(0, 10)
            for k in range(3):
                drop(at + k * .28, chirp(1500, 950, .22, 90), .1)
    if name == "space":
        out += (np.sin(2 * np.pi * 55 * t) + .5 * np.sin(2 * np.pi * 82.5 * t) + .3 * np.sin(2 * np.pi * 110.25 * t)) * .25
        out += lowpass(noise, 260) * .5
        for _ in range(5):
            at, f = rng.uniform(0, 11), rng.choice((880, 1174, 1318, 1760))
            for k in range(2):
                drop(at + k * .12, chirp(f, f, .08), .07)
    return out


# --- Efectos ---

def sweep(f0, f1, d, amps=(1, .3, .1), curve=1.0):
    t = _t(d)
    f = f0 * (f1 / f0) ** ((t / d) ** curve)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return sum(a * np.sin(ph * (i + 1)) for i, a in enumerate(amps)) * _env(t, d, .005, d * .4)


def layer(*parts):
    n = max(int(at * SR) + len(w) for at, w, _ in parts)
    out = np.zeros(n)
    for at, w, g in parts:
        i = int(at * SR)
        out[i:i + len(w)] += w * g
    return out


def puff(cut, d, decay):
    t = _t(d)
    return lowpass(NOISE[3000:3000 + len(t)], cut) * np.exp(-t * decay) * np.minimum(1, t / .003)


def effects():
    notes = lambda ns, step, inst, g=.5: [(i * step, inst(hz(n), .3), g) for i, n in enumerate(ns)]
    t = _t(.9)
    return {
        "click": layer((0, sweep(620, 940, .05), .5), (0, puff(3000, .03, 150), .3)),
        "step": layer((0, puff(700, .09, 55), 1.0), (0, tom(95)[:4000], .2)),
        "run": layer((0, puff(1100, .1, 50), 1.0), (0, tom(120)[:4400], .35)),
        "pickup": layer(*notes((76, 80, 83, 88), .07, bell), (.28, bell(hz(95), 1), .35)),
        "steal": layer((0, sweep(300, 1500, .16, (1, .4), 1.6), .4), (.13, snare(), .9), (.13, tom(130), .8), (.2, brass(hz(79), .16), .5),
                       (.34, brass(hz(84), .28), .5)),
        "robbed": layer((0, tom(80), 1.0), (0, snare(), .6), (.08, brass(hz(67), .15), .5), (.24, brass(hz(63), .15), .5),
                        (.4, brass(hz(58), .4), .5)),
        "stun": np.sin(2 * np.pi * np.cumsum(520 - 380 * t / .9 + 60 * np.sin(2 * np.pi * 9 * t)) / SR) * _env(t, .9, .01, .5) * .6,
        "recover": layer((0, sweep(260, 900, .3, (1, .3)), .4), *[(.18 + a, w, g) for a, w, g in notes((79, 84), .08, bell)]),
        "tick": bell(hz(84), .2)[:int(SR * .4)] * np.linspace(1, 0, int(SR * .4)),
    }


def jingle(kind):
    t = Track(8 if kind == "victory" else 6, 138 if kind == "victory" else 96, False, 1.2)
    if kind == "victory":
        for beat, n, d in ((0, 67, .33), (.33, 67, .33), (.67, 67, .33), (1, 72, 1), (2, 70, .66), (2.67, 72, .33), (3, 74, .66),
                           (3.67, 76, .33), (4, 79, 3)):
            for k, g in ((0, .4), (-12, .22), (-5 if beat < 4 else -3, .2)):
                t.add(beat, brass(hz(n + k), d * t.spb * .9), g)
        for beat in (0, 1, 2, 3, 4):
            t.add(beat, kick(), .7)
            t.add(beat, snare(), .3)
        for i in range(8):
            t.add(4 + i * .25, bell(hz((84, 88, 91, 96)[i % 4]), 1), .16, (-.5, .5)[i % 2])
    else:
        for beat, n, d in ((0, 67, .9), (1, 63, .9), (2, 62, .9), (3, 60, 2.6)):
            t.add(beat, reed(hz(n), d * t.spb), .4)
            t.add(beat, pad(hz(n - 12), d * t.spb), .4)
        for k in (48, 55, 63):
            t.add(3, pad(hz(k), 2.4 * t.spb), .3)
        t.add(0, tom(70), .6)
        t.add(3, tom(60), .8)
    return t.echo(.5, .15, 2).buf


def save(path, wave, peak=None, rms=None, quality=1):
    wave = np.asarray(wave, float)
    if rms:
        wave = wave * rms / np.sqrt(np.mean(wave ** 2))
        wave = np.tanh(wave * 1.05) / 1.05  # picos suaves, sin recorte
    if peak:
        wave = wave * peak / np.abs(wave).max()
    channels = wave.shape[1] if wave.ndim > 1 else 1
    path.parent.mkdir(parents=True, exist_ok=True)
    codec = ["-c:a", "libvorbis", "-q:a", str(quality)] if path.suffix == ".ogg" else ["-ar", "22050", "-c:a", "pcm_s16le"]
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", str(channels), "-i", "-",
                    "-map_metadata", "-1", "-fflags", "+bitexact", *codec, str(path)],
                   input=(np.clip(wave, -1, 1) * 32767).astype("<i2").tobytes(), check=True)


ENVS = ("castle", "egypt", "jungle", "ice", "pirate", "space")


def make(job):
    if job == "effects":
        for name, wave in effects().items():
            save(OUT / f"effects/{name}.wav", wave, peak=.8)
    elif job in ("victory", "defeat"):
        save(OUT / f"music/{job}.ogg", jingle(job), peak=.8, quality=2)
    elif job == "menu" or job == "ceremony":
        song = Song(job)
        first = song.base()
        extra = Song(job).home_layer()
        save(OUT / f"music/{job}.ogg", first + extra * (.35 if job == "menu" else .9), rms=.13, quality=2)
    else:
        for layer_name, wave in (("base", Song(job).base()), ("chase", Song(job).chase()), ("home", Song(job).home_layer())):
            save(OUT / f"music/{job}_{layer_name}.ogg", wave, rms=.11)
        save(OUT / f"ambience/{job}.ogg", ambience(job), rms=.06)
    return job


if __name__ == "__main__":
    with ProcessPoolExecutor() as pool:
        # El tema del menú no se genera: es assets/source/menu_theme.ogg, elegido por el autor.
        for done in pool.map(make, sys.argv[1:] or ("effects", "victory", "defeat", "ceremony", *ENVS)):
            print("listo:", done)
