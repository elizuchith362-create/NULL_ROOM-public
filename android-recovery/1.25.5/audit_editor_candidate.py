#!/usr/bin/env python3
"""Audit a GDRE reconstruction against the exact recovered D export, without running game code.

Only original text resources are overlaid. Decompiled files are candidates, not
original source. A passing structural check is not an editor or gameplay test.
"""
import argparse
import hashlib
import json
import pathlib
import re
import shutil
import zipfile

def safe_path(root, name):
    p = pathlib.PurePosixPath(name)
    if p.is_absolute() or ".." in p.parts:
        raise ValueError("unsafe path: " + name)
    out = (root / pathlib.Path(*p.parts)).resolve()
    if not out.is_relative_to(root.resolve()):
        raise ValueError("path escapes project: " + name)
    return out

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--source", required=True, type=pathlib.Path)
    p.add_argument("--candidate", required=True, type=pathlib.Path)
    p.add_argument("--report", required=True, type=pathlib.Path)
    a = p.parse_args()
    root = a.candidate.resolve()
    if not (root / "project.godot").is_file():
        raise SystemExit("GDRE did not produce project.godot; not an editor candidate")
    required = set()
    restored = []
    aliases = []
    with zipfile.ZipFile(a.source) as z:
        names = set(z.namelist())
        # Direct text-to-text redirects can be restored exactly from the export.
        # Do not guess aliases targeting compiled files: retain any GDRE recovery.
        for name in sorted(names):
            if not name.startswith("assets/") or not name.endswith((".gd.remap", ".tscn.remap")):
                continue
            rel = name[len("assets/"):-len(".remap")]
            required.add(rel)
            m = re.search(r'path="res://([^"]+)"', z.read(name).decode("utf-8"))
            if m:
                source_name = "assets/" + m.group(1)
                if source_name in names and m.group(1).endswith(".gd") and rel.endswith(".gd"):
                    dest = safe_path(root, rel)
                    if not dest.exists():
                        dest.parent.mkdir(parents=True, exist_ok=True)
                        dest.write_bytes(z.read(source_name))
                        aliases.append({"alias": rel, "target": m.group(1)})
        # Keep GDRE's recovered import metadata and project configuration.
        # Replace its reconstructed text only with the exact shipped text.
        for name in sorted(names):
            if not name.startswith("assets/"):
                continue
            rel = name[len("assets/"):]
            if rel.startswith(".godot/") or pathlib.PurePosixPath(rel).suffix not in {
                ".gd", ".tscn", ".tres", ".gdshader", ".gdshaderinc", ".json", ".txt"
            }:
                continue
            dest = safe_path(root, rel)
            data = z.read(name)
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
            restored.append({"path": rel, "sha256": hashlib.sha256(data).hexdigest()})
            if rel.endswith((".gd", ".tscn")):
                required.add(rel)
        for name in sorted(names):
            if name.startswith("credits/") and not name.endswith("/"):
                out = safe_path(root, "recovery_" + name)
                out.parent.mkdir(parents=True, exist_ok=True)
                out.write_bytes(z.read(name))
    missing = [rel for rel in sorted(required) if not safe_path(root, rel).is_file()]
    report = {
        "classification": "reconstructed editor candidate, not original source",
        "original_text_restored": restored,
        "text_aliases_generated": aliases,
        "script_scene_paths_checked": len(required),
        "missing_script_scene_paths": missing,
        "structural_script_scene_check_passed": not missing,
        "editor_import_tested": False,
        "gameplay_tested": False,
    }
    a.report.parent.mkdir(parents=True, exist_ok=True)
    a.report.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("Restored", len(restored), "exact text assets; missing", len(missing), "required script/scene paths")
    if missing:
        raise SystemExit("Candidate is incomplete; see audit report")

if __name__ == "__main__":
    main()
