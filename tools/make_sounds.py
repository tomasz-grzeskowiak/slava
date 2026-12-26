"""Makes every sound and the music of the game from numbers: no recordings are used.

python tools/make_sounds.py            everything, into assets/audio
python tools/make_sounds.py moo horn   only these

Strings are Karplus-Strong plucks (a gusli), the pipe is a sine with breath, drums and knocks are
short bursts of filtered noise, cows are a buzz sent through two formants like in a throat.
The same seed always gives the same file.
"""
import sys
import wave
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

RATE = 24000
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"


# --- tools ----------------------------------------------------------------------------------

def seconds(t):
    return np.arange(int(t * RATE)) / RATE


def decay(t, half):
    """Loudness that halves every `half` seconds."""
    return 0.5 ** (seconds(t) / half)


def fade(x, start=0.004, end=0.02):
    x = x.copy()
    a, b = max(1, int(start * RATE)), max(1, int(end * RATE))
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b)
    return x


def band(x, low, high, soft=0.35):
    """Keeps the frequencies between low and high; the edges are soft."""
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / RATE) + 1e-6
    shape = 1 / (1 + (low / f) ** (2 / soft)) / (1 + (f / high) ** (2 / soft)) if low > 0 else 1 / (1 + (f / high) ** (2 / soft))
    return np.fft.irfft(np.fft.rfft(x) * shape, n)


def noise(t, rng):
    return rng.standard_normal(int(t * RATE))


def norm(x, peak=0.8):
    return x * (peak / max(1e-9, np.abs(x).max()))


def put(track, x, at, loud=1.0):
    i = int(at * RATE)
    if i >= len(track):
        return
    part = x[: len(track) - i]
    track[i : i + len(part)] += part * loud


def room(x, length=1.4, wet=0.25, rng=None, dark=3500):
    """A wooden hall: the sound once more through noise that dies away."""
    rng = rng or np.random.default_rng(1)
    tail = band(noise(length, rng), 120, dark) * decay(length, length / 7)
    n = len(x) + len(tail)
    size = 1 << (n - 1).bit_length()
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(tail, size), size)[:n]
    dry = np.concatenate([x, np.zeros(len(tail))])
    return dry + y / max(1e-9, np.abs(y).max()) * np.abs(x).max() * wet


def pluck(freq, t, rng, bright=0.5, half=None):
    """One string of the gusli: a burst of noise going round and round, a little duller each time."""
    period = RATE / freq
    n = int(period)
    burst = rng.uniform(-1, 1, n)
    burst = band(np.tile(burst, 3), 0, 1200 + 6000 * bright)[n : 2 * n]
    burst -= burst.mean()
    count = int(t * RATE)
    out = np.zeros(count + n)
    out[:n] = burst
    # A block of one period at a time: y[i] = the mean of y[i-n] and y[i-n-1].
    keep = 0.5 ** (1.0 / freq / (half or 0.9 * (220 / freq) ** 0.5))
    last = burst
    for i in range(n, count + n, n):
        block = keep * (0.5 * last + 0.5 * np.roll(last, 1)) if bright < 0.9 else keep * (0.75 * last + 0.25 * np.roll(last, 1))
        part = min(n, count + n - i)
        out[i : i + part] = block[:part]
        last = block
    # The whole number of samples in a period is a little off: read it at the right speed.
    speed = freq / (RATE / (n + 0.5))
    place = np.arange(count) * speed
    x = np.interp(np.minimum(place, len(out) - 1), np.arange(len(out)), out)
    return fade(x, 0.001, 0.06)


def pipe(freq, t, rng, loud=1.0):
    """A shepherd's pipe: nearly a sine, a slow trembling and some breath."""
    s = seconds(t)
    tremble = 1 + 0.006 * np.sin(2 * np.pi * 5.1 * s) * np.clip(s / 0.35, 0, 1)
    phase = 2 * np.pi * np.cumsum(freq * tremble) / RATE
    x = np.sin(phase) + 0.18 * np.sin(2 * phase) + 0.07 * np.sin(3 * phase)
    breath = band(noise(t, rng), freq * 0.9, freq * 3) * 0.12
    shape = np.clip(s / 0.07, 0, 1) * np.clip((t - s) / 0.12, 0, 1)
    return (x + breath) * shape * loud


def drum(freq, t, rng, skin=0.4):
    """A frame drum: a low tone that sinks a little, and the slap of the hand."""
    s = seconds(t)
    x = np.sin(2 * np.pi * np.cumsum(freq * (1 + 0.5 * np.exp(-s * 30))) / RATE) * decay(t, 0.09)
    slap = band(noise(t, rng), 300, 2600) * decay(t, 0.018)
    return fade(x + slap / np.abs(slap).max() * skin, 0.001)


def horn(freq, t, rng):
    s = seconds(t)
    bend = 1 - 0.06 * np.exp(-s * 9)
    phase = 2 * np.pi * np.cumsum(freq * bend * (1 + 0.004 * np.sin(2 * np.pi * 4.3 * s))) / RATE
    swell = np.clip(s / 0.18, 0, 1) * np.clip((t - s) / 0.35, 0, 1)
    x = sum(np.sin(k * phase) / k * np.exp(-((k - 1) / (2.0 + 4.0 * swell)) ** 2) for k in range(1, 12))
    return (x + band(noise(t, rng), 200, 1500) * 0.03) * swell


def knock(low, ring, t, rng, hardness=2400):
    """Wood on wood."""
    s = seconds(t)
    x = np.sin(2 * np.pi * low * s) * decay(t, ring) + 0.5 * np.sin(2 * np.pi * low * 2.63 * s) * decay(t, ring * 0.5)
    return fade(x + norm(band(noise(t, rng), 400, hardness) * decay(t, 0.012), 0.8), 0.001)


# --- sounds ------------------------------------------------------------------------------------

def clash(rng):
    t = 0.42
    s = seconds(t)
    base = rng.uniform(1050, 1350)
    x = sum(a * np.sin(2 * np.pi * base * k * s + rng.uniform(0, 6)) * decay(t, h) for k, a, h in
            [(1, 0.7, 0.07), (1.83, 1.0, 0.05), (2.71, 0.8, 0.035), (3.95, 0.5, 0.02), (5.1, 0.35, 0.012)])
    return fade(x + norm(band(noise(t, rng), 1500, 9000) * decay(t, 0.01), 2.0), 0.001)


def chop(rng):
    return knock(rng.uniform(150, 190), 0.035, 0.3, rng, 3200)


def hammer(rng):
    return knock(rng.uniform(290, 350), 0.022, 0.2, rng, 4200)


def bow(rng):
    t = 0.32
    string = pluck(rng.uniform(150, 175), t, rng, 0.8, 0.05)
    air = band(noise(t, rng), 900, 5200) * np.exp(-((seconds(t) - 0.06) / 0.05) ** 2)
    return norm(string, 0.8) + norm(air, 0.35)


def arrow(rng):
    return knock(rng.uniform(210, 260), 0.02, 0.16, rng, 1900)


def fall(rng):
    t = 0.4
    x = np.sin(2 * np.pi * 72 * seconds(t)) * decay(t, 0.05)
    return fade(x + norm(band(noise(t, rng), 90, 700) * decay(t, 0.05), 0.7), 0.002)


def trap(rng):
    x = np.zeros(int(0.35 * RATE))
    put(x, knock(620, 0.012, 0.12, rng, 6500), 0.0, 0.7)
    put(x, knock(300, 0.03, 0.2, rng, 5000), 0.05)
    return x


def thunder(rng):
    t = 2.6
    s = seconds(t)
    crack = band(noise(t, rng), 500, 7000) * decay(t, 0.04)
    roll = band(noise(t, rng), 25, 170) * (0.35 + 0.65 * np.abs(band(noise(t, rng), 0, 3.5)) / 0.02).clip(0, 1.5)
    return fade(norm(crack, 0.75) + norm(roll * np.clip(s / 0.05, 0, 1) * decay(t, 0.55), 1.0), 0.001, 0.4)


def collapse(rng):
    t = 1.9
    x = norm(band(noise(t, rng), 40, 420) * np.clip(seconds(t) / 0.12, 0, 1) * decay(t, 0.35), 0.8)
    for _ in range(16):
        at = 1.3 * rng.uniform(0, 1) ** 1.6
        put(x, knock(rng.uniform(90, 260), rng.uniform(0.02, 0.05), 0.3, rng, 2600), at, 0.55 * (1.3 - at))
    return fade(x, 0.002, 0.3)


D = 146.83  # the note D below middle C
SCALE = [0, 2, 3, 5, 7, 9, 10]  # Dorian: a minor scale with a bright sixth, common in old songs


def note(step):
    """Frequency of a step of the scale; step 0 is D, 7 the D above it."""
    return D * 2 ** ((SCALE[step % 7] + 12 * (step // 7)) / 12)


def strum(steps, gap, rng, t=1.3, bright=0.6):
    x = np.zeros(int((t + gap * len(steps)) * RATE))
    for i, step in enumerate(steps):
        put(x, pluck(note(step), t, rng, bright), i * gap, 0.8)
    return room(x, 0.9, 0.2, rng)


def order(rng):
    return strum([rng.integers(7, 12)], 0.05, rng, 0.4, 0.3)


def click(rng):
    return knock(780, 0.008, 0.07, rng, 3000)


def refuse(rng):
    x = np.zeros(int(0.36 * RATE))
    put(x, knock(150, 0.03, 0.18, rng, 900), 0)
    put(x, knock(130, 0.03, 0.18, rng, 900), 0.13)
    return x


def ready(rng):
    return strum([7, 9, 11], 0.09, rng)


def built(rng):
    x = strum([4, 7, 8, 11], 0.11, rng)
    put(x, hammer(rng), 0.0, 0.5)
    return x


def promote(rng):
    x = strum([7, 9, 11, 14, 16], 0.08, rng, 1.6, 0.8)
    put(x, room(pipe(note(18), 0.7, rng, 0.25), 0.9, 0.3, rng), 0.42)
    return x


def milk(rng):
    x = np.zeros(int(0.4 * RATE))
    for i, freq in enumerate([620, 820, 740]):
        s = seconds(0.14)
        drop = np.sin(2 * np.pi * np.cumsum(freq * (1 + 0.7 * s / 0.14)) / RATE) * decay(0.14, 0.025)
        put(x, fade(drop, 0.002), i * 0.085, 0.8 - 0.2 * i)
    return x


def honey(rng):
    return strum([4, 6], 0.07, rng, 0.9, 0.2)


def alarm(rng):
    """Somebody beats an iron bar on a rope."""
    x = np.zeros(int(1.9 * RATE))
    for i in range(3):
        t = 1.2
        s = seconds(t)
        bar = sum(a * np.sin(2 * np.pi * 587 * k * s) * decay(t, h) for k, a, h in [(1, 1, 0.16), (2.76, 0.7, 0.09), (5.4, 0.35, 0.04)])
        put(x, fade(bar, 0.001, 0.2), i * 0.24, 0.7)
    return x


def war_horn(rng):
    x = np.zeros(int(3.0 * RATE))
    put(x, horn(note(0) * 0.75, 0.9, rng), 0)
    put(x, horn(note(0), 1.9, rng), 0.8)
    return room(x, 1.8, 0.4, rng)


def moo(rng):
    t = rng.uniform(1.0, 1.5)
    s = seconds(t)
    way = s / t
    tone = rng.uniform(105, 125) * (0.82 + 0.3 * np.sin(np.pi * np.clip(way * 1.15, 0, 1)) ** 0.8)
    phase = np.cumsum(tone * (1 + 0.012 * band(noise(t, rng), 0, 14) / 0.03)) / RATE
    buzz = (phase % 1.0) * -2 + 1
    closed = band(buzz, 60, 330)
    open_mouth = band(buzz, 380, 800) + 0.35 * band(buzz, 1500, 2300)
    mouth = np.sin(np.pi * np.clip((way - 0.12) / 0.8, 0, 1)) ** 1.5
    x = norm(closed, 0.8) + norm(open_mouth, 0.7) * mouth
    shape = np.clip(s / 0.14, 0, 1) * np.clip((t - s) / 0.3, 0, 1)
    return room(x * shape, 0.6, 0.15, rng, 2500)


def victory(rng):
    x = np.zeros(int(7.0 * RATE))
    for i, steps in enumerate([[0, 4, 7], [3, 7, 10], [4, 8, 11], [0, 7, 11, 14]]):
        for k, step in enumerate(steps):
            put(x, pluck(note(step), 2.5, rng, 0.7), i * 0.6 + k * 0.04, 0.6)
        put(x, drum(78, 0.6, rng), i * 0.6, 0.7)
        put(x, drum(96, 0.4, rng), i * 0.6 + 0.3, 0.4)
    for at, step, t in [(0, 11, 0.55), (0.6, 12, 0.3), (0.9, 13, 0.3), (1.2, 14, 0.55), (1.8, 16, 0.35), (2.1, 14, 1.6)]:
        put(x, pipe(note(step), t, rng, 0.3), at)
    put(x, horn(note(0), 1.8, rng), 1.8, 0.25)
    return room(x[: int(5.4 * RATE)], 1.6, 0.35, rng)


def defeat(rng):
    x = np.zeros(int(6.0 * RATE))
    for i, step in enumerate([11, 9, 8, 7, 4, 2, 0]):
        put(x, pluck(note(step), 3.0, rng, 0.3), i * 0.55, 0.7)
    put(x, horn(note(0) / 2, 3.2, rng), 0.2, 0.22)
    put(x, drum(62, 1.0, rng, 0.2), 3.3, 0.8)
    return room(x, 2.0, 0.45, rng)


def meadow(rng):
    """Wind over the grass with a few birds; the end runs into the beginning."""
    t = 26.0
    over = 2.0
    s = seconds(t + over)
    gusts = 0.55 + 0.45 * np.sin(2 * np.pi * s / 13) * np.sin(2 * np.pi * s / 8.67 + 1)
    x = norm(band(noise(t + over, rng), 180, 900) * gusts, 0.16)
    for _ in range(9):
        at = rng.uniform(0.5, t - 1.5)
        base = rng.uniform(2400, 3900)
        loud = rng.uniform(0.02, 0.06)
        for k in range(rng.integers(2, 6)):
            d = rng.uniform(0.05, 0.12)
            q = seconds(d)
            chirp = np.sin(2 * np.pi * np.cumsum(base * (1 + rng.uniform(-0.25, 0.3) * q / d)) / RATE) * np.sin(np.pi * q / d) ** 2
            put(x, chirp, at + k * rng.uniform(0.11, 0.16), loud)
    n, m = int(t * RATE), int(over * RATE)
    ramp = np.linspace(0, 1, m)
    x[:m] = x[:m] * ramp + x[n : n + m] * (1 - ramp)
    return x[:n]


# --- music -------------------------------------------------------------------------------------

def tune(rng, chords, bars_of, beat, rhythm):
    """A melody that walks along the scale and rests on notes of the chord. Bars come back, so
    that the ear finds a song in it: `bars_of` says which bar is heard when."""
    known = {}
    out = []
    at = 0.0
    here = 11
    for i, bar in enumerate(bars_of):
        chord = chords[i % len(chords)]
        if bar not in known:
            line = []
            pattern = rhythm[rng.integers(len(rhythm))]
            for k, length in enumerate(pattern):
                if k in (0, len(pattern) - 1):  # the strong places belong to the chord
                    goals = [c + 7 * o for c in chord for o in (1, 2) if 8 <= c + 7 * o <= 17]
                    here = min(goals, key=lambda g: abs(g - here) + rng.uniform(0, 1.2))
                else:
                    here = int(np.clip(here + rng.choice([-2, -1, -1, 1, 1, 2]), 7, 17))
                line.append((here, length))
            known[bar] = line
        t = at
        for step, length in known[bar]:
            out.append((t, step, length * beat))
            t += length * beat
        at += sum(l for _, l in known[bar]) * beat
    return out


def village_song(seed, beat, chords, bars_of, rhythm, accompany, with_pipe):
    rng = np.random.default_rng(seed)
    beats = sum(rhythm[0])
    bar = beats * beat
    total = bar * len(bars_of)
    x = np.zeros(int((total + 3) * RATE))
    melody = tune(rng, chords, bars_of, beat, rhythm)
    pause = {i for i in range(len(bars_of)) if bars_of[i] == "-"}
    for t, step, length in melody:
        i = int(t / bar + 1e-6)
        if i in pause:
            continue
        t += rng.normal(0, 0.006)
        if with_pipe(i):
            put(x, pipe(note(step), length * 0.96, rng, 0.22), max(0, t))
        else:
            put(x, pluck(note(step), min(2.4, length + 1.2), rng, 0.65), max(0, t), 0.62)
            if length >= 2 * beat:
                put(x, pluck(note(step - 2), 2.0, rng, 0.4), max(0, t) + 0.02, 0.25)
    for i in range(len(bars_of)):
        chord = chords[i % len(chords)]
        for when, which, loud in accompany:
            step = chord[which % 3] + 7 * (which // 3)
            put(x, pluck(note(step), 2.2, rng, 0.35), i * bar + when * beat + rng.normal(0, 0.005) + 0.01, loud)
        if i % 2 == 0:
            put(x, band(pipe(note(chord[0]) / 2, bar * 2, rng, 0.10), 40, 500), i * bar)
    return room(x, 1.8, 0.3, rng)


# Chords as steps of the scale: 0 = D minor, 3 = G major, 4 = A minor, 5 = B, 6 = C major.
Dm, F, G, Am, C = [0, 2, 4], [2, 4, 6], [3, 5, 7], [4, 6, 8], [-1, 1, 3]


def song_meadow(_):
    """Three beats in a bar, gusli and pipe by turns."""
    return village_song(11, 0.42, [Dm, C, Dm, G, F, C, G, Dm], list("--abacab" "deabdfac" "--ghgigh" "acabdeac" "abg-hidf" "acabacab"), [[1, 1, 1], [2, 1], [1.5, 0.5, 1], [1, 0.5, 0.5, 1]],
                        [(0, 0, 0.55), (1, 1, 0.32), (1.5, 2, 0.26), (2, 3, 0.3)], lambda i: 8 <= i < 16 or 32 <= i < 36)


def song_evening(_):
    """Slower, four beats, mostly the gusli alone."""
    return village_song(23, 0.52, [Dm, Am, G, Dm, F, C, Am, Dm], list("-abacdab" "cdefabac" "ghgi-hab" "cdabacab"), [[2, 1, 1], [1, 1, 2], [1.5, 0.5, 2], [1, 1, 1, 1]],
                        [(0, 0, 0.5), (0.5, 2, 0.22), (1, 3, 0.3), (2, 1, 0.34), (3, 2, 0.26)], lambda i: i in (4, 5, 6, 7, 16, 17, 18, 19, 28, 29))


def song_war(_):
    """Drums, a low string that does not rest, and a horn far away."""
    rng = np.random.default_rng(31)
    beat = 0.36
    bars = 40
    bar = 4 * beat
    x = np.zeros(int((bars * bar + 3) * RATE))
    chords = [Dm, Dm, C, Dm, F, C, Am, Dm]
    for i in range(bars):
        chord = chords[i % 8]
        for when, loud, freq in [(0, 1.0, 66), (0.75, 0.5, 88), (1.5, 0.75, 72), (2, 0.55, 88), (2.75, 0.6, 72), (3.25, 0.45, 96), (3.5, 0.5, 96)]:
            if i >= 2 or when in (0, 2):
                put(x, drum(freq * rng.uniform(0.98, 1.02), 0.6, rng), i * bar + when * beat + rng.normal(0, 0.004) + 0.01, loud * 0.8)
        if i >= 2:
            for k in range(8):
                step = chord[[0, 0, 2, 0, 1, 0, 2, 1][k]]
                put(x, pluck(note(step), 0.6, rng, 0.75, 0.25), i * bar + k * beat / 2 + 0.01, 0.42 if k % 2 else 0.55)
        if i >= 4 and i % 4 == 0:
            put(x, horn(note(chord[0]) / 2, bar * 1.7, rng), i * bar, 0.16)
    for t, step, length in tune(rng, chords, list("abacdeac"), beat, [[1, 1, 1, 1], [2, 1, 1], [1.5, 0.5, 2]]):
        put(x, pluck(note(step), 1.4, rng, 0.8), 8 * bar + t, 0.6)
        put(x, pluck(note(step + 2), 1.0, rng, 0.8), 32 * bar + t, 0.4)
        put(x, pluck(note(step), 1.4, rng, 0.8), 32 * bar + t, 0.55)
        put(x, pipe(note(step), length * 0.9, rng, 0.17), 16 * bar + t)
        put(x, pluck(note(step - 7), 1.2, rng, 0.6), 16 * bar + t, 0.4)
    return room(x, 1.5, 0.25, rng)


# name: (maker, how many versions, loudness)
SOUNDS = {
    "clash": (clash, 4, 0.5), "chop": (chop, 3, 0.75), "hammer": (hammer, 3, 0.55), "bow": (bow, 3, 0.55), "arrow": (arrow, 3, 0.55),
    "fall": (fall, 2, 0.7), "trap": (trap, 1, 0.7), "thunder": (thunder, 2, 0.95), "collapse": (collapse, 2, 0.9), "order": (order, 3, 0.4),
    "click": (click, 1, 0.4), "refuse": (refuse, 1, 0.5), "ready": (ready, 1, 0.6), "built": (built, 1, 0.6), "promote": (promote, 1, 0.6),
    "milk": (milk, 1, 0.35), "honey": (honey, 1, 0.4), "alarm": (alarm, 1, 0.6), "war_horn": (war_horn, 1, 0.75), "moo": (moo, 4, 0.55),
    "victory": (victory, 1, 0.8), "defeat": (defeat, 1, 0.8), "meadow": (meadow, 1, 0.3),
    "song_meadow": (song_meadow, 1, 0.7), "song_evening": (song_evening, 1, 0.7), "song_war": (song_war, 1, 0.75),
}


def make(job):
    name, number, count = job
    maker, _, loud = SOUNDS[name]
    x = norm(maker(np.random.default_rng([sum(name.encode()), number])), loud)
    if name != "meadow":
        x = fade(x, 0.0008, min(0.03, len(x) / RATE / 4))
    path = OUT / (f"{name}_{number + 1}.wav" if count > 1 else f"{name}.wav")
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32767).astype("<i2").tobytes())
    return f"{path.name:20} {len(x) / RATE:6.2f} s  loud {20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9):6.1f} dB"


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    names = sys.argv[1:] or list(SOUNDS)
    jobs = [(n, i, SOUNDS[n][1]) for n in names for i in range(SOUNDS[n][1])]
    with ProcessPoolExecutor(8) as pool:
        for line in pool.map(make, jobs):
            print(line)
