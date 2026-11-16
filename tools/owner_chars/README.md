# owner_chars — builds the owner's four characters

FBX (no embedded textures; the `.fbm` folder was never supplied) → `export_mesh.gd` (Godot) → `build_character.py`:
orient (front −Z) + scale → attribute-aware decimation (+ sloppy fallback) → skeleton fit from landmark fractions
(`landmarks.py`) → harmonic skin weights, cloth/skirt weights moved to skirt_* / hair bones → A-pose bake →
provisional vertex-colour palette (`paint.py`) → GLB with skin (`glb_writer.py`) → `assets/characters/owner/*.glb`.

    python3 tools/owner_chars/build_character.py Girl2 /tmp/gl_in/Girl2.bin out_dir

Runtime: `src/client/owner_heroes.gd` (registry, loader, outfit id `hero_<id>`), `RigSync` (secondary bones).
Defaults: Boy2 = male, Girl2 = female. NEXT: bake a real albedo + normal map (hi-res mesh → low-poly) to replace vertex colours.
