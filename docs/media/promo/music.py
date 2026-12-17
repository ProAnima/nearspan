"""The sound of the promo video, made from nothing but numbers.

    python docs/media/promo/music.py <out.wav>

A calm 96 BPM piece in C for the 46 seconds of scene.html: a pad, a plucked arpeggio,
a soft bass and kick, and quiet interface sounds placed on the moments of the picture
(the connect button, the failing route, typing, the outro). Every random choice is
seeded, so the same file comes out every time. Needs numpy and scipy.
"""

import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, fftconvolve, istft, sosfilt, stft

SR = 48000
DUR = 46.0
N = int(SR * DUR)
BEAT = 60 / 96
BAR = 4 * BEAT
GRID = 41.9 - 15 * BAR  # bar lines fall so that the outro lands on one
rng = np.random.default_rng(20261217)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def at(t):
    return int(round(t * SR))


def add(bus, start, sig, pan=0.0, gain=1.0):
    """Mixes a mono or stereo signal into a stereo bus at `start` seconds."""
    i = at(start)
    if i >= N:
        return
    if sig.ndim == 1:
        left, right = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        sig = np.stack([sig * left, sig * right], axis=1)
    j = min(N, i + len(sig))
    bus[i:j] += sig[: j - i] * gain


def env(n, a, r, hold=None):
    """Attack, sustain, release envelope over n samples (a, r in seconds)."""
    e = np.ones(n)
    na, nr = max(1, at(a)), max(1, at(r))
    e[:na] = np.linspace(0, 1, na) ** 2
    if nr < n:
        e[n - nr:] *= np.linspace(1, 0, nr) ** 2
    return e


def table(cutoff, f0, size=4096):
    """One period of a soft saw: harmonics 1/k, rolled off above `cutoff` Hz."""
    ph = np.arange(size) / size * 2 * np.pi
    w = np.zeros(size)
    for k in range(1, 40):
        if k * f0 > 9000:
            break
        w += np.sin(k * ph) / k / (1 + (k * f0 / cutoff) ** 4)
    return w / np.max(np.abs(w))


def osc(wave, f, n, phase=0.0):
    idx = (phase + np.arange(n) * f / SR) % 1.0 * len(wave)
    return wave[idx.astype(np.int64)]


# Chords: pad notes and the bass root, in MIDI.
CH = {
    'Am9': ([57, 60, 64, 67, 71], 45),
    'F': ([53, 57, 60, 64, 67], 41),
    'G': ([55, 59, 62, 69], 43),
    'Am': ([57, 60, 64, 71], 45),
    'Em': ([52, 55, 59, 62, 66], 40),
    'Dm': ([50, 53, 57, 60, 64], 38),
    'C': ([48, 55, 60, 64, 67, 71, 74], 36),
}
SEQ = ['F', 'G', 'Am', 'Em'] * 3 + ['F', 'Dm', 'G']  # 15 bars from GRID; the outro is C

pad = np.zeros((N, 2))
arp = np.zeros((N, 2))
low = np.zeros((N, 2))
drums = np.zeros((N, 2))
sfx = np.zeros((N, 2))


def pad_chord(name, t0, length, cutoff, gain):
    notes, _ = CH[name]
    n = at(length + 1.6)
    e = env(n, 0.9, 1.6)
    for m in notes:
        f = hz(m)
        w = table(cutoff, f)
        for det, pan in ((-7, -0.6), (0, 0.0), (7, 0.6)):
            ff = f * 2 ** (det / 1200)
            sig = osc(w, ff, n, rng.random())
            add(pad, t0, sig * e, pan, gain / len(notes))


# Intro: one long chord that opens slowly.
pad_chord('Am9', 0.0, GRID + 0.2, 700, 0.9)
for i, name in enumerate(SEQ):
    t0 = GRID + i * BAR
    cutoff = 1100 if t0 < 11.9 else 1500 if t0 < 31.4 else 2100
    pad_chord(name, t0, BAR, cutoff, 0.85)
pad_chord('C', 41.9, 4.1, 2600, 1.0)


def pluck(f, n_sec=0.5):
    n = at(n_sec)
    t = np.arange(n) / SR
    sig = (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) + 0.12 * np.sin(6 * np.pi * f * t))
    return sig * np.exp(-t * 9) * np.minimum(1, t * 400)


# Arpeggio: sixteenth notes over the chord, an octave up, from the bar the window comes in.
PATTERN = [0, 2, 1, 3, 2, 1, 3, 1, 0, 2, 1, 3, 2, 3, 1, 2]
for i, name in enumerate(SEQ):
    t0 = GRID + i * BAR
    notes = sorted(CH[name][0])[:4]
    for s in range(16):
        t = t0 + s * BEAT / 4
        lvl = min(1.0, max(0.0, (t - GRID) / 2.0)) * (0.55 if t < 11.9 else 0.75)
        if 36.9 <= t < 39.4:
            lvl *= 0.6  # the quiet bar before the build
        vel = 0.75 + 0.25 * (s % 4 == 0) + rng.uniform(-0.08, 0.08)
        add(arp, t, pluck(hz(notes[PATTERN[s]] + 12)), pan=0.45 * (1 if s % 2 else -1), gain=0.16 * vel * lvl)
# The last arpeggio rings out on C, slowing down.
for s, m in enumerate([72, 76, 79, 83, 86]):
    add(arp, 41.9 + s * BEAT / 2, pluck(hz(m), 1.2), pan=0.3 * (1 if s % 2 else -1), gain=0.13)

# A ping-pong echo on the arpeggio (dotted eighth).
d = at(BEAT * 0.75)
echo = np.zeros_like(arp)
src = arp.copy()
for k in range(1, 6):
    g = 0.38 ** k
    sh = src[:-d * k] if d * k < N else None
    if sh is None:
        break
    side = (k % 2)
    echo[d * k:, side] += (sh[:, 0] + sh[:, 1]) * 0.5 * g
arp += echo * 0.8


# Bass and kick from the failover scene on.
def kick():
    n = at(0.45)
    t = np.arange(n) / SR
    f = 46 + 80 * np.exp(-t * 32)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t * 7.5) * np.minimum(1, t * 2000)


duck = np.ones(N)
K = kick()
for b in range(int((41.9 - 11.9) / BEAT)):
    t = 11.9 + b * BEAT
    if 36.9 <= t < 39.4:
        continue
    add(drums, t, K, gain=0.55)
    i = at(t)
    dn = at(0.3)
    seg = 1 - 0.35 * np.exp(-np.arange(dn) / SR * 12)
    duck[i:i + dn] = np.minimum(duck[i:i + dn], seg[: len(duck[i:i + dn])])

for i, name in enumerate(SEQ):
    t0 = GRID + i * BAR
    if t0 < 11.9 - 1e-6:
        continue
    root = hz(CH[name][1])
    for e8 in range(8):
        t = t0 + e8 * BEAT / 2
        if 36.9 <= t < 39.4 and e8 % 4:
            continue
        n = at(BEAT / 2 * 0.95)
        tt = np.arange(n) / SR
        sig = np.sin(2 * np.pi * root * tt) + 0.25 * np.sin(4 * np.pi * root * tt)
        sig *= np.minimum(1, tt * 300) * np.exp(-tt * 3) * np.minimum(1, (n - np.arange(n)) / 400)
        add(low, t, sig, gain=0.32 * (1.0 if e8 % 2 == 0 else 0.7))
# The outro's root.
n = at(4.0)
tt = np.arange(n) / SR
add(low, 41.9, np.sin(2 * np.pi * hz(36) * tt) * np.exp(-tt * 0.9) * np.minimum(1, tt * 200), gain=0.42)

hp = butter(2, 6500, 'highpass', fs=SR, output='sos')
for b in range(int((41.9 - 19.4) / (BEAT / 2))):
    t = 19.4 + b * BEAT / 2
    if 36.9 <= t < 39.4:
        continue
    n = at(0.06)
    hat = sosfilt(hp, rng.standard_normal(n)) * np.exp(-np.arange(n) / SR * 70)
    add(drums, t, hat, pan=0.25, gain=0.05 * (1.0 if b % 2 else 0.45))


# Interface sounds.
def bell(f, length=2.5):
    n = at(length)
    t = np.arange(n) / SR
    mod = np.sin(2 * np.pi * f * 3.5 * t) * 1.6 * np.exp(-t * 3)
    return np.sin(2 * np.pi * f * t + mod) * np.exp(-t * 2.2) * np.minimum(1, t * 800)


def blip(f, length=0.18):
    n = at(length)
    t = np.arange(n) / SR
    return np.sin(2 * np.pi * f * t) * np.exp(-t * 28) * np.minimum(1, t * 3000)


def click():
    n = at(0.03)
    t = np.arange(n) / SR
    return (sosfilt(butter(2, 2500, 'highpass', fs=SR, output='sos'), rng.standard_normal(n)) * np.exp(-t * 260)
            + 0.6 * np.sin(2 * np.pi * 1800 * t) * np.exp(-t * 180))


def whoosh(length, rise=0.6, lo=300, hi=5000):
    """Noise whose band sweeps up and back: a soft pass of air."""
    n = at(length)
    x = rng.standard_normal(n)
    f, _, Z = stft(x, fs=SR, nperseg=1024)
    frames = Z.shape[1]
    pos = np.linspace(0, 1, frames)
    centre = lo * (hi / lo) ** np.clip(np.where(pos < rise, pos / rise, 1 - (pos - rise) / (1 - rise)), 0, 1)
    mask = np.exp(-((np.log(f[:, None] + 1) - np.log(centre[None, :])) ** 2) / 0.35)
    _, y = istft(Z * mask, fs=SR, nperseg=1024)
    y = y[:n]
    e = np.where(np.arange(n) < n * rise, (np.arange(n) / (n * rise)) ** 2,
                 (1 - (np.arange(n) - n * rise) / (n * (1 - rise))) ** 1.5)
    return y * e / (np.max(np.abs(y)) + 1e-9)


add(sfx, 0.25, bell(hz(88), 3.0), pan=-0.1, gain=0.11)   # the mark appears
add(sfx, 0.95, bell(hz(95), 2.5), pan=0.15, gain=0.06)
add(sfx, 3.25, bell(hz(100), 2.0), pan=0.2, gain=0.045)  # the tagline
for t, g in ((4.7, 0.16), (31.2, 0.16), (36.6, 0.14)):    # the window comes in, the scene changes
    add(sfx, t, whoosh(1.1), pan=0, gain=g)
add(sfx, 7.7, click(), gain=0.18)                          # the connect button
add(sfx, 7.85, blip(hz(79)), pan=-0.2, gain=0.10)
add(sfx, 7.98, blip(hz(84)), pan=0.2, gain=0.10)
add(sfx, 12.5, blip(hz(64), 0.3), gain=0.10)                # the primary route stops answering
add(sfx, 12.68, blip(hz(60), 0.35), gain=0.10)
add(sfx, 14.0, blip(hz(79)), pan=-0.2, gain=0.10)           # the backup takes over
add(sfx, 14.13, blip(hz(86)), pan=0.2, gain=0.10)
add(sfx, 20.4, click(), gain=0.16)                          # home-pc, Connect
add(sfx, 20.55, blip(hz(84)), gain=0.08)
add(sfx, 26.65, click(), gain=0.14)                         # the field takes focus
text = 'bank.example.com, ads.example.net'
for k in range(len(text)):
    t = 26.9 + (k + 0.5) * 1.4 / len(text)
    add(sfx, t, click(), pan=rng.uniform(-0.2, 0.2), gain=0.05 * rng.uniform(0.6, 1.0))
add(sfx, 29.6, blip(hz(79)), pan=-0.2, gain=0.10)           # the rules
add(sfx, 29.73, blip(hz(84)), pan=0.2, gain=0.10)
add(sfx, 29.86, blip(hz(88)), gain=0.08)

# The build into the outro and the outro itself.
n = at(2.5)
riser = whoosh(2.5, rise=0.98, lo=200, hi=7000)
add(sfx, 39.4, riser, gain=0.12)
add(drums, 41.9, kick(), gain=0.7)
n = at(3.5)
tt = np.arange(n) / SR
crash = sosfilt(butter(2, [800, 9000], 'bandpass', fs=SR, output='sos'), rng.standard_normal(n)) * np.exp(-tt * 1.6)
add(sfx, 41.9, crash, gain=0.05)
add(sfx, 41.95, bell(hz(91), 4.0), pan=-0.15, gain=0.08)
add(sfx, 42.3, bell(hz(98), 3.5), pan=0.15, gain=0.05)

# Mix: the pad and the bass make room for the kick; a shared hall reverb.
pad *= duck[:, None]
low *= duck[:, None] ** 0.5
dry = pad * 0.55 + arp * 0.9 + low * 0.9 + drums * 0.8 + sfx * 1.0
send = pad * 0.5 + arp * 0.6 + sfx * 0.7

ir_n = at(2.6)
tt = np.arange(ir_n) / SR
ir = rng.standard_normal((ir_n, 2)) * np.exp(-tt * 2.4)[:, None]
ir = sosfilt(butter(1, 5000, 'lowpass', fs=SR, output='sos'), ir, axis=0)
ir /= np.sqrt(np.sum(ir ** 2, axis=0))
wet = np.stack([fftconvolve(send[:, c], ir[:, c])[:N] for c in range(2)], axis=1)
mix = dry + wet * 0.45

# Low cut, level, a soft limiter and the fades.
mix = sosfilt(butter(2, 30, 'highpass', fs=SR, output='sos'), mix, axis=0)
rms = np.sqrt(np.mean(mix[at(12):at(40)] ** 2))
mix *= 10 ** (-17 / 20) / rms
mix = np.tanh(mix * 1.1) / 1.1
mix *= 10 ** (-1 / 20) / np.max(np.abs(mix))
fade_in, fade_out = at(0.08), at(2.2)
mix[:fade_in] *= np.linspace(0, 1, fade_in)[:, None]
mix[-fade_out:] *= (np.linspace(1, 0, fade_out) ** 2)[:, None]

wavfile.write(sys.argv[1], SR, (mix * 32767).astype(np.int16))
print(f'{sys.argv[1]}: {DUR:.0f} s, peak {20 * np.log10(np.max(np.abs(mix))):.1f} dBFS, '
      f'rms {20 * np.log10(np.sqrt(np.mean(mix ** 2))):.1f} dBFS')
