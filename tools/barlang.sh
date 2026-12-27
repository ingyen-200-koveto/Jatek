#!/bin/bash
# The caves under the cellar, from the plan to the game: measures the plan, shapes the rock of both, paints it and
# writes assets/props/barlang.glb and the table of what stands in there (scripts/cellar_stones.gd).
# GODOT: the engine's binary; TMP_DIR: where the steps in between go. Afterwards: tools/konnyu.sh barlang
set -e
cd "$(dirname "$0")/.."
T=${TMP_DIR:-$(mktemp -d)}
[ -n "$KEEP" ] || "${GODOT:-godot}" --headless --path . -s tools/barlang_alap.gd -- "$T/alap.bin" 2>&1 | grep "measured\|ERROR"
for n in ${ONLY:-barlang tavas}; do
	python3 tools/blender/barlang_shape.py "$T/alap.bin" "$T/$n.npz" $n > "$T/$n.txt"
	grep -v ":=" "$T/$n.txt"
done
python3 - "$T" <<'END'
import re, sys
s = '''class_name CellarStones
extends RefCounted
## What stands in the caves under the cellar and cannot be walked through: x, z, radius, height.
## Written by tools/barlang.sh; do not change it by hand.
'''
for f in ("barlang", "tavas"):
    name, rows = re.search(r"(\w+) := \[(.*)\]", open("%s/%s.txt" % (sys.argv[1], f)).read()).groups()
    rows = re.findall(r"\[[-\d., ]+\]", rows)
    s += "\nconst %s := [\n" % name + "".join("\t" + ", ".join(rows[i:i + 5]) + ",\n" for i in range(0, len(rows), 5)) + "]\n"
open("scripts/cellar_stones.gd", "w").write(s)
END
blender -b --factory-startup --python tools/blender/barlang.py -- "$T/barlang.npz" "$T/tavas.npz" assets/props/barlang.glb 2>&1 | grep "triangles\|rror:\|Trace\|line \|exported"
