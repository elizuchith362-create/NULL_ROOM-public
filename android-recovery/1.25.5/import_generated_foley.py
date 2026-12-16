"""Fetch three approved/generated Foley assets once, then validate offline WAVs.
No runtime network dependency; all audio is imported by Godot from local files.
"""
import argparse
import array
import hashlib
import json
import math
import os
import pathlib
import subprocess
import sys
import tempfile
import wave

CUES = {
    "pause_ui.wav": ("https://cdn.creativeclaw.co/u/691eb0d7/audio/47986e36-30d0-4fc1-a961-510c3db96894.mp3", 0.65),
    "door_open.wav": ("https://cdn.creativeclaw.co/u/691eb0d7/audio/192b4fb8-68f6-431f-8ee1-d58be85e3a14.mp3", 0.84),
    "door_close.wav": ("https://cdn.creativeclaw.co/u/691eb0d7/audio/abc6d6b8-8558-4ede-b267-2a5b86b5ac62.mp3", 0.73),
}
SUBDIR = pathlib.Path("Audio/BedroomFoley/painted")

def verify(path):
    with wave.open(str(path), "rb") as w:
        if w.getnchannels() != 1 or w.getsampwidth() != 2 or w.getframerate() != 44100:
            raise ValueError(f"Unexpected WAV format: {path.name}")
        duration = w.getnframes() / w.getframerate()
        if not 0.20 <= duration <= 1.60:
            raise ValueError(f"Unexpected cue duration: {path.name}: {duration}")
        samples = array.array("h", w.readframes(w.getnframes()))
        if sys.byteorder != "little":
            samples.byteswap()
        peak = max(abs(s) for s in samples)
        if peak < 400 or peak >= 32760:
            raise ValueError(f"Silent or clipped cue: {path.name}: peak={peak}")
    return {"duration_s": round(duration, 4), "peak_dbfs": round(20 * math.log10(peak / 32768), 2),
            "bytes": path.stat().st_size, "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}

def convert(source, output, target):
    meta = subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration:stream=codec_name,codec_type", "-of", "json", str(source)])
    parsed = json.loads(meta)
    streams = parsed.get("streams", [])
    if len(streams) != 1 or streams[0].get("codec_name") != "mp3" or streams[0].get("codec_type") != "audio":
        raise ValueError("Expected exactly one MP3 audio stream")
    duration = float(parsed["format"]["duration"])
    if not math.isfinite(duration) or not 0.20 <= duration <= 4.0:
        raise ValueError("Unexpected source length")
    tempo = max(1.0, duration / target)
    # Match the 0.61-second authored swing plus decay; preserve pitch.
    filters = []
    while tempo > 2.0:
        filters.append("atempo=2.0")
        tempo /= 2.0
    filters.append(f"atempo={tempo:.6f}")
    subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-y", "-i", str(source), "-map", "0:a:0",
                    "-af", ",".join(filters), "-ac", "1", "-ar", "44100", "-c:a", "pcm_s16le", str(output)], check=True)
    # Attenuate only if necessary; short fades prevent a digital click.
    with wave.open(str(output), "rb") as w:
        params = w.getparams()
        samples = array.array("h", w.readframes(w.getnframes()))
    if sys.byteorder != "little":
        samples.byteswap()
    peak = max(abs(s) for s in samples)
    gain = min(1.0, 25000.0 / max(1, peak))
    for i in range(len(samples)):
        fade = min(1.0, i / 132.0, (len(samples) - 1 - i) / 660.0)
        samples[i] = round(samples[i] * gain * fade)
    if sys.byteorder != "little":
        samples.byteswap()
    with wave.open(str(output), "wb") as w:
        w.setparams(params)
        w.writeframes(samples.tobytes())

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--project", type=pathlib.Path, required=True)
    ap.add_argument("--report", type=pathlib.Path, required=True)
    ap.add_argument("--check-only", action="store_true")
    args = ap.parse_args()
    dest = args.project / SUBDIR
    dest.mkdir(parents=True, exist_ok=True)
    info = {}
    with tempfile.TemporaryDirectory() as tmp:
        temp = pathlib.Path(tmp)
        for name, (url, target) in CUES.items():
            existing = dest / name
            if existing.is_file():
                info[name] = verify(existing)
                continue
            if args.check_only:
                raise FileNotFoundError(existing)
            source = temp / (name + ".mp3")
            output = temp / name
            subprocess.run(["curl", "--fail", "--location", "--silent", "--show-error",
                            "--proto", "=https", "--proto-redir", "=https", "--retry", "2",
                            "--connect-timeout", "15", "--max-time", "60", "--max-filesize", "2097152",
                            url, "-o", str(source)], check=True)
            convert(source, output, target)
            info[name] = verify(output)
            info[name]["source_sha256"] = hashlib.sha256(source.read_bytes()).hexdigest()
        # Install all new assets only after every source and WAV was checked.
        for name in CUES:
            if not (dest / name).exists():
                (dest / name).write_bytes((temp / name).read_bytes())
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(info, indent=2) + "\n")
    print(json.dumps(info, indent=2))

if __name__ == "__main__":
    main()
