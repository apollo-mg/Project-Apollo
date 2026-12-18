import struct, sys
def imports(path):
    f = open(path, 'rb')
    def rd(off, n): f.seek(off); return f.read(n)
    pe = struct.unpack('<I', rd(0x3c, 4))[0]
    assert rd(pe, 4) == b'PE\0\0'
    nsec = struct.unpack('<H', rd(pe + 6, 2))[0]
    optsz = struct.unpack('<H', rd(pe + 20, 2))[0]
    opt = pe + 24
    magic = struct.unpack('<H', rd(opt, 2))[0]
    ddir = opt + (112 if magic == 0x20b else 96)
    def dd(i): return struct.unpack('<II', rd(ddir + 8 * i, 8))
    secs = []
    for i in range(nsec):
        s = rd(opt + optsz + 40 * i, 40)
        vsz, va, rsz, raw = struct.unpack('<IIII', s[8:24])
        secs.append((va, max(vsz, rsz), raw))
    def off(rva):
        for va, sz, raw in secs:
            if va <= rva < va + sz: return raw + rva - va
        raise ValueError(hex(rva))
    def cstr(rva):
        b = rd(off(rva), 256); return b.split(b'\0')[0].decode()
    out = {}
    for label, idx, size, name_off in (('import', 1, 20, 12), ('delay', 13, 32, 4)):
        rva, sz = dd(idx)
        names = []
        if rva:
            p = off(rva)
            while True:
                d = rd(p, size)
                nm = struct.unpack('<I', d[name_off:name_off + 4])[0]
                if not any(d): break
                if nm: names.append(cstr(nm))
                p += size
        out[label] = names
    return out
for p in sys.argv[1:]:
    print(p.rsplit('/', 1)[-1], imports(p))
