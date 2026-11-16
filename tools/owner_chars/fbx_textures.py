#!/usr/bin/env python3
"""Extract the textures embedded in a binary FBX (Video nodes -> Content) without any FBX SDK.

Usage: python3 tools/owner_chars/fbx_textures.py <file.fbx> <out_dir>
Writes <out_dir>/<name>.jpg for every embedded image (basecolor / metallic / normal / roughness ...).
"""
import os, struct, sys, zlib


def _read_props(b, o, n):
    props = []
    for _ in range(n):
        t = chr(b[o]); o += 1
        if t == 'Y': props.append(struct.unpack_from('<h', b, o)[0]); o += 2
        elif t == 'C': props.append(b[o]); o += 1
        elif t == 'I': props.append(struct.unpack_from('<i', b, o)[0]); o += 4
        elif t == 'F': props.append(struct.unpack_from('<f', b, o)[0]); o += 4
        elif t == 'D': props.append(struct.unpack_from('<d', b, o)[0]); o += 8
        elif t == 'L': props.append(struct.unpack_from('<q', b, o)[0]); o += 8
        elif t in 'fdlib':
            ln, enc, clen = struct.unpack_from('<III', b, o); o += 12
            o += clen            # arrays are not needed here
            props.append(None)
        elif t in 'SR':
            ln = struct.unpack_from('<I', b, o)[0]; o += 4
            props.append(bytes(b[o:o + ln])); o += ln
        else:
            raise ValueError('bad property type %r' % t)
    return props, o


def _nodes(b, o, end, wide):
    out = []
    while o < end:
        if wide:
            eo, np_, pl, nl = struct.unpack_from('<QQQB', b, o); o += 25
        else:
            eo, np_, pl, nl = struct.unpack_from('<IIIB', b, o); o += 13
        if eo == 0:
            break
        name = bytes(b[o:o + nl]).decode('latin1'); o += nl
        props, _ = _read_props(b, o, np_)
        o += pl
        children = _nodes(b, o, eo, wide) if o < eo else []
        out.append((name, props, children))
        o = eo
    return out


def extract(path, out_dir):
    b = open(path, 'rb').read()
    ver = struct.unpack_from('<I', b, 23)[0]
    tree = _nodes(b, 27, len(b), ver >= 7500)
    os.makedirs(out_dir, exist_ok=True)
    written = []
    def walk(nodes):
        for name, props, ch in nodes:
            if name == 'Video':
                fn, data = None, None
                for cn, cp, _ in ch:
                    if cn == 'RelativeFilename' and cp: fn = cp[0].decode('utf8', 'ignore')
                    if cn == 'Content' and cp and isinstance(cp[0], (bytes, bytearray)) and len(cp[0]) > 1000: data = cp[0]
                if fn and data:
                    base = os.path.basename(fn.replace('\\', '/'))
                    dst = os.path.join(out_dir, base)
                    if not os.path.exists(dst):
                        open(dst, 'wb').write(data); written.append(dst)
            walk(ch)
    walk(tree)
    return written


if __name__ == '__main__':
    for p in extract(sys.argv[1], sys.argv[2]):
        print(p, os.path.getsize(p))
