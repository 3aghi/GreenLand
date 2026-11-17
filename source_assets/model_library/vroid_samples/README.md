# VRoid / VRM sample characters (anime style, fully textured, with faces)

Downloaded from GitHub (media.githubusercontent.com mirrors of the official samples) and used as the playable heroes.
Each `.vrm` here is the untouched original; `assets/characters/vrm/<id>.glb` is the same file renamed so Godot imports it.

| File | Title in file | Author | License (from the file's own metadata) | Game id |
|---|---|---|---|---|
| kuro_AvatarSample_C.vrm | AvatarSample_C (male, black jacket) | VRoid Project | VRoid Hub licence: everyone may use, commercial use allowed, modification and redistribution allowed, no credit needed | kuro |
| mika_AvatarSample_A.vrm | AvatarSample_A (girl, cream sweater) | VRoid Project | same | mika |
| yuna_AvatarSample_B.vrm | AvatarSample_B (girl, purple twin tails) | VRoid Project | same | yuna |
| rin_VRM1_Constraint_Twist_Sample.vrm | VRM1_Constraint_Twist_Sample (girl, long brown hair) | pixiv Inc. | VRM 1.0 licence (https://vrm.dev/licenses/1.0/): everyone, commercial allowed, redistribution + modification allowed, credit unnecessary | rin |

Rig: standard VRM humanoid (J_Bip_* bones, T-pose). VRM0 models face -Z (game forward); the VRM1 sample faces +Z and is
flipped by `OwnerHeroes` (`"flip": true`). ~25-28K triangles each.
