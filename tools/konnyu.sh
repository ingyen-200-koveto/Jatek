#!/bin/bash
# Makes the light versions of the model files (assets/konnyu/*.res) after a model has changed:
# tools/konnyu.sh [name …]      e.g. tools/konnyu.sh falu shed ; without a name all of them
# GODOT: the engine's binary; MESHOPT: where pip put the meshoptimizer library (pip install --target DIR meshoptimizer)
set -e
cd "$(dirname "$0")/.."
G=${GODOT:-godot}
T=$(mktemp -d)
W=$(IFS=+; echo "$*")
"$G" --headless --path . -s tools/konnyu_ki.gd -- --to="$T" ${W:+--glb=$W} 2>&1 | grep "ERROR" || true
MESHOPT=${MESHOPT:-} python3 -B tools/konnyu.py "$T" "$@"
"$G" --headless --path . -s tools/konnyu_be.gd -- --from="$T" ${W:+--glb=$W} 2>&1 | grep "konnyu\]\|ERROR\|Assert"
rm -r "$T"
