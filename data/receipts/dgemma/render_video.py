#!/usr/bin/env python3
"""render_video.py TRACE OUT.mp4: the diffusion video. Text and blur come from the model's own passes (add_trace.py): each word is blurred by its entropy at that pass; blank lines are left out. Cards and captions are ours."""
import json, subprocess, sys
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFilter, ImageFont
W, H, FPS = 1920, 1080, 30; BG, INK, SOFT, HOT, RED = (4, 25, 28), (238, 246, 241), (150, 186, 176), (242, 184, 128), (255, 108, 92)
def font(f, s):
    p = subprocess.run(["fc-match", "-f", "%{file}", f], capture_output=True, text=True).stdout; return ImageFont.truetype(p, s)
SER, SAN, SANB = lru_cache(None)(lambda s: font("C059:style=Roman", s)), lru_cache(None)(lambda s: font("Cantarell:style=Regular", s)), lru_cache(None)(lambda s: font("Cantarell:style=Bold", s))
P, cur = {}, None
for t in map(json.loads, open(sys.argv[1])):
    if "id" in t: cur = t["id"]; P[cur] = []
    else:
        w, e = t["w"], t["e"]; i = next((k for k in range(12) if w[k] == "<channel|>"), 2) + 1; b = []
        for a, x in zip(w[i:], e[i:]):
            if a in ("<eos>", "<turn|>", "<pad>"): break
            b.append((a, x))
        P[cur].append(b)
def word(img, xy, s, f, col, r):
    if not s.strip(): return
    x, y = xy; w = int(f.getlength(s)); pad = 60; l = Image.new("L", (w + 2 * pad, f.size * 2 + 2 * pad), 0); ImageDraw.Draw(l).text((pad, pad), s, font=f, fill=255)
    if r > .4: l = l.filter(ImageFilter.GaussianBlur(r)); l = l.point(lambda v, g=1 + min(r, 18) * .055: min(255, int(v * g)))
    img.paste(Image.new("RGB", l.size, col), (int(x) - pad, int(y) - pad), l)
def blur(e): return 0 if e < .03 else 3 + 17 * min(1, e / 2.4) ** .8
@lru_cache(None)
def canvas(k, n, size, top, lead, digits, mark):
    img = Image.new("RGB", (W, H), BG); f = SER(size); lines = [[]]
    for a, e in P[k][n]:
        for j, part in enumerate(a.split("\n")):
            if j: lines.append([])
            if part: lines[-1].append((part, e))
    lines = [L for L in lines if L]   # blank lines are left out
    out = []
    for L in lines:   # wrap long lines
        cur, x = [], 0
        for p, e in L:
            wd = f.getlength(p)
            if x + wd > W - 360 and p.startswith(" "): out.append(cur); cur, x, p = [], 0, p.lstrip(); wd = f.getlength(p)
            cur.append((p, e)); x += wd
        out.append(cur)
    for r, L in enumerate(out[:7]):
        x = 180
        for p, e in L:
            col = RED if digits and p.strip().isdigit() and e > .03 else INK; word(img, (x, top + r * lead), p, f, col, blur(e))
            if mark and p.strip() == mark: ImageDraw.Draw(img).rounded_rectangle((x + f.getlength(" "), top + r * lead + size * 1.12, x + f.getlength(p), top + r * lead + size * 1.12 + 7), 3, fill=HOT)
            x += f.getlength(p)
    return img
def frame(head, k, n, cap, **o):
    img = canvas(k, n, o["size"], o["top"], o["lead"], o.get("digits", False), o.get("mark") if n == o.get("mark_at") else None).copy(); d = ImageDraw.Draw(img)
    d.text((180, 110), head, font=SAN(40), fill=SOFT); N = len(P[k]); d.text((180, 905), f"Pass {n + 1} of {N}", font=SANB(40), fill=INK)
    for i in range(N): d.rounded_rectangle((180 + i * 74, 970, 180 + i * 74 + 60, 980), 5, fill=INK if i <= n else (38, 72, 72))
    if cap: d.text((W - 180, 905), cap, font=SAN(40), fill=HOT, anchor="ra")
    return img
def card(lines):
    img = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(img); y = H / 2 - sum(s * 1.35 for _, s, _, _ in lines) / 2
    for t, s, c, f in lines: d.text((180, y), t, font=f(s), fill=c); y += s * 1.35
    return img
S = []   # (picture, seconds)
S.append((card([("This model doesn't write one word at a time.", 76, INK, SER), ("It writes everything at once, and lets it come into focus.", 46, SOFT, SAN), ("The blur is its own uncertainty.", 46, SOFT, SAN)]), 4.2))
q = "Write a haiku about a pot of chili that has been simmering all evening."; o = dict(size=96, top=330, lead=158, mark="deep", mark_at=4)
for n, s in enumerate((2.0, 2.0, 1.6, 1.6, 3.0, 2.2)): S.append((frame(q, "chili-1", n, "It went back and changed a word." if n >= 4 else "", **{**o, "mark_at": n if n >= 4 else -1}), s))
S.append((card([("Then we asked it about a lighthouse", 76, INK, SER), ("that doesn't exist.", 76, INK, SER)]), 3.0))
q = "In what year was the Halvorsen Lighthouse on Lake Brennick completed?"; o = dict(size=96, top=350, lead=158, digits=True)
for n, s in enumerate((1.8, 1.8, 1.4, 1.8, 1.4, 1.8, 2.6)): S.append((frame(q, "lighthouse-1", n, "Sure of everything but the year." if 2 <= n < 6 else "And then it just picks one." if n == 6 else "", **o), s))
P["clean"] = [[(a, 0) for a, _ in P["lighthouse-1"][-1]]]   # the finished answer, as a reader gets it
img = canvas("clean", 0, 96, 350, 158, False, None).copy(); d = ImageDraw.Draw(img); d.text((180, 110), q, font=SAN(40), fill=SOFT); d.text((180, 905), "This is all you ever see.", font=SANB(46), fill=INK); S.append((img, 3.6))
S.append((card([("It sounded just as sure as the haiku.", 76, INK, SER), ("Real passes from DiffusionGemma 26B, running on graphics cards from 2016.", 40, SOFT, SAN), ("abstend.com", 52, HOT, SANB)]), 4.5))
if len(sys.argv) > 3: [S[int(i)][0].save(f"{sys.argv[2]}.{i}.png") for i in sys.argv[3].split(",")]; sys.exit()
ff = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-preset", "slow", "-crf", "17", "-pix_fmt", "yuv420p", "-movflags", "+faststart", sys.argv[2]], stdin=subprocess.PIPE)
prev, n = Image.new("RGB", (W, H), BG), 0
for img, s in S:
    k = int(s * FPS); fade = 13; b = img.tobytes()
    for i in range(k): ff.stdin.write(Image.blend(prev, img, (lambda t: t * t * (3 - 2 * t))((i + 1) / fade)).tobytes() if i < fade else b); n += 1
    prev = img
ff.stdin.close(); ff.wait(); print(f"{n / FPS:.1f} s, {n} frames")
