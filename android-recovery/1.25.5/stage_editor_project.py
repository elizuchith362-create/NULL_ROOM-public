#!/usr/bin/env python3
"""Stage the verified GDRE candidate in a separate main-branch directory.

Never modify existing project files. Preserve imported assets; omit only
explicitly identified disposable editor caches. Stop on ambiguous layouts,
unsafe paths, credential-like files, or blobs too large for normal Git.
"""
import argparse
import hashlib
import json
import pathlib
import shutil
import stat
import zipfile

MAX_GIT_FILE = 95 * 1024 * 1024
MAX_UNPACKED = 5 * 1024**3
CACHE_PREFIXES = (".godot/editor/", ".godot/shader_cache/")
CREDENTIAL_SUFFIXES = {".jks", ".keystore", ".p12", ".pfx", ".pem", ".key"}
CREDENTIAL_NAMES = {".env", "credentials.json", "service-account.json", "keystore.properties"}

def hash_file(path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        for b in iter(lambda: f.read(1024 * 1024), b""):
            h.update(b)
    return h.hexdigest()

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--archive", required=True, type=pathlib.Path)
    ap.add_argument("--destination", required=True, type=pathlib.Path)
    ap.add_argument("--report", required=True, type=pathlib.Path)
    args = ap.parse_args()
    dest = args.destination.resolve()
    if dest.exists():
        raise SystemExit("Destination already exists; refusing to overwrite")
    report = {"classification": "GDRE reconstructed project, not original editor source",
              "archive_sha256": hash_file(args.archive), "copied_files": [],
              "omitted_disposable_caches": [], "blocking_files": [],
              "runtime_tested": False, "editor_import_tested": False}
    with zipfile.ZipFile(args.archive) as z:
        infos = [i for i in z.infolist() if not i.is_dir()]
        if sum(i.file_size for i in infos) > MAX_UNPACKED:
            raise SystemExit("Unexpected unpacked size")
        seen = set()
        paths = []
        for i in infos:
            p = pathlib.PurePosixPath(i.filename)
            if (p.is_absolute() or ".." in p.parts or "\\" in i.filename or
                not p.parts or ".git" in [part.lower() for part in p.parts] or
                stat.S_ISLNK(i.external_attr >> 16) or str(p) in seen):
                raise SystemExit("Unsafe or duplicate archive member: " + i.filename)
            seen.add(str(p))
            paths.append((i,p))
        projects = [p for _,p in paths if p.name == "project.godot"]
        if len(projects) != 1:
            raise SystemExit("Expected one project.godot, found " + str(len(projects)))
        root = projects[0].parent
        report["archive_project_root"] = str(root)
        planned = []
        for i,p in paths:
            if not p.is_relative_to(root):
                report["blocking_files"].append({"path": str(p), "reason": "outside project root"})
                continue
            rel = p.relative_to(root)
            name = str(rel)
            if any(name.startswith(prefix) for prefix in CACHE_PREFIXES):
                report["omitted_disposable_caches"].append(name)
                continue
            if rel.suffix.lower() in CREDENTIAL_SUFFIXES or rel.name.lower() in CREDENTIAL_NAMES:
                report["blocking_files"].append({"path": name, "reason": "credential-like filename"})
                continue
            if i.file_size > MAX_GIT_FILE:
                report["blocking_files"].append({"path": name, "reason": "exceeds conservative Git blob limit", "bytes": i.file_size})
                continue
            planned.append((i,rel))
        args.report.parent.mkdir(parents=True, exist_ok=True)
        if report["blocking_files"]:
            args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
            raise SystemExit("Source staging blocked; inspect report. No source directory written.")
        dest.mkdir(parents=True)
        try:
            for i,rel in planned:
                out = dest.joinpath(*rel.parts)
                out.parent.mkdir(parents=True, exist_ok=True)
                with z.open(i) as src, out.open("xb") as dst:
                    shutil.copyfileobj(src, dst, length=1024*1024)
                report["copied_files"].append({"path": str(rel), "bytes": i.file_size, "sha256": hash_file(out)})
        except Exception:
            shutil.rmtree(dest)
            raise
    report["copied_count"] = len(report["copied_files"])
    report["copied_bytes"] = sum(i["bytes"] for i in report["copied_files"])
    report["gdscript_count"] = sum(i["path"].endswith(".gd") for i in report["copied_files"])
    args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    print("Staged", report["copied_count"], "files;", report["gdscript_count"], "GDScript files;", report["copied_bytes"], "bytes.")
    print("Excluded disposable editor caches:", len(report["omitted_disposable_caches"]))
if __name__ == "__main__":
    main()
