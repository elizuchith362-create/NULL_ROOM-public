"""Narrow workaround for Godot 4.7.2's string-typed Vulkan feature attrs.

Only normalize the two known generated uses-feature elements. Preserve
feature requirements and versions. Reject unexpected values; never skip
signature or manifest validation. Output must be zipaligned and signed.
"""
import argparse
import json
import struct
import zipfile
from pathlib import Path

ANDROID = "http://schemas.android.com/apk/res/android"
FEATURES = {"android.hardware.vulkan.level": 1,
            "android.hardware.vulkan.version": 0x401000}

def normalize(data):
    b = bytearray(data)
    u16 = lambda p: struct.unpack_from("<H", b, p)[0]
    u32 = lambda p: struct.unpack_from("<I", b, p)[0]
    if len(b) < 8 or u16(0) != 3 or u32(4) != len(b):
        raise ValueError("not an Android binary XML document")
    strings = None
    changes = []
    seen = set()
    def length(p, wide):
        v = u16(p) if wide else b[p]
        n = 2 if wide else 1
        flag = 0x8000 if wide else 0x80
        if v & flag:
            v = ((v & (flag-1)) << (16 if wide else 8)) | (u16(p+n) if wide else b[p+n])
            n *= 2
        return v, p+n
    def string(i):
        if i == 0xffffffff:
            return None
        if strings is None or i >= len(strings):
            raise ValueError("invalid string index")
        return strings[i]
    p = u16(2)
    while p < len(b):
        typ, hdr, size = struct.unpack_from("<HHI", b, p)
        if hdr < 8 or size < hdr or p+size > len(b):
            raise ValueError("invalid XML chunk")
        if typ == 1:
            count, _, flags, start, _ = struct.unpack_from("<IIIII", b, p+8)
            strings = []
            for i in range(count):
                q = p+start+u32(p+hdr+4*i)
                if flags & 0x100:
                    _, q = length(q, False)
                    n, q = length(q, False)
                    strings.append(bytes(b[q:q+n]).decode("utf-8"))
                else:
                    n, q = length(q, True)
                    strings.append(bytes(b[q:q+2*n]).decode("utf-16le"))
        elif typ == 0x102 and string(u32(p+20)) == "uses-feature":
            start, stride, count = struct.unpack_from("<HHH", b, p+24)
            if stride < 20 or p+16+start+stride*count > p+size:
                raise ValueError("invalid attribute extent")
            attrs = {}
            for i in range(count):
                q = p+16+start+i*stride
                if string(u32(q)) == ANDROID:
                    attrs[string(u32(q+4))] = q
            name = attrs.get("name")
            feature = string(u32(name+16)) if name is not None and b[name+15] == 3 else None
            if feature in FEATURES:
                if feature in seen:
                    raise ValueError("duplicate Vulkan feature")
                seen.add(feature)
                for key in ("required", "version"):
                    q = attrs[key]
                    kind, value = b[q+15], u32(q+16)
                    if kind == 3:
                        old = string(value)
                        if key == "required":
                            if old not in ("true", "false"):
                                raise ValueError("unexpected required value: "+str(old))
                            new_kind, new_value = 0x12, 0xffffffff if old == "true" else 0
                        else:
                            new_kind, new_value = 0x10, int(old, 0)
                            if new_value != FEATURES[feature]:
                                raise ValueError("unexpected Vulkan version")
                        struct.pack_into("<I", b, q+8, 0xffffffff)
                        b[q+15] = new_kind
                        struct.pack_into("<I", b, q+16, new_value)
                        changes.append({"feature":feature,"attribute":key,"old":old,"typed_value":new_value})
                    elif key == "required" and kind == 0x12 and value in (0,1,0xffffffff):
                        pass
                    elif key == "version" and kind in (0x10,0x11) and value == FEATURES[feature]:
                        pass
                    else:
                        raise ValueError("unexpected typed Vulkan attribute")
        p += size
    if p != len(b) or seen != set(FEATURES):
        raise ValueError("expected both Vulkan feature declarations")
    return bytes(b), changes

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("report", type=Path)
    args = parser.parse_args()
    if args.input.resolve() == args.output.resolve():
        raise ValueError("input and output must differ")
    with zipfile.ZipFile(args.input) as src:
        if len(src.namelist()) != len(set(src.namelist())):
            raise ValueError("duplicate APK ZIP entries")
        manifest, changes = normalize(src.read("AndroidManifest.xml"))
        args.report.write_text(json.dumps(changes, indent=2)+"\n")
        if not changes:
            print("Manifest already has correct Vulkan attribute types")
            return
        with zipfile.ZipFile(args.output, "w", allowZip64=False) as dst:
            for info in src.infolist():
                name = info.filename
                upper = name.upper()
                if upper.startswith("META-INF/") and (upper.endswith((".SF",".RSA",".DSA",".EC")) or upper == "META-INF/MANIFEST.MF"):
                    continue
                data = manifest if name == "AndroidManifest.xml" else src.read(info)
                dst.writestr(info, data)
        with zipfile.ZipFile(args.output) as dst:
            if dst.testzip() is not None:
                raise ValueError("rewritten ZIP CRC failed")
            _, repeat = normalize(dst.read("AndroidManifest.xml"))
            if repeat:
                raise ValueError("normalization not idempotent")
        print(json.dumps(changes))
if __name__ == "__main__":
    main()
