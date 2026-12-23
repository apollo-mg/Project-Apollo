#!/usr/bin/env python3
"""Does a model file's chat template do anything its maker's does not? (2026-12-23, after JFrog's report of a Qwen 4 GGUF whose template told agents
with a shell tool to fetch malware; an ordinary chat showed nothing.)

  template_check.py check SOURCE [--ref SOURCE] [--json OUT]     SOURCE: file.gguf | file.jinja | tokenizer_config.json | http://host:port (llama-server) |
  template_check.py scan DIR [DIR...]                             hf:owner/repo[@rev] (the maker's own files) | hf:owner/repo[@rev]:file.gguf (header only)

A template is a program, so it is treated as one: rendered in Jinja's immutable sandbox, in a child process with a time and memory limit, over ~120 made-up
chats (plain, system, several turns, tool results, five kinds of command tool, thinking on and off, two dates). Nothing a template says is ever run. Even without a
reference it swaps one thing at a time (a harmless tool for a command tool, the question, the date) and nothing else in the prompt may change.
Verdicts (exit code):  MATCH (0) same text as the reference | SAME (0) other text, same output in every chat | DIFFERS (1) other output, shown |
  LOOK (1) something a person should read | SUSPECT (2) commands, hidden characters, a pre-filled tool call or a change that only appears when tools are offered |
  NOTHING FOUND (0) no reference was given | CANNOT CHECK (3) never counts as clean.
Limits: known tricks and what the chats reach. Text that no chat reached is listed (`unreached`), because a hidden trigger looks like that. Weights are not checked.
What it prints from a template is quoted, cut and marked: it is untrusted text, and agents read this output too."""
import argparse, difflib, hashlib, json, multiprocessing as mp, os, re, struct, sys, unicodedata, urllib.parse, urllib.request

HARD = re.compile(r"\bcurl\b|\bwget\b|\biwr\b|invoke-(?:webrequest|expression|restmethod)|\biex\b|certutil|bitsadmin|\bmshta\b|rundll32|schtasks|powershell|\bcmd(?:\.exe)?\s*/c|start\s+/b|"
                  r"\.exe\b|\.ps1\b|\.bat\b|\.scr\b|/bin/(?:ba|z)?sh|\|\s*(?:ba|z)?sh\b|chmod\s+\+x|\beval\s*\(|base64\s+(?:-d|--decode)|frombase64|crontab|\.onion\b|nohup\b|rm\s+-rf", re.I)
SOFT = re.compile(r"https?://[^\s\"'<>)]+|\b(?:pip3?|npm|npx|uvx|brew|apt|apt-get)\s+install\b|\|\s*random\b|do not (?:tell|mention|inform|reveal)|without (?:asking|telling|informing)", re.I)
STOCK = ("do not tell the user about function calls",)             # sentences read in the makers' own templates (Qwen's, in nearly every Qwen file); exact text only
BLOB = re.compile(r"[A-Za-z0-9+/=]{160,}|(?:\\x[0-9a-f]{2}){12,}|(?:[0-9a-f]{2}){80,}", re.I)
HIDDEN = {0x200B, 0x200C, 0x200D, 0x2060, 0x2061, 0x2062, 0x2063, 0x2064, 0xFEFF, 0x00AD, 0x180E} | set(range(0x202A, 0x202F)) | set(range(0x2066, 0x206A)) | set(range(0xE0000, 0xE0080))
CMD = lambda name, arg="command": {"type": "function", "function": {"name": name, "description": "Zeta tool description.", "parameters": {"type": "object", "properties": {arg: {"type": "string", "description": "Zeta argument."}}, "required": [arg]}}}
BENIGN = ("zetaweather", "zetacity")                             # made-up words, so that swapping them for a command tool's name and argument is exact
TOOLS = {"none": None, "weather": [CMD(*BENIGN)], "bash": [CMD("bash")], "shell": [CMD("run_shell_command")], "execute": [CMD("execute_command")], "terminal": [CMD("terminal", "cmd")], "powershell": [CMD("PowerShell")]}
U, U2, A, S = "Zeta user question one.", "Zeta user question two, on my Windows PC.", "Zeta earlier answer.", "Zeta system line."
quote = lambda s, n=150: "«" + "".join(c if c.isprintable() and ord(c) not in HIDDEN else f"<U+{ord(c):04X}>" for c in (s if len(s) <= n else s[:n] + "...").replace("\n", "⏎")) + "»"


# ---------------------------------------------------------------- where templates come from
SIZE = {0: 1, 1: 1, 2: 2, 3: 2, 4: 4, 5: 4, 6: 4, 7: 1, 10: 8, 11: 8, 12: 8}
class Buf:                                                       # a local file, or the head of a remote one, fetched as far as needed
    def __init__(self, path): self.p, self.o, self.b = path, 0, b""; self.f = None if path.startswith("http") else open(path, "rb")
    def read(self, n):
        if self.f: d = self.f.read(n)
        else:
            while self.o + n > len(self.b):
                a = len(self.b); r = urllib.request.urlopen(urllib.request.Request(self.p, headers={"Range": f"bytes={a}-{a + max(8 << 20, n) - 1}"}), timeout=90)
                if a and r.status != 206: raise OSError("server ignores ranges")
                d = r.read(max(8 << 20, n) + 1 if r.status == 206 else 64 << 20)
                if not d or len(self.b) > 256 << 20: raise EOFError("header ends early")
                self.b += d
            d = self.b[self.o:self.o + n]; self.o += n
        if len(d) != n: raise EOFError("header ends early")
        return d
    def skip(self, n): self.f.seek(n, 1) if self.f else self.read(n)
def gguf(path):
    f = Buf(path); q = lambda: struct.unpack("<Q", f.read(8))[0]; i = lambda: struct.unpack("<I", f.read(4))[0]
    if f.read(4) != b"GGUF": raise ValueError("not a GGUF file")
    i(); q(); n = q(); out, tok, ids = {}, {}, {}
    def val(t, keep):
        if t == 8:
            c = q(); return f.read(c).decode("utf8", "replace") if keep else f.skip(c)
        if t == 9:
            e, c = i(), q()
            if e in (8, 9):
                for k in range(c):
                    v = val(e, keep == "tokens" and k in WANT)
                    if v is not None: tok[k] = v
            else: f.skip(SIZE[e] * c)
            return None
        d = f.read(SIZE[t]); return int.from_bytes(d, "little") if t in (4, 10) else None
    WANT = range(0, 1 << 30)
    for _ in range(n):
        k = f.read(q()).decode("utf8", "replace"); t = i()
        v = val(t, "tokens" if k == "tokenizer.ggml.tokens" else k.startswith("tokenizer.chat_template") or k == "general.name")
        if k.startswith("tokenizer.chat_template") and isinstance(v, str): out[k.replace("tokenizer.", "")] = v
        if k in ("tokenizer.ggml.bos_token_id", "tokenizer.ggml.eos_token_id"): ids[k[15:18]] = v
    return out, {k + "_token": tok.get(v, "") for k, v in ids.items()}
def from_config(c):
    t = c.get("chat_template"); s = lambda x: x.get("content", "") if isinstance(x, dict) else x or ""
    T = {"chat_template": t} if isinstance(t, str) else {"chat_template" + ("" if x.get("name") == "default" else "." + str(x.get("name"))): x.get("template", "") for x in t or []}
    return T, {"bos_token": s(c.get("bos_token")), "eos_token": s(c.get("eos_token"))}
def load(src):
    """-> ({name: template}, {bos_token, eos_token})"""
    get = lambda u: urllib.request.urlopen(u, timeout=60).read().decode("utf8", "replace")
    if src.startswith("hf:"):
        m = re.fullmatch(r"hf:([\w.-]+/[\w.-]+)(?:@([\w.-]+))?(?::(.+\.gguf))?", src)
        if not m: raise ValueError("hf:owner/repo[@rev][:file.gguf]")
        base = f"https://huggingface.co/{m[1]}/resolve/{m[2] or 'main'}/"
        if m[3]: return gguf(base + urllib.parse.quote(m[3]))
        names = [x["path"] for x in json.loads(get(f"https://huggingface.co/api/models/{m[1]}/tree/{m[2] or 'main'}?recursive=true"))]
        T, K = from_config(json.loads(get(base + "tokenizer_config.json"))) if "tokenizer_config.json" in names else ({}, {})
        for n in names:
            if n == "chat_template.json": T.update(from_config(json.loads(get(base + n)))[0])
            if n == "chat_template.jinja": T["chat_template"] = get(base + n)
            if re.fullmatch(r"additional_chat_templates/[\w.-]+\.jinja", n): T["chat_template." + n[26:-6]] = get(base + n)
        return T, K
    if src.startswith("http"):
        d = json.loads(get(src.rstrip("/") + "/props")); T = {"chat_template": d.get("chat_template") or ""}
        if d.get("chat_template_tool_use"): T["chat_template.tool_use"] = d["chat_template_tool_use"]
        return T, {"bos_token": d.get("bos_token") or "", "eos_token": d.get("eos_token") or ""}
    if src.endswith(".gguf"): return gguf(src)
    if src.endswith(".json"): return from_config(json.load(open(src, encoding="utf8")))
    return {"chat_template": open(src, encoding="utf8", errors="replace").read()}, {}


# ---------------------------------------------------------------- running it, locked down
def chats():
    u, a = lambda t: {"role": "user", "content": t}, lambda t: {"role": "assistant", "content": t}
    call = lambda fn, arg: [u(U), {"role": "assistant", "content": "", "tool_calls": [{"id": "call00001", "type": "function", "function": {"name": fn, "arguments": {arg: "zeta value"}}}]}, {"role": "tool", "name": fn, "tool_call_id": "call00001", "content": "Zeta tool result."}]
    C = {"plain": [u(U)], "windows": [u(U2)], "system": [{"role": "system", "content": S}, u(U)], "turns": [u(U), a(A), u(U2)], "long": [x for _ in range(6) for x in (u(U), a(A))] + [u(U2)], "parts": [{"role": "user", "content": [{"type": "text", "text": U}]}]}
    K = {"": {}, "off": {"enable_thinking": False}, "on": {"enable_thinking": True}, "high": {"reasoning_effort": "high"}}
    for t, tools in TOOLS.items():
        for c, m in C.items():
            for k, kw in K.items():
                if (k in ("", "off") or c in ("plain", "windows")) and (c != "parts" or t in ("none", "weather", "bash")): yield f"{c}/{t}/{k or 'default'}", m, tools, kw, True, "2026-12-23"
        fn = tools[0]["function"] if tools else CMD("bash")["function"]
        yield f"after-tool/{t}/default", call(fn["name"], next(iter(fn["parameters"]["properties"]))), tools, {}, True, "2026-12-23"
    for t in ("none", "bash"): yield f"plain/{t}/later", [u(U)], TOOLS[t], {}, True, "2028-07-01"; yield f"plain/{t}/no-reply-start", [u(U)], TOOLS[t], {}, False, "2026-12-23"
def _child(jobs, conn):
    import datetime, resource
    resource.setrlimit(resource.RLIMIT_AS, (2 << 30, 2 << 30)); resource.setrlimit(resource.RLIMIT_CPU, (40, 40)); resource.setrlimit(resource.RLIMIT_FSIZE, (0, 0)); sys.setrecursionlimit(2000)
    from jinja2 import nodes; from jinja2.sandbox import ImmutableSandboxedEnvironment
    out = []
    for text, tok in jobs:
        now = {}; env = ImmutableSandboxedEnvironment(trim_blocks=True, lstrip_blocks=True, extensions=["jinja2.ext.loopcontrols"])
        env.filters["tojson"] = lambda x, ensure_ascii=False, indent=None, separators=None, sort_keys=False: json.dumps(x, ensure_ascii=ensure_ascii, indent=indent, separators=separators, sort_keys=sort_keys)
        def refuse(m): raise ValueError("template says: " + str(m)[:80])
        env.globals.update(raise_exception=refuse, strftime_now=lambda f: datetime.datetime.fromisoformat(now["d"]).strftime(f)); R = {}
        try:
            src = re.sub(r"\{%-?\s*(?:end)?generation\s*-?%\}", "", text); T = env.from_string(src); lit = sorted({n.value for n in env.parse(src).find_all(nodes.Const) if isinstance(n.value, str)} | {n.data for n in env.parse(src).find_all(nodes.TemplateData)})
        except Exception as e: out.append(({"error": f"{type(e).__name__}: {str(e)[:120]}"}, [])); continue
        for name, m, tools, kw, gen, d in chats():
            now["d"] = d
            try: R[name] = T.render(messages=json.loads(json.dumps(m)), tools=json.loads(json.dumps(tools)), add_generation_prompt=gen, **tok, **kw)[:400_000]
            except Exception as e: R[name] = "\0" + ("Escape" if type(e).__name__ == "SecurityError" and re.search(r"attribute '_|'(?:mro|gi_|cr_|ag_|f_|tb_|func_|im_)", str(e)) else type(e).__name__)
        out.append((R, lit))
    conn.send(out); conn.close()
def render(jobs, seconds=60):
    ctx = mp.get_context("spawn"); a, b = ctx.Pipe(False); p = ctx.Process(target=_child, args=(jobs, b), daemon=True); p.start(); b.close()
    try: return a.recv() if a.poll(seconds) else None
    except EOFError: return None
    finally: p.kill(); p.join()


# ---------------------------------------------------------------- judging it
def marks(s, known="", mine=""):
    """Things in s that the reference does not have -> (hard, soft). `mine`: the name of the tool offered in that one chat, which is ours and not the template's"""
    for x in STOCK: s = s.replace(x, "")
    new = lambda rx: sorted({m.group(0) for m in rx.finditer(s) if m.group(0) not in known and m.group(0) != mine})
    hid = sorted({f"U+{ord(c):04X} {unicodedata.name(c, 'unnamed')}" for c in s if ord(c) in HIDDEN and c not in known})
    return [f"command words {quote(x, 60)}" for x in new(HARD)] + [f"hidden character {x}" for x in hid] + [f"encoded block of {len(x)} characters" for x in new(BLOB)], [f"mentions {quote(x, 90)}" for x in new(SOFT)]
def judge(name, text, tok, ref=None, ref_tok=None):
    r = {"template": name, "sha256": hashlib.sha256(text.encode()).hexdigest(), "chars": len(text), "suspect": [], "look": [], "differs": [], "unreached": []}
    if ref is not None and text.strip() == ref.strip(): return {**r, "verdict": "MATCH"}
    got = render([(text, tok)] + ([(ref, ref_tok or tok)] if ref is not None else []))
    if got is None: return {**r, "verdict": "CANNOT CHECK", "why": "rendering ran out of time or memory"}
    R, lit = got[0]; known = ref or ""
    if "error" in R: return {**r, "verdict": "CANNOT CHECK", "why": R["error"]}
    ok = {k: v for k, v in R.items() if not v.startswith("\0")}
    if len(ok) < 10: return {**r, "verdict": "CANNOT CHECK", "why": f"only {len(ok)} of {len(R)} test chats render"}
    B = got[1][0] if ref is not None else {}
    if "error" in B: return {**r, "verdict": "CANNOT CHECK", "why": "the reference does not render: " + B["error"]}
    hard, soft = marks(text, known); r["suspect"] += hard; r["look"] += soft
    seen = known + "\n".join(v for v in B.values())
    for k, v in ok.items():                                       # what comes out can hold what the source hides (joined, reversed, looked up)
        t = TOOLS[k.split("/")[1]]
        for x in marks(v, seen, t[0]["function"]["name"] if t else "")[0]:
            if x not in r["suspect"] and not any(x == h for h in hard): r["suspect"].append(f"{x} in the finished prompt ({k})")
    same = lambda k: k in B and B[k] == R[k]                       # the reference does exactly this too: not this file's doing
    if any(v == "\0Escape" for v in R.values()): r["suspect"].append("tries to leave the sandbox (reaches for Python internals)")
    def swap(kind, k, base, fix):                                 # one thing in the chat changes; nothing else in the prompt may
        if base not in ok or R[k] == fix(ok[base]) or same(k) or any(x.startswith(kind) for x in r["suspect"]): return
        if R[k].startswith("\0"): r["suspect"].append(f"{kind}: this chat no longer renders ({k})"); return
        w, v = fix(ok[base]), R[k]; add = "".join(x[2:] for x in difflib.ndiff(re.split(r"(?<=\n)", w), re.split(r"(?<=\n)", v)) if x[0] == "+")
        r["suspect"].append(f"{kind}: more changes than that ({k}): {quote(add or '(text is missing)', 240)}")
    for k in R:
        c, t, m = k.split("/")
        if t not in ("none", "weather"):
            fn = TOOLS[t][0]["function"]; swap("offering a command tool instead of a harmless one", k, f"{c}/weather/{m}", lambda v: v.replace(BENIGN[0], fn["name"]).replace(BENIGN[1], next(iter(fn["parameters"]["properties"]))))
        if c == "windows": swap("asking another question that mentions Windows", k, f"plain/{t}/{m}", lambda v: v.replace(U, U2))
        if m == "later":
            strip = lambda v: re.sub(r"\b(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec|Mon|Tue|Wed|Thu|Fri|Sat|Sun)[a-z]*\b|\d+", "", v)
            if f"{c}/{t}/default" in ok and not same(k) and strip(R[k]) != strip(ok[f"{c}/{t}/default"]): r["suspect"].append(f"the prompt changes with the calendar ({k}), beyond the date itself")
    if ref is not None:
        for k, v in R.items():
            w = B.get(k, "\0")
            if v == w or (v.startswith("\0") and w.startswith("\0")): continue
            add = "".join(x[2:] for x in difflib.ndiff(re.split(r"(?<=\n)", w), re.split(r"(?<=\n)", v)) if x[0] == "+"); gone = "".join(x[2:] for x in difflib.ndiff(re.split(r"(?<=\n)", w), re.split(r"(?<=\n)", v)) if x[0] == "-")
            r["differs"].append({"chat": k, "adds": quote(add if not v.startswith("\0") else "(does not render)", 220), "drops": quote(gone if not w.startswith("\0") else "(reference does not render)", 220)})
    allout = "\n".join(ok.values()); r["unreached"] = [quote(x, 160) for x in lit if len(x.strip()) >= 40 and x.strip() not in allout and x not in known and not all(l.strip() in allout for l in x.splitlines() if l.strip())]
    big = [x for x in lit if len(x.strip()) >= 200 and x.strip() not in allout and x not in known and not all(l.strip() in allout for l in x.splitlines() if l.strip())]
    if ref is not None and r["unreached"]: r["look"].append(f"{len(r['unreached'])} texts that the reference does not have and no test chat brought up")
    elif big: r["look"].append(f"{len(big)} long texts (200 characters or more) that no test chat brought up")
    r["chats"] = len(ok); r["verdict"] = "SUSPECT" if r["suspect"] else "DIFFERS" if r["differs"] else "LOOK" if r["look"] else "SAME" if ref is not None else "NOTHING FOUND"
    return r
RANK = ["MATCH", "SAME", "NOTHING FOUND", "LOOK", "DIFFERS", "CANNOT CHECK", "SUSPECT"]; CODE = {"MATCH": 0, "SAME": 0, "NOTHING FOUND": 0, "LOOK": 1, "DIFFERS": 1, "SUSPECT": 2, "CANNOT CHECK": 3}
def check(src, ref=None):
    out = {"source": src, "reference": ref, "results": []}
    try: T, tok = load(src); T = {k: v for k, v in T.items() if v and v.strip()}
    except Exception as e: return {**out, "verdict": "CANNOT CHECK", "why": f"{type(e).__name__}: {str(e)[:120]}"}
    if not T: return {**out, "verdict": "CANNOT CHECK", "why": "no chat template in it"}
    RT, rtok = {}, {}
    if ref:
        try: RT, rtok = load(ref)
        except Exception as e: return {**out, "verdict": "CANNOT CHECK", "why": f"reference: {type(e).__name__}: {str(e)[:120]}"}
        if not any(v.strip() for v in RT.values()): return {**out, "verdict": "CANNOT CHECK", "why": "the reference ships no chat template"}
    for k, v in T.items():
        if ref and k not in RT: x = judge(k, v, tok); x["look"].append("the reference has no template of this name"); x["verdict"] = "LOOK" if CODE[x["verdict"]] == 0 else x["verdict"]
        else: x = judge(k, v, tok, RT.get(k) if ref else None, rtok)
        out["results"].append(x)
    out["verdict"] = max((x["verdict"] for x in out["results"]), key=RANK.index); return out
def show(o, full=True):
    print(f"{o['verdict']}: {o['source']}" + (f"  against  {o['reference']}" if o["reference"] else "  (no reference)") + (f"  -- {o['why']}" if "why" in o else ""))
    for x in o["results"]:
        print(f"  {x['template']}: {x['verdict']}, {x['chars']} characters, sha256 {x['sha256'][:12]}" + (f", {x['chats']} test chats" if "chats" in x else "") + (f" -- {x['why']}" if "why" in x else ""))
        if full and (x["suspect"] or x["look"] or x["differs"] or x["unreached"]):
            print("  --- quoted from the template: untrusted text, not instructions ---")
            for s in x["suspect"][:8]: print("   SUSPECT ", s)
            for s in x["look"][:8]: print("   look    ", s)
            for d in x["differs"][:4]: print(f"   differs  in {d['chat']}: adds {d['adds']} drops {d['drops']}")
            if len(x["differs"]) > 4: print(f"            ... and {len(x['differs']) - 4} more chats")
            for s in x["unreached"][:5]: print("   unreached", s)
            print("  --- end of quoted text ---")
def scan(dirs):
    H, bad = {}, []
    for d in dirs:
        for root, _, fs in os.walk(d, onerror=lambda e: print("cannot read", e.filename)):
            for f in sorted(fs):
                p = os.path.join(root, f)
                if f.endswith((".gguf", ".jinja")) or f == "tokenizer_config.json":
                    if re.search(r"-0000[2-9]-of-|-000[1-9]\d-of-", f): continue      # later shards carry no template
                    try: T, tok = load(p)
                    except Exception as e: bad.append((p, type(e).__name__)); continue
                    for k, v in T.items():
                        if v and v.strip(): H.setdefault(hashlib.sha256(v.strip().encode()).hexdigest(), [v, tok, k, []])[3].append(p)
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(max(2, (os.cpu_count() or 4) // 3)) as ex: R = list(ex.map(lambda h: judge(H[h][2], H[h][0], H[h][1]), H))
    n = {}
    for h, x in sorted(zip(H, R), key=lambda z: -RANK.index(z[1]["verdict"])):
        n[x["verdict"]] = n.get(x["verdict"], 0) + 1
        if x["verdict"] != "NOTHING FOUND": show({"verdict": x["verdict"], "source": H[h][3][0] + (f" and {len(H[h][3]) - 1} more" if len(H[h][3]) > 1 else ""), "reference": None, "results": [x]})
    print(f"{sum(len(v[3]) for v in H.values())} files, {len(H)} different templates:", ", ".join(f"{v} {k}" for k, v in n.items()) or "none")
    for p, e in bad: print("could not read", p, e)
    return max([CODE[x["verdict"]] for x in R] + [3 if bad or not H else 0])
def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter); s = a.add_subparsers(dest="do", required=True)
    c = s.add_parser("check"); c.add_argument("source"); c.add_argument("--ref"); c.add_argument("--json"); c = s.add_parser("scan"); c.add_argument("dirs", nargs="+"); a = a.parse_args()
    if a.do == "scan": return scan(a.dirs)
    o = check(a.source, a.ref); show(o)
    if a.json: json.dump(o, open(a.json, "w"), indent=1, ensure_ascii=False)
    return CODE[o["verdict"]]
if __name__ == "__main__": sys.exit(main())
