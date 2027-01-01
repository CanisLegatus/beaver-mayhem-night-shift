"""Reproduce the three authored phone excerpts from the approved real recording.

Usage: python tools/edit_palych_phone_recording.py /path/to/536967.mp3
Requires FFmpeg and the exact CC0 public preview; no downloads or synthesis.
"""
from pathlib import Path
import hashlib
import subprocess
import sys

EXPECTED = "b92bc5262d2ca81ba29dfb54a65c225cfbac17671a805ce5cc636abeb43a2fd4"
source = Path(sys.argv[1])
if hashlib.sha256(source.read_bytes()).hexdigest() != EXPECTED:
    raise SystemExit("Input differs from the approved audio preview.")
destination = Path(__file__).resolve().parents[1] / "assets/audio/jobs/guard/supply"
for variant, start, duration, gain in [(1, 0.08, 4.05, 20), (2, 5.12, 5.15, 14), (3, 15.32, 5.78, 9)]:
    filters = (
        "highpass=f=320,lowpass=f=2400,"
        "acompressor=threshold=-20dB:ratio=2:attack=10:release=120,"
        f"volume={gain}dB,afade=t=in:st=0:d=0.035,"
        f"afade=t=out:st={duration-0.09}:d=0.09"
    )
    subprocess.run([
        "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
        "-ss", str(start), "-t", str(duration), "-i", str(source),
        "-af", filters, "-ar", "24000", "-ac", "1", "-c:a", "libvorbis", "-q:a", "5",
        str(destination / f"palych_phone_{variant}.ogg"),
    ], check=True)
