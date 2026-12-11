#!/usr/bin/env python3
"""Prepare real recorded Foley for export; no synthesized replacement sounds."""
from pathlib import Path
import array
import math
import subprocess
import sys
import wave

folder = Path(".github/workflows/Audio/NULL_ROOM_Audio")
rate = 24000

def decode(name):
    raw = subprocess.check_output(["ffmpeg", "-v", "error", "-i", str(folder / name), "-ac", "1", "-ar", str(rate), "-f", "s16le", "-"])
    data = array.array("h", raw)
    if sys.byteorder != "little":
        data.byteswap()
    if len(data) < rate // 5:
        raise RuntimeError(f"Recording too short: {name}")
    return data

def save(name, clip, max_gain, fade_in, fade_out):
    peak = max(abs(x) for x in clip)
    if peak < 100:
        raise RuntimeError(f"Silent recording: {name}")
    gain = min(max_gain, 23000 / peak)
    for k in range(len(clip)):
        fade = min(1.0, k / max(1, int(rate * fade_in)), (len(clip)-1-k) / max(1, int(rate * fade_out)))
        clip[k] = int(max(-32767, min(32767, clip[k] * gain * fade)))
    if sys.byteorder != "little":
        clip.byteswap()
    with wave.open(str(folder / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(clip.tobytes())
    print(f"{name}: {len(clip)/rate:.2f}s, source peak={peak}, gain={gain:.2f}")

samples = decode("freesound_community-footsteps-on-wooden-floor-26822 (1).mp3")
window = rate // 50
rms = [math.sqrt(sum(x*x for x in samples[i:i+window]) / len(samples[i:i+window])) for i in range(0, len(samples), window)]
candidates = []
for i in range(6, len(rms)-19):
    previous = sum(rms[i-6:i])/6
    peak = max(rms[i:i+3])
    if peak >= 100:
        candidates.append((peak - previous * 0.8, i))
selected = []
for separation in (24, 12, 4):
    for score, i in sorted(candidates, reverse=True):
        if all(abs(i-j) >= separation for j in selected):
            selected.append(i)
        if len(selected) >= 4:
            break
    if len(selected) >= 4:
        break
if not selected:
    raise RuntimeError("No audible footfalls found in original recording")
while len(selected) < 4:
    selected.append(selected[len(selected) % len(selected)])
for n, i in enumerate(sorted(selected), 1):
    start = max(0, i*window - int(rate*0.035))
    clip = samples[start:start+int(rate*0.40)]
    save(f"wood_step_real_{n:02d}.wav", clip, 3.0, 0.004, 0.035)

mirror = decode("freesound_community-mirror-touchs-and-squeaks-62498.mp3")
length = min(len(mirror), int(rate*0.85))
positions = list(range(0, len(mirror)-length+1, rate//5))
onset = max(positions, key=lambda k: sum(v*v for v in mirror[k:k+length]))
save("mirror_touch_real.wav", mirror[onset:onset+length], 2.0, 0.015, 0.08)
