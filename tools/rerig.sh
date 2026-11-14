#!/bin/bash
# Re-bakes the rigged female model. Usage: GODOT=/path/to/godot tools/rerig.sh   (run from the project root)
set -e
cp source_assets/scifi_girl.glb assets/characters/scifi_girl.glb
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . -s res://tools/rig_scifi_girl.gd 2>&1 | grep -E "^rigged"
rm -f assets/characters/scifi_girl.glb assets/characters/scifi_girl.glb.import
