"""Read-only: how every scored Qwen3.8-27B GGUF spends its bits by layer, its calibration metadata, and its measured fact loss."""
import json, math, re, struct, urllib.request
from concurrent.futures import ThreadPoolExecutor

HDR = 25165824
B = {0: 32, 1: 16, 30: 16, 8: 8.5, 10: 2.625, 11: 3.4375, 12: 4.5, 13: 5.5, 14: 6.5625, 16: 2.0625, 17: 2.3125, 18: 3.0625, 19: 1.5625, 21: 3.4375,
     22: 2.5625, 23: 4.25, 29: 1.75, 20: 4.5, 2: 4.5, 3: 5.0, 6: 5.5, 7: 6.0}
M, H = "/mnt/TG_2TB/AI/Models", "/mnt/HDD/apollo-mirror"
U = "https://huggingface.co"
FILES = {
    "ABL_S6": f"{M}/_mirror/Qwen3.8-27B-Q6_K.gguf", "UD4XS": f"{M}/unsloth-v3/Qwen3.8-27B-UD-IQ4_XS.gguf", "AP2S": f"{M}/ap/Qwen3.8-27B-AP-IQ2_S.gguf",
    "AP3S": f"{M}/ap/Qwen3.8-27B-AP-IQ3_S.gguf", "AP3XS": f"{M}/ap/Qwen3.8-27B-AP-IQ3_XS.gguf", "AP3XXS": f"{M}/ap/Qwen3.8-27B-AP-IQ3_XXS.gguf",
    "APEXM": f"{M}/apex/Qwen3.8-27B-APEX-I-Mini.gguf", "APEXN": f"{M}/apex/Qwen3.8-27B-APEX-I-Nano.gguf",
    "GSQ2S": f"{M}/gsq-rco/Qwen3.8-27B-GSQ-RCO-IQ2_S-mtp.gguf", "GSQ2XS": f"{M}/gsq-rco/Qwen3.8-27B-GSQ-RCO-IQ2_XS-mtp.gguf",
    "GSQ3S": f"{M}/gsq-rco/Qwen3.8-27B-GSQ-RCO-IQ3_S-mtp.gguf", "GSQ3XXS": f"{M}/gsq-rco/Qwen3.8-27B-GSQ-RCO-IQ3_XXS-mtp.gguf",
    "AD2XS": f"{H}/Qwen3.8-27B-AD-IQ2_XS.gguf", "AD3XXS": f"{H}/Qwen3.8-27B-AD-IQ3_XXS.gguf", "UD2M": f"{H}/Qwen3.8-27B-UD-IQ2_M.gguf",
    "UDQ2KXL": f"{H}/Qwen3.8-27B-UD-Q2_K_XL.gguf", "UD3XXS": f"{H}/Qwen3.8-27B-UD-IQ3_XXS.gguf",
    "UD3NEW": f"{U}/unsloth/Qwen3.8-27B-GGUF/resolve/4af51b3542f775b0a8e4b310bfb3f17e01c306c9/Qwen3.8-27B-UD-IQ3_XXS.gguf",
    "AD3S": f"{U}/AtomicChat/Qwen3.8-27B-GGUF/resolve/main/Qwen3.8-27B-AD-IQ3_S-IQ3_XXS.gguf",
}


def head(p):
    if p.startswith("http"):
        return urllib.request.urlopen(urllib.request.Request(p, headers={"Range": f"bytes=0-{HDR - 1}"}), timeout=120).read()
    with open(p, "rb") as f:
        return f.read(HDR)


def parse(b):
    o = 4
    F = {0: "B", 1: "b", 2: "H", 3: "h", 4: "I", 5: "i", 6: "f", 7: "?", 10: "Q", 11: "q", 12: "d"}

    def rd(f):
        nonlocal o
        v = struct.unpack_from("<" + f, b, o)[0]
        o += struct.calcsize("<" + f)
        return v

    def st():
        nonlocal o
        n = rd("Q")
        v = b[o:o + n]
        o += n
        return v.decode("utf8", "replace")

    def val(t):
        if t == 8:
            return st()
        if t == 9:
            e = rd("I")
            return [val(e) for _ in range(rd("Q"))]
        return rd(F[t])

    rd("I"); nt = rd("Q"); nk = rd("Q")
    kv = {}
    for _ in range(nk):
        k = st()
        kv[k] = val(rd("I"))
    ti = {}
    for _ in range(nt):
        n = st()
        sh = [rd("Q") for _ in range(rd("I"))]
        t = rd("I"); rd("Q")
        ti[n] = (t, math.prod(sh))
    return kv, ti


def spearman(x, y):
    def rk(v):
        o = sorted(v)
        return [(o.index(q) + len(o) - 1 - o[::-1].index(q)) / 2 for q in v]
    a, b = rk(x), rk(y)
    ma, mb = sum(a) / len(a), sum(b) / len(b)
    return sum((p - ma) * (q - mb) for p, q in zip(a, b)) / math.sqrt(sum((p - ma) ** 2 for p in a) * sum((q - mb) ** 2 for q in b))


if __name__ == "__main__":
    cfg = json.load(open("/mnt/TG_2TB/Projects/Apollo/data/scorecard/cards.json"))["qwen3.8-27b"]["configs"]
    V = {x["config_id"][3:]: x for x in cfg}
    with ThreadPoolExecutor(6) as ex:
        heads = dict(zip(FILES, ex.map(head, FILES.values())))
    rows = []
    for a, b in heads.items():
        kv, ti = parse(b)
        L = {}
        for n, (t, k) in ti.items():
            m = re.match(r"blk\.(\d+)\.", n)
            if m and int(m.group(1)) < 64:
                q = L.setdefault(int(m.group(1)), [0, 0])
                q[0] += k * B[t]
                q[1] += k
        band = lambda i, j: sum(L[k][0] for k in range(i, j)) / sum(L[k][1] for k in range(i, j))
        f = V[a]["file"]
        rows.append((a, band(0, 64), min(L[k][0] / L[k][1] for k in L), band(8, 20), band(0, 32), band(32, 64), f["facts"][0] * 100, f["honesty"][0] * 100,
                     f["loses"], kv.get("quantize.imatrix.chunks_count"), str(kv.get("quantize.imatrix.dataset") or "")[-40:]))
    print(f"{'file':8s} {'mean':>5s} {'worst':>5s} {'8-19':>5s} {'0-31':>5s} {'32-63':>5s} {'facts':>6s} {'decl':>5s} loses    chunks dataset")
    for r in sorted(rows, key=lambda r: -r[6]):
        print(f"{r[0]:8s} {r[1]:5.2f} {r[2]:5.2f} {r[3]:5.2f} {r[4]:5.2f} {r[5]:5.2f} {r[6]:+6.1f} {r[7]:+5.0f} {r[8]:8s} {r[9]} {r[10]}")
    low = [r for r in rows if r[1] < 5]
    y = [r[6] for r in low]
    print(f"rank correlation with facts kept, {len(low)} files under 5 bits:",
          {n: round(spearman([r[i] for r in low], y), 2) for n, i in (("mean bits", 1), ("worst layer", 2), ("layers 8-19", 3), ("first half", 4), ("second half", 5))})
    i = urllib.request.urlopen(f"{U}/unsloth/Qwen3.8-27B-GGUF/resolve/4af51b35/imatrix_unsloth.gguf", timeout=120).read()
    for k in (b"imatrix.chunk_count", b"imatrix.chunk_size"):
        j = i.find(k)
        print("Unsloth's published imatrix:", k.decode(), struct.unpack_from("<I", i, j + len(k) + 4)[0] if j > 0 else "absent")
