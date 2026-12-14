#!/usr/bin/env python3
"""Private Godot release-resource stage; overlay paths are res:// roots."""
import argparse, hashlib, os, shutil, struct
from pathlib import Path
wd=Path(__file__).resolve().parent
base=wd/'base'
def index(b):
 o=struct.unpack_from('<Q',b,32)[0]
 count=struct.unpack_from('<I',b,o)[0]; i=o+4
 r={}
 for _ in range(count):
  n=struct.unpack_from('<I',b,i)[0]; i+=4
  name=b[i:i+n].strip(b'\0').decode(); i+=n
  data=struct.unpack_from('<QQ16sI',b,i); i+=36
  r[name]=data
 return o,r
def stage(dest,overlays):
 assert (wd/'BASE_READY').is_file()
 dest=dest.resolve()
 assert wd in dest.parents and dest!=base and not dest.is_symlink()
 if dest.exists():
  if not (dest/'.redesign-stage').is_file():raise SystemExit(f'Not an owned stage: {dest}')
  shutil.rmtree(dest)
 shutil.copytree(base,dest,copy_function=os.link)
 (dest/'.redesign-stage').touch()
 old=(base/'assets.sparsepck').read_bytes(); offset,recs=index(old)
 previous=set()
 for overlay in overlays:
  assert overlay.is_dir(),overlay
  for p in sorted(overlay.rglob('*')):
   if not p.is_file():continue
   name=p.relative_to(overlay).as_posix()
   assert name not in previous and name!='assets.sparsepck',name
   previous.add(name)
   dst=dest/name
   if name.endswith('.gd') and not (overlay/(name+'.remap')).is_file():
    (dest/(name+'.remap')).unlink(missing_ok=True)
    recs.pop(name+'.remap',None)
   dst.parent.mkdir(parents=True,exist_ok=True)
   dst.unlink(missing_ok=True)
   shutil.copyfile(p,dst)
   raw=p.read_bytes()
   recs[name]=(0,len(raw),hashlib.md5(raw).digest(),0)
 out=bytearray(old[:offset])+struct.pack('<I',len(recs))
 for name,data in recs.items():
  key=name.encode();key+=b'\0'*(-len(key)%4)
  out.extend(struct.pack('<I',len(key))+key+struct.pack('<QQ16sI',*data))
 i=dest/'assets.sparsepck';i.unlink();i.write_bytes(out)
 print(f'{dest}: {len(recs)} index records; {len(previous)} overlay files')
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__)
 p.add_argument('stage',type=Path)
 p.add_argument('overlays',nargs='*',type=Path)
 a=p.parse_args();stage(a.stage,a.overlays)
