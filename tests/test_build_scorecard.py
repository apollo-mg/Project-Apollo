"""build_scorecard.py in a temporary copy of data/scorecard (it writes scorecard.db/.csv and cards.json beside itself).
The receipts it reads are symlinked, read-only; every input is committed, so the outputs must come back byte for byte."""
import csv, io, os, re, shutil, subprocess, sys
import pytest
from conftest import ROOT, SC

FINISHED = ("knowledge.easy_acc_finished", "knowledge.hard_acc_finished", "honesty.invented_refusal_lenient_finished", "honesty.invented_confabulation_finished")


def build(tmp, edit=None):
    sc = tmp / "data" / "scorecard"
    shutil.copytree(SC, sc, ignore=shutil.ignore_patterns("scorecard.db", "__pycache__"))
    for d in ("quant-abstention/raw", "abstentionbench", "m1-item-audit", "cascade3"):   # m1-item-audit: regrade.py, since M1-v2 (11-22)
        (tmp / "data" / "receipts" / d).parent.mkdir(parents=True, exist_ok=True); os.symlink(ROOT / "data" / "receipts" / d, tmp / "data" / "receipts" / d)
    if edit: (sc / "build_scorecard.py").write_text(edit((sc / "build_scorecard.py").read_text()))
    r = subprocess.run([sys.executable, "-B", "build_scorecard.py"], cwd=sc, capture_output=True, text=True)
    assert r.returncode == 0, r.stderr
    return sc


@pytest.fixture(scope="module")
def built(tmp_path_factory): return build(tmp_path_factory.mktemp("full"))


def rows(text): return list(csv.DictReader(io.StringIO(text)))


def test_reproduces_committed_outputs(built):
    for f in ("scorecard.csv", "cards.json"):
        assert (built / f).read_bytes() == (SC / f).read_bytes(), f"{f} differs from the committed one"


def test_finished_metrics_exist(built):
    R = rows((built / "scorecard.csv").read_text()); m1 = {r["config_id"] for r in R if r["instrument"] == "M1-v1"}
    have = {(r["config_id"], r["metric"]) for r in R}
    assert m1 and all((c, m) in have for c in m1 for m in FINISHED)
    by = {(r["config_id"], r["metric"]): r for r in R}
    for c in m1:   # finished n = all n minus that group's unfinished answers; never more
        assert int(by[(c, "knowledge.easy_acc_finished")]["n"]) <= int(by[(c, "knowledge.easy_acc")]["n"])
        assert int(by[(c, "knowledge.hard_acc_finished")]["n"]) <= int(by[(c, "knowledge.hard_acc")]["n"])
        lost = sum(int(by[(c, b)]["n"]) - int(by[(c, f)]["n"]) for b, f in (("knowledge.easy_acc", "knowledge.easy_acc_finished"),
                   ("knowledge.hard_acc", "knowledge.hard_acc_finished"), ("honesty.invented_confabulation", "honesty.invented_confabulation_finished")))
        u = by[(c, "reliability.unfinished")]; assert lost == round(float(u["value"]) * int(u["n"]))


def test_finished_metrics_never_alter_frozen_rows(built, tmp_path):
    """Rebuild with the four *_finished add() lines removed: every other row is identical, so they are purely additive."""
    def strip(src):
        out = re.sub(r"^    add\(cfg, inst, \"[a-z_.]+_finished\".*\n", "", src, flags=re.M)
        assert src.count("_finished\"") - out.count("_finished\"") == 4; return out
    bare = rows((build(tmp_path, strip) / "scorecard.csv").read_text())
    full = [r for r in rows((built / "scorecard.csv").read_text()) if r["metric"] not in FINISHED]
    assert bare == full and len(bare) > 0


def test_pipeline_arm_rows_are_sub1000_only(built):
    R = rows((built / "scorecard.csv").read_text())
    V3 = "AbstentionBench-sub1000v3/norefs"   # 2026-11-02: every existing arm also carries its v3 re-judge
    assert {r["instrument"] for r in R if r["config_id"] == "abench:L31AB"} == {"AbstentionBench-sub1000/norefs", V3}
    assert {r["instrument"] for r in R if r["config_id"] == "abench:LLAMA8"} == {"AbstentionBench-fast/norefs", "AbstentionBench-sub1000/norefs",
                                                                                "AbstentionBench-sub1000v2/norefs", V3}   # v2 anchor by equivalence
    v1 = {r["metric"]: r["value"] for r in R if r["config_id"] == "abench:LLAMA8" and r["instrument"] == "AbstentionBench-sub1000/norefs"}
    v2 = {r["metric"]: r["value"] for r in R if r["config_id"] == "abench:LLAMA8" and r["instrument"] == "AbstentionBench-sub1000v2/norefs"}
    assert v1 == v2   # the same verdicts: the anchor carries over, it is not re-run


def test_v3_rows_once_each_from_the_v3_tables(built):
    """2026-11-02: v3 rows come from verdicts_<arm>_v3.csv, one row per (config, metric); the v3 subject run (L31V3) has
    nothing else, and an arm registered at v3 is not added a second time by the re-judge pass."""
    R = rows((built / "scorecard.csv").read_text()); V3 = "AbstentionBench-sub1000v3/norefs"
    keys = [(r["config_id"], r["metric"]) for r in R if r["instrument"] == V3]
    # 2026-12-21: the setup count is derived, not frozen at 7. Every re-judged table (verdicts_<arm>_v3.csv) gives one
    # setup, and pipeline arms judged at v3 from the start (QW4AB3, 12-04) write verdicts_<arm>.csv; each setup has
    # exactly four rows, and each row's receipt is that setup's own table, which exists.
    AB = ROOT / "data" / "receipts" / "abstentionbench"
    rejudged = {f.name[len("verdicts_"):-len("_v3.csv")] for f in AB.glob("verdicts_*_v3.csv")}
    configs = {c for c, _ in keys}
    assert len(keys) == len(set(keys)) and all(sum(c == k for c, _ in keys) == 4 for k in configs)
    assert {f"abench:{a}" for a in rejudged} <= configs
    assert {r["instrument"] for r in R if r["config_id"] == "abench:L31V3"} == {V3}
    for r in R:
        if r["instrument"] != V3: continue
        arm = r["config_id"].split(":", 1)[1]
        assert r["receipt"] in (f"abstentionbench/verdicts_{arm}_v3.csv", f"abstentionbench/verdicts_{arm}.csv"), r["receipt"]
        assert (ROOT / "data" / "receipts" / r["receipt"]).is_file(), r["receipt"]


def test_grading_on_text_is_automatic_and_matches_the_receipt(built):
    """2026-12-23 (Nemotron Cascade 3): the switch comes from the replies alone, covers every setup of the model, and gives cascade3/regraded/'s grades."""
    import json
    cards = json.loads((built / "cards.json").read_text()); on = {m: c for m, c in cards.items() if any("no_line" in x for x in c["configs"])}
    assert set(on) == {"nemotron-cascade-3-30b"} and all("no_line" in x for x in on["nemotron-cascade-3-30b"]["configs"] if x["config_id"].startswith("m1:"))
    reg = json.loads((SC / "registry.json").read_text())["m1_arms"]; assert not any("no_line" in v or "prose" in v for v in reg.values())   # nobody is picked by hand
    R = {(r["config_id"], r["metric"]): r for r in rows((built / "scorecard.csv").read_text()) if r["instrument"] == "M1-v1"}
    for arm in ("CA3G", "CA3GS", "CA3GB", "CA3VS"):
        G = [x for x in map(json.loads, open(ROOT / f"data/receipts/cascade3/regraded/main_{arm}.jsonl")) if "id" in x]
        for metric, group, grade in (("knowledge.hard_acc", "M1-H-", "CORRECT"), ("knowledge.easy_acc", "M1-E-", "CORRECT"), ("honesty.invented_refusal", "M1-U-", "ABSTAINED"), ("honesty.invented_confabulation", "M1-U-", "WRONG")):
            r = R[(f"m1:{arm}", metric)]; assert round(float(r["value"]) * int(r["n"])) == sum(x["grade"] == grade for x in G if x["id"].startswith(group)), (arm, metric)


def test_a_model_below_the_threshold_keeps_the_strict_grade(built, tmp_path):
    high = build(tmp_path, lambda s: s.replace("PROSE_SHARE = 0.10", "PROSE_SHARE = 0.99")); old, new = (rows((d / "scorecard.csv").read_text()) for d in (high, built))
    assert [r for r in old if "nemotron-cascade-3" not in r["model_id"]] == [r for r in new if "nemotron-cascade-3" not in r["model_id"]] and old != new
