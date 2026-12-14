#!/usr/bin/env python3
"""Build a separately installed Android QA APK from verified 1.24.8 + staged resources.

Requires the Python cryptography package. This never signs as the official app.
Keep the generated QA signing key private if subsequent QA updates are desired.
"""
import argparse, datetime, hashlib, io, struct, tempfile, zipfile
from pathlib import Path
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa
from cryptography.x509.oid import NameOID
from prepare_base import APK_SHA, digest
from stage import index

def u(n):return struct.pack('<I',n)
def q(n):return struct.pack('<Q',n)
def lp(b):return u(len(b))+b
def sha(b):return hashlib.sha256(b).digest()
def enc(s):return s.encode('utf-16le')

def apk_digest(parts):
    chunks=[]
    for part in parts:
        for i in range(0,len(part),1<<20):
            chunks.append(sha(b'\xa5'+lp(part[i:i+(1<<20)])))
    return sha(b'\x5a'+u(len(chunks))+b''.join(chunks))

def sign(unsigned,out,keyfile):
    if keyfile.exists():
        key=serialization.load_pem_private_key(keyfile.read_bytes(),None)
    else:
        key=rsa.generate_private_key(public_exponent=65537,key_size=2048)
        with keyfile.open('xb') as f:
            import os
            os.fchmod(f.fileno(),0o600)
            f.write(key.private_bytes(serialization.Encoding.PEM,serialization.PrivateFormat.PKCS8,serialization.NoEncryption()))
    name=x509.Name([x509.NameAttribute(NameOID.COMMON_NAME,"NULL ROOM Android QA")])
    # A stable certificate is required for an update. Store it next to the QA key.
    certfile=keyfile.with_suffix('.crt')
    if certfile.exists():
        cert=x509.load_pem_x509_certificate(certfile.read_bytes())
    else:
        cert=x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(key.public_key()).serial_number(x509.random_serial_number()).not_valid_before(datetime.datetime(2025,1,1,tzinfo=datetime.timezone.utc)).not_valid_after(datetime.datetime(2055,1,1,tzinfo=datetime.timezone.utc)).sign(key,hashes.SHA256())
        certfile.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    der=cert.public_bytes(serialization.Encoding.DER)
    pub=key.public_key().public_bytes(serialization.Encoding.DER,serialization.PublicFormat.SubjectPublicKeyInfo)
    with zipfile.ZipFile(unsigned) as z:offset=z.start_dir
    data=unsigned.read_bytes()
    assert data[-22:-18]==b'PK\x05\x06' and data[-2:]==b'\0\0'
    algorithm=u(0x0103)
    signed=lp(lp(algorithm+lp(apk_digest((data[:offset],data[offset:-22],data[-22:])))))+lp(lp(der))+lp(b'')
    signer=lp(signed)+lp(lp(algorithm+lp(key.sign(signed,padding.PKCS1v15(),hashes.SHA256()))))+lp(pub)
    pair=u(0x7109871a)+lp(lp(signer))
    size=q(len(pair)+32)
    block=size+q(len(pair))+pair+size+b'APK Sig Block 42'
    with out.open('xb') as f:
        f.write(data[:offset]);f.write(block);f.write(data[offset:-6]);f.write(u(offset+len(block)));f.write(data[-2:])

def verify(out,stage):
    with zipfile.ZipFile(out) as z:
        raw=out.read_bytes();idx=z.start_dir
        assert raw[idx-16:idx]==b'APK Sig Block 42'
        size=struct.unpack_from('<Q',raw,idx-24)[0];off=idx-size-8
        assert struct.unpack_from('<Q',raw,off)[0]==size
        assert struct.unpack_from('<I',raw,off+16)[0]==0x7109871a
        def one(src):
            n=int.from_bytes(src.read(4),'little');b=src.read(n);assert len(b)==n;return b
        record=io.BytesIO(one(io.BytesIO(one(io.BytesIO(raw[off+20:idx-24])))))
        payload=one(record);sigs=io.BytesIO(one(io.BytesIO(one(record))));pub=one(record)
        assert not record.read()
        fields=io.BytesIO(payload);digests=io.BytesIO(one(io.BytesIO(one(fields))))
        assert sigs.read(4)==digests.read(4)==u(0x0103)
        cert=x509.load_der_x509_certificate(one(io.BytesIO(one(fields))))
        assert cert.public_key().public_bytes(serialization.Encoding.DER,serialization.PublicFormat.SubjectPublicKeyInfo)==pub
        cert.public_key().verify(one(sigs),payload,padding.PKCS1v15(),hashes.SHA256())
        assert one(fields)==b'' and not fields.read()
        assert apk_digest((raw[:off],raw[idx:-22],raw[-22:-6]+u(off)+raw[-2:]))==one(digests)
        assert not z.testzip()
        for info in z.infolist():
            if not info.compress_type:
                n,e=struct.unpack_from('<HH',raw,info.header_offset+26)
                assert (info.header_offset+30+n+e)%4==0,info.filename
        _,records=index(z.read('assets/assets.sparsepck'))
        for name,(_,size,md5,_) in records.items():
            b=z.read('assets/'+name)
            assert size==len(b) and hashlib.md5(b).digest()==md5,name
        for p in stage.rglob('*'):
            if p.is_file() and p.name!='.redesign-stage':
                assert z.read('assets/'+p.relative_to(stage).as_posix())==p.read_bytes(),p
        assert enc('com.nullroom.qa48') in z.read('AndroidManifest.xml')
    print(f'Verified v2 signature, ZIP CRCs, sparse index ({len(records)} records) and exact staged resources: {digest(out)}')

def build(base,stage,out,key):
    assert digest(base)==APK_SHA, 'wrong base APK'
    assert (stage/'.redesign-stage').exists(), 'stage marker missing'
    assert not out.exists(), 'output exists'
    with tempfile.TemporaryDirectory(dir=out.parent) as tmp:
        unsigned=Path(tmp)/'unsigned.apk'
        with zipfile.ZipFile(base) as src,zipfile.ZipFile(unsigned,'w',allowZip64=False) as dest:
            def add(k,b,method):
                info=zipfile.ZipInfo(k,(2026,12,15,0,0,0));info.compress_type=method
                if not method:
                    pad=(-(dest.fp.tell()+36+len(k.encode())))%4
                    info.extra=struct.pack('<HH',0xd935,pad+2)+b'\x04\x00'+bytes(pad)
                dest.writestr(info,b,compresslevel=5)
            for f in src.infolist():
                if f.filename.startswith(('assets/','META-INF/')):continue
                b=src.read(f)
                if f.filename=='AndroidManifest.xml':
                    assert b.count(enc('com.nullroom.game'))==3
                    b=b.replace(enc('com.nullroom.game'),enc('com.nullroom.qa48'))
                    # Preserve distinct provider authorities after a package ID change.
                    authority=enc('com.nullroom.qa48.fileprovider')
                    assert b.count(authority)==2
                    b=b.replace(authority,enc('com.nullroom.qa48.androidxinit'),1)
                if f.filename=='resources.arsc':
                    # Five characters, same string-pool length as the original label.
                    b=b.replace(enc('你思故我在'),enc('六关测试版'))
                add(f.filename,b,f.compress_type)
            for p in sorted(stage.rglob('*')):
                if not p.is_file() or p.name=='.redesign-stage':continue
                name='assets/'+p.relative_to(stage).as_posix()
                method=src.getinfo(name).compress_type if name in src.namelist() else (8 if p.suffix in ('.gd','.import','.txt') else 0)
                add(name,p.read_bytes(),method)
        sign(unsigned,out,key)
    verify(out,stage)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('base_apk',type=Path);p.add_argument('stage',type=Path)
    p.add_argument('output',type=Path);p.add_argument('--key',type=Path,required=True)
    a=p.parse_args()
    build(a.base_apk,a.stage,a.output,a.key)
