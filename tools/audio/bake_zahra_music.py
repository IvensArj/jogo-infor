"""Render the three in-game edits from the Hidden Island master with FFmpeg."""

from pathlib import Path
import re
import subprocess


ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/audio/trilhas/Hidden Island.wav"
OUTPUT = ROOT / "assets/audio/zahra/music"
EQ = "highpass=f=58,equalizer=f=2300:t=o:w=1.8:g=-2.5"
TARGET_LUFS = -24.0
MAX_TRUE_PEAK = -4.0


def run_ffmpeg(*args: str) -> str:
    result = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-i", str(SOURCE), *args],
        text=True,
        encoding="utf-8",
        errors="replace",
        stderr=subprocess.PIPE,
    )
    if result.returncode != 0:
        raise SystemExit(result.stderr)
    return result.stderr


def one_shot(start: float, end: float, fade_in: float, fade_out: float) -> str:
    return (
        f"[0:a]atrim=start={start}:end={end},asetpts=PTS-STARTPTS,{EQ},"
        f"afade=t=in:d={fade_in}:curve=hsin,"
        f"afade=t=out:st={end - start - fade_out:.3f}:d={fade_out}:curve=hsin[edit]"
    )


def search_loop() -> str:
    # Blend into the source audio immediately before the loop start. The seam
    # stays continuous without shortening the 33.83-second musical phrase.
    return (
        f"[0:a]{EQ},asplit[phrase][pre_roll];"
        "[phrase]atrim=start=39.860:end=73.690,asetpts=PTS-STARTPTS[body];"
        "[pre_roll]atrim=start=39.680:end=39.860,asetpts=PTS-STARTPTS[lead];"
        "[body][lead]acrossfade=d=0.18:c1=hsin:c2=hsin[edit]"
    )


def render(name: str, filters: str) -> None:
    report = run_ffmpeg(
        "-filter_complex", f"{filters};[edit]ebur128=framelog=verbose:peak=true[out]",
        "-map", "[out]", "-f", "null", "-",
    )
    loudness = float(re.findall(r"\bI:\s+(-?\d+\.\d+) LUFS", report)[-1])
    peak = float(re.findall(r"\bPeak:\s+(-?\d+\.\d+) dBFS", report)[-1])
    gain = min(TARGET_LUFS - loudness, MAX_TRUE_PEAK - peak)
    run_ffmpeg(
        "-filter_complex", f"{filters};[edit]volume={gain:.2f}dB[out]",
        "-map", "[out]", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "5",
        "-y", str(OUTPUT / f"{name}.ogg"),
    )
    print(f"{name}: {loudness + gain:.1f} LUFS before the AudioCue gain")


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    render("caminhada", one_shot(0.140, 12.800, 0.18, 2.4))
    render("busca", search_loop())
    render("entrega", one_shot(290.050, 302.300, 0.22, 2.2))
