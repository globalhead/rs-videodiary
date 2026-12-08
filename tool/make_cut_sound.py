"""Writes assets/sounds/cut.wav: a short, soft two-note chime played when a
clip is cut. Made from sine waves here, so the app needs no licensed sound.

Run from the repository root: python3 tool/make_cut_sound.py
"""
import math
import struct
import wave

RATE = 44100


def note(freq, start, length, volume):
    """A bell-like note: a sine with a soft overtone, a quick rise and an
    exponential fade."""
    samples = []
    for i in range(int(length * RATE)):
        t = i / RATE
        rise = min(1.0, t / 0.004)
        fade = math.exp(-t * 9)
        tone = math.sin(2 * math.pi * freq * t) + 0.25 * math.sin(4 * math.pi * freq * t)
        samples.append((start + i, volume * rise * fade * tone))
    return samples


def main():
    total = int(0.45 * RATE)
    mix = [0.0] * total
    for at, value in note(1318.5, 0, 0.3, 0.35) + note(1760.0, int(0.07 * RATE), 0.38, 0.35):
        if at < total:
            mix[at] += value
    peak = max(abs(v) for v in mix)
    with wave.open('assets/sounds/cut.wav', 'wb') as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(b''.join(
            struct.pack('<h', int(v / peak * 0.6 * 32767)) for v in mix))


if __name__ == '__main__':
    main()
