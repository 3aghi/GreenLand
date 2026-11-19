# Hanieh 3D Character Library — v0.1

A first procedural 3D prototype has been generated from the owner's visual reference.

## Prototype artifact status

- Format: GLB (binary glTF)
- File: `hanieh_character_v01.glb`
- Size: 579,708 bytes
- Mesh parts: 88 named geometry parts
- Approximate character height: 1.85 m
- Axes: +Y forward, +Z up
- Visual design: adult fantasy adventurer, long red hair, blue/gold ornaments, cream blouse, brown leather harness/corset, burgundy travel skirt, boots and bracers.
- Reference image: owner-provided image, retained in the delivered prototype bundle.

## Critical limitations

This is a **static assembled prototype**, not a production-ready playable character:
- No humanoid armature / skin weights yet.
- No animation clips yet.
- No LODs, optimized collision, or Android import verification yet.
- The separate mesh pieces are named to support later rigging and cleanup.

Do not replace the current Hanieh model in the game with v0.1. It must first be rigged, weighted, retargeted, optimized, imported into Godot, and checked in the Android build.

## Delivery

The binary prototype and visual reference are delivered to the project owner as `GreenLand_Hanieh_3D_Prototype_v0.1.zip` in the current ChatGPT conversation. The GLB binary is not committed by this documentation-only change; it must be added to this folder by an asset-capable uploader before it can be fetched from GitHub.

## Next production steps

1. Refine silhouette and face proportions against the supplied reference.
2. Build a clean humanoid armature and skin weights.
3. Add/retarget idle, walk, run, jump, swim, gather and combat animations.
4. Create LODs and mobile-friendly texture/material variants.
5. Validate forward axis, scale, materials, deformation, collision and Android memory/performance in Godot.
6. Only then propose replacement of the existing Hanieh asset.
