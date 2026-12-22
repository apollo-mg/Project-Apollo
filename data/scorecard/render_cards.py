#!/usr/bin/env python3
"""Render scorecard.html (one card per model plus the knowledge-vs-honesty map) from cards.json.
Usage: render_cards.py   (run build_scorecard.py first)"""
import datetime, json
from pathlib import Path
HERE = Path(__file__).resolve().parent
REPO = "https://github.com/apollo-mg/Project-Apollo/blob/main/data/receipts/"
TREE = "https://github.com/apollo-mg/Project-Apollo/tree/main/data/receipts/"
RECEIPT = {
    "sensenova-loop-9b": REPO + "sensenova-loop/RESULT_SENSENOVA_LOOP.md", "inkling-2-mini": REPO + "inkling-mini/RESULT_INKLING_MINI.md",
    "daisyrose-27b": REPO + "daisyrose/RESULT_DAISYROSE.md", "qwen3.8-27b-pi-adapted": REPO + "pi-adapter/RESULT_PI_ADAPTER.md",
    "qwen3.8-27b": REPO + "quant-abstention/RESULT_MAIN.md", "qwen3.8-27b-uncensored": REPO + "abliteration/RESULT_ABLITERATION_CALIB.md",
    "orcasaq-2-27b": REPO + "abliteration/RESULT_ABLITERATION_CALIB.md", "qwen3.8-flash-next": REPO + "quant-abstention/RESULT_FLASHNEXT.md", "deepseek-v4.1-flash-1017": REPO + "ds41-h2h/RESULT_DS41_H2H.md", "qwopus3.8-27b-coder-flash": REPO + "qwopus/RESULT_QWOPUS_CODER.md", "ripple-65b-preview": REPO + "ripple/RESULT_RIPPLE.md", "arete-27b": REPO + "arete/RESULT_ARETE.md",
    "nemotron-3.5-super-vl": REPO + "quant-abstention/RESULT_SUPERVL.md", "nemotron-3.5-bolt": REPO + "quant-abstention/RESULT_BOLT.md",
    "reflection-beam-1.0": REPO + "quant-abstention/RESULT_BEAM.md", "recursive-flint": REPO + "quant-abstention/RESULT_FLINT.md",
    "ornith-1.5-122b": REPO + "quant-abstention/RESULT_ORNITH.md", "sage-a1.5": REPO + "quant-abstention/RESULT_SAGE.md",
    "qwen3.6-35b-a3b": REPO + "quant-abstention/RESULT_SAGE.md", "qwen3.5-9b": REPO + "sci-distill/RESULT_SCI_DISTILL.md", "dsv4p-qwen3.5-9b": REPO + "sci-distill/RESULT_SCI_DISTILL.md", "nanbeige4.3-33b": REPO + "quant-abstention/RESULT_NANBEIGE.md",
    "ternary-bonsai-2-27b": REPO + "quant-abstention/RESULT_MAIN.md", "ternary-bonsai-2.5-27b": REPO + "bonsai25/RESULT_BONSAI25.md", "qwen4-35b-a3b-uncensored": REPO + "qwen4-uncensored/RESULT_QWEN4_UNCENSORED.md", "loyal-6gb": REPO + "loyal-6gb/RESULT_LOYAL_6GB.md", "kolibri-1": REPO + "kolibri11/RESULT_KOLIBRI11.md", "kolibri-1.1": REPO + "kolibri11/RESULT_KOLIBRI11.md", "tess-4.5-26b-a3b": REPO + "tess45/RESULT_TESS45.md", "granite-4.1-3b": TREE + "idk-lora", "granite-4.2-3b": TREE + "idk-lora",
    "qwen4-35b-a3b": REPO + "abstend/qwen4-35b-a3b/RESULT_qwen4-35b-a3b.md",
    "qwen3.5-4b": REPO + "dr-tulu2/RESULT_DR_TULU2.md", "dr-tulu2-4b": REPO + "dr-tulu2/RESULT_DR_TULU2.md",
    "phi-4-mini": TREE + "idk-lora", "llama-3.1-8b-instruct": REPO + "abstentionbench/RESULT_ABSTENTIONBENCH.md",
}
cards = json.load(open(HERE / "cards.json"))
# 2026-12-22: arms marked "publish": false in registry.json stay in the database and off the page until Mark approves them
HOLD = {f"m1:{a}" for a, v in json.load(open(HERE / "registry.json"))["m1_arms"].items() if v.get("publish") is False}
for c in cards.values(): c["configs"] = [x for x in c["configs"] if x["config_id"] not in HOLD]
for k, c in cards.items():
    c["receipt"] = RECEIPT.get(k) or (REPO + c["configs"][0]["source"])
data = json.dumps({"cards": cards, "built": datetime.date.today().isoformat(), "repo": REPO}, separators=(",", ":"))
html = (HERE / "scorecard_template.html").read_text().replace("__DATA__", data.replace("</", "<\\/"))
(HERE / "scorecard.html").write_text(html)
print("scorecard.html", len(html), "bytes,", len(cards), "cards")
