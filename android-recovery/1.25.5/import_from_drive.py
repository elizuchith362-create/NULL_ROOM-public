#!/usr/bin/env python3
"""Download only the verified 1.25.5 recovery files, or join local Drive parts.

No game code is executed. No publishing occurs in this script.
"""
import argparse
import hashlib
import pathlib
import subprocess
import sys
import tempfile
import zipfile

PACKAGES = [
    ("NULL_ROOM_1.25.5_D_recovery_test.apk", 386369633,
     "333f4e5d20e88bc721ba32f8b3411164c1063c90102c906dcd64420b56e57157", [
         "11xeh2v1HaIsQyFxLENtwmmpkr87fYRCu",
         "1X0EUd_L5_DoOz8E5LEcpS3PrNJUGJuQQ",
         "1YQFZpIDOm9V_jTDzcp0URiyqZDY21tbW",
         "1ron3LKkkHVJ4Z-taVVAUGFQF7mH_lumO",
         "16_t_lhdcdT73Y3mZPWlU9LPDrM9YHbod",
         "1vAmROl0Dy8w-uEgfDycL4tQWa57Yk2l-",
         "1nxXCyDpsIwBpGorXUyp35feocOpC_CsJ",
         "1Gpl_ghh1NI9O9q5u23ixy-zirpCctH8E",
     ]),
    ("NULL_ROOM_1.25.5_Godot_recovered_export.zip", 305371757,
     "5983e476a0a5d7b74d1310db800d54f4fb5843593e9195078d34d1743dec3876", [
         "1gnjO-6GKOKb3bCgsz_PlWznDP5i0zZIH",
         "19BWFBrL911EReJEuqJ-wzoQ8fvYdvMbo",
         "1WU-HCQ4CPVEqbw3upMk0t9rXui1sKE0D",
         "1167l2DGorthowN4D6g9jEwqkwXR369fz",
         "1pyTtYN-V7RdRY9s3dWY0TYhUsZ0u6NXJ",
         "1iNcNd4oqx7qB6IP-n4zZY8gNEarvyG6U",
         "12VeYhHWXAFQU4RuTziVY4ArkLHvP2pXP",
     ]),
    ("NULL_ROOM_1.25.5_D_editable_source.zip", 659308,
     "50cb8176e79b337fda9d14142529d7f5d6b3ec74a46252f052d86aa0d203c383", [
         "1pU6Pl0dFvSslphtwhwE1t7-rbwsJSzma",
     ]),
]

def sha256(path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()

def fetch(name, file_id, local):
    target = local / name
    if not target.is_file():
        tmp = target.with_name(target.name + ".download")
        try:
            subprocess.run([sys.executable, "-m", "gdown", file_id, "-O", str(tmp)], check=True)
            tmp.replace(target)
        finally:
            tmp.unlink(missing_ok=True)
    return target

def assemble(package, local, output, offline):
    name, size, expected, ids = package
    result = output / name
    if result.exists() and result.stat().st_size == size and sha256(result) == expected:
        print("Already verified:", result)
        return result
    temp = result.with_name(result.name + ".joining")
    try:
        with temp.open("wb") as dest:
            for i, file_id in enumerate(ids, 1):
                part = name if len(ids) == 1 else f"{name}.{i:03d}"
                expected_size = size if len(ids) == 1 else min(50_000_000, size - (i-1)*50_000_000)
                source = local / part if offline else fetch(part, file_id, local)
                if source.stat().st_size != expected_size:
                    raise ValueError(f"Wrong size: {source}; delete and re-download this part")
                with source.open("rb") as f:
                    for chunk in iter(lambda: f.read(1024 * 1024), b""):
                        dest.write(chunk)
        if temp.stat().st_size != size or sha256(temp) != expected:
            raise ValueError("Full SHA-256 mismatch: " + name)
        with zipfile.ZipFile(temp) as z:
            bad = z.testzip()
            if bad:
                raise ValueError("CRC mismatch: " + bad)
        temp.replace(result)
        print("Verified:", result, expected)
        return result
    finally:
        temp.unlink(missing_ok=True)

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--parts", type=pathlib.Path, required=True)
    ap.add_argument("--output", type=pathlib.Path, required=True)
    ap.add_argument("--offline", action="store_true")
    args = ap.parse_args()
    args.parts.mkdir(parents=True, exist_ok=True)
    args.output.mkdir(parents=True, exist_ok=True)
    for package in PACKAGES:
        assemble(package, args.parts, args.output, args.offline)

if __name__ == "__main__":
    main()
