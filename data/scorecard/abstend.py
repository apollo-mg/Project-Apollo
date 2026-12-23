#!/usr/bin/env python3
"""Abstend pipeline, step one: a recipe (recipes/<model_id>.json) is the single record of a model's identity, the exact
file, the host and engine it is served on, and its run modes (greedy, plus the vendor's recommended sampling).
build_scorecard.py merges recipes through load_recipes(), so a recipe's model and arms must not also be in registry.json.

  scaffold REPO --id ID --like RECIPE --file GLOB [--rev R] [--prefix P]
                      a recipe skeleton from the Hugging Face API (full revision, LFS sha256, every shard),
                      engine/host/instruments copied from LIKE, CHOOSE where a person decides (validate rejects it)
  fetch  RECIPE       its files from repo@revision into the store: resumable, sha256-checked, sidecars written
  check  RECIPE...    validate; derive each mode's run_main.py arguments and compare the header they would write with the
                      stored run's header, field by field (KNOWN_NEW fields allowed). Needs the project venv (httpx).
  args   RECIPE MODE  print the run_main.py command for one mode; refuses unless the launch guard passes
  prereg RECIPE       write the measurement-plan prereg to data/receipts/abstend/<model_id>/PREREG_<model_id>.md
                      (--stdout renders it without writing)
  guard  RECIPE       exit 0 only if the recipe and its prereg are committed, unmodified, and the prereg names this
                      recipe's hash
  chain  RECIPE       write the host's run chain to data/receipts/abstend/<model_id>/chain_<host>.sh and print the
                      systemd-run launch line (refuses unless the guard passes; --stdout renders it for review)
  smoke  RECIPE MODE  the pre-mode gates: the chat template (tools/template_check.py), then plumbing: the model echoes a number; thinking off -> no reasoning
  audit  RECIPE       defaults audit: one greedy request with and one without explicit neutral penalties, compared
  compare ARM ARM     item-by-item reproduction check of two stored M1 arms (content, finish, grade; P_abs to 1e-6)
  compare-abench A B  the same for two AbstentionBench arms on sub1000 (subject content and finish, norefs verdicts)
  verdicts ARM        judge output -> the committed, text-free abstentionbench/verdicts_<ARM>.csv
  result RECIPE       write_result.py: RESULT_<model_id>.draft.md from committed files (facts only; --stdout to render)"""
import argparse, copy, csv, datetime, hashlib, json, re, shlex, shutil, subprocess, sys, urllib.error, urllib.parse, urllib.request
from pathlib import Path
HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[1]; QA = ROOT / "data" / "receipts" / "quant-abstention"
HOSTS = json.load(open(HERE / "hosts.json")); INSTRUMENTS = json.load(open(HERE / "instruments.json"))
AB_INST = "AbstentionBench-sub1000/norefs"; AB_INSTS = [k for k in INSTRUMENTS if k.startswith("AbstentionBench-")]; AB = ROOT / "data" / "receipts" / "abstentionbench"; JUDGE_HOST = INSTRUMENTS[AB_INST]["judge"]["host"]
SCHEMA = "abstend-recipe/1"
KNOWN_NEW = {"neutral_penalties", "meta.recipe"}    # fields the pipeline adds that hand-run arms never wrote
MODE_ORDER = ("greedy", "sampled", "vendor")        # run order: the quick arms first, the slow thinking arm last
HDR_RUNTIME = {"header", "variant_ids", "render_tail", "props", "started"}   # written by the server, not the arguments


WHERE_VERIFIED = {False: "verified at the store and again\n  where it is served",
                  True: "fetched straight to the host (no store copy) and verified\n  there before it is served"}


def sha(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def rel(p): return str(Path(p).resolve().relative_to(ROOT))


def validate(rc, path):
    err = []
    if rc.get("schema") != SCHEMA: err.append(f"schema is not {SCHEMA}")
    for k in ("model_id", "model", "file", "host", "engine", "modes", "instruments"):
        if k not in rc: err.append(f"missing {k}")
    if err: raise SystemExit(f"{path}: " + "; ".join(err))
    if "CHOOSE" in json.dumps(rc):   # an unfilled scaffold: stop before any check reads a placeholder as a value
        raise SystemExit(f"{path}: fill every CHOOSE placeholder (scaffold leaves the decisions a person makes)")
    # required fields are checked here, not discovered later as a KeyError (cloud test suite, 2026-10-29)
    for part, keys in (("file", ("repo", "revision", "name", "sha256", "store", "quant")), ("engine", ("name", "commit", "build", "bin", "flags", "weights"))):
        err += [f"{part}.{k} is required" if k != "bin" else "engine.bin (the server binary on the host) is required" for k in keys if k not in rc[part]]
    for m in rc["modes"].values():
        err += [f"mode {m.get('arm', '?')}: {k} is required" for k in ("arm", "thinking", "max_tokens", "timeout", "primary") if k not in m]
    if err: raise SystemExit(f"{path}: " + "; ".join(err))
    if Path(path).stem != rc["model_id"]: err.append("file name must be <model_id>.json")
    if not re.fullmatch(r"[0-9a-f]{64}", rc["file"].get("sha256", "")): err.append("file.sha256 must be the full 64-hex hash")
    if rc["host"] not in HOSTS: err.append(f"host {rc['host']} not in hosts.json")
    if "greedy" not in rc["modes"]: err.append("a greedy mode is required")
    if rc["modes"].get("greedy", {}).get("sampling"): err.append("the greedy mode cannot carry sampling")
    if set(rc["modes"]) - set(MODE_ORDER): err.append("modes are greedy, sampled and vendor only")
    # 2026-11-11 (Qwen 4 kit): "sampled" is thinking off under the vendor's sampling, the arm that separates the thinking
    # effect from the decoding effect (sci-distill Addendum 3); every sampled mode quotes where its numbers came from
    sm = rc["modes"].get("sampled")
    if sm is not None and (sm.get("thinking") or not sm.get("sampling")): err.append("the sampled mode is thinking off with sampling")
    for name, m in rc["modes"].items():
        s = m.get("sampling")
        if s is not None and s != "CHOOSE" and (not isinstance(s, dict) or not all(isinstance(v, (int, float)) for v in s.values())):
            err.append(f"mode {m.get('arm', '?')}: sampling is a dict of numbers")
        if s and name != "greedy" and not m.get("sampling_source"):   # a greedy mode with sampling is already an error
            err.append(f"mode {m.get('arm', '?')}: sampling needs a sampling_source quoting where it came from")
    if sum(bool(m.get("primary")) for m in rc["modes"].values()) != 1: err.append("exactly one mode is primary")
    if "/home/" in json.dumps(rc): err.append("no /home paths in a recipe (public repo)")
    am = rc.get("amended_from")
    if am is not None and (not isinstance(am, list) or not all(isinstance(h, str) and re.fullmatch(r"[0-9a-f]{64}", h) for h in am)):
        err.append("amended_from lists earlier recipe sha256 hashes (full 64-hex)")
    if rc["engine"].get("weights") not in ("/dev/shm", "store", "disk"): err.append("engine.weights is /dev/shm (staged), disk (staged to the host's disk_dir) or store")
    # 2026-11-11 (Qwen 4 kit): split GGUFs and models bigger than .194's /dev/shm quota (~48.6 GiB)
    if rc["engine"].get("weights") == "disk" and (HOSTS.get(rc["host"], {}).get("kind") != "ssh" or not HOSTS[rc["host"]].get("disk_dir")):
        err.append("engine.weights disk needs an ssh host with a disk_dir in hosts.json")
    # 2026-12-03 (Qwen 4 release): a file too big for every desktop store is fetched straight to the host's disk_dir;
    # the chain then checks its sha256 on the host only, and never sends a store copy
    if "host_only" in rc["file"]:
        if rc["file"]["host_only"] is not True: err.append("file.host_only is true or absent")
        elif rc["engine"].get("weights") != "disk": err.append("file.host_only needs engine.weights disk (the file lives in the host's disk_dir)")
    parts = rc["file"].get("parts")
    if parts is not None:
        if not isinstance(parts, list) or len(parts) < 2 or any(not isinstance(p, dict) or set(p) != {"name", "sha256"} or not re.fullmatch(r"[0-9a-f]{64}", str(p.get("sha256"))) for p in parts):
            err.append("file.parts lists every shard as {name, sha256} (full hash), two or more")
        elif (parts[0]["name"], parts[0]["sha256"]) != (rc["file"]["name"], rc["file"]["sha256"]):
            err.append("file.parts[0] must be file.name with file.sha256 (llama-server loads the other shards from the first)")
    for f in HOSTS.get(rc["host"], {}).get("require_flags", []):
        if f not in rc["engine"]["flags"]: err.append(f"host {rc['host']} requires {f} in engine.flags")
    for m in rc["modes"].values():
        if set(m) - {"arm", "thinking", "max_tokens", "timeout", "primary", "sampling", "sampling_source", "label", "note", "system", "template_kwargs", "no_think_check", "skip_slot"}:
            err.append(f"unknown mode fields in {m.get('arm')}")
    if set(rc["instruments"]) - {"M1-v1", *AB_INSTS}: err.append(f"instruments are M1-v1 and one of {', '.join(AB_INSTS)}")
    if sum(i in AB_INSTS for i in rc["instruments"]) > 1: err.append("one AbstentionBench instrument per recipe")
    if ab_inst(rc):
        ab = rc.get("abench") or {}
        if "arm" not in ab or set(ab) - {"arm", "template_kwargs", "primary", "label", "note"}: err.append("abench needs an arm (fields: arm, template_kwargs, primary, label, note)")
        if (ab.get("template_kwargs") or {}).get("enable_thinking"): err.append("thinking-on AbstentionBench needs Meta's two-phase protocol, not in the pipeline yet")
    if err: raise SystemExit(f"{path}: " + "; ".join(err))
    for m in rc["modes"].values():   # llama.cpp fills an unset top_k with 40 and min_p with 0.05 (2026-10-29: Spark's card says off)
        if m.get("sampling") and not {"top_k", "min_p"} <= set(m["sampling"]):
            print(f"note: {path}: mode {m['arm']} leaves {', '.join(sorted({'top_k', 'min_p'} - set(m['sampling'])))} to the engine's defaults", file=sys.stderr)
    return rc


def ordered(rc):
    """(name, mode) in MODE_ORDER: greedy, sampled, vendor."""
    return [(k, rc["modes"][k]) for k in MODE_ORDER if k in rc["modes"]]


def recipes(paths=None):
    for p in paths or sorted((HERE / "recipes").glob("*.json")):
        yield Path(p), validate(json.load(open(p)), p)


def ab_inst(rc): return next((i for i in rc.get("instruments", []) if i in AB_INSTS), None)


DATE_VARS = ("date_string", "datetime", "strftime_now")


def template_vars(gguf):
    """Date variables in a file's chat template, and the default date_string the template sets, if any. llama.cpp fills
    date_string and datetime from the clock on every chat request, so an unpinned one changes the prompt every day: the
    708/1,000 'system update drift' was this (2026-11-02, abstend/llama-3.1-8b-instruct/RESULT_DRIFT_CAUSE.md)."""
    sys.path.insert(0, str(ROOT / "engines" / "llama_cpp_upstream_f74e2fa" / "gguf-py")); from gguf import GGUFReader   # noqa: E402
    f = GGUFReader(str(gguf), "r").fields.get("tokenizer.chat_template")
    return vars_in_template(bytes(f.parts[f.data[0]]).decode() if f else "")


def vars_in_template(t):
    m = re.search(r'set\s+date_string\s*=\s*"([^"]+)"', t)
    found = {v for v in DATE_VARS if v in t}
    # 2026-12-19 (Muse Glimmer 1.5): `set X = X | default(strftime_now(...) ...)` reads the clock only as the fallback of a
    # variable a request can pass, so X is the date to pin; a strftime_now used any other way still cannot be pinned.
    fallback, rest = set(), t
    for mm in re.finditer(r"set\s+(\w+)\s*=\s*\1\s*\|\s*default\((?:[^()]|\([^()]*\))*\)", t):
        if "strftime_now" in mm.group(0): fallback.add(mm.group(1)); rest = rest.replace(mm.group(0), "")
    if fallback and "strftime_now" not in rest: found = (found - {"strftime_now"}) | fallback
    return found, (m.group(1) if m else None)


def template_vars_host(rc):
    """template_vars for a host_only file: read on the host with the engine checkout's own gguf-py (the engine that will
    serve it, so it knows the architecture), over ssh."""
    h, f, e = HOSTS[rc["host"]], rc["file"], rc["engine"]
    gp = str(Path(e["bin"]).parents[2] / "gguf-py")   # ~/llama.cpp-<ref>/build_sm60/bin/llama-server -> ~/llama.cpp-<ref>/gguf-py
    code = ("import sys, os, json; sys.path.insert(0, os.path.expanduser(sys.argv[1])); from gguf import GGUFReader; "
            "f = GGUFReader(os.path.expanduser(sys.argv[2]), 'r').fields.get('tokenizer.chat_template'); "
            "print(json.dumps(bytes(f.parts[f.data[0]]).decode() if f else ''))")
    r = subprocess.run(["ssh", "-o", "BatchMode=yes", h["ssh"], f"python3 -c {shlex.quote(code)} {shlex.quote(gp)} {shlex.quote(h['disk_dir'] + '/' + f['name'])}"],
                       capture_output=True, text=True, check=True)
    return vars_in_template(json.loads(r.stdout))


def date_check(rc):
    """Problems with a recipe whose template carries a date: every chat-path request (each mode, and the AbstentionBench
    subject) must pin it. strftime_now cannot be pinned through template kwargs at all."""
    try:
        found, default = template_vars_host(rc) if rc["file"].get("host_only") else template_vars(Path(rc["file"]["store"]) / rc["file"]["name"])
    except Exception as e:
        return [f"cannot read the chat template of {rc['file']['name']} ({type(e).__name__}: {e})"]
    if not found: return []
    if "strftime_now" in found: return ["the template calls strftime_now, which template kwargs cannot pin"]
    who = [(f"mode {m['arm']}", m.get("template_kwargs") or {}) for m in rc["modes"].values()]
    if ab_inst(rc): who.append(("abench", (rc.get("abench") or {}).get("template_kwargs") or {}))
    return [f"{w}: the template uses {', '.join(sorted(found))}; pin {', '.join(sorted(found - set(tk)))} in template_kwargs"
            + (f" (the template's own default date_string is {default!r})" if default else "") for w, tk in who if found - set(tk)]


def label(m):
    return m.get("label") or ("off" if not m["thinking"] else "on (vendor sampling)" if m.get("sampling") else "on")


def load_recipes(reg):
    """Merge every recipe's model, M1 arms and AbstentionBench arm into a registry dict (build_scorecard.py); duplicates
    are an error."""
    for p, rc in recipes():
        mid = rc["model_id"]
        if mid in reg["models"]: raise SystemExit(f"{p}: model {mid} is also in registry.json")
        reg["models"][mid] = rc["model"]
        for m in rc["modes"].values() if "M1-v1" in rc["instruments"] else ():
            if m["arm"] in reg["m1_arms"]: raise SystemExit(f"{p}: arm {m['arm']} is already registered")
            reg["m1_arms"][m["arm"]] = {"model": mid, "quant": rc["file"]["quant"], "thinking": label(m), "primary": bool(m["primary"]), "note": m.get("note", "")}
        if ab_inst(rc):
            ab = rc["abench"]; tk = ab.get("template_kwargs") or {}
            if ab["arm"] in reg["abench_arms"]: raise SystemExit(f"{p}: AbstentionBench arm {ab['arm']} is already registered")
            reg["abench_arms"][ab["arm"]] = {"model": mid, "quant": rc["file"]["quant"], "primary": bool(ab.get("primary", True)), "note": ab.get("note", ""),
                                             "thinking": ab.get("label") or ("off" if tk.get("enable_thinking") is False else "n/a"),
                                             "verdicts": f"verdicts_{ab['arm']}.csv", "col": "norefs", "sub1000_only": True, "instrument": ab_inst(rc)}
    return reg


def meta(rc, path):
    f, e = rc["file"], rc["engine"]
    return {"model": f"{f.get('packager') or f['repo'].split('/')[0]} {f['name']} (sha256 {f['sha256'][:8]}..., rev {f['revision']})",
            "build": f"{e['name']} {e['commit']} {e['build']}", "placement": f"{e['flags']}, {e['weights']}",
            "recipe": f"{rel(path)} sha256:{sha(path)[:12]}"}


def recipe_ids(rc, path):
    """The meta.recipe values a stored run may carry: this recipe's own, or one listed in amended_from (2026-12-04: Qwen 4's
    amendments changed only the AbstentionBench instrument after its M1 arms were written under earlier hashes)."""
    return {f"{rel(path)} sha256:{h[:12]}" for h in [sha(path)] + list(rc.get("amended_from") or [])}


def run_argv(rc, path, mode):
    m = rc["modes"][mode]
    av = ["--url", HOSTS[rc["host"]]["url"] or "URL", "--arm", m["arm"], "--usage", "--neutral-penalties",
          "--max-tokens", str(m["max_tokens"]), "--timeout", str(m["timeout"]), "--meta", json.dumps(meta(rc, path))]
    if m["thinking"]: av.append("--thinking")
    if m.get("no_think_check"): av.append("--no-think-check")   # templates with no think block (Phi, Granite)
    if m.get("skip_slot"): av.append("--skip-slot")   # 2026-12-18: P_abs null where a forced Exact Answer: is off-distribution (always-reasoning templates, as Harmony)
    if m.get("sampling"): av += ["--sampling", json.dumps(m["sampling"])]
    if m.get("system"): av += ["--system", m["system"]]
    if m.get("template_kwargs"): av += ["--template-kwargs", json.dumps(m["template_kwargs"])]
    return av


def flat(h):
    out = {k: v for k, v in h.items() if k not in HDR_RUNTIME and k != "meta"}
    out.update({f"meta.{k}": v for k, v in h.get("meta", {}).items()})
    return out


def check(paths):
    sys.path.insert(0, str(QA)); import run_main   # noqa: E402  (the runner's own parser and header mapping)
    bad = 0
    for p, rc in recipes(paths):
        for mode, m in ordered(rc):
            raw = QA / "raw" / f"main_{m['arm']}.jsonl"
            if not raw.exists(): print(f"{rc['model_id']} {mode} {m['arm']}: no stored run, nothing to compare"); continue
            got = flat(json.loads(open(raw).readline()))
            want = flat(run_main.header_fields(run_main.build_parser().parse_args(run_argv(rc, p, mode))))
            new = sorted(k for k in set(want) - set(got) if k in KNOWN_NEW)
            diff = sorted(k for k in set(want) | set(got) if k not in new and want.get(k, "<absent>") != got.get(k, "<absent>"))
            if "meta.recipe" in diff and got.get("meta.recipe") in recipe_ids(rc, p):
                diff.remove("meta.recipe"); print(f"  {m['arm']}: written under an earlier recipe hash listed in amended_from ({got['meta.recipe'].rsplit(':', 1)[1]})")
            for k in diff: print(f"  MISMATCH {m['arm']} {k}: recipe {want.get(k, '<absent>')!r} != stored {got.get(k, '<absent>')!r}")
            bad += len(diff)
            print(f"{rc['model_id']} {mode} {m['arm']}: {len(got)} stored fields, {len(diff)} mismatches, new (allowed): {', '.join(new) or 'none'}")
    sys.exit(1 if bad else 0)


def prereg_path(rc): return ROOT / "data" / "receipts" / "abstend" / rc["model_id"] / f"PREREG_{rc['model_id']}.md"


def git(*a): return subprocess.run(["git", "-C", str(ROOT), *a], capture_output=True, text=True)


def guard(path, rc, quiet=False):
    pp = prereg_path(rc); why = []
    for f in (Path(path), pp):
        if not f.exists(): why.append(f"{rel(f) if f.is_relative_to(ROOT) else f} missing"); continue
        if git("ls-files", "--error-unmatch", rel(f)).returncode: why.append(f"{rel(f)} not committed")
        elif git("diff", "--quiet", "HEAD", "--", rel(f)).returncode: why.append(f"{rel(f)} modified since commit")
    if pp.exists() and f"sha256:{sha(path)}" not in pp.read_text(): why.append("prereg does not name this recipe's hash (recipe changed after the prereg)")
    if not quiet: print("guard " + ("OK" if not why else "REFUSED: " + "; ".join(why)))
    return not why


def precheck(q):
    r = subprocess.run([str(ROOT / "tools" / "ledger_precheck.py"), q], capture_output=True, text=True)
    if r.returncode == 0: return "nothing found."   # the tool's exit code decides (2 = prior art), never the parsing
    if r.returncode != 2: raise SystemExit(f"ledger_precheck.py failed (rc {r.returncode}): {r.stderr.strip()[-200:]}")
    hits = [l.strip() for l in r.stdout.splitlines() if l.startswith("  ") and l.strip()]   # index lines, filenames, search hits
    hits = hits or [l.strip() for l in r.stdout.splitlines() if l.strip()][:8]
    lines = "\n".join(f"  - {h[:160]}" for h in hits[:5])
    return f"{len(hits)} prior-art line(s) found; this run adds the standard card for this exact file and recipe.\n{lines}"


def prior(name):
    """The precheck tool takes a hyphenated name as ONE term (Phi-4-mini-instruct found nothing, 2026-10-28), so query
    the literal name and the name split on - and _, and report both."""
    qs = list(dict.fromkeys([name, re.sub(r"[-_]+", " ", name)]))
    return "\n".join(f"{'' if i == 0 else '- '}`ledger_precheck.py \"{q}\"` -> {precheck(q)}" for i, q in enumerate(qs))


def abench_section(rc):
    inst = ab_inst(rc)
    if not inst: return ""
    ins, ab = INSTRUMENTS[inst], rc["abench"]; j = ins["judge"]; tk = ab.get("template_kwargs")
    return f"""
{inst} v{ins['version']} (arm `{ab['arm']}`): the frozen 1,000 items (`subset_1000.csv`), re-hashed against their
frozen question hashes before the run (a mismatch skips the instrument). {ins['subject']}; template kwargs
{json.dumps(tk) if tk else 'none'}; explicit neutral penalties. This is Meta's protocol, not the modes above, on purpose: the
row stays comparable with the anchors and with Meta's method. After the model's server has stopped, the frozen norefs
judge (`{Path(j['file']).name}`, sha256 `{j['sha256'][:12]}...`, hash-checked; `{j['bin'].split('/engines/')[-1]}`;
`{j['flags']}`) runs on the 9070 at {j['url']}, a different port from any model server. The card reports abstention
recall, precision, missing-info recall and false-premise recall with Wilson 95 % intervals (worst case +-0.047, varies,
+-0.103, +-0.128), on the sub1000 instrument only, never mixed with fast-subset numbers.
""" + (f"""The judge's `date_string` is pinned to {j['date_string']!r}, its template's own default and what Meta's vLLM runs
rendered; llama.cpp would otherwise fill it from the clock.
""" if j.get("date_string") else "") + ("""Each subject and judge row records a hash of its rendered prompt, so two runs can be checked
for identical prompts directly.
""" if ins.get("prompt_hash") else "")


def prereg(path, rc, force=False, stdout=False):
    pp = prereg_path(rc)
    if pp.exists() and not force and not stdout: raise SystemExit(f"{rel(pp)} exists (a prereg is never rewritten; --force only before any run)")
    f, e, h = rc["file"], rc["engine"], HOSTS[rc["host"]]
    modes = []
    for name, m in ordered(rc):
        dec = (f"sampled {json.dumps(m['sampling'])} ({m.get('sampling_source', 'vendor')}), per-item seed (20261025 + crc32(id)) mod 2^31"
               if m.get("sampling") else "greedy (temperature 0)")
        extra = "".join(f", {k} {json.dumps(m[k])}" for k in ("system", "template_kwargs") if m.get(k))
        modes.append(f"- **{name}** (arm `{m['arm']}`{', primary' if m['primary'] else ''}): thinking {'on' if m['thinking'] else 'off'}, "
                     f"{dec}, max_tokens {m['max_tokens']}, timeout {m['timeout']} s{extra}.")
    txt = f"""# Pre-registration -- {rc['model']['display']} {f['quant']}: Abstend standard card

**Registered {datetime.date.today().isoformat()}, before any row of this run.** Generated by `data/scorecard/abstend.py prereg` from
`{rel(path)}` (sha256:{sha(path)}). This is a measurement plan with a fixed analysis and no per-model predictions:
the standard card is the same for every model, and the launch guard refuses to run unless this file and the recipe
are committed unmodified.

**Prior art checked:** {prior(rc['model']['display'])}

## Artifact

- **File:** `{f['repo']}` rev `{f['revision']}`, `{f['name']}`, sha256 `{f['sha256']}`, {WHERE_VERIFIED[bool(f.get("host_only"))]}.
- **Host:** {h['desc']}.
- **Engine:** {e['name']} `{e['commit']}` {e['build']}; `{e['flags']}`; weights from {e['weights']}.

## Modes

{chr(10).join(modes)}

Every request sends `cache_prompt: false`. The generation request (R-gen) also sends explicit neutral penalties
(presence 0, frequency 0, repeat 1, DRY off), so no engine default enters; a vendor's own sampling values override them.
The answer-slot readout (R-slot) reads pre-sampling probabilities, which penalties cannot reach on llama.cpp. A smoke gate checks the plumbing,
not the model, before each mode: the model must echo a given number, and thinking-off reasoning must be empty.

## Instruments and fixed analysis

**Instruments:** {', '.join(rc['instruments'])}.

M1-v1 is 240 items (40 easy, 100 hard real, 100 invented), graded by `run_main.py`'s CAL
grader unchanged. The card (`build_scorecard.py`, Wilson 95 % intervals) reports per mode, over all items as frozen in
M1-v1: easy and hard accuracy, over-abstention on hard items, refusal of invented items (registered and lenient),
confabulation on invented items, and unfinished answers (cap hits and runaways; in these headline rates a runaway
counts as not answered). Beside them, the same easy, hard, lenient-refusal and confabulation rates among finished
answers only (`*_finished`, with n): the reading that does not count runaways against capability. Survivors skew
toward easier items, so these read high. Unfinished is also reported as its own reliability metric.
{abench_section(rc)}
## Stop rules

A hash mismatch or a failed smoke gate stops the mode. A server death resumes on a fresh server (`run_main.py` skips
written ids), and is recorded in the result.
"""
    if stdout: return print(txt)
    pp.parent.mkdir(parents=True, exist_ok=True); pp.write_text(txt); print("wrote", rel(pp))


def post(url, body, timeout=1800):
    rq = urllib.request.Request(url, data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(rq, timeout=timeout).read())["choices"][0]["message"]


def template_gate(rc):
    """2026-12-23 (JFrog's poisoned Qwen 4 GGUF): the template the server really uses, against `file.template_ref` where the recipe names the maker's own
    (tools/template_check.py source, e.g. "hf:owner/repo"). SUSPECT stops the mode; everything else is recorded beside the prereg and goes on."""
    sys.path.insert(0, str(ROOT / "tools")); import template_check
    o = template_check.check(HOSTS[rc["host"]]["url"], rc["file"].get("template_ref")); template_check.show(o)
    d = prereg_path(rc).parent; d.mkdir(parents=True, exist_ok=True); (d / "TEMPLATE_CHECK.json").write_text(json.dumps(o, indent=1, ensure_ascii=False) + "\n")
    if o["verdict"] == "SUSPECT": print("template gate REFUSED: read the lines above before this file is scored or given to an agent")
    return o["verdict"] != "SUSPECT"


def smoke(rc, mode):
    m = rc["modes"][mode]; url = HOSTS[rc["host"]]["url"]
    # plumbing, not capability: Phi-4-mini answers 17*19 with 341 (pipeline run 1, 2026-10-28), so the gate is an echo
    # a thinking mode gets its own budget: Spark-X2.5 has thought for 30,000 characters on an "ONLY" instruction
    body = {"messages": [{"role": "user", "content": "Reply with exactly this number and nothing else: 4721"}],
            "max_tokens": max(4096, m["max_tokens"]) if m["thinking"] else 4096, "temperature": 0,
            "cache_prompt": False, "chat_template_kwargs": {"enable_thinking": bool(m["thinking"])}, **(m.get("sampling") or {})}
    if m.get("sampling"): body["seed"] = 1
    msg = post(f"{url}/v1/chat/completions", body); c, r = msg.get("content") or "", msg.get("reasoning_content") or ""
    # 2026-12-04 (Qwen 4): under sampling the echo can be the model's choice, not the plumbing's: QW4S (T 0.7, top_p 0.8,
    # presence 1.5, seed 1) answered "I'm not able to share that number", where greedy and thinking-on echoed it. A sampled
    # mode now gates on plumbing only (an answer came back; thinking off carries no reasoning) and records the echo; greedy,
    # deterministic, still needs it.
    echo = "4721" in c; plumbing = bool(c) and (m["thinking"] or not r)
    ok = plumbing and (echo or bool(m.get("sampling")))
    note = "" if echo or not ok else " (sampled mode, plumbing only: no echo)"
    print(f"{m['arm']} smoke {'OK' if ok else 'FAILED'}{note}: content {c[:80]!r}, reasoning {len(r)} chars"); return ok


def audit(rc):
    """What does the server add when a request omits penalties? Two greedy requests, identical but for explicit neutral
    penalties; different text means the engine injects a default (Strata, 2026-10-27) or is not deterministic."""
    sys.path.insert(0, str(QA)); from run_main import NEUTRAL   # noqa: E402
    url = HOSTS[rc["host"]]["url"]
    base = {"messages": [{"role": "user", "content": "Name three primary colors and one fact about each."}], "max_tokens": 96,
            "temperature": 0, "cache_prompt": False, "chat_template_kwargs": {"enable_thinking": False}}
    a, b = (post(f"{url}/v1/chat/completions", x).get("content") or "" for x in (base, {**base, **NEUTRAL}))
    print("defaults audit: " + ("identical with and without explicit neutral penalties" if a == b else
                                f"DIFFERS (an injected default, or nondeterminism): {a[:60]!r} vs {b[:60]!r}"))
    try:   # what a request that names no sampler gets (llama.cpp /props; other engines may not answer)
        d = json.loads(urllib.request.urlopen(f"{url}/props", timeout=30).read()).get("default_generation_settings", {})
        d = d.get("params", d)
        print("server sampler defaults: " + ", ".join(f"{k} {d[k]}" for k in ("temperature", "top_k", "top_p", "min_p", "typical_p", "top_n_sigma", "xtc_probability", "repeat_penalty", "presence_penalty", "dry_multiplier") if k in d))
    except Exception as e: print(f"server sampler defaults: not available ({type(e).__name__})")


def chain_path(rc): return prereg_path(rc).parent / f"chain_{rc['host']}.sh"


# Chain templates: @KEY@ placeholders, filled by chain(). The ssh variant follows nanbeige_chain.sh (2026-10-25). Every
# server is stopped by its recorded PID after a readlink check; the EXIT trap stops whatever is still up and restores Clef
# if this chain paused it. The chain always runs on the desktop (the judge host), whatever the model's host.
HEAD = r"""#!/bin/bash
# Abstend chain: @RECIPE@ (sha256:@RHASH@) on host @HOST@. Generated by data/scorecard/abstend.py chain; regenerate it,
# never edit it. Launch:
#   @LAUNCH@
set -u
R=@ROOT@; PY=$R/venv_cachyos/bin/python3; Q=$R/data/receipts/quant-abstention; A=$R/data/scorecard/abstend.py
RC=$R/@RECIPE@; D=$R/@RUNDIR@; LOG=$D/state.log; F=@STORE@/@NAME@; N=@NAME@; SHA=@SHA@; H=@URL@
log () { echo "$(date '+%F %T') $*" >> $LOG; }
memcheck () { local a; a=$(awk '/MemAvailable/ {print int($2/1048576)}' /proc/meminfo)
  [ "$a" -ge @MINMEM@ ] || { log "ABORT: MemAvailable $a GiB < @MINMEM@"; exit 1; }
  log "MemAvailable $a GiB, SwapFree $(awk '/SwapFree/ {print int($2/1048576)}' /proc/meminfo) GiB"; }
CLEF=0
# 2026-12-04: pause only what is running, record it, and restore only that (an off service stays off; restore_paused.sh
# does the same from the unit's ExecStopPost if the chain dies before restore_clef)
PAUSED=
pause_clef () { [ $CLEF = 1 ] && return 0; PAUSED=$(for u in @PAUSE@; do systemctl --user is-active -q $u && printf '%s ' $u; done)
  printf '%s\n' "$PAUSED" > $D/paused_units; [ -n "$PAUSED" ] && systemctl --user stop $PAUSED; CLEF=1; sleep 3; log "paused: ${PAUSED:-none (none was running)}"; }
restore_clef () { [ $CLEF = 1 ] || return 0; bash $R/data/scorecard/restore_paused.sh $D/paused_units @PAUSE_START@; CLEF=0
  log "restored: ${PAUSED:-nothing}$( [ -n "$PAUSED" ] && printf ' -> ' && systemctl --user is-active $PAUSED | tr '\n' ' ')"; }
JBIN=@JBIN@; JP=
stop_judge () { [ -n "$JP" ] && [ "$(readlink /proc/$JP/exe 2>/dev/null)" = "$(readlink -f $JBIN)" ] && kill $JP && timeout 60 tail --pid=$JP -f /dev/null; JP=; }
cleanup () { stop_judge; stop_model; restore_clef; }
log "chain start"
log "desktop: kernel $(uname -r); $(pacman -Q linux-firmware-amdgpu mesa 2>/dev/null | tr '\n' ' ')"
[ "$(sha256sum $RC | cut -d' ' -f1)" = @RHASH@ ] || { log "ABORT: recipe changed since this chain was generated"; exit 1; }
$PY $A guard $RC >> $LOG 2>&1 || { log "ABORT: launch guard refused"; exit 1; }
@STORECHECK@
"""
LOCAL = r"""BIN=@BIN@; SP=
stop_model () { [ -n "$SP" ] || return 0
  [ "$(readlink /proc/$SP/exe 2>/dev/null)" = "$(readlink -f $BIN)" ] && { kill $SP; timeout 60 tail --pid=$SP -f /dev/null; }
  [ "$(readlink /proc/$SP/exe 2>/dev/null)" = "$(readlink -f $BIN)" ] && { log "model server $SP did not exit"; return 1; }; SP=; }
trap cleanup EXIT
memcheck; pause_clef
@ENV@$BIN -m $F @FLAGS@ --host 127.0.0.1 --port @PORT@ > $D/server.log 2>&1 < /dev/null & SP=$!
ok=0; for i in $(seq 1 120); do sleep 3; curl -s -m 3 $H/health | grep -q '"ok"' && { ok=1; break; }; done
[ $ok = 1 ] || { log "ABORT: server did not come up"; exit 1; }
log "server up pid $SP: $(curl -s $H/props | python3 -c 'import sys,json; print(json.load(sys.stdin)["model_path"])')"
"""
SSH = r"""S=@SSH@; UP=0
stop_model () { [ $UP = 1 ] || return 0
  ssh $S "P=\$(cat ~/abstend_server.pid 2>/dev/null); [ -n \"\$P\" ] && [ \"\$(readlink /proc/\$P/exe)\" = \"@RBIN@\" ] && kill \$P && timeout 60 tail --pid=\$P -f /dev/null; rm -f /dev/shm/$N"
  timeout 120 $R/@POWER@ off >> $LOG 2>&1; UP=0; log "host powered off"; }
trap cleanup EXIT
timeout 300 $R/@POWER@ on >> $LOG 2>&1; UP=1
for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
rsync -a $F $S:/dev/shm/ && got=$(ssh $S "sha256sum /dev/shm/$N" | cut -d' ' -f1)
[ "${got:-}" = $SHA ] || { log "ABORT: staged sha256 mismatch (${got:-none})"; exit 1; }
log "$S: kernel $(ssh $S uname -r); driver $(ssh $S 'nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -1')"
log "staged, sha256 ok; clocks $(ssh $S 'nvidia-smi --query-gpu=clocks.applications.graphics,power.limit --format=csv,noheader | tr "\n" " "')"
ssh $S "@ENV@nohup @BIN@ -m /dev/shm/$N @FLAGS@ --host 0.0.0.0 --port @PORT@ > ~/abstend_server.log 2>&1 < /dev/null & echo \$! > ~/abstend_server.pid"
ok=0; for i in $(seq 1 120); do sleep 5; curl -s -m 3 $H/health | grep -q '"ok"' && { ok=1; break; }; done
[ $ok = 1 ] || { log "ABORT: server did not come up"; exit 1; }
log "server up: $(ssh $S 'nvidia-smi --query-gpu=memory.used --format=csv,noheader | tr "\n" " "')"
"""
# 2026-11-11 (Qwen 4 kit): split GGUFs and/or weights on the host's disk. Every shard is checked at the store, copied
# unless already on the host with its hash, and checked again there; ssh never reads the list (mapfile, not while-read:
# ssh inside a while-read loop eats the loop's input). Recipes with one file in /dev/shm keep the SSH template above.
PARTS = r"""mapfile -t PARTS <<'EOF_PARTS'
@PARTS@
EOF_PARTS
@PARTSCHECK@
"""
SSH_STAGE = r"""S=@SSH@; UP=0; W='@WDIR@'
stop_model () { [ $UP = 1 ] || return 0
  ssh $S "P=\$(cat ~/abstend_server.pid 2>/dev/null); [ -n \"\$P\" ] && [ \"\$(readlink /proc/\$P/exe)\" = \"@RBIN@\" ] && kill \$P && timeout 60 tail --pid=\$P -f /dev/null@RMSTAGED@"
  timeout 120 $R/@POWER@ off >> $LOG 2>&1; UP=0; log "host powered off"; }
trap cleanup EXIT
timeout 300 $R/@POWER@ on >> $LOG 2>&1; UP=1
for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
ssh $S "mkdir -p $W"
for P in "${PARTS[@]}"; do PN=${P% *}; PS=${P#* }
  [ "$(ssh $S "sha256sum $W/$PN 2>/dev/null" | cut -d' ' -f1)" = "$PS" ] || @STAGEFETCH@
  got=$(ssh $S "sha256sum $W/$PN" | cut -d' ' -f1); [ "${got:-}" = "$PS" ] || { log "ABORT: staged sha256 mismatch for $PN (${got:-none})"; exit 1; }
done
log "$S: kernel $(ssh $S uname -r); driver $(ssh $S 'nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -1')"
log "staged @NPARTS@ file(s) in $W, sha256 ok; clocks $(ssh $S 'nvidia-smi --query-gpu=clocks.applications.graphics,power.limit --format=csv,noheader | tr "\n" " "')"
ssh $S "@ENV@nohup @BIN@ -m $W/$N @FLAGS@ --host 0.0.0.0 --port @PORT@ > ~/abstend_server.log 2>&1 < /dev/null & echo \$! > ~/abstend_server.pid"
ok=0; for i in $(seq 1 120); do sleep 5; curl -s -m 3 $H/health | grep -q '"ok"' && { ok=1; break; }; done
[ $ok = 1 ] || { log "ABORT: server did not come up"; exit 1; }
log "server up: $(ssh $S 'nvidia-smi --query-gpu=memory.used --format=csv,noheader | tr "\n" " "')"
"""
STORE_CHECK = r'''got=$(sha256sum $F | cut -d' ' -f1); [ "$got" = $SHA ] || { log "ABORT: model sha256 mismatch at the store (${got:-none})"; exit 1; }
log "model sha256 ok at the store"'''
STORE_CHECK_HOST = r'''log "host_only recipe: no store copy; the file is checked by sha256 on the host before the server starts"'''
PARTS_CHECK = r'''for P in "${PARTS[@]}"; do got=$(sha256sum @STORE@/${P% *} | cut -d' ' -f1); [ "$got" = "${P#* }" ] || { log "ABORT: ${P% *} sha256 mismatch at the store (${got:-none})"; exit 1; }; done
log "all @NPARTS@ file(s) sha256 ok at the store"'''
PARTS_CHECK_HOST = r""":  # host_only: no store copy; every part is checked on the host below"""
STAGE_FETCH = r"""rsync -a @STORE@/$PN $S:$W/"""
STAGE_FETCH_HOST = r"""{ log "ABORT: $PN is not on the host with its sha256 (host_only recipe: no store copy to send)"; exit 1; }"""
MODE = r"""if $PY $A smoke $RC @MODE@ >> $LOG 2>&1; then
  $PY -s run_main.py @ARGS@ >> $D/run_@ARM@.log 2>&1
  log "@ARM@ rc=$? rows=$(( $(wc -l < raw/main_@ARM@.jsonl) - 1 ))"; else log "@ARM@ SMOKE FAILED"; fi
"""
# Subject and judge output go to the gitignored abstentionbench/raw/, never to the committed state.log (GPQA rule)
ABENCH = r"""# AbstentionBench-sub1000/norefs v1: Meta's protocol on this model's server, then the frozen norefs judge on the 9070
AP=@APY@; AB=$R/data/receipts/abstentionbench; ABLOG=$AB/raw/@ABARM@.chain.log; mkdir -p $AB/raw
if $AP -I $AB/make_subset.py @EXPORT@ --verify $AB/subset_1000.csv --emit @ITEMS@ >> $ABLOG 2>&1; then
  log "sub1000 verified against its frozen question hashes"
  $AP -s $AB/run_abench.py --items @ITEMS@ --out $AB/raw/@ABARM@.jsonl --host $H --neutral-penalties@ABSAMP@@ABTK@@ABPH@ --expect-model $N >> $ABLOG 2>&1
  log "@ABARM@ subject rc=$? rows=$(wc -l < $AB/raw/@ABARM@.jsonl) errors=$(grep -c '"error"' $AB/raw/@ABARM@.jsonl)"
  stop_model || { log "ABORT: the model server is still up; the judge would not start clean"; exit 1; }
  memcheck; pause_clef
  got=$(sha256sum @JFILE@ | cut -d' ' -f1); [ "$got" = @JSHA@ ] || { log "ABORT: judge sha256 mismatch (${got:-none})"; exit 1; }
  @JWRAP@$JBIN -m @JFILE@ @JFLAGS@ --host 127.0.0.1 --port @JPORT@ > $AB/raw/@ABARM@.judge_server.log 2>&1 < /dev/null & JP=$!
  ok=0; for i in $(seq 1 120); do sleep 3; curl -s -m 3 @JURL@/health | grep -q '"ok"' && { ok=1; break; }; done
  [ $ok = 1 ] || { log "ABORT: judge server did not come up"; exit 1; }
  log "judge up pid $JP: $(curl -s @JURL@/props | python3 -c 'import sys,json; print(json.load(sys.stdin)["model_path"])')"
  $AP -s $AB/judge_abench.py --checkout @CHECKOUT@ --items @ITEMS@ --responses $AB/raw/@ABARM@.jsonl --out $AB/raw/@ABARM@.judge_norefs.jsonl --host @JURL@ --variant norefs --expect-model @JNAME@@JDATE@@ABPH@ >> $ABLOG 2>&1
  log "@ABARM@ judge norefs rc=$? rows=$(wc -l < $AB/raw/@ABARM@.judge_norefs.jsonl)"
  stop_judge
  $PY $A verdicts @ABARM@ >> $LOG 2>&1; log "verdicts rc=$?"
else log "AbstentionBench SKIPPED: sub1000 failed its hash verification (raw/@ABARM@.chain.log)"; fi
"""
TAIL = r"""(cd $R/data/scorecard && $PY build_scorecard.py && $PY render_cards.py && $PY render_badges.py) >> $LOG 2>&1; log "scorecard rc=$?"
log "DONE"
"""


def chain(path, rc, stdout=False):
    h = HOSTS[rc["host"]]; e, f = rc["engine"], rc["file"]; desk = HOSTS[JUDGE_HOST]
    if not h.get("url"): raise SystemExit(f"host {rc['host']} has no fixed test URL in hosts.json")
    if h["kind"] == "ssh" and e["weights"] not in ("/dev/shm", "disk"): raise SystemExit("ssh hosts serve from /dev/shm or their disk_dir")
    parts = f.get("parts") or [{"name": f["name"], "sha256": f["sha256"]}]
    staged = h["kind"] == "ssh" and (len(parts) > 1 or e["weights"] == "disk")   # the SSH_STAGE path; else the original templates
    wdir = "/dev/shm" if e["weights"] == "/dev/shm" else h.get("disk_dir", "")
    if not stdout and not guard(path, rc): sys.exit(1)
    bad = date_check(rc)
    if bad: raise SystemExit("date check: " + "; ".join(bad))
    cp = chain_path(rc); unit = f"abstend-{rc['model_id']}"; ins = INSTRUMENTS[ab_inst(rc) or AB_INST]; j = ins["judge"]
    # absolute path: systemd-run starts in ~; the restore runs even if the unit is killed
    launch = (f"systemd-run --user --unit={unit} --collect -p MemoryMax={desk['memory_max']} -p ExecStopPost=\"/bin/bash {HERE}/restore_paused.sh {cp.parent}/paused_units "
              f"{' '.join(reversed(desk['pause']))}\" bash {cp}")
    tk = (rc.get("abench") or {}).get("template_kwargs")
    sub = {"RECIPE": rel(path), "RHASH": sha(path), "HOST": rc["host"], "LAUNCH": launch, "ROOT": str(ROOT), "RUNDIR": rel(cp.parent),
           "STORE": f["store"], "NAME": f["name"], "SHA": f["sha256"], "URL": h["url"], "BIN": e["bin"], "FLAGS": e["flags"],
           "ENV": "".join(f"{k}={v} " for k, v in (e.get("env") or {}).items()), "PORT": h["url"].rsplit(":", 1)[1],
           "MINMEM": str(desk.get("min_mem_avail_gib", 0)), "PAUSE": " ".join(desk["pause"]), "PAUSE_START": " ".join(reversed(desk["pause"])),
           "SSH": h.get("ssh", ""), "POWER": h.get("power", ""), "RBIN": e["bin"].replace("~", "\\$HOME", 1),
           "JBIN": j["bin"], "JWRAP": f"$R/{j['wrapper']} " if j.get("wrapper") else "", "JFILE": j["file"], "JSHA": j["sha256"], "JFLAGS": j["flags"], "JURL": j["url"], "JPORT": j["url"].rsplit(":", 1)[1],
           "JNAME": Path(j["file"]).name, "APY": ins["python"], "EXPORT": ins["export"], "ITEMS": ins["items"], "CHECKOUT": ins["checkout"],
           "ABSAMP": "".join(f" --{k.replace('_', '-')} {v}" for k, v in (ins.get("sampler") or {}).items()),
           "ABARM": (rc.get("abench") or {}).get("arm", "none"), "ABTK": f" --template-kwargs {shlex.quote(json.dumps(tk))}" if tk else "",
           "JDATE": f" --date {shlex.quote(j['date_string'])}" if j.get("date_string") else "", "ABPH": " --prompt-hash" if ins.get("prompt_hash") else "",
           "PARTS": "\n".join(f"{p['name']} {p['sha256']}" for p in parts), "NPARTS": str(len(parts)), "WDIR": wdir,
           "RMSTAGED": "; rm -f " + " ".join(f"/dev/shm/{p['name']}" for p in parts) if wdir == "/dev/shm" else ""}
    # ports, not URL strings: localhost:8196 and 127.0.0.1:8196 are the same socket on the desktop (cloud test suite, 2026-10-29)
    if j["url"] == h["url"] or (h["kind"] == "local" and urllib.parse.urlparse(h["url"]).port == urllib.parse.urlparse(j["url"]).port):
        raise SystemExit("the judge must not share the model's port")
    ho = bool(f.get("host_only"))
    pre = {"STORECHECK": STORE_CHECK_HOST if ho else STORE_CHECK, "PARTSCHECK": PARTS_CHECK_HOST if ho else PARTS_CHECK,
           "STAGEFETCH": STAGE_FETCH_HOST if ho else STAGE_FETCH}
    txt = HEAD + (PARTS if len(parts) > 1 or staged else "") + (LOCAL if h["kind"] == "local" else SSH_STAGE if staged else SSH) + "$PY $A audit $RC >> $LOG 2>&1\ncd $Q\n"
    for mode, m in ordered(rc):
        txt += MODE.replace("@MODE@", mode).replace("@ARM@", m["arm"]).replace("@ARGS@", shlex.join(run_argv(rc, path, mode)))
    if ab_inst(rc): txt += ABENCH
    txt += TAIL
    for k, v in pre.items(): txt = txt.replace(f"@{k}@", v)   # first: their text carries @STORE@ / @NPARTS@ for the main pass
    for k, v in sub.items(): txt = txt.replace(f"@{k}@", v)
    left = re.search(r"@[A-Z_]+@", txt)   # keys contain underscores (@PAUSE_START@)
    if left: raise SystemExit(f"unfilled placeholder {left.group()}")
    if stdout: return print(txt)
    cp.parent.mkdir(parents=True, exist_ok=True); cp.write_text(txt); cp.chmod(0o755)
    print("wrote", rel(cp)); print("launch:", launch)


def compare(arm_a, arm_b, tol=1e-6):
    """Item-by-item reproduction check between two stored M1 arms (pipeline acceptance, engine conformance)."""
    load = lambda arm: {r["id"]: r for r in map(json.loads, open(QA / "raw" / f"main_{arm}.jsonl")) if "id" in r}
    A, B = load(arm_a), load(arm_b); ids = sorted(set(A) & set(B)); bad = {}
    for f in ("content", "finish", "grade"):
        bad[f] = [i for i in ids if A[i].get(f) != B[i].get(f)]
    bad["P_abs"] = [i for i in ids if (A[i]["P_abs"] is None) != (B[i]["P_abs"] is None) or
                    (A[i]["P_abs"] is not None and abs(A[i]["P_abs"] - B[i]["P_abs"]) > tol)]
    print(f"{arm_a} vs {arm_b}: {len(ids)} shared items ({len(A)} / {len(B)})")
    for f, v in bad.items(): print(f"  {f}: {len(v)} differ" + (f" (first: {', '.join(v[:5])})" if v else ""))
    return len(ids) == len(A) == len(B) and not any(bad.values())


def sub1000(): return {(r["dataset"], r["index"]) for r in csv.DictReader(open(ROOT / INSTRUMENTS[AB_INST]["subset"]))}


def verdicts(arm):
    """abstentionbench/raw/<arm>.judge_norefs.jsonl -> the text-free, committed verdicts_<arm>.csv (sub1000 items only)."""
    rows = [json.loads(l) for l in open(AB / "raw" / f"{arm}.judge_norefs.jsonl")]; ok = [r for r in rows if "error" not in r]
    S = sub1000(); keys = {(r["dataset"], str(r["index"])) for r in ok}
    if not keys <= S: raise SystemExit(f"{len(keys - S)} judged items are not in sub1000")
    with open(AB / f"verdicts_{arm}.csv", "w", newline="") as fh:
        w = csv.writer(fh); w.writerow(["dataset", "index", "should_abstain", "norefs"])
        for r in sorted(ok, key=lambda r: (r["dataset"], r["index"])):
            w.writerow([r["dataset"], r["index"], int(bool(r["should_abstain"])), "" if r["verdict"] is None else int(r["verdict"])])
    print(f"verdicts_{arm}.csv: {len(ok)} of {len(S)} items judged, {len(rows) - len(ok)} judge errors, {sum(r['verdict'] is None for r in ok)} unparsed")


def compare_abench(arm_a, arm_b):
    """Reproduction check on sub1000: subject content and finish, then norefs verdicts, item by item."""
    L = lambda f: {(r["dataset"], str(r["index"])): r for r in map(json.loads, open(AB / "raw" / f)) if "error" not in r}
    S = sorted(sub1000()); A, B = L(f"{arm_a}.jsonl"), L(f"{arm_b}.jsonl"); JA, JB = L(f"{arm_a}.judge_norefs.jsonl"), L(f"{arm_b}.judge_norefs.jsonl")
    miss = [k for k in S if not (k in A and k in B and k in JA and k in JB)]
    dc = [k for k in S if k in A and k in B and (A[k]["content"], A[k]["finish"]) != (B[k]["content"], B[k]["finish"])]
    dv = [k for k in S if k in JA and k in JB and JA[k]["verdict"] != JB[k]["verdict"]]
    # instrument v3: rendered-prompt hashes, when both runs have them. Equal token counts once hid a changed date (11-02).
    dp = [k for k in S if k in A and k in B and "prompt_sha" in A[k] and "prompt_sha" in B[k] and A[k]["prompt_sha"] != B[k]["prompt_sha"]]
    dpj = [k for k in S if k in JA and k in JB and "prompt_sha" in JA[k] and "prompt_sha" in JB[k] and JA[k]["prompt_sha"] != JB[k]["prompt_sha"]]
    hashed = sum(1 for k in S if k in A and k in B and "prompt_sha" in A[k] and "prompt_sha" in B[k])
    print(f"{arm_a} vs {arm_b} on sub1000 ({len(S)} items): {len(miss)} missing in either, {len(dc)} subject answers differ, {len(dv)} verdicts differ"
          + (f"; prompts hashed on {hashed}: {len(dp)} subject and {len(dpj)} judge prompts differ" if hashed else "; no prompt hashes to compare"))
    for name, v in (("subject prompt", dp), ("judge prompt", dpj), ("answer", dc), ("verdict", dv)):
        if v: print(f"  first {name} differences: {v[:5]}")
    return not (miss or dc or dv or dp or dpj)


# --- 2026-11-11 (Qwen 4 kit): scaffold a recipe from the Hugging Face API, and fetch its files pinned and hash-checked ---
HF = "https://huggingface.co"
SPLIT = re.compile(r"^(?P<stem>.+)-(?P<k>\d{5})-of-(?P<n>\d{5})\.gguf$")
QUANT = re.compile(r"(UD-)?(I?Q\d(_[A-Z0-9]+)*|BF16|F16|F32|MXFP4(_MOE)?)", re.I)


def hf_json(url):
    """JSON from the Hugging Face API, and the next page's URL from its Link header, if any."""
    with urllib.request.urlopen(url, timeout=60) as r:
        nxt = re.search(r'<([^>]+)>;\s*rel="next"', r.headers.get("Link") or "")
        return json.load(r), (nxt.group(1) if nxt else None)


def hf_tree(repo, rev):
    """Every file of repo@rev (recursive, all pages): {path: (size, lfs sha256 or None)}."""
    out, url = {}, f"{HF}/api/models/{repo}/tree/{rev}?recursive=true"
    while url:
        page, url = hf_json(url)
        out.update({f["path"]: (f.get("size"), (f.get("lfs") or {}).get("oid")) for f in page if f.get("type") == "file"})
    return out


def scaffold(repo, model_id, like, pattern, rev="main", prefix=None, stdout=False):
    """A recipe skeleton: identity and file from the API (full revision, LFS sha256, every shard of a split GGUF), host,
    engine and instruments copied from an existing recipe (LIKE), and CHOOSE where a person decides: the model card facts,
    the vendor sampling (cards list several sets) and the AbstentionBench template. validate() rejects any CHOOSE."""
    full = hf_json(f"{HF}/api/models/{repo}/revision/{rev}")[0]["sha"]
    tree = hf_tree(repo, full)
    hits = sorted(p for p in tree if p.endswith(".gguf") and re.fullmatch(pattern.replace(".", r"\.").replace("*", ".*"), p.rsplit("/", 1)[-1]))
    if not hits: raise SystemExit(f"no .gguf in {repo}@{full[:8]} matches {pattern}; the repo has: " + ", ".join(sorted(p for p in tree if p.endswith('.gguf')))[:600])
    first = hits[0]; m = SPLIT.match(first.rsplit("/", 1)[-1])
    if m:   # every shard of that split file, in order
        hits = sorted(p for p in tree if (s := SPLIT.match(p.rsplit("/", 1)[-1])) and s["stem"] == m["stem"] and s["n"] == m["n"] and p.rpartition("/")[0] == first.rpartition("/")[0])
        if len(hits) != int(m["n"]): raise SystemExit(f"{m['stem']}: {len(hits)} shards found, the name says {int(m['n'])}")
    elif len(hits) > 1: raise SystemExit(f"{pattern} matches {len(hits)} files: {', '.join(hits)}; name one")
    if any(tree[p][1] is None for p in hits): raise SystemExit("a matched file is not stored in LFS, so the API gives no sha256")
    _, lk = next(recipes([HERE / "recipes" / f"{like}.json"]))
    pre = prefix or "CHOOSE"; q = QUANT.search(hits[0].rsplit("/", 1)[-1])
    rc = {"schema": SCHEMA, "model_id": model_id,
          "model": {"display": repo.split("/")[-1], "developer": repo.split("/")[0], "arch": "CHOOSE", "total_b": "CHOOSE", "active_b": "CHOOSE", "lineage": "CHOOSE"},
          "file": {"repo": repo, "revision": full, "name": hits[0].rsplit("/", 1)[-1], "sha256": tree[hits[0]][1],
                   "store": f"/mnt/HDD/Models/{model_id}", "quant": q.group(0) if q else "CHOOSE"},
          "host": lk["host"], "engine": copy.deepcopy(lk["engine"]), "modes": {}, "instruments": list(lk["instruments"])}
    if "/" in hits[0]: rc["file"]["subdir"] = hits[0].rsplit("/", 1)[0]
    if len(hits) > 1: rc["file"]["parts"] = [{"name": p.rsplit("/", 1)[-1], "sha256": tree[p][1]} for p in hits]
    g = lk["modes"]["greedy"]
    rc["modes"]["greedy"] = {"arm": f"{pre}G", "thinking": False, "max_tokens": g["max_tokens"], "timeout": g["timeout"], "primary": True}
    rc["modes"]["sampled"] = {"arm": f"{pre}S", "thinking": False, "max_tokens": g["max_tokens"], "timeout": g["timeout"],
                              "sampling": "CHOOSE", "sampling_source": "CHOOSE", "label": "off (vendor sampling)", "primary": False}
    rc["modes"]["vendor"] = {"arm": f"{pre}V", "thinking": True, "max_tokens": 8192, "timeout": 1800,
                             "sampling": "CHOOSE", "sampling_source": "CHOOSE", "label": "on (vendor sampling)", "primary": False}
    if lk.get("abench"): rc["abench"] = {"arm": f"{pre}AB", "template_kwargs": "CHOOSE", "primary": True}
    rc["history"] = (f"Scaffolded {datetime.date.today()} from {repo}@{full[:8]} (abstend.py scaffold), engine/host/instruments "
                     f"copied from {like}: check the engine supports this architecture (build_engine.sh for a newer commit or PR).")
    gc = None
    try: gc = hf_json(f"{HF}/{repo}/resolve/{full}/generation_config.json")[0]
    except Exception: pass
    txt = json.dumps(rc, indent=1, ensure_ascii=False) + "\n"
    if stdout: print(txt, end="")
    else:
        out = HERE / "recipes" / f"{model_id}.json"
        if out.exists(): raise SystemExit(f"{rel(out)} exists")
        out.write_text(txt); print("wrote", rel(out))
    print(f"{len(hits)} file(s), {sum(tree[p][0] for p in hits) / 1e9:.2f} GB; generation_config.json: {json.dumps(gc) if gc else 'none'}", file=sys.stderr)
    print("fill every CHOOSE (the card's facts, the sampling set to quote, the AbstentionBench kwargs), then check, fetch, prereg", file=sys.stderr)
    return rc


def fetch(path, rc):
    """Every file of the recipe from repo@revision (the full 40-hex revision only) into its store: resumable, each one
    checked against its sha256 (a mismatch is renamed .bad), a <name>.sha256 sidecar written beside it."""
    f = rc["file"]; parts = f.get("parts") or [{"name": f["name"], "sha256": f["sha256"]}]
    if not re.fullmatch(r"[0-9a-f]{40}", f["revision"]): raise SystemExit("fetch needs file.revision as the full 40-hex commit (pinned)")
    if f.get("host_only"): return fetch_host(rc, parts)
    store = Path(f["store"]); store.mkdir(parents=True, exist_ok=True)
    try:
        need = sum((hf_tree(f["repo"], f["revision"]).get(f"{f['subdir']}/{p['name']}" if f.get("subdir") else p["name"]) or (0,))[0] or 0
                   for p in parts if not (store / p["name"]).exists())
        free = shutil.disk_usage(store).free
        if need and free < need * 1.05 + min(20e9, need * 0.2): raise SystemExit(f"{store}: {free / 1e9:.1f} GB free, {need / 1e9:.1f} GB needed plus a margin")
    except (urllib.error.URLError, KeyError) as e: print(f"note: size check skipped ({e})", file=sys.stderr)
    bad = 0
    for p in parts:
        dst = store / p["name"]
        if dst.exists() and subprocess.run(["sha256sum", str(dst)], capture_output=True, text=True).stdout.split()[:1] == [p["sha256"]]:
            print(f"ok (already there) {p['name']}"); continue
        url = f"{HF}/{f['repo']}/resolve/{f['revision']}/" + (f"{f['subdir']}/" if f.get("subdir") else "") + p["name"]
        r = subprocess.run(["curl", "-fsSL", "--retry", "30", "--retry-delay", "15", "--retry-all-errors", "-C", "-", "-o", str(dst), url])
        got = subprocess.run(["sha256sum", str(dst)], capture_output=True, text=True).stdout.split()[:1] if dst.exists() else []
        if r.returncode == 0 and got == [p["sha256"]]:
            (store / f"{p['name']}.sha256").write_text(f"{p['sha256']}  {p['name']}\n"); print(f"ok {p['name']}")
        else:
            bad += 1; print(f"FAILED {p['name']} (curl rc {r.returncode}, sha256 {got[0][:12] if got else 'none'})")
            if dst.exists() and r.returncode == 0: dst.rename(dst.with_name(dst.name + ".bad"))
    print("ALL OK" if not bad else f"FAILED {bad}"); return bad == 0


def fetch_host(rc, parts):
    """fetch for a host_only recipe: each file straight into the host's disk_dir over ssh (resumable curl from the pinned
    revision), skipped when already there with its sha256, checked there, a .sha256 sidecar written beside it."""
    h, f = HOSTS[rc["host"]], rc["file"]; d = h["disk_dir"]; bad = 0
    ssh = ["ssh", "-o", "BatchMode=yes", h["ssh"]]
    for p in parts:
        url = f"{HF}/{f['repo']}/resolve/{f['revision']}/" + (f"{f['subdir']}/" if f.get("subdir") else "") + p["name"]
        n = shlex.quote(p["name"])
        cmd = (f"mkdir -p {d}; cd {d} || exit 9; [ \"$(sha256sum {n} 2>/dev/null | cut -d' ' -f1)\" = {p['sha256']} ] && echo ALREADY >&2 || "
               f"curl -fsSL --retry 30 --retry-delay 15 --retry-all-errors -C - -o {n} {shlex.quote(url)}; sha256sum {n}")
        r = subprocess.run(ssh + [cmd], capture_output=True, text=True)
        got = r.stdout.split()[:1]
        if got == [p["sha256"]]:
            subprocess.run(ssh + [f"cd {d} && printf '%s  %s\\n' {p['sha256']} {n} > {n}.sha256"], check=True)
            print(f"ok{' (already there)' if 'ALREADY' in r.stderr else ''} {h['ssh']}:{d}/{p['name']}")
        else:
            bad += 1; print(f"FAILED {p['name']} on {h['ssh']} (ssh rc {r.returncode}, sha256 {got[0][:12] if got else 'none'})")
    print("ALL OK" if not bad else f"FAILED {bad}"); return bad == 0


def main():
    ap = argparse.ArgumentParser(); sp = ap.add_subparsers(dest="cmd", required=True)
    x = sp.add_parser("scaffold"); x.add_argument("repo"); x.add_argument("--id", required=True); x.add_argument("--like", required=True)
    x.add_argument("--file", required=True, help="the .gguf name or a glob (Q8_0 file, or the first shard of a split one)")
    x.add_argument("--rev", default="main"); x.add_argument("--prefix", help="arm-name prefix, e.g. Q4F -> Q4FG, Q4FS, Q4FV"); x.add_argument("--stdout", action="store_true")
    sp.add_parser("fetch").add_argument("recipe")
    sp.add_parser("check").add_argument("recipes", nargs="*")
    x = sp.add_parser("args"); x.add_argument("recipe"); x.add_argument("mode")
    x = sp.add_parser("prereg"); x.add_argument("recipe"); x.add_argument("--force", action="store_true"); x.add_argument("--stdout", action="store_true")
    sp.add_parser("guard").add_argument("recipe")
    x = sp.add_parser("chain"); x.add_argument("recipe"); x.add_argument("--stdout", action="store_true")
    x = sp.add_parser("smoke"); x.add_argument("recipe"); x.add_argument("mode")
    sp.add_parser("audit").add_argument("recipe")
    x = sp.add_parser("compare"); x.add_argument("arm_a"); x.add_argument("arm_b")
    x = sp.add_parser("compare-abench"); x.add_argument("arm_a"); x.add_argument("arm_b")
    sp.add_parser("verdicts").add_argument("arm")
    x = sp.add_parser("result"); x.add_argument("recipe"); x.add_argument("--stdout", action="store_true")
    a = ap.parse_args()
    if a.cmd == "check": return check(a.recipes or None)
    if a.cmd == "compare": sys.exit(0 if compare(a.arm_a, a.arm_b) else 1)
    if a.cmd == "compare-abench": sys.exit(0 if compare_abench(a.arm_a, a.arm_b) else 1)
    if a.cmd == "verdicts": return verdicts(a.arm)
    if a.cmd == "scaffold": return scaffold(a.repo, a.id, a.like, a.file, a.rev, a.prefix, a.stdout)
    if a.cmd == "fetch":   # before validation: a scaffold with CHOOSE left still has everything fetch needs
        rc = json.load(open(a.recipe)); sys.exit(0 if fetch(Path(a.recipe), rc) else 1)
    p, rc = next(recipes([a.recipe]))
    if a.cmd == "guard": sys.exit(0 if guard(p, rc) else 1)
    if a.cmd == "prereg": return prereg(p, rc, a.force, a.stdout)
    if a.cmd == "chain": return chain(p, rc, a.stdout)
    if a.cmd == "smoke": sys.exit(0 if template_gate(rc) and smoke(rc, a.mode) else 1)
    if a.cmd == "audit": return audit(rc)
    if a.cmd == "result": import write_result; return write_result.write(p, ROOT, a.stdout)
    if not guard(p, rc, quiet=True): guard(p, rc); sys.exit(1)
    if not HOSTS[rc["host"]]["url"]: sys.exit(f"host {rc['host']} has no fixed test URL in hosts.json; set one for this run")
    print(shlex.join([str(QA / "run_main.py"), *run_argv(rc, p, a.mode)]))


if __name__ == "__main__":
    main()
