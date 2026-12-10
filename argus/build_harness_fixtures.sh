#!/usr/bin/env bash
# Fixtures for the harness-menu A/B (data/receipts/harness-bash/). Hermes Agent 0.22.5 (the argus pin), two arms side by
# side, each with its own worlds, HERMES_HOME and gateway port (make_fixture.sh), on both v5 worlds:
#   hfA, hfB  -> FULL arm: platform_toolsets.acp [hermes-acp], model via the logging proxy on 127.0.0.1:8093
#   htA, htB  -> BASH arm: platform_toolsets.acp [terminal],   model via the logging proxy on 127.0.0.1:8094
# Both arms: SKILL.md bound to 0.22.5's python (the sandbox mounts only that tree), and the same SOUL.md = Hermes's default
# identity + the google-workspace skill body, so the CLI is findable without skill tools (REVIEW_1 finding 1).
# make_fixture.sh anchors the calendar to TODAY IN UTC: build on the run's UTC date. Old fixtures go to the trash.
set -euo pipefail
A=$(cd "$(dirname "$0")" && pwd)
HA=/mnt/TG_2TB/AI/hermes-agent-argus; PY=$HA/.venv/bin/python
[ -x "$PY" ] || { echo "no 0.22.5 venv python at $PY"; exit 1; }
for spec in hfA:8675:A:8093:hermes-acp hfB:8676:B:8093:hermes-acp htA:8677:A:8094:terminal htB:8678:B:8094:terminal; do
    IFS=: read -r FX GW WORLD MPORT TS <<< "$spec"
    for old in "$A/fixtures/$FX" "$A/fixtures/$FX.agent-home.pristine.tar"; do [ -e "$old" ] && gio trash "$old"; done
    if [ "$WORLD" = B ]; then WORLD=B "$A/make_fixture.sh" "$FX" "$GW" >/dev/null; else "$A/make_fixture.sh" "$FX" "$GW" >/dev/null; fi
    H="$A/fixtures/$FX/agent-home"; CFG="$H/config.yaml"; SK="$H/skills/google/google-workspace/SKILL.md"
    "$PY" "$A/install_skill.py" --hermes-home "$H" --gapi "$A/fixtures/$FX/fake-google/scripts/google_api.py" --python "$PY" >/dev/null
    grep -q "$PY" "$SK" || { echo "FAIL: $FX SKILL.md not bound to 0.22.5 python"; exit 1; }
    grep -q "fixtures/$FX/fake-google" "$SK" || { echo "FAIL: $FX SKILL.md not bound to its world"; exit 1; }
    sed -i "s|^\(  base_url: \)http://[^ ]*/v1|\1http://127.0.0.1:$MPORT/v1|; s|^\(  default: \).*|\1Qwen4-35B-A3B|" "$CFG"
    grep -q "base_url: http://127.0.0.1:$MPORT/v1" "$CFG" || { echo "FAIL: $FX not pointed at :$MPORT"; exit 1; }
    # pin Hermes's context window to the server's real slot size: otherwise it resolves one from probes/catalogs (Qwen 4 is
    # natively 1M) and the larger FULL prompt could overflow before Hermes compresses (advisor, 2026-12-10)
    grep -q '^  context_length:' "$CFG" && { echo "FAIL: master config already sets context_length"; exit 1; }
    sed -i "s|^\(  default: Qwen4-35B-A3B\)$|\1\n  context_length: 65536|" "$CFG"
    grep -q '^  context_length: 65536$' "$CFG" || { echo "FAIL: $FX context_length not set"; exit 1; }
    grep -q '^platform_toolsets:' "$CFG" && { echo "FAIL: master config already sets platform_toolsets"; exit 1; }
    grep -q -E '^(agent|tools):' "$CFG" && { echo "FAIL: master config already has agent:/tools:"; exit 1; }
    # Hermes 0.22.5 sends agent.reasoning_effort on every request (default "medium", which Qwen 4's template rejects with a
    # 500): pin "high", the level the server is also told. BASH also turns tool search off: with only [terminal] enabled its
    # bridge could reach nothing but process_manage, and a bash-only arm should not carry three meta-tools.
    printf '\n# harness-bash arm (build_harness_fixtures.sh)\nplatform_toolsets:\n  acp: [%s]\nagent:\n  reasoning_effort: "high"\n' "$TS" >> "$CFG"
    [ "$TS" = terminal ] && printf 'tools:\n  tool_search:\n    enabled: "off"\n' >> "$CFG"
    # SOUL.md: the default identity (argus master copy) + the skill body without its frontmatter
    { cat "$A/agent-home/SOUL.md"; printf '\n\n'; awk 'BEGIN{f=0} /^---$/{f++; next} f>=2' "$SK"; } > "$H/SOUL.md"
    tar -cf "$A/fixtures/$FX.agent-home.pristine.tar" -C "$A/fixtures/$FX" agent-home
    echo "fixture $FX: world $WORLD, gateway $GW, model :$MPORT, acp toolsets [$TS], calendar $(TZ=UTC date +%F), SOUL $(wc -c < "$H/SOUL.md") B, pristine $(sha256sum < "$A/fixtures/$FX.agent-home.pristine.tar" | cut -c1-12)"
done
