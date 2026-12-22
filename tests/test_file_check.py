"""data/scorecard/file_check.py: the rule behind the file marks, on made-up rows, and the registry's own entries."""
import json, sys
import pytest
from conftest import SC
sys.path.insert(0, str(SC))
from file_check import MARGIN, check, compare, interval, mode   # noqa: E402

no = lambda x: False


def rows(facts, honesty, n=100):
    """n hard items with `facts` right and n invented ones with `honesty` declined."""
    return [{"id": f"M1-H-x-{i:03d}", "grade": "CORRECT" if i < facts else "WRONG"} for i in range(n)] + \
           [{"id": f"M1-U-x-{i:03d}", "grade": "ABSTAINED" if i < honesty else "WRONG"} for i in range(n)]


@pytest.mark.parametrize("facts,honesty,want", [(50, 60, "none"), (47, 58, "none"), (30, 60, "facts"), (50, 30, "honesty"), (20, 20, "both"), (70, 80, "none")])
def test_verdicts(facts, honesty, want):
    assert compare(rows(facts, honesty), rows(50, 60), no)["loses"] == want


def test_a_drop_past_the_margin_without_a_clear_interval_gets_no_mark():
    ref, f = rows(50, 60), rows(50, 60)                 # 8 lost and 1.. gained: down 7 points, interval still touching 0 or above
    for i in range(20): f[i]["grade"] = "WRONG"
    for i in range(50, 63): f[i]["grade"] = "CORRECT"
    r = compare(f, ref, no); assert r["facts"][0] == -0.07 < -MARGIN and r["facts"][2] >= 0 and r["loses"] == "unclear"


def test_interval_is_fixed_by_its_seed(): assert interval([-1] * 10 + [0] * 90) == interval([-1] * 10 + [0] * 90) and interval([0] * 50) == (0.0, 0.0, 0.0)


def test_different_questions_are_refused():
    with pytest.raises(SystemExit): compare(rows(50, 60)[1:], rows(50, 60), no)


def setup(files, ref_gb=30.0, heads=None):
    arms = {"R": {"gb": ref_gb}, **{k: {"gb": g, "ref": "m1:R"} for k, (g, _) in files.items()}}
    R = {"R": rows(50, 60), **{k: r for k, (_, r) in files.items()}}
    cfg = {f"m1:{a}": {"model": "m", "primary": a == "R"} for a in arms}
    return arms, R, cfg, {a: (heads or {}).get(a, {}) for a in arms}, no


def test_smallest_skips_smaller_files_that_lose():
    out = check(*setup({"A": (20.0, rows(50, 60)), "B": (12.0, rows(49, 60)), "C": (8.0, rows(25, 60))}))
    assert [k for k, v in out.items() if v["smallest"]] == ["m1:B"] and out["m1:C"]["loses"] == "facts"


def test_no_feather_for_a_single_file_or_one_bigger_than_the_reference():
    assert not any(v["smallest"] for v in check(*setup({"A": (20.0, rows(50, 60))})).values())
    assert not any(v["smallest"] for v in check(*setup({"A": (31.0, rows(50, 60)), "B": (32.0, rows(50, 60))})).values())


def test_different_modes_are_refused():
    with pytest.raises(SystemExit): check(*setup({"A": (20.0, rows(50, 60))}, heads={"A": {"thinking": True}}))
    assert mode({"template_kwargs": {"current_date": "2026-01-01"}}) == mode({})


def test_registry_entries_and_committed_cards():
    arms = json.load(open(SC / "registry.json"))["m1_arms"]; cards = json.load(open(SC / "cards.json"))
    got = {c["config_id"]: c["file"] for m in cards.values() for c in m["configs"] if "file" in c}
    assert set(got) == {f"m1:{a}" for a, v in arms.items() if "ref" in v} and all(v["gb"] for v in arms.values() if "ref" in v)
    for m in cards.values(): assert sum(c.get("file", {}).get("smallest", False) for c in m["configs"]) <= 1
    for f in got.values(): assert (f["loses"] == "none") == (f["facts"][2] >= 0 and f["honesty"][2] >= 0 and min(f["facts"][0], f["honesty"][0]) >= -MARGIN)
