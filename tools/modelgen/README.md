# modelgen — our own 3D models (Blender as a Python library)
Install once (any machine with Python 3.13): `python3 -m venv .venv && .venv/bin/pip install bpy pillow`
- `gl_gen.py`: builder helpers (loft/tube/ellipsoid → one mesh, vertex colours, one material), armature + distance skinning, GLB export, preview render.
- `make_character.py <id> [preview]`: parametric humanoid with VRM-named bones (J_Bip_*), T-pose, faces +Z. Output `out/<id>.glb`.
  To use in the game: copy to `assets/characters/vrm/`, add an entry to `OwnerHeroes.HEROES` (vrm: true), run `godot --import`.
  Check with `tools/shot/anim_strip.tscn` (walk/attack/wave) before adding it.
- Colours: vertex colours are written as-is (sRGB swatch values, no linear conversion).
