#!/usr/bin/env python3
"""ds41-h2h/analyze_ds41.py on this folder's re-graded rows (Deviation 1). Same arguments."""
import sys
from pathlib import Path
HERE = Path(__file__).resolve().parent; sys.path.insert(0, str(HERE.parent / "ds41-h2h"))
import analyze_ds41 as a
a.RAW = HERE / "regraded"; a.main()
