"""Writes assets/sounds/beat.wav: one drum hit for a movie's beat. A kick
with a tom-like body, so it's heard on a phone's small speaker too, and a
short snap on top. Made from sine waves and noise here, so the app needs
no licensed sound.

Run from the repository root: python3 tool/make_beat_sound.py
"""
import math
import random
import struct
import wave

RATE = 44100
LENGTH = 0.32


def main():
    random.seed(7)
    mix = []
    phase = 0.0
    for i in range(int(LENGTH * RATE)):
        t = i / RATE
        # Pitch falls quickly from 190 Hz to 55 Hz: the thump.
        freq = 55 + 135 * math.exp(-t * 28)
        phase += 2 * math.pi * freq / RATE
        body = math.sin(phase) * math.exp(-t * 11)
        # An overtone an octave up keeps it audible on small speakers.
        over = 0.35 * math.sin(2 * phase) * math.exp(-t * 18)
        # A few milliseconds of noise for the attack.
        snap = 0.25 * (random.random() * 2 - 1) * math.exp(-t * 180)
        rise = min(1.0, t / 0.002)
        mix.append(rise * (body + over + snap))
    peak = max(abs(v) for v in mix)
    with wave.open('assets/sounds/beat.wav', 'wb') as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(b''.join(
            struct.pack('<h', int(v / peak * 0.85 * 32767)) for v in mix))


if __name__ == '__main__':
    main()
