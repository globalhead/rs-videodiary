"""Writes assets/sounds/beat_<name>.wav: the eight percussion hits a movie's
beat can use (BeatSound in lib/domain/movie.dart). Made from sine waves
and noise here, so the app needs no licensed sound. Each has some body
in the middle frequencies, so it's heard on a phone's small speaker too.

Run from the repository root: python3 tool/make_beat_sounds.py
"""
import math
import random
import struct
import wave

RATE = 44100


def samples(length):
    """The times of every sample in [length] seconds."""
    return [i / RATE for i in range(int(length * RATE))]


def noise():
    return random.random() * 2 - 1


class HighPass:
    """Keeps the hiss and drops the rumble, for cymbals and claps."""

    def __init__(self, amount):
        self.amount, self.last_in, self.last_out = amount, 0.0, 0.0

    def __call__(self, value):
        self.last_out = self.amount * (self.last_out + value - self.last_in)
        self.last_in = value
        return self.last_out


def kick():
    """A kick with a tom-like body and a short snap on top."""
    out, phase = [], 0.0
    for t in samples(0.32):
        phase += 2 * math.pi * (55 + 135 * math.exp(-t * 28)) / RATE
        body = math.sin(phase) * math.exp(-t * 11)
        over = 0.35 * math.sin(2 * phase) * math.exp(-t * 18)
        snap = 0.25 * noise() * math.exp(-t * 180)
        out.append(body + over + snap)
    return out


def snare():
    """A short drum note under a burst of rattling noise."""
    out, high = [], HighPass(0.9)
    for t in samples(0.25):
        drum = math.sin(2 * math.pi * 185 * t) * math.exp(-t * 30)
        rattle = 0.9 * high(noise()) * math.exp(-t * 18)
        out.append(0.6 * drum + rattle)
    return out


def clap():
    """Three quick bursts of noise and a short tail: hands clapping."""
    out, high = [], HighPass(0.85)
    for t in samples(0.22):
        bursts = sum(math.exp(-(t - s) * 250) for s in (0.0, 0.011, 0.022) if t >= s)
        tail = math.exp(-t * 22) if t >= 0.022 else 0
        out.append(high(noise()) * (bursts + 0.6 * tail))
    return out


def hi_hat():
    """A closed hi-hat: bright hiss with a metallic ring, very short."""
    out, high = [], HighPass(0.97)
    for t in samples(0.09):
        ring = sum(math.sin(2 * math.pi * f * t) for f in (3150, 4430, 5870)) / 3
        out.append((high(noise()) + 0.35 * ring) * math.exp(-t * 55))
    return out


def rimshot():
    """A stick on the drum's rim: a sharp, high crack."""
    out = []
    for t in samples(0.12):
        crack = math.sin(2 * math.pi * 1700 * t) + 0.6 * math.sin(2 * math.pi * 460 * t)
        out.append(crack * math.exp(-t * 60) + 0.5 * noise() * math.exp(-t * 400))
    return out


def wood_block():
    """A hollow knock on wood."""
    out = []
    for t in samples(0.15):
        knock = math.sin(2 * math.pi * 950 * t) + 0.4 * math.sin(2 * math.pi * 2650 * t)
        out.append(knock * math.exp(-t * 38))
    return out


def cowbell():
    """Two clashing notes that ring a little: a cowbell."""
    out = []
    for t in samples(0.35):
        bell = (math.copysign(1, math.sin(2 * math.pi * 562 * t))
                + math.copysign(1, math.sin(2 * math.pi * 845 * t)))
        # A square wave's edges soften as it fades, like the real thing.
        out.append(bell * (0.7 * math.exp(-t * 30) + 0.3 * math.exp(-t * 9)))
    return out


def conga():
    """A hand drum: a round note that bends down slightly."""
    out, phase = [], 0.0
    for t in samples(0.3):
        phase += 2 * math.pi * (330 + 60 * math.exp(-t * 40)) / RATE
        slap = 0.2 * noise() * math.exp(-t * 300)
        out.append(math.sin(phase) * math.exp(-t * 14) + slap)
    return out


def write(name, mix):
    """Saves [mix] as a mono 16-bit WAV, faded in over 2 ms so it doesn't
    click, its loudest point at 85 % of full scale."""
    mix = [v * min(1.0, i / (0.002 * RATE)) for i, v in enumerate(mix)]
    peak = max(abs(v) for v in mix)
    with wave.open(f'assets/sounds/beat_{name}.wav', 'wb') as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(b''.join(
            struct.pack('<h', int(v / peak * 0.85 * 32767)) for v in mix))


def main():
    random.seed(7)
    for name, make in (('kick', kick), ('snare', snare), ('clap', clap),
                       ('hiHat', hi_hat), ('rimshot', rimshot),
                       ('woodBlock', wood_block), ('cowbell', cowbell),
                       ('conga', conga)):
        write(name, make())


if __name__ == '__main__':
    main()
