"""Bruitages et musiques du jeu, entièrement calculés ici : aucun enregistrement, aucune licence à suivre.

    python3 art/sons/composer.py [noms]     (demande numpy, et ffmpeg avec libvorbis)

Sans nom, tout est refait. Les musiques bouclent sans coupure : ce qui dépasse la fin est replié sur le début.
"""
import os
import subprocess
import sys
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "sons")
rng = np.random.default_rng(7)
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(note):
    """« F#4 » ou un numéro MIDI."""
    if isinstance(note, str):
        step = NAMES[note[0]] + note.count("#") - note[1:].count("b")
        note = 12 * (int(note[-1]) + 1) + step
    return 440.0 * 2 ** ((note - 69) / 12)


def time(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def env(n, attack, decay, sustain=0.0, release=0.02):
    """Montée, puis chute exponentielle vers « sustain », puis relâchement."""
    t = np.arange(n) / RATE
    e = np.minimum(1, t / max(attack, 1e-4)) * (sustain + (1 - sustain) * np.exp(-np.maximum(0, t - attack) / decay))
    r = min(n, int(release * RATE))
    if r:
        e[-r:] *= np.linspace(1, 0, r)
    return e


def saw(f, seconds, bright=3000.0, detune=0.0, vibrato=0.0):
    """Dent de scie adoucie au-dessus de « bright » Hz."""
    t = time(seconds)
    phase = 2 * np.pi * (f * (1 + detune) * t) + rng.uniform(0, 6.28)
    if vibrato:
        phase += vibrato * f / 5.5 * np.minimum(1, t / 0.35) * np.sin(2 * np.pi * 5.5 * t)
    out = np.zeros(len(t))
    for k in range(1, min(40, int(14000 / f)) + 1):
        out += np.sin(k * phase) / k / (1 + (k * f / bright) ** 2)
    return out


def sweep(f0, f1, seconds, curve=6.0):
    """Sinus qui glisse de f0 à f1."""
    t = time(seconds)
    f = f1 + (f0 - f1) * np.exp(-curve * t / seconds)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def bell(f, seconds, ring=0.7):
    t = time(seconds)
    parts = [(1, 1, 1), (2, .5, .7), (3.01, .28, .45), (4.2, .16, .3), (5.43, .1, .2)]
    return sum(a * np.sin(2 * np.pi * f * m * t) * np.exp(-t / (ring * d)) for m, a, d in parts) * np.minimum(1, t / 0.002)


def noise(seconds, low, high):
    """Souffle filtré entre deux fréquences."""
    n = int(seconds * RATE)
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec *= 1 / (1 + (f / high) ** 4) * (f / low) ** 2 / (1 + (f / low) ** 2)
    x = np.fft.irfft(spec, n)
    return x / np.abs(x).max()


def whoosh(seconds, low, high, peak=0.5):
    n = int(seconds * RATE)
    x = np.linspace(0, 1, n)
    shape = np.where(x < peak, (x / peak) ** 2, np.exp(-5 * (x - peak) / (1 - peak)))
    mix = np.clip(x / peak, 0, 1)
    return (noise(seconds, low, low * 3) * (1 - mix) + noise(seconds, high / 3, high) * mix) * shape * np.minimum(1, (1 - x) * 20)


def place(track, sound, at, gain=1.0, pan=0.0):
    """Ajoute un son mono dans une piste stéréo. La piste est circulaire."""
    i = (int(at * RATE) + np.arange(len(sound))) % len(track)
    np.add.at(track[:, 0], i, sound * gain * np.cos((pan + 1) * np.pi / 4))
    np.add.at(track[:, 1], i, sound * gain * np.sin((pan + 1) * np.pi / 4))


def reverb(track, seconds=1.6, amount=0.25, tone=4500):
    """Écho de salle, lui aussi circulaire."""
    n = len(track)
    out = track.copy()
    t = time(min(seconds * 1.5, n / RATE))
    for side in range(2):
        tail = np.zeros(n)
        tail[:len(t)] = noise(len(t) / RATE, 200, tone)[:len(t)] * np.exp(-t * 6.9 / seconds) * np.minimum(1, t / 0.012)
        tail /= np.sqrt((tail ** 2).sum())
        out[:, side] += amount * np.fft.irfft(np.fft.rfft(track[:, side]) * np.fft.rfft(tail), n)
    return out


# --- Percussions ---------------------------------------------------------------

def kick():
    return sweep(150, 46, 0.32, 9) * env(int(.32 * RATE), .001, .11) + .15 * noise(.32, 1500, 6000) * env(int(.32 * RATE), .001, .006)


def snare():
    n = int(.24 * RATE)
    return .75 * noise(.24, 900, 8000) * env(n, .001, .07) + .5 * sweep(260, 170, .24) * env(n, .001, .05)


def hat(length=0.035):
    return noise(.12, 7000, 15000) * env(int(.12 * RATE), .001, length)


def taiko(f=62):
    n = int(.9 * RATE)
    return sweep(f * 2.2, f, .9, 22) * env(n, .002, .24) + .22 * noise(.9, 150, 900) * env(n, .001, .05)


# --- Musiques --------------------------------------------------------------------

CHORDS = {"G": "G3 B3 D4", "A": "A3 C#4 E4", "F#m": "F#3 A3 C#4", "Bm": "F#3 B3 D4", "Em": "G3 B3 E4", "D": "F#3 A3 D4",
          "Dm": "F3 A3 D4", "Bb": "F3 Bb3 D4", "Gm": "G3 Bb3 D4", "F": "F3 A3 C4", "Eb": "G3 Bb3 Eb4"}
ROOTS = {"G": "G2", "A": "A2", "F#m": "F#2", "Bm": "B2", "Em": "E2", "D": "D2", "Dm": "D2", "Bb": "Bb1", "Gm": "G2", "F": "F2", "Eb": "Eb2"}


class Song:
    def __init__(self, tempo, bars):
        self.beat = 60 / tempo
        self.bar = 4 * self.beat
        self.track = np.zeros((round(bars * self.bar * RATE), 2))

    def add(self, sound, beats, gain, pan=0.0):
        place(self.track, sound, beats * self.beat, gain, pan)

    def pad(self, chord, bar, bars=1, gain=.05, bright=1600):
        length = bars * self.bar + .5
        shape = env(int(length * RATE), .35, 99, 1, .5)
        for note in CHORDS[chord].split():
            for side in (-1, 1):
                self.add(saw(hz(note), length, bright, side * .0035) * shape, bar * 4, gain, side * .7)

    def bass(self, chord, bar, pattern, gain=.11, bright=700):
        for beat, length in pattern:
            s = length * self.beat
            f = hz(ROOTS[chord])
            tone = saw(f, s, bright) + .6 * np.sin(2 * np.pi * f * time(s))
            self.add(tone * env(len(tone), .006, .5, .4, .04), bar * 4 + beat, gain)

    def lead(self, start_bar, melody, voice, gain):
        """melody : « note durée », durées en temps, « - » pour un silence."""
        beat = start_bar * 4
        words = melody.split()
        for note, length in zip(words[::2], words[1::2]):
            length = float(length)
            if note != "-":
                self.add(voice(hz(note), length * self.beat), beat, gain, .08)
                self.add(voice(hz(note), length * self.beat), beat + .75, gain * .18, -.6)  # écho
            beat += length


def pluck(f, s):
    x = saw(f, .5, 6500)
    return x * env(len(x), .002, .13)


def sing(f, s):
    x = saw(f, s, 4500, .002, .006) + saw(f, s, 4500, -.002, .006)
    return x * env(len(x), .02, .9, .55, min(.09, s / 3))


def music_box(f, s):
    return bell(f, 1.8, .55)


def cello(f, s):
    x = saw(f, s, 1600, .002, .005) + saw(f, s, 1600, -.003, .005)
    return x * env(len(x), .05, 2, .7, min(.12, s / 3))


THEME = "F#4 1.5 A4 .5 B4 2 C#5 1.5 B4 .5 A4 2 A4 1.5 C#5 .5 E5 1 C#5 1 D5 3 B4 1 "
THEME_END = "B4 1.5 A4 .5 G4 1 B4 1 D5 1.5 C#5 .5 B4 2 C#5 1 E5 1 C#5 1 A4 1 D5 3 - 1 "
THEME_HIGH = "E5 1.5 D5 .5 B4 1 D5 1 E5 1.5 F#5 .5 A5 2 G5 1 F#5 1 E5 1 C#5 1 D5 3 - 1 "


def alliance():
    """Ré majeur, élan héroïque et clair."""
    song = Song(124, 32)
    chords = ["G", "A", "F#m", "Bm", "Em", "G", "A", "D"]
    k, s, h, o = kick(), snare(), hat(), hat(.11)
    for bar in range(32):
        chord = chords[bar % 8]
        part = bar // 8
        song.pad(chord, bar, gain=.032 if part != 3 else .042)
        notes = [hz(n) * 2 for n in CHORDS[chord].split()]
        order = [0, 1, 2, 1, 0, 2, 1, 2]
        for i in range(8):
            song.add(pluck(notes[order[i]], 0), bar * 4 + i / 2, .075 if part else .1, .55 * (-1) ** i)
        if part in (1, 2):
            song.bass(chord, bar, [(0, .75), (.75, .75), (1.5, .5), (2, .75), (2.75, .75), (3.5, .5)])
        else:
            song.bass(chord, bar, [(0, 2), (2, 2)], .1)
        if part in (1, 2):
            for beat in (0, 1.75, 2.5) if bar % 2 else (0, 2, 2.75):
                song.add(k, bar * 4 + beat, .4)
            for beat in (1, 3):
                song.add(s, bar * 4 + beat, .3, .05)
            for i in range(8):
                song.add(o if i == 7 else h, bar * 4 + i / 2, .16 if i % 2 else .1, -.25)
        else:
            song.add(k, bar * 4, .36)
            song.add(k, bar * 4 + 2, .24)
            for i in range(1, 8, 2):
                song.add(h, bar * 4 + i / 2, .1, -.25)
        if bar in (7, 15, 23, 31):  # relance avant la partie suivante
            for i in range(4):
                song.add(s, bar * 4 + 3 + i / 4, .1 + .05 * i, .2 - .1 * i)
    song.lead(8, THEME + THEME_END, sing, .062)
    song.lead(16, THEME + THEME_HIGH, sing, .062)
    song.lead(24, THEME + THEME_END, music_box, .085)
    return reverb(song.track, 1.5, .26)


SHADOW_THEME = "D5 1 F5 .5 E5 .5 D5 1 A4 1 Bb4 1.5 A4 .5 F4 2 G4 1 Bb4 .5 A4 .5 G4 1 D5 1 C#5 3 - 1 "
SHADOW_END = "D5 1 F5 .5 G5 .5 A5 2 F5 1 E5 .5 F5 .5 C5 2 Eb5 1 D5 .5 Eb5 .5 G5 1 Bb4 1 A4 1 C#5 1 E5 1 - 1 "


def lower(melody):
    """La même mélodie, une octave plus bas."""
    return "".join(w[:-1] + str(int(w[-1]) - 1) + " " if w[0].isalpha() else w + " " for w in melody.split())


def ombre():
    """Ré mineur, marche lourde, boîte à musique et tambours."""
    song = Song(100, 24)
    chords = ["Dm", "Bb", "Gm", "A", "Dm", "F", "Eb", "A"]
    big, small, h = taiko(58), taiko(92), hat(.025)
    for bar in range(24):
        chord = chords[bar % 8]
        part = bar // 8
        song.pad(chord, bar, gain=.04, bright=750)
        root = hz(ROOTS[chord])
        fifth = root * 1.5 if chord != "Eb" else root * 2
        for i in range(8):  # ostinato de cordes graves
            f = [root, root, fifth, root, root * 2, root, fifth, root][i] * 2
            x = saw(f, .5 * song.beat, 2800)
            song.add(x * env(len(x), .008, .11, .12, .03), bar * 4 + i / 2, .1 if part else .075, -.3)
        song.bass(chord, bar, [(0, 3.5)], .085, 500)
        song.add(big, bar * 4, .46)
        if part:
            for beat, d, g in ((1.5, small, .22), (2, big, .36), (3, small, .26), (3.5, small, .2)):
                song.add(d, bar * 4 + beat, g, .2 if d is small else 0)
            for i in range(16):
                song.add(h, bar * 4 + i / 4, .14 if i % 4 == 2 else .06, .35)
        if bar % 8 == 7:
            for i in range(6):
                song.add(small, bar * 4 + 2.5 + i / 4, .12 + .04 * i, .3 - .1 * i)
        if bar % 4 == 0:
            song.add(bell(hz("D3"), 4, 1.6), bar * 4, .09, -.2)
    song.lead(0, SHADOW_THEME + SHADOW_END, music_box, .1)
    song.lead(8, lower(SHADOW_THEME) + "D4 2 A4 2 F4 2 C4 2 G4 2 Eb4 2 E4 2 C#4 2 ", cello, .085)
    song.lead(16, SHADOW_THEME + SHADOW_END, music_box, .085)
    song.lead(16, "D4 4 F4 4 G4 4 E4 4 F4 4 A4 4 G4 4 E4 4 ", cello, .055)
    return reverb(song.track, 2.4, .34, 3500)


def menu():
    """Le thème de l'Alliance au ralenti, sur des accords plus graves."""
    song = Song(80, 16)
    chords = ["Bm", "G", "D", "A", "Em", "G", "A", "D"]
    for bar in range(16):
        chord = chords[bar % 8]
        song.pad(chord, bar, gain=.045, bright=1500)
        song.bass(chord, bar, [(0, 4)], .075, 400)
        notes = [hz(n) for n in CHORDS[chord].split()]
        for i, n in enumerate([0, 1, 2, 1, 0, 2, 1, 2]):
            song.add(pluck(notes[n] * (2 if i > 3 else 1), 0), bar * 4 + i / 2, .075, .5 * (-1) ** i)
        if bar >= 8:
            song.add(taiko(60), bar * 4, .22)
    song.lead(0, "F#4 1.5 A4 .5 B4 2 B4 1.5 A4 .5 G4 2 A4 1.5 F#4 .5 D4 2 E4 3 - 1 "
                 "G4 1.5 A4 .5 B4 2 D5 1.5 C#5 .5 B4 2 C#5 1 B4 1 A4 2 F#4 3 - 1 ", music_box, .11)
    song.lead(8, "F#5 1.5 A5 .5 B5 2 B5 1.5 A5 .5 G5 2 A5 1.5 F#5 .5 D5 2 E5 3 - 1 "
                 "G5 1.5 A5 .5 B5 2 D5 1.5 C#5 .5 B4 2 C#5 1 E5 1 A4 2 D5 3 - 1 ", music_box, .08)
    return reverb(song.track, 2.6, .36)


# --- Bruitages ---------------------------------------------------------------------

def stage(seconds):
    return np.zeros((int(seconds * RATE), 2))


def layers(seconds, sounds, room=.18, length=.5):
    """sounds : (son, instant, volume, panoramique). La fin s'éteint toujours avant la coupure."""
    track = stage(seconds)
    for sound, at, gain, pan in sounds:
        place(track, sound[:max(0, len(track) - int(at * RATE))], at, gain, pan)
    track = reverb(np.concatenate([track, stage(length)]), length, room)[:len(track)]
    fade = min(len(track), int(.06 * RATE))
    track[-fade:] *= np.linspace(1, 0, fade)[:, None]
    return track


def tone(f, seconds, decay):
    t = time(seconds)
    return np.sin(2 * np.pi * f * t) * np.exp(-t / decay) * np.minimum(1, t / .002)


def notes(text, step, voice, gain=.3, last=1.2):
    names = text.split()
    return [(voice(hz(n), last if i == len(names) - 1 else step * 2.2), i * step, gain, 0) for i, n in enumerate(names)]


def brass(f, s):
    x = saw(f, s, 2600, .003) + saw(f, s, 2600, -.003) + .6 * saw(f / 2, s, 1500)
    return x * env(len(x), .015, .5, .5, min(.3, s / 2))


SOUNDS = {
    # nom : (construction, niveau de crête)
    "clic": (lambda: layers(.12, [(tone(1500, .1, .012), 0, 1, 0), (tone(700, .1, .02), 0, .6, 0)], .05, .1), .3),
    "choix": (lambda: layers(.3, [(tone(hz("A5"), .2, .05), 0, 1, 0), (tone(hz("E6"), .2, .06), .05, .8, 0), (noise(.05, 3000, 9000) * env(2205, .001, .01), 0, .3, 0)]), .33),
    "retrait": (lambda: layers(.3, [(tone(hz("E6"), .2, .04), 0, .7, 0), (tone(hz("A5"), .2, .06), .05, 1, 0)]), .28),
    "achat": (lambda: layers(.7, [(bell(hz(n), .5, .16), i * .055, .5, (i - 1.5) * .3) for i, n in enumerate(["B5", "E6", "G#6", "B6"])]), .42),
    "tampon": (lambda: layers(.6, [(taiko(75), .02, 1, 0), (snare(), .02, .6, 0), (whoosh(.08, 800, 6000, .9), 0, .3, 0)]), .75),
    "vol": (lambda: layers(.45, [(whoosh(.42, 500, 7000, .55), 0, 1, 0)], .1, .3), .3),
    "pose": (lambda: layers(.5, [(sweep(210, 70, .3) * env(int(.3 * RATE), .001, .07), 0, 1, 0), (noise(.12, 1200, 7000) * env(int(.12 * RATE), .001, .02), 0, .5, 0), (bell(hz("D6"), .4, .1), .01, .1, 0)]), .6),
    "bonus": (lambda: layers(.8, [(bell(hz(n), .6, .2), i * .06, .5, 0) for i, n in enumerate(["D5", "F#5", "A5", "D6"])]), .42),
    "malus": (lambda: layers(.7, [(saw(hz(n), .22, 1300) * env(int(.22 * RATE), .004, .09), i * .08, .5, 0) for i, n in enumerate(["Eb4", "C4", "A3"])]), .4),
    "capacite": (lambda: layers(1.3, [(whoosh(.34, 300, 9000, .85), 0, .7, 0), (taiko(52), .24, 1, 0), (brass(hz("D4"), .8), .24, .16, -.4), (brass(hz("A4"), .8), .24, .14, .4), (brass(hz("D5"), .8), .24, .1, 0)], .35, 1.0), .8),
    "destruction": (lambda: layers(1.0, [(whoosh(.12, 1500, 11000, .6), 0, .6, -.3), (noise(.7, 90, 2600) * env(int(.7 * RATE), .001, .14), .08, .8, 0), (sweep(180, 38, .7) * env(int(.7 * RATE), .001, .18), .08, 1, 0)] + [(bell(rng.uniform(1800, 4200), .3, .07), .1 + .04 * i, .1, rng.uniform(-.8, .8)) for i in range(7)], .25, .7), .8),
    "passe": (lambda: layers(.7, [(whoosh(.35, 300, 2500, .3), 0, .5, 0), (tone(hz("A4"), .4, .12), .03, .5, 0), (tone(hz("D4"), .5, .16), .13, .6, 0)]), .42),
    "chrono": (lambda: layers(.12, [(tone(1100, .1, .015), 0, 1, 0), (tone(2200, .1, .008), 0, .5, 0)], .04, .1), .33),
    "a_vous": (lambda: layers(.6, [(bell(hz(n), .5, .2), i * .11, .5, 0) for i, n in enumerate(["A5", "D6"])]), .45),
    "manche_gagnee": (lambda: layers(2.0, notes("D4 F#4 A4 D5", .13, brass, .2, 1.1) + notes("D5 F#5 A5 D6", .13, music_box, .16) + [(taiko(60), .39, .7, 0)], .35, 1.3), .7),
    "manche_perdue": (lambda: layers(2.0, notes("A4 F4 E4 D4", .2, brass, .18, 1.1) + [(taiko(48), .6, .7, 0)], .4, 1.4), .6),
    "victoire": (lambda: layers(4.2, notes("D4 D4 D4 A4 G4 A4 D5", .17, brass, .2, 2.0) + [(brass(hz(n), 2.0), 1.02, .13, p) for n, p in (("F#4", -.5), ("A4", .5), ("D3", 0))] + [(bell(hz(n), 1.6, .6), 1.02 + .08 * i, .14, (-1) ** i * .5) for i, n in enumerate(["D5", "F#5", "A5", "D6", "F#6", "A6"])] + [(taiko(58), 1.02, .9, 0), (taiko(58), .51, .5, 0)], .4, 1.8), .8),
    "defaite": (lambda: layers(4.0, notes("D5 C5 Bb4 A4", .36, cello, .22, 2.2) + [(cello(hz(n), 2.2), 1.08, .16, p) for n, p in (("D3", 0), ("F3", -.4), ("A3", .4))] + [(taiko(46), 1.08, .8, 0), (bell(hz("D3"), 2.4, 1.0), 1.08, .2, 0)], .45, 2.0), .65),
}
MUSIC = {"musique_menu": menu, "musique_alliance": alliance, "musique_ombre": ombre}


def write_wav(path, track):
    data = (np.clip(track, -1, 1) * 32767).round().astype("<i2")
    with wave.open(path, "wb") as f:
        f.setnchannels(2)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())


def main():
    os.makedirs(OUT, exist_ok=True)
    asked = sys.argv[1:] or [*SOUNDS, *MUSIC]
    for name in asked:
        path = os.path.join(OUT, name)
        if name in SOUNDS:
            make, peak = SOUNDS[name]
            track = make()
            write_wav(path + ".wav", track / np.abs(track).max() * peak)
        else:
            track = MUSIC[name]()
            track = track / np.sqrt((track ** 2).mean()) * .11     # même volume moyen pour les trois
            track = np.tanh(track * 1.1) / 1.1                      # arrondit les pointes
            write_wav(path + ".tmp.wav", track)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path + ".tmp.wav", "-c:a", "libvorbis", "-q:a", "4", path + ".ogg"], check=True)
            os.remove(path + ".tmp.wav")
        print(name, "%.1f s" % (len(track) / RATE))


if __name__ == "__main__":
    main()
