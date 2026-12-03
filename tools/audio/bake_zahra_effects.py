"""Render Zahra's soft effects from the original clips and synthesized sounds."""

from array import array
from math import exp, pi, sin, tanh
from pathlib import Path
import random
import subprocess
import wave


ROOT = Path(__file__).resolve().parents[2] / "assets/audio/zahra"
OUTPUT = ROOT / "suaves"
RATE = 24000


def source(name: str, filters: str) -> array:
    audio = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(ROOT / name), "-af", filters,
        "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-",
    ])
    return array("f", audio)


def envelope(time: float, attack: float, end: float, decay: float) -> float:
    if not 0.0 < time < end:
        return 0.0
    if time < attack:
        return sin(pi * time / (2 * attack)) ** 2
    progress = (time - attack) / (end - attack)
    return exp(-decay * progress) * (1 - progress**2) ** 2


def landing() -> list[float]:
    noise = random.Random(51)
    length = 0.176
    cloth = 0.0
    brush = 0.0
    samples = []
    for index in range(round(length * RATE)):
        time = index / RATE
        cloth += 0.13 * (noise.uniform(-1, 1) - cloth)
        brush += 0.29 * (cloth - brush)
        contact = sin(2 * pi * (164 * time - 145 * time**2))
        body = (cloth + contact * 0.14) * envelope(time, 0.023, length * 0.82, 4.0)
        scuff = (cloth - brush) * envelope(time - 0.024, 0.028, length - 0.024, 2.7)
        samples.append(body + 0.65 * scuff)
    return samples


def jump() -> list[float]:
    noise = random.Random(73)
    cloth = 0.0
    samples = []
    for index in range(round(0.145 * RATE)):
        time = index / RATE
        cloth += 0.17 * (noise.uniform(-1, 1) - cloth)
        phase = 2 * pi * (210 * time + 310 * time**2)
        samples.append((cloth + 0.032 * sin(phase)) * envelope(time, 0.033, 0.145, 2.7))
    return samples


def wood_note(tone: float, length: float, taps: tuple[float, ...] = (0.0,)) -> list[float]:
    samples = [0.0] * round((length + taps[-1]) * RATE)
    for note, delay in enumerate(taps):
        frequency = tone * (1.19**note)
        start = round(delay * RATE)
        for index in range(round(length * RATE)):
            time = index / RATE
            phase = 2 * pi * frequency * time
            ring = sin(phase) + 0.22 * sin(2.03 * phase) * exp(-25 * time)
            samples[start + index] += ring * envelope(time, 0.014, length, 5.0) * (0.72**note)
    return samples


def write(name: str, samples: list[float] | array, drive: float | None = None) -> None:
    if drive is not None:
        samples = [tanh(sample * drive) for sample in samples]
    gain = 32767 * 10**(-6 / 20) / max(map(abs, samples))
    pcm = array("h", (round(sample * gain) for sample in samples))
    with wave.open(str(OUTPUT / f"{name}.wav"), "wb") as stream:
        stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    # Isolate the sole contact. The earlier fades keep the heel louder than the toe.
    for variant, original, start, length, fade_out in [
        (1, "00", 0.022, 0.111, 0.045),
        (2, "02", 0.011, 0.101, 0.028),
        (3, "05", 0.011, 0.091, 0.059),
    ]:
        write(
            f"passo_{variant}",
            source(
                f"kenney/footstep{original}.ogg",
                "aresample=24000,asetpts=N/SR/TB,"
                f"atrim=start={start}:duration={length},asetpts=PTS-STARTPTS,"
                "highpass=f=135,lowpass=f=1650,"
                f"afade=t=in:d=0.009:curve=hsin,afade=t=out:st={fade_out}:d={length - fade_out:.3f}:curve=hsin",
            ),
            drive=3.0,
        )
    write("pouso", landing(), drive=1.25)
    write("salto", jump(), drive=1.25)
    write("foco", wood_note(495, 0.085))
    write("confirmar", wood_note(415, 0.112, (0.0, 0.048)))
    write("voltar", wood_note(330, 0.111))

    for variant, start, length in [(1, 0.035, 0.80), (2, 0.033, 1.14)]:
        write(
            f"porta_{variant}",
            source(
                f"kenney/doorOpen_{variant}.ogg",
                f"atrim=start={start}:duration={length},asetpts=PTS-STARTPTS,"
                "highpass=f=155,lowpass=f=2300,"
                f"afade=t=in:d=0.045:curve=hsin,afade=t=out:st={length - 0.14}:d=0.14:curve=hsin",
            ),
            drive=5.0,
        )
    for name, variant, region, fade_out in [
        ("papel_1", 1, "start=0.271:end=0.69", 0.335),
        ("papel_2", 2, "start=0.02:end=0.383", 0.283),
        ("guardar_carta", 2, "start=0.079:end=0.367", 0.208),
    ]:
        fold = ",areverse,asetrate=20000,aresample=24000" if name == "guardar_carta" else ""
        write(
            name,
            source(
                f"kenney/bookFlip{variant}.ogg",
                f"atrim={region},asetpts=PTS-STARTPTS,aresample=24000{fold},"
                "highpass=f=430,lowpass=f=3300,"
                f"afade=t=in:d=0.027:curve=hsin,afade=t=out:st={fade_out}:d=0.075:curve=hsin",
            ),
            drive=7.0,
        )
    write(
        "orelhao",
        source("orelhao.wav", "lowpass=f=1250,afade=t=in:d=0.085:curve=hsin,"
                              "afade=t=out:st=0.87:d=0.13:curve=hsin"),
    )


if __name__ == "__main__":
    main()
