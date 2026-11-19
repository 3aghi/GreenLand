# owner_chars — rebuild the owner's four playable heroes

Sources are preserved in `source_assets/model_library/owner_characters/{Boy2,Girl2,GoldenDressGirl,WhiteWeddingDressGirl}.fbx`.
The temporary `/tmp` intermediates can always be recreated from these FBX files.

## Rebuild (Godot 4.7.2 + Blender/Cycles + Python)

```bash
bash tools/owner_chars/rebuild_all.sh
```

The script imports each original FBX with Blender into a temporary geometry-only GLB (so it does not depend on Godot's optional FBX2glTF loader), then uses `export_mesh.gd` to extract **all triangle surfaces** with node transforms. It extracts any embedded FBX Video textures with `fbx_textures.py` and builds a rigged GLB at
`OWNER_HERO_TRIS=100000` triangles by default. Override with `OWNER_HERO_TRIS=90000` if a target device needs it.

The build emits:
- a 2K UV albedo atlas (uses an extracted basecolor/albedo/diffuse texture when present; otherwise paints the existing skin/cloth/hair/boot regions into a UV atlas with subtle fabric grain);
- a 2K ORM atlas (R=AO, G=roughness, B=metallic); Golden Lady's clothing region receives a metallic map while skin/hair/boots stay non-metallic;
- a 2K tangent-space normal map baked in Blender/Cycles from the original high-poly mesh onto the simplified mesh;
- the final skinned GLB in `assets/characters/owner/`.

The normal bake uses high/low meshes exported in the same game-space T-pose, before the arm-lowering deformation, so the tangent detail remains attached when the rig moves into its A-pose. Long gowns use a wider cloth-to-leg weight transition and damped independent skirt panels in `RigSync`.

## Pipeline details

`export_mesh.gd` exports every triangle surface and applies each MeshInstance transform (the old exporter only read the first mesh and first surface). `build_character.py` applies orientation/scale, attribute-aware decimation, landmark skeleton fitting, harmonic weights, long-skirt secondary weights, A-pose baking and top-four skin weights. `bake_normals.py` performs selected-to-active tangent normal baking. The final GLB embeds its textures.

## Important source-art limitation

The four FBX files are present, but the original `.fbm` folders were not supplied. If the FBX contains embedded basecolor images, the extractor will use them. If it does not, the generated albedo atlas is a region-aware GreenLand material pass—not a reconstruction of missing hand-painted source textures. The high-poly geometry and its normal detail are still transferred. Do not claim exact recovery of unavailable painted details.

Runtime defaults remain Boy2 for male and Girl2 for female. All four hero IDs and the current loader contract are preserved.
