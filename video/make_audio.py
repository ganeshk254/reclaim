"""Synthesizes the launch-video soundtrack (120 BPM, 20 s) as a 44.1 kHz mono WAV. No dependencies."""
import math, random, struct, sys, wave

SR, DUR, BEAT = 44100, 20.0, 0.5
N = int(SR * DUR)
buf = [0.0] * N
random.seed(7)

def add(start, samples, gain=1.0):
    i0 = int(start * SR)
    for i, v in enumerate(samples):
        if i0 + i >= N: break
        buf[i0 + i] += v * gain

def kick():
    out, ph = [], 0.0
    for i in range(int(0.28 * SR)):
        t = i / SR
        f = 48 + 130 * math.exp(-t * 28)
        ph += 2 * math.pi * f / SR
        out.append(math.sin(ph) * math.exp(-t * 11))
    return out

def hat():
    return [(random.random() * 2 - 1) * math.exp(-i / SR * 70) for i in range(int(0.06 * SR))]

def clap():
    out = []
    for i in range(int(0.22 * SR)):
        t = i / SR
        env = sum(math.exp(-(t - d) * 45) for d in (0, 0.012, 0.024) if t >= d) * 0.5 + math.exp(-t * 14) * 0.5
        out.append((random.random() * 2 - 1) * env)
    return out

def bass(freq, dur):
    return [math.sin(2 * math.pi * freq * i / SR) * min(1, i / 200) * math.exp(-(i / SR) * 3) * 0.9 +
            math.sin(4 * math.pi * freq * i / SR) * 0.15 * math.exp(-(i / SR) * 6) for i in range(int(dur * SR))]

def riser(dur):
    out, ph = [], 0.0
    n = int(dur * SR)
    for i in range(n):
        p = i / n
        ph += 2 * math.pi * (200 + 2600 * p * p) / SR
        out.append((math.sin(ph) * 0.4 + (random.random() * 2 - 1) * 0.35) * p * p)
    return out

def hit(dur=1.4):
    out = []
    for i in range(int(dur * SR)):
        t = i / SR
        out.append(sum(math.sin(2 * math.pi * f * t) for f in (110, 165, 220, 277)) * 0.25 * math.exp(-t * 3) +
                   (random.random() * 2 - 1) * 0.4 * math.exp(-t * 7))
    return out

K, Hh, C = kick(), hat(), clap()
scene_starts = [0, 2.5, 5, 7.5, 10, 12.5, 16.5]
add(0, riser(2.5), 0.35)
for b in range(int(DUR / BEAT)):
    t = b * BEAT
    if t < 19.5: add(t, K, 0.9)
    if t >= 2.5: add(t + BEAT / 2, Hh, 0.25)
    if t >= 5 and b % 2 == 1: add(t, C, 0.45)
    if t >= 7.5 and t < 19: add(t, bass([55, 55, 65.4, 49][b % 4], 0.45), 0.5)
    if t >= 12.5 and t < 16.5: add(t + BEAT / 2, Hh, 0.25)       # busier pitch section
for s in scene_starts[1:]:
    add(s, hit(), 0.55)
add(19.0, hit(1.0), 0.5)

peak = max(abs(x) for x in buf) or 1
fade = int(0.3 * SR)
for i in range(fade): buf[N - 1 - i] *= i / fade
with wave.open(sys.argv[1], "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x / peak * 0.9)) * 32767)) for x in buf))
