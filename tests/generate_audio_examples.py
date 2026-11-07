"""Regenera somente os exemplos sintéticos do laboratório (biblioteca padrão)."""
from pathlib import Path
import math
import struct
import wave

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/audio/examples"


def generate():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for name, frequency, seconds, loop in [
        ("step", 140, .08, False), ("jump", 520, .18, False),
        ("dash", 220, .2, False), ("pickup", 880, .23, False),
        ("mechanism", 180, .28, False), ("denied", 110, .18, False),
        ("ui", 660, .07, False), ("music_a", 220, 4, True),
        ("music_b", 330, 4, True), ("ambience", 90, 2, True),
    ]:
        rate = 22050
        samples = []
        for index in range(round(seconds * rate)):
            t = index / rate
            if loop:
                # Frequências inteiras e envelope periódico: emenda contínua.
                amplitude = .10 * (.7 + .3 * math.cos(2 * math.pi * t / seconds))
                value = amplitude * (math.sin(2 * math.pi * frequency * t)
                                      + .3 * math.sin(2 * math.pi * frequency * 1.5 * t))
            else:
                envelope = min(1, t / .008) * max(0, 1 - t / seconds) ** 2
                value = .25 * envelope * math.sin(2 * math.pi * frequency * t)
            samples.append(struct.pack("<h", round(value * 32767)))
        with wave.open(str(OUTPUT / f"{name}.wav"), "wb") as output:
            output.setparams((1, 2, rate, 0, "NONE", "not compressed"))
            output.writeframes(b"".join(samples))


if __name__ == "__main__":
    generate()
