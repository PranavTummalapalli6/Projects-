"""Original bansuri phrase in Raga Bhupali over a soft tanpura drone, synthesised from scratch
(no samples, no recordings, so nothing to license). Written for the Flute of Wisdom reveal:
it starts as the golden air enters the flute (clip time 0.5 s) and ends with the clip (6.08 s).

    /Users/pranav_t/anaconda3/bin/python3 Scripts/Audio/make_flute_raga.py out.wav
    afconvert -f m4af -d aac -b 128000 out.wav Bodh/Resources/Animations/flute_raga.m4a
"""
import sys, wave
import numpy as np

SR = 44100
LENGTH = 5.55                      # 6.08 s clip - 0.5 s start, a hair short so it ends inside the clip
SA = 293.66                        # D4: a medium bansuri's Sa
RATIO = {"S": 1, "R": 9/8, "G": 5/4, "P": 3/2, "D": 5/3, "S'": 2, ".D": 5/6, ".P": 3/4}
rng = np.random.default_rng(7)

# (swara, seconds, grace note before it or None). Bhupali: S R G P D, an evening raga.
PHRASE = [
    ("G", 0.85, "R"),   # rises out of the breath with a meend from Re
    ("P", 0.40, None),
    ("D", 0.40, None),
    ("S'", 0.90, "D"),  # the high Sa, held, vibrato
    ("D", 0.32, None),
    ("P", 0.32, None),
    ("G", 0.52, "P"),   # glide down
    ("R", 0.34, None),
    ("S", 1.50, "R"),   # home, fading out
]
assert abs(sum(d for _, d, _ in PHRASE) - LENGTH) < 0.02

n = int(LENGTH * SR)
t = np.arange(n) / SR

# Pitch curve (log Hz) with short glides between notes and quick grace notes.
logf = np.zeros(n)
cursor = 0
prev = np.log(SA * RATIO["R"])
for sw, dur, grace in PHRASE:
    a, b = cursor, min(n, cursor + int(dur * SR))
    target = np.log(SA * RATIO[sw])
    seg = np.full(b - a, target)
    if grace:
        g = np.log(SA * RATIO[grace]); k = int(0.07 * SR)
        seg[:k] = g
        start = g
        glide_from = k
    else:
        start = prev; glide_from = 0
    gl = int(0.06 * SR)
    ramp = np.linspace(0, 1, gl)
    ramp = ramp * ramp * (3 - 2 * ramp)
    seg[glide_from:glide_from + gl] = start + (target - start) * ramp[: len(seg[glide_from:glide_from + gl])]
    # Vibrato that grows on held notes.
    tt = np.arange(b - a) / SR
    depth = 0.006 * np.clip((tt - 0.25) / 0.4, 0, 1)
    seg += depth * np.sin(2 * np.pi * 5.3 * tt)
    logf[a:b] = seg
    prev = target
    cursor = b
logf[cursor:] = prev
freq = np.exp(logf)
phase = 2 * np.pi * np.cumsum(freq) / SR

# Breath envelope: gentle swell in, small dips at note changes, long fade at the end.
env = np.ones(n)
env *= np.clip(t / 0.18, 0, 1) ** 1.5
fade = 1.1
env *= np.clip((LENGTH - t) / fade, 0, 1) ** 1.6
cursor = 0
for sw, dur, grace in PHRASE[:-1]:
    cursor += int(dur * SR)
    k = np.arange(n) - cursor
    env *= 1 - 0.18 * np.exp(-(k / (0.025 * SR)) ** 2)
env *= 1 + 0.04 * np.sin(2 * np.pi * 0.7 * t)

flute = (np.sin(phase) + 0.22 * np.sin(2 * phase) + 0.10 * np.sin(3 * phase) + 0.04 * np.sin(4 * phase))
# Breath noise, shaped by the same envelope and lightly band-limited.
noise = rng.standard_normal(n)
noise = np.convolve(noise, np.ones(12) / 12, mode="same") - np.convolve(noise, np.ones(90) / 90, mode="same")
flute = flute * env * 0.5 + noise * env * 0.05

# Tanpura: Pa, Sa, Sa, low Sa plucked in a slow cycle, very soft.
def pluck(f0, start, length=2.4):
    out = np.zeros(n)
    a = int(start * SR)
    if a >= n: return out
    tt = np.arange(min(n - a, int(length * SR))) / SR
    tone = sum((0.9 ** h) * np.sin(2 * np.pi * f0 * h * tt * (1 + 0.0004 * h)) for h in range(1, 12))
    out[a:a + len(tt)] = tone * np.exp(-tt / 1.3) * np.clip(tt / 0.01, 0, 1)
    return out
drone = np.zeros(n)
lowSa = SA / 2
for i, (f0, at) in enumerate([(lowSa * 3 / 4, 0.0), (lowSa, 0.7), (lowSa, 1.4), (lowSa / 2, 2.1),
                              (lowSa * 3 / 4, 2.8), (lowSa, 3.5), (lowSa, 4.2), (lowSa / 2, 4.9)]):
    drone += pluck(f0, at)
drone *= 0.035 * np.clip((LENGTH - t) / 1.2, 0, 1) * np.clip(t / 0.3, 0, 1)

dry = flute + drone

# Small hall: exponentially decaying noise impulse response, a little different per side.
def hall(x, seed):
    r = np.random.default_rng(seed)
    L = int(1.2 * SR)
    ir = r.standard_normal(L) * np.exp(-np.arange(L) / (0.32 * SR))
    ir[0] = 0
    ir /= np.sqrt((ir ** 2).sum())
    wet = np.fft.irfft(np.fft.rfft(x, 2 * n + L) * np.fft.rfft(ir, 2 * n + L))[:n]
    return x * 0.8 + wet * 0.35
left, right = hall(dry, 1), hall(dry, 2)
# Make sure the tail is silent at the very end.
tail = np.clip((LENGTH - t) / 0.25, 0, 1)
stereo = np.stack([left * tail, right * tail], axis=1)
stereo /= np.abs(stereo).max() / 0.7   # peak about -3 dB

out = sys.argv[1] if len(sys.argv) > 1 else "flute_raga.wav"
with wave.open(out, "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((stereo * 32767).astype("<i2").tobytes())
print("wrote", out, f"{LENGTH:.2f} s")
