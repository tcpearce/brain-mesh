#!/usr/bin/env bash
# Scale test for the brain-mesh tooling: a synthetic vault of 400 sources and about 44,000 evidence cards, built, then
# health, check, discover and routes --readiness timed and held to the budgets at the top of tests/scale.py.
# Slow (about a quarter of an hour on two cores), so it is not part of tests/run.sh. Run from the repository root:
#   bash tests/scale.sh [sources]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; T="$(mktemp -d)"; N="${1:-400}"
trap 'rm -rf "$T"' EXIT
export PYTHONUTF8=1 BRAIN_MESH_NO_VERSION_CHECK=1 BRAIN_MESH_NO_RESOLVE=1
python3 "$ROOT/tests/scale.py" make "$T/v" --sources "$N"
( cd "$T/v" && { ulimit -v 3000000 2>/dev/null || true; } && python3 tools/mesh.py build | tail -3 )
python3 "$ROOT/tests/scale.py" budget "$T/v"
