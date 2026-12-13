"""Writes assets/sounds/beat_<name>.wav: the sounds a movie's beat is made
of (BeatSound in lib/domain/movie.dart). A heartbeat's two beats, lub and
dub, and a simple techno beat's kick drum and open hi-hat. Made from sine
waves and noise here, so the app needs no licensed sound.

A phone's small speaker plays almost nothing below about 150 Hz, so the
low sounds are driven into soft clipping, which adds the overtones that
let them be heard there too, as a real kick drum is on a phone.

Each file has its own loudness, so the beats are balanced as they are
mixed: the hi-hat and the dub sit under the kick and the lub.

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


class LowPass:
    """A one-pole low-pass: softens noise into a thud."""

    def __init__(self, amount):
        self.amount, self.last = amount, 0.0

    def __call__(self, value):
        self.last += self.amount * (value - self.last)
        return self.last


class HighPass:
    """A one-pole high-pass: keeps a cymbal's sizzle, drops its rumble."""

    def __init__(self, amount):
        self.amount, self.last_in, self.last_out = amount, 0.0, 0.0

    def __call__(self, value):
        self.last_out = self.amount * (self.last_out + value - self.last_in)
        self.last_in = value
        return self.last_out


def heart(low, high, length, decay, drive):
    """One heartbeat: a soft-edged, low thump whose pitch sinks from
    [high] to [low] Hz, with a muffled knock of filtered noise in it."""
    out, phase, thud = [], 0.0, LowPass(0.04)
    for t in samples(length):
        phase += 2 * math.pi * (low + (high - low) * math.exp(-t * 30)) / RATE
        # A gentle rise, so it thumps rather than clicks.
        shape = min(1.0, t / 0.008) * math.exp(-t * decay)
        body = math.sin(phase) + 0.5 * thud(noise()) * 6
        out.append(math.tanh(drive * shape * body))
    return out


def techno_kick():
    """A punchy electronic kick: a fast drop in pitch from 200 Hz to 48 Hz,
    a click at the front and a long, round tail."""
    out, phase = [], 0.0
    for t in samples(0.45):
        phase += 2 * math.pi * (48 + 152 * math.exp(-t * 32)) / RATE
        body = math.sin(phase) * math.exp(-t * 6.5)
        click = 0.5 * noise() * math.exp(-t * 600)
        out.append(math.tanh(2.6 * (body + click)))
    return out


def techno_hat():
    """An open hi-hat: six clashing square waves, as in the classic drum
    machines, with noise, kept above the rumble and ringing briefly."""
    freqs = (205.3, 304.4, 369.6, 522.7, 540.0, 800.0)
    out, high, high2 = [], HighPass(0.92), HighPass(0.92)
    for t in samples(0.28):
        metal = sum(math.copysign(1, math.sin(2 * math.pi * f * 1.7 * t))
                    for f in freqs) / len(freqs)
        sizzle = high2(high(0.6 * metal + 0.6 * noise()))
        out.append(sizzle * (0.7 * math.exp(-t * 22) + 0.3 * math.exp(-t * 9)))
    return out


def write(name, mix, level):
    """Saves [mix] as a mono 16-bit WAV, its loudest point at [level] of
    full scale."""
    peak = max(abs(v) for v in mix)
    with wave.open(f'assets/sounds/beat_{name}.wav', 'wb') as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(b''.join(
            struct.pack('<h', int(v / peak * level * 32767)) for v in mix))


def main():
    random.seed(5)
    write('heartLub', heart(55, 95, 0.26, 16, 2.4), 0.9)
    write('heartDub', heart(70, 120, 0.2, 24, 2.0), 0.62)
    write('technoKick', techno_kick(), 0.9)
    write('technoHat', techno_hat(), 0.38)


if __name__ == '__main__':
    main()
