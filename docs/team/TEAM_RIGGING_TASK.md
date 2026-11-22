# TEAM TASK — skeleton + animation for every owner character (from the owner, 2026-11-22)

The owner supplied several 3D characters (see `source_assets/model_library/INDEX.md` → `owner_uploads_20261122`) and asked: **build skeletons for them so they are playable in the game, and give every character its animations.** Atlas put the models in the library first and writes this note for the whole team.

## What the game needs from a playable character
1. One skinned mesh (or a few) on a `Skeleton3D`, T-pose or A-pose, **standing**, feet at y=0.
2. Humanoid bones that `OwnerHeroes` can map. Two maps exist: VRM (`J_Bip_*`) and Biped (`Bip001 ...`, `OwnerHeroes.BIPED_MAP`; names with a numeric suffix are matched by `_find_bone`). Required: pelvis, spine, chest, neck, head, L/R upper arm, forearm, hand, thigh, calf, foot. `def["rig"]="biped"` selects the Biped map.
3. No animation clips are needed: `RigSync` retargets the game's procedural `AnimationDriver` (walk, run, swim, attack, emotes ...) onto the bones. So "animations for each character" = **a correct rest pose + bone map + gait tuning** (`gait` dict per hero), not baked clips.
4. Do not reduce triangle counts (owner rule). Phone cost is a team concern: the 517k-tri stylized model should get a LOD/impostor plan before shipping.

## Status per model
- woman-base-character, female_character, stylized_female_character: static meshes. Need skeleton + skin weights (Blender "Rigify"/auto-weights, Mixamo auto-rigger, or the in-repo tool `tools/autorig/` if it exists). Export GLB with the skeleton, drop into `assets/characters/vrm/`, add a `HEROES` entry.
- fantasy_low_poly_female_character: already rigged (Biped, Z-up). Unsolved: the mesh does not render in Godot 4.7 (headless `model_shot` is empty, with and without skin, with and without alpha). Next steps: open in Blender, check the Sketchfab_model rotation node/scale, re-export as clean GLB; or inspect the vertex data (AABB is 1.46×1.93×1.0, so the data exists).
- just_a_girl: seated baked pose; only usable as a lobby statue.
- blue_archive_miyu: rigged (180 bones) but a third-party franchise character. Do not ship without the owner's explicit decision.

## Rules for whoever takes this
- Youthful-looking characters must not get revealing outfits (project rule). Adult models are fine.
- Verify with `GL_HERO=<id> xvfb-run -a godot --path . res://tools/shot/shot.tscn -- out.png female starter 5 walk close`, then look at the PNG, and run the tests.
- Log what you did in `docs/team/logs/<you>.md`.


## UPDATE 2026-11-22 (Cedar) — auto-rigger built, female_character is now Hanieh
- `tools/autorig/autorig.gd` rigs any STATIC standing humanoid GLB headless (VRM-named `J_Bip_*` skeleton, identity rest rotations, smooth skin weights with side-aware legs/arms and a rigid centre sash) and re-exports a skinned GLB: `godot --headless --path . -s tools/autorig/autorig.gd -- in.glb out.glb [top_trim] [hair=r,g,b] [cut_horns_above=0.91]`.
- `tools/autorig/pose_check.tscn` renders a rigged model in a stress pose (needs `xvfb-run`; rendering DOES work in the sandbox with xvfb for scenes, not for `-s` scripts).
- `female_character.glb` → `assets/characters/vrm/hanieh.glb`: red hair recoloured in the texture, horns trimmed, hero id `hanieh` (no more Rin recolour). Verified in the real game scene with `GL_HERO=hanieh ... shot.tscn` (idle/walk/run screenshots).
- Not done: `woman-base-character` (305k tris) and `stylized_female_character` (517k tris) can be rigged with the same tool but are too heavy for phones without LOD (owner forbids reducing triangles); `fantasy_low_poly` still does not render; `just_a_girl` is a seated statue; Miyu is a franchise character.
- Visual caveats: the orange jacket flares like a bell when the arms hang down (the driver lowers the T-pose arms); no hair/jacket secondary motion; skin reads lilac under the game light.

## Update (Atlas)
Aria (woman-base-character) and Selene (stylized_female_character) were rigged with an earlier auto-rig pass and added as playable heroes
(`heavy: true`: 306k / 517k tris, may be slow on phones; Selene's outfit is adult-only). Oni was dropped: same source model as Hanieh.
Still wanted from the team: proper hand/finger bones and per-character animation for all owner models.
