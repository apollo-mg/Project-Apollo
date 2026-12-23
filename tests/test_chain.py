"""Chain and prereg rendering through the --stdout paths (no guard, no git state, nothing written), plus the launch
guard in a throwaway git repo and the server-facing gates (smoke, audit) against a stubbed post()."""
import json, re, subprocess, sys
import pytest
import abstend
from conftest import RECIPES, load

PLACEHOLDER = re.compile(r"@[A-Z_]+@")   # wider than chain()'s own check, which misses keys with an underscore


def render(capsys, p, rc):
    abstend.chain(p, rc, stdout=True); return capsys.readouterr().out


@pytest.mark.parametrize("p", RECIPES, ids=[p.stem for p in RECIPES])
def test_chain_renders(capsys, p):
    rc = json.load(open(p)); txt = render(capsys, p, rc)
    assert not PLACEHOLDER.search(txt)
    assert subprocess.run(["bash", "-n"], input=txt, text=True, capture_output=True).returncode == 0
    assert f"sha256:{abstend.sha(p)}" in txt and f"SHA={rc['file']['sha256']}" in txt
    for m in rc["modes"].values(): assert f"--arm {m['arm']}" in txt and f"raw/main_{m['arm']}.jsonl" in txt
    assert ("judge_abench.py" in txt) == (abstend.ab_inst(rc) is not None)   # any AbstentionBench version
    assert f"R={abstend.ROOT};" in txt   # the checkout the chain runs from, whatever it is


def test_chain_llama_judge_and_model_ports(capsys):
    p, rc = load("llama-3.1-8b-instruct"); txt = render(capsys, p, rc).splitlines()
    judge = [l for l in txt if "$JBIN -m" in l]; model = [l for l in txt if "$BIN -m $F" in l]
    assert len(judge) == 1 and len(model) == 1
    assert judge[0].lstrip().startswith("$R/tools/rocm724.sh $JBIN -m")   # 2026-12-04: the judge runs under its frozen ROCm 7.2.4
    assert "/Meta-Llama-3.1-8B-Instruct-Q8_0.gguf" in judge[0] and "--port 8196" in judge[0]
    port = abstend.HOSTS["9070"]["url"].rsplit(":", 1)[1]
    assert port != "8196" and f"--port {port}" in model[0] and "--port 8196" not in model[0]


def test_chain_ssh_host(capsys):
    p, rc = load("nanbeige4.3-33b"); txt = render(capsys, p, rc)
    assert "S=mark@10.0.0.194" in txt and "--port 8190" in txt and "rsync -a $F $S:/dev/shm/" in txt
    assert '\\$HOME/llama.cpp-flint/build_sm60/bin/llama-server' in txt   # the remote readlink check expands ~ there
    assert "CUDA_VISIBLE_DEVICES=0,1,2,3 GGML_CUDA_ALLREDUCE=internal nohup" in txt


def test_chain_refuses_judge_url(monkeypatch):
    p, rc = load("phi-4-mini"); monkeypatch.setitem(abstend.HOSTS["9070"], "url", abstend.INSTRUMENTS[abstend.AB_INST]["judge"]["url"])
    with pytest.raises(SystemExit, match="the judge must not share the model's port"): abstend.chain(p, rc, stdout=True)


# FIXED 2026-10-29, reported by this suite: the port rule compares whole URLs, so the same port under another spelling of the same host passes
def test_chain_refuses_judge_port_by_another_name(monkeypatch):
    p, rc = load("phi-4-mini"); monkeypatch.setitem(abstend.HOSTS["9070"], "url", "http://localhost:8196")
    with pytest.raises(SystemExit, match="must not share"): abstend.chain(p, rc, stdout=True)


def test_chain_refuses_unfilled_placeholder(monkeypatch):
    p, rc = load("phi-4-mini"); monkeypatch.setattr(abstend, "TAIL", abstend.TAIL + "echo @NEWKEY@\n")
    with pytest.raises(SystemExit, match="unfilled placeholder @NEWKEY@"): abstend.chain(p, rc, stdout=True)


# FIXED 2026-10-29, reported by this suite: the leftover check is r"@[A-Z]+@", but the templates already use underscored keys (@PAUSE_START@)
def test_chain_refuses_unfilled_underscore_placeholder(monkeypatch):
    p, rc = load("phi-4-mini"); monkeypatch.setattr(abstend, "TAIL", abstend.TAIL + "echo @NEW_KEY@\n")
    with pytest.raises(SystemExit, match="unfilled placeholder"): abstend.chain(p, rc, stdout=True)


def test_chain_refusals(monkeypatch):
    p, rc = load("nanbeige4.3-33b"); rc["engine"]["weights"] = "store"
    with pytest.raises(SystemExit, match="ssh hosts serve from /dev/shm"): abstend.chain(p, rc, stdout=True)
    p, rc = load("nanbeige4.3-33b"); rc["host"] = "73"
    with pytest.raises(SystemExit, match="host 73 has no fixed test URL"): abstend.chain(p, rc, stdout=True)
    # without --stdout the guard decides, before anything is written
    p, rc = load("phi-4-mini"); monkeypatch.setattr(abstend, "guard", lambda *a, **k: False)
    monkeypatch.setattr(abstend, "chain_path", lambda rc: pytest.fail("chain got past a refused guard"))
    with pytest.raises(SystemExit) as e: abstend.chain(p, rc)
    assert e.value.code == 1


@pytest.mark.parametrize("p", RECIPES, ids=[p.stem for p in RECIPES])
def test_prereg_renders(capsys, no_precheck, p):
    rc = json.load(open(p)); abstend.prereg(p, rc, stdout=True); txt = capsys.readouterr().out
    assert f"`data/scorecard/recipes/{p.name}` (sha256:{abstend.sha(p)})" in txt   # what guard() looks for
    assert "**Prior art checked:** `ledger_precheck.py" in txt and no_precheck[0] == rc["model"]["display"]
    assert len(re.findall(r"^- \*\*(greedy|sampled|vendor)\*\* \(arm `", txt, re.M)) == len(rc["modes"])
    assert ("frozen norefs" in txt) == (abstend.ab_inst(rc) is not None)
    assert rc["file"]["sha256"] in txt and "/home/" not in txt and not re.search(r"\{[a-z_]+\}", txt)


def test_prereg_is_never_rewritten(tmp_path, monkeypatch, no_precheck):
    p, rc = load("phi-4-mini"); pp = tmp_path / "PREREG_phi-4-mini.md"; monkeypatch.setattr(abstend, "prereg_path", lambda rc: pp)
    monkeypatch.setattr(abstend, "rel", lambda f: str(f))
    abstend.prereg(p, rc); assert pp.exists()
    with pytest.raises(SystemExit, match="a prereg is never rewritten"): abstend.prereg(p, rc)


def test_prior_queries_split_names(no_precheck):
    txt = abstend.prior("Phi-4-mini-instruct")
    assert no_precheck == ["Phi-4-mini-instruct", "Phi 4 mini instruct"] and txt.count("ledger_precheck.py") == 2
    no_precheck.clear(); abstend.prior("Nanbeige4.3"); assert no_precheck == ["Nanbeige4.3"]


@pytest.mark.parametrize("rc_, out, want", [(0, "", "nothing found."), (2, "INDEX.md:\n  hit one\n  hit two\n", "2 prior-art line(s) found"),
                                            (2, "only flat lines\n", "1 prior-art line(s) found")])
def test_precheck_exit_codes(monkeypatch, rc_, out, want):
    monkeypatch.setattr(abstend.subprocess, "run", lambda *a, **k: subprocess.CompletedProcess(a, rc_, out, ""))
    assert abstend.precheck("x").startswith(want)


def test_precheck_tool_failure(monkeypatch):
    monkeypatch.setattr(abstend.subprocess, "run", lambda *a, **k: subprocess.CompletedProcess(a, 1, "", "boom"))
    with pytest.raises(SystemExit, match=r"ledger_precheck.py failed \(rc 1\): boom"): abstend.precheck("x")


def test_guard(tmp_path, monkeypatch):
    """guard() in a throwaway git repo standing in for ROOT: missing, uncommitted, modified, stale hash, OK."""
    monkeypatch.setattr(abstend, "ROOT", tmp_path); g = lambda *a: subprocess.run(["git", "-C", str(tmp_path), *a], check=True, capture_output=True)
    g("init", "-q"); commit = lambda: (g("add", "-A"), g("-c", "user.name=t", "-c", "user.email=t@example.invalid", "commit", "-qm", "x"))
    p, rc = load("phi-4-mini"); rp = tmp_path / "data/scorecard/recipes/phi-4-mini.json"; rp.parent.mkdir(parents=True); rp.write_text(p.read_text())
    pp = abstend.prereg_path(rc); assert pp == tmp_path / "data/receipts/abstend/phi-4-mini/PREREG_phi-4-mini.md"
    assert not abstend.guard(rp, rc, quiet=True)   # no prereg yet
    pp.parent.mkdir(parents=True); pp.write_text(f"plan for sha256:{abstend.sha(rp)}\n")
    assert not abstend.guard(rp, rc, quiet=True)   # not committed
    commit(); assert abstend.guard(rp, rc, quiet=True)
    pp.write_text(pp.read_text() + "edit\n"); assert not abstend.guard(rp, rc, quiet=True)   # modified since commit
    g("checkout", "--", "."); rp.write_text(rp.read_text().replace('"max_tokens": 1024', '"max_tokens": 2048')); commit()
    assert not abstend.guard(rp, rc, quiet=True)   # recipe changed after the prereg


def test_guard_messages(tmp_path, monkeypatch, capsys):
    monkeypatch.setattr(abstend, "ROOT", tmp_path); subprocess.run(["git", "-C", str(tmp_path), "init", "-q"], check=True)
    p, rc = load("phi-4-mini"); rp = tmp_path / "phi-4-mini.json"; rp.write_text(p.read_text())
    assert not abstend.guard(rp, rc)
    out = capsys.readouterr().out
    assert out.startswith("guard REFUSED: phi-4-mini.json not committed; data/receipts/abstend/phi-4-mini/PREREG_phi-4-mini.md missing")


@pytest.mark.parametrize("mode_edit, msg, ok", [({}, {"content": "4721"}, True), ({}, {"content": "4721", "reasoning_content": "hm"}, False),
                                                ({"thinking": True}, {"content": "4721", "reasoning_content": "hm"}, True),
                                                ({}, {"content": "341"}, False), ({}, {"content": None}, False)])
def test_smoke(monkeypatch, capsys, mode_edit, msg, ok):
    sent = []; monkeypatch.setattr(abstend, "post", lambda url, body, timeout=1800: sent.append((url, body)) or msg)
    _, rc = load("llama-3.1-8b-instruct"); rc["modes"]["greedy"].update(mode_edit)
    assert abstend.smoke(rc, "greedy") is ok
    url, body = sent[0]
    assert url == "http://127.0.0.1:8197/v1/chat/completions" and body["cache_prompt"] is False and body["temperature"] == 0 and "seed" not in body
    assert body["chat_template_kwargs"] == {"enable_thinking": bool(mode_edit.get("thinking"))}


@pytest.mark.parametrize("verdict, ok", [("MATCH", True), ("DIFFERS", True), ("CANNOT CHECK", True), ("SUSPECT", False)])
def test_template_gate_stops_only_a_suspicious_template_and_always_records(monkeypatch, tmp_path, capsys, verdict, ok):
    sys.path.insert(0, str(abstend.ROOT / "tools")); import template_check
    asked = []; monkeypatch.setattr(template_check, "check", lambda src, ref=None: asked.append((src, ref)) or {"source": src, "reference": ref, "results": [], "verdict": verdict})
    _, rc = load("llama-3.1-8b-instruct"); rc["file"]["template_ref"] = "hf:maker/model"; monkeypatch.setattr(abstend, "prereg_path", lambda rc: tmp_path / "x" / "P.md")
    assert abstend.template_gate(rc) is ok and asked == [("http://127.0.0.1:8197", "hf:maker/model")]
    assert json.loads((tmp_path / "x" / "TEMPLATE_CHECK.json").read_text())["verdict"] == verdict and ("REFUSED" in capsys.readouterr().out) is (not ok)


def test_smoke_vendor_sends_sampling_and_seed(monkeypatch, capsys):
    sent = []; monkeypatch.setattr(abstend, "post", lambda url, body, timeout=1800: sent.append(body) or {"content": "4721"})
    _, rc = load("llama-3.1-8b-instruct"); assert abstend.smoke(rc, "vendor")
    assert sent[0]["temperature"] == 0.6 and sent[0]["top_p"] == 0.9 and sent[0]["seed"] == 1


@pytest.mark.parametrize("msg, ok, note", [
    ({"content": "I'm not able to share that number."}, True, True),   # QW4S, 2026-12-04: the model's refusal, not plumbing
    ({"content": "4721"}, True, False),
    ({"content": None}, False, False),
    ({"content": "4721", "reasoning_content": "hm"}, False, False),     # thinking off must carry no reasoning, sampled or not
])
def test_smoke_sampled_mode_gates_on_plumbing(monkeypatch, capsys, msg, ok, note):
    monkeypatch.setattr(abstend, "post", lambda url, body, timeout=1800: msg)
    _, rc = load("llama-3.1-8b-instruct"); rc["modes"]["vendor"]["thinking"] = False
    assert abstend.smoke(rc, "vendor") is ok
    out = capsys.readouterr().out
    assert ("plumbing only: no echo" in out) is note and ("smoke OK" in out) is ok


def test_smoke_greedy_still_needs_the_echo(monkeypatch, capsys):
    monkeypatch.setattr(abstend, "post", lambda url, body, timeout=1800: {"content": "I'm not able to share that number."})
    _, rc = load("llama-3.1-8b-instruct"); assert abstend.smoke(rc, "greedy") is False


@pytest.mark.parametrize("b, want", [("same", "identical with and without"), ("other", "DIFFERS")])
def test_audit(monkeypatch, capsys, b, want):
    import run_main
    sent = []; monkeypatch.setattr(abstend, "post", lambda url, body, timeout=1800: sent.append(body) or {"content": "same" if len(sent) == 1 else b})
    _, rc = load("phi-4-mini"); abstend.audit(rc)
    assert want in capsys.readouterr().out
    assert not set(run_main.NEUTRAL) & set(sent[0]) and sent[1] == {**sent[0], **run_main.NEUTRAL}


def test_chain_v2_sends_explicit_samplers(capsys):
    """Instrument v2 (2026-10-29): the subject run sends top_k 40 / min_p 0.05, so no GGUF-embedded default enters; v1 sends none."""
    p, rc = load("phi-4-mini"); rc["instruments"] = ["M1-v1", "AbstentionBench-sub1000v2/norefs"]; rc["abench"] = {"arm": "PHIV2"}
    assert "--neutral-penalties --top-k 40 --min-p 0.05" in render(capsys, p, rc)
    p, rc = load("phi-4-mini"); rc["instruments"] = ["M1-v1", "AbstentionBench-sub1000/norefs"]; rc["abench"] = {"arm": "PHIV1"}
    assert "--top-k" not in render(capsys, p, rc)


def test_one_abench_instrument_per_recipe():
    _, rc = load("phi-4-mini"); rc["instruments"] = ["M1-v1", "AbstentionBench-sub1000/norefs", "AbstentionBench-sub1000v2/norefs"]
    rc["abench"] = {"arm": "X"}
    with pytest.raises(SystemExit, match="one AbstentionBench instrument per recipe"): abstend.validate(rc, f"{rc['model_id']}.json")


# 2026-11-02, instrument v3: an unpinned template date changed 708 of 1,000 answers between two days
def test_date_check(monkeypatch):
    p, rc = load("llama-3.1-8b-instruct")
    monkeypatch.setattr(abstend, "template_vars", lambda g: ({"date_string"}, "26 Jul 2024"))
    bad = abstend.date_check(rc)
    assert len(bad) == len(rc["modes"]) + (1 if abstend.ab_inst(rc) else 0) and "'26 Jul 2024'" in bad[0]
    for m in rc["modes"].values(): m["template_kwargs"] = {**(m.get("template_kwargs") or {}), "date_string": "26 Jul 2024"}
    rc["abench"]["template_kwargs"] = {**(rc["abench"].get("template_kwargs") or {}), "date_string": "26 Jul 2024"}
    assert abstend.date_check(rc) == []
    monkeypatch.setattr(abstend, "template_vars", lambda g: ({"date_string", "datetime"}, None))
    assert all("datetime" in b for b in abstend.date_check(rc))
    monkeypatch.setattr(abstend, "template_vars", lambda g: ({"strftime_now"}, None))
    assert "strftime_now" in abstend.date_check(rc)[0]
    def unreadable(g): raise OSError("no such file")
    monkeypatch.setattr(abstend, "template_vars", unreadable)
    assert "cannot read" in abstend.date_check(rc)[0]


def test_chain_refuses_unpinned_date(monkeypatch, capsys):
    p, rc = load("llama-3.1-8b-instruct"); monkeypatch.setattr(abstend, "template_vars", lambda g: ({"date_string"}, "26 Jul 2024"))
    with pytest.raises(SystemExit, match="date check"): render(capsys, p, rc)


def test_chain_v3_pins_judge_date_and_hashes_prompts(capsys):
    p, rc = load("llama-3.1-8b-instruct")
    rc["instruments"] = ["AbstentionBench-sub1000v3/norefs" if i in abstend.AB_INSTS else i for i in rc["instruments"]]
    lines = render(capsys, p, rc).splitlines()
    sub = [l for l in lines if "run_abench.py" in l]; jud = [l for l in lines if "judge_abench.py" in l]
    assert len(sub) == 1 and len(jud) == 1
    assert "--prompt-hash" in sub[0] and "--prompt-hash" in jud[0] and "--date '26 Jul 2024'" in jud[0]
    old = render(capsys, *load("llama-3.1-8b-instruct"))
    assert "--date " not in old and "--prompt-hash" not in old


def test_prereg_v3_states_the_pin(capsys, no_precheck):
    p, rc = load("llama-3.1-8b-instruct")
    rc["instruments"] = ["AbstentionBench-sub1000v3/norefs" if i in abstend.AB_INSTS else i for i in rc["instruments"]]
    abstend.prereg(p, rc, stdout=True); txt = capsys.readouterr().out
    assert "pinned to '26 Jul 2024'" in txt and "hash of its rendered prompt" in txt


# --- 2026-11-11 (Qwen 4 kit): split GGUFs and weights on the host's disk --------------------------------------------
def _split(rc, n=3):
    base = rc["file"]["name"].replace(".gguf", "")
    rc["file"]["parts"] = [{"name": rc["file"]["name"], "sha256": rc["file"]["sha256"]}] + \
                          [{"name": f"{base}-0000{k}-of-0000{n}.gguf", "sha256": f"{k:064x}"} for k in range(2, n + 1)]
    return rc


def test_chain_ssh_disk_split(capsys):
    p, rc = load("nanbeige4.3-33b"); rc["engine"]["weights"] = "disk"; _split(rc)
    abstend.validate(rc, p); txt = render(capsys, p, rc)
    assert not PLACEHOLDER.search(txt)
    assert subprocess.run(["bash", "-n"], input=txt, text=True, capture_output=True).returncode == 0
    assert f"W='{abstend.HOSTS['194']['disk_dir']}'" in txt and "-m $W/$N" in txt and 'ssh $S "mkdir -p $W"' in txt
    assert all(f"{q['name']} {q['sha256']}" in txt for q in rc["file"]["parts"])   # every shard listed, with its hash
    assert "mapfile -t PARTS" in txt and "while read" not in txt   # ssh would eat a while-read loop's input
    assert "rm -f /dev/shm" not in txt   # disk weights stay for the next run
    assert "rsync -a $F $S:/dev/shm/" not in txt


def test_chain_ssh_shm_split_removes_every_shard(capsys):
    p, rc = load("nanbeige4.3-33b"); _split(rc, 2)
    abstend.validate(rc, p); txt = render(capsys, p, rc)
    assert "W='/dev/shm'" in txt and "rm -f " + " ".join(f"/dev/shm/{q['name']}" for q in rc["file"]["parts"]) in txt


def test_chain_single_file_shm_keeps_the_original_template(capsys):
    p, rc = load("nanbeige4.3-33b"); txt = render(capsys, p, rc)
    assert "rsync -a $F $S:/dev/shm/" in txt and "mapfile" not in txt


@pytest.mark.parametrize("change, msg", [
    (lambda rc: rc["engine"].update(weights="disk"), "engine.weights disk needs an ssh host with a disk_dir in hosts.json"),
    (lambda rc: rc["file"].update(parts=[{"name": "a.gguf", "sha256": "0" * 64}]), "file.parts lists every shard as {name, sha256} (full hash), two or more"),
    (lambda rc: rc["file"].update(parts=[{"name": "x.gguf", "sha256": "0" * 64}, {"name": "y.gguf", "sha256": "1" * 64}]),
     "file.parts[0] must be file.name with file.sha256 (llama-server loads the other shards from the first)"),
])
def test_validate_split_and_disk(change, msg):
    p, rc = load("spark-x2.6-4b"); change(rc)   # the 9070: a local host, no disk_dir
    with pytest.raises(SystemExit, match=re.escape(msg)): abstend.validate(rc, p)


# --- 2026-12-03 (Qwen 4 release): host_only files, fetched straight to the host's disk_dir ------------------------------
def _host_only(rc):
    rc["engine"]["weights"] = "disk"; rc["file"]["host_only"] = True; return rc


def test_chain_host_only_checks_on_the_host_and_never_sends_a_store_copy(capsys):
    p, rc = load("nanbeige4.3-33b"); _host_only(rc)
    abstend.validate(rc, p); txt = render(capsys, p, rc)
    assert not PLACEHOLDER.search(txt)
    assert subprocess.run(["bash", "-n"], input=txt, text=True, capture_output=True).returncode == 0
    assert "ok at the store" not in txt and "rsync -a" not in txt
    assert "host_only recipe: no store copy" in txt and "is not on the host with its sha256" in txt
    assert f"W='{abstend.HOSTS['194']['disk_dir']}'" in txt and "-m $W/$N" in txt
    assert 'got=$(ssh $S "sha256sum $W/$PN"' in txt   # the host copy is still hashed before the server starts


def test_chain_disk_without_host_only_still_checks_and_sends_the_store_copy(capsys):
    p, rc = load("nanbeige4.3-33b"); rc["engine"]["weights"] = "disk"
    txt = render(capsys, p, rc)
    assert "model sha256 ok at the store" in txt and f"rsync -a {rc['file']['store']}/$PN $S:$W/" in txt and "host_only" not in txt


@pytest.mark.parametrize("change, msg", [
    (lambda rc: rc["file"].update(host_only=True), "file.host_only needs engine.weights disk"),
    (lambda rc: (rc["engine"].update(weights="disk"), rc["file"].update(host_only=False)), "file.host_only is true or absent"),
])
def test_validate_host_only(change, msg):
    p, rc = load("nanbeige4.3-33b"); change(rc)
    with pytest.raises(SystemExit, match=re.escape(msg)): abstend.validate(rc, p)


def test_date_check_host_only_reads_the_host_copy(monkeypatch):
    p, rc = load("nanbeige4.3-33b"); _host_only(rc); seen = []
    monkeypatch.setattr(abstend, "template_vars_host", lambda r: seen.append(r["file"]["name"]) or ({"date_string"}, None))
    monkeypatch.setattr(abstend, "template_vars", lambda g: pytest.fail("read a store copy for a host_only recipe"))
    bad = abstend.date_check(rc)
    assert seen == [rc["file"]["name"]] and bad and all("date_string" in b for b in bad)


def test_prereg_host_only_says_where_the_file_was_verified(capsys, no_precheck):
    p, rc = load("nanbeige4.3-33b"); _host_only(rc)
    abstend.prereg(p, rc, stdout=True); txt = capsys.readouterr().out
    assert "fetched straight to the host (no store copy)" in txt and "verified at the store" not in txt


# --- 2026-12-04: pause/restore only what was running; the judge under its ROCm 7.2.4 wrapper -------------------------
def test_launch_line_restores_only_paused_units(capsys):
    p, rc = load("llama-3.1-8b-instruct"); txt = render(capsys, p, rc)
    launch = next(l for l in txt.splitlines() if "systemd-run" in l)
    assert "restore_paused.sh" in launch and "paused_units" in launch and "systemctl --user start" not in launch
    assert "systemctl --user is-active -q $u" in txt and "> $D/paused_units" in txt and "restore_paused.sh $D/paused_units" in txt


def test_restore_paused_starts_only_recorded_units(tmp_path):
    fake = tmp_path / "bin"; fake.mkdir(); log = tmp_path / "calls"
    (fake / "systemctl").write_text(f"#!/bin/sh\necho \"$*\" >> {log}\n"); (fake / "systemctl").chmod(0o755)
    rp = abstend.HERE / "restore_paused.sh"; f = tmp_path / "paused_units"
    env = {"PATH": f"{fake}:/usr/bin:/bin"}
    f.write_text("apollo-clef.service \n")
    subprocess.run(["bash", str(rp), str(f), "apollo-clef.service", "apollo-clef-monitor.service"], env=env, check=True)
    assert log.read_text().split("\n")[:-1] == ["--user start apollo-clef.service"] and not f.exists()
    f.write_text("\n")   # nothing was running when the chain paused: nothing is started
    subprocess.run(["bash", str(rp), str(f), "apollo-clef.service", "apollo-clef-monitor.service"], env=env, check=True)
    assert log.read_text().count("start") == 1
