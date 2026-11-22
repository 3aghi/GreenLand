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
