#!/usr/bin/env python3
"""Verify and extract only the exact released 1.24.8 resource baseline."""
from pathlib import Path, PurePosixPath
from zipfile import ZipFile
import argparse, hashlib, json, shutil, tempfile

RELEASE_SHA = "3762fbd820a45ba7be99c006751ec4ba41b7bd98290260da495f7197200bad3d"
APK_SHA = "24b8125e96040b2748e4be3fc27a0d24affff55783bfc6c8e99e98f8d996b64b"
HERE = Path(__file__).resolve().parent

def digest(p):
    with open(p, 'rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()

def prepare(source):
    # Never use an unverified base, or delete an existing working copy.
    source = source.resolve()
    if (HERE/'base').exists():
        raise SystemExit("base already exists; use a fresh tools directory")
    with tempfile.TemporaryDirectory(dir=HERE) as temp:
        src = source
        if source.suffix.lower() == '.zip':
            assert digest(source) == RELEASE_SHA, "incorrect release ZIP"
            with ZipFile(source) as z:
                names = [n for n in z.namelist() if n.endswith('.apk')]
                assert len(names) == 1
                src = Path(temp)/'base.apk'
                with z.open(names[0]) as r, src.open('wb') as w:
                    shutil.copyfileobj(r,w)
        assert digest(src) == APK_SHA, "incorrect APK"
        stage = Path(temp)/'base'
        stage.mkdir()
        with ZipFile(src) as z:
            for item in z.infolist():
                if not item.filename.startswith('assets/') or item.is_dir():
                    continue
                n = PurePosixPath(item.filename[7:])
                assert not n.is_absolute() and '..' not in n.parts
                p = stage.joinpath(*n.parts)
                p.parent.mkdir(parents=True,exist_ok=True)
                with z.open(item) as r, p.open('wb') as w:
                    shutil.copyfileobj(r,w)
        manifest = json.loads((HERE.parent/'evidence/1/draft.manifest.json').read_text())
        for name, rec in manifest['files'].items():
            if rec['old']:
                assert digest(stage/name) == rec['old'], f"baseline mismatch: {name}"
        stage.rename(HERE/'base')
    (HERE/'BASE_READY').write_text(APK_SHA+'\n')
    print('Exact 1.24.8 baseline verified.')

if __name__ == '__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('source',type=Path)
    prepare(p.parse_args().source)
