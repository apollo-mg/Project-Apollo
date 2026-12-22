"""tools/ledger_precheck.py --deep must work from any folder (found by agy-me-01, 2026-12-22): its search opens vault/ by a relative
path, so from another folder it reported "(no hits)" and left an empty vault/chroma_db there. Runs the real tool and index.
Run: ./venv_cachyos/bin/python3 -m pytest -q tools/test_ledger_precheck.py"""
import os
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
TOOL = ROOT / "tools" / "ledger_precheck.py"
HEAD = "=== hybrid search"


def start(cwd):
    return subprocess.Popen([str(TOOL), "--deep", "prompt cache determinism"], cwd=cwd, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, env={**os.environ, "HF_HUB_OFFLINE": "1"})


def hits(out):
    body = out[out.index(HEAD):].splitlines()[1:]
    return [l.strip() for l in body[:body.index("")]]


@pytest.mark.skipif(not (ROOT / "vault" / "bm25_index.db").exists(), reason="the search index is local (gitignored)")
def test_deep_finds_the_same_hits_from_another_folder_and_leaves_nothing_there(tmp_path):
    home, away = start(ROOT), start(tmp_path)
    (a, _), (b, _) = home.communicate(timeout=120), away.communicate(timeout=120)
    assert home.returncode == away.returncode == 2
    assert len(hits(a)) >= 3 and "(no hits)" not in hits(a)
    assert hits(b) == hits(a)
    assert list(tmp_path.iterdir()) == []
