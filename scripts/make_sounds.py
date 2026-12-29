#!/usr/bin/env python3
"""Makes app/sounds/*.wav: short, soft wooden notes. Standard library only."""
import math, struct, wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "app/sounds"


def note(freq, length, decay, level=0.5):
    n = int(RATE * length)
    for i in range(n):
        t = i / RATE
        body = math.sin(2 * math.pi * freq * t) + 0.25 * math.sin(2 * math.pi * freq * 3.9 * t) * math.exp(-t * decay * 3)
        yield level * body * min(1, t / 0.002) * math.exp(-t * decay) * min(1, (n - i) / 200)


def save(name, *parts):
    total = max(int(at * RATE) + int(p[1] * RATE) for at, p in parts)
    mix = [0.0] * total
    for at, p in parts:
        for i, v in enumerate(note(*p)):
            mix[int(at * RATE) + i] += v
    OUT.mkdir(exist_ok=True)
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 30000)) for v in mix))


save("move.wav", (0, (880, 0.07, 60, 0.4)))
save("pick.wav", (0, (659, 0.2, 22, 0.45)), (0.07, (988, 0.32, 14, 0.45)))
save("back.wav", (0, (659, 0.14, 30, 0.4)), (0.06, (494, 0.24, 20, 0.4)))
