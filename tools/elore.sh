#!/bin/bash
# elore.sh: writes assets/elore.json, the list of files each place reads (run it after new models or textures were added).
# GODOT=path of the engine; OUT=folder for the notes
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; O=${OUT:-/tmp/elore}; mkdir -p $O
run() { timeout 60 $G --headless --path . --audio-driver Dummy res://tools/elore.tscn -- --elore_to=$O/$1.txt $2 > $O/$1.log 2>&1; }
run volgy "" & run pince "--auto --solo --map=pince --open=erdo/pince" & wait
python3 - $O <<'PY'
import json, os, sys
o = sys.argv[1]
def files(n):
    # what comes along inside another file has "::" in its name; scripts come with the main scene
    return [f for f in open(f'{o}/{n}.txt').read().split('\n') if f.startswith('res://') and '::' not in f and not f.endswith(('.gd', '.tscn')) and '/tools/' not in f and '/.godot/' not in f]
home = files('volgy')
out = {'volgy': home}
for n in ('pince',):
    out[n] = [f for f in files(n) if f not in set(home)]
json.dump(out, open('assets/elore.json', 'w'), indent=0)
print({k: len(v) for k, v in out.items()})
PY
