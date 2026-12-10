"""Writes assets/sounds/photo_<name>.wav: the eight short sounds a photo
clip can make (lib/domain/photo_sound.dart). Made from sine waves and
noise here, so the app needs no licensed sound. Each is under a second,
so it fits even a short photo clip.

Run from the repository root: python3 tool/make_photo_sounds.py
"""
import math
import random
import struct
import wave

RATE = 44100


def samples(length):
    """The times of every sample in [length] seconds."""
    return [i / RATE for i in range(int(length * RATE))]


def bell(t, freq, decay):
    """A struck bell: the note plus two quieter, faster-fading overtones."""
    return math.exp(-t * decay) * (
        math.sin(2 * math.pi * freq * t)
        + 0.4 * math.sin(2 * math.pi * freq * 2.76 * t) * math.exp(-t * decay)
        + 0.2 * math.sin(2 * math.pi * freq * 5.4 * t) * math.exp(-t * decay * 2))


def whoosh():
    """Noise that swells and fades while its brightness sweeps up and down:
    air rushing past."""
    out, low, length = [], 0.0, 0.42
    for t in samples(length):
        shape = math.sin(math.pi * t / length) ** 2
        # A one-pole low-pass whose opening follows the swell.
        open_ = 0.02 + 0.25 * shape
        low += open_ * ((random.random() * 2 - 1) - low)
        out.append(shape * low)
    return out


def pop():
    """A quick drop in pitch with a tiny snap: a bubble bursting."""
    out, phase = [], 0.0
    for t in samples(0.12):
        phase += 2 * math.pi * (300 + 700 * math.exp(-t * 60)) / RATE
        snap = 0.3 * (random.random() * 2 - 1) * math.exp(-t * 400)
        out.append(math.exp(-t * 35) * math.sin(phase) + snap)
    return out


def boing():
    """A low note that wobbles fast and settles: a spring."""
    out, phase = [], 0.0
    for t in samples(0.6):
        freq = 170 * (1 + 0.45 * math.sin(2 * math.pi * 11 * t) * math.exp(-t * 4))
        phase += 2 * math.pi * freq / RATE
        tone = math.sin(phase) + 0.3 * math.sin(2 * phase)
        out.append(math.exp(-t * 4.5) * tone)
    return out


def ding():
    """One bright bell note."""
    return [bell(t, 1320, 5) for t in samples(0.8)]


def click():
    """A very short tick, like a camera's shutter button."""
    out = []
    for t in samples(0.05):
        tick = 0.6 * (random.random() * 2 - 1) * math.exp(-t * 900)
        out.append(tick + math.sin(2 * math.pi * 2800 * t) * math.exp(-t * 160))
    return out


def chime():
    """Three bell notes rising quickly, C E G."""
    out = [0.0] * int(0.85 * RATE)
    for start, freq in ((0.0, 1046.5), (0.09, 1318.5), (0.18, 1568.0)):
        offset = int(start * RATE)
        for i, t in enumerate(samples(0.85 - start)):
            out[offset + i] += 0.6 * bell(t, freq, 6)
    return out


def thump():
    """A soft, low knock: something landing."""
    out, phase = [], 0.0
    for t in samples(0.25):
        phase += 2 * math.pi * (70 + 90 * math.exp(-t * 35)) / RATE
        body = math.sin(phase) + 0.4 * math.sin(2 * phase) * math.exp(-t * 20)
        knock = 0.2 * (random.random() * 2 - 1) * math.exp(-t * 250)
        out.append(math.exp(-t * 16) * body + knock)
    return out


def sparkle():
    """A shower of tiny high pings: glitter."""
    length = 0.6
    out = [0.0] * int(length * RATE)
    for n in range(14):
        start = n * 0.032 + random.random() * 0.01
        freq = random.choice((2637, 3136, 3520, 3951, 4699))
        offset = int(start * RATE)
        for i, t in enumerate(samples(min(0.25, length - start))):
            out[offset + i] += (
                (1 - n / 18) * math.sin(2 * math.pi * freq * t) * math.exp(-t * 28))
    return out


def write(name, mix):
    """Saves [mix] as a mono 16-bit WAV, faded in over 2 ms so it doesn't
    click, its loudest point at 85 % of full scale."""
    mix = [v * min(1.0, i / (0.002 * RATE)) for i, v in enumerate(mix)]
    peak = max(abs(v) for v in mix)
    with wave.open(f'assets/sounds/photo_{name}.wav', 'wb') as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(b''.join(
            struct.pack('<h', int(v / peak * 0.85 * 32767)) for v in mix))


def main():
    random.seed(11)
    for make in (whoosh, pop, boing, ding, click, chime, thump, sparkle):
        write(make.__name__, make())


if __name__ == '__main__':
    main()
