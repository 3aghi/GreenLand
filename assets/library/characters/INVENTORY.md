# Character library inventory — audited 2026-11-22

Audit base: `3aghi/GreenLand` `main` at `fcbc8150734f070bf819fb7ba621aa5087933320`.
Scope: character-only folders and their current library/runtime copies. This is an inventory, not a claim that every model is playable or visually approved.

## Existing inventory

| Location | Count | Current status |
|---|---:|---|
| `source_assets/model_library/avatars_100_r1/` | 71 GLB | Source archive only. Despite the pack folder name, 71 GLB files are actually committed. The model-library INDEX marks all 71 as non-animated. |
| `source_assets/model_library/modular_women/` | 10 GLB | Rigged/animated source models. INDEX lists Idle, Idle_Gun, Gun_Shoot, HitRecieve, HitRecieve_2 and Death; it does not list walk/run locomotion. |
| `assets/models/heroes/` | 9 GLB | Runtime hero copies. All nine are byte-identical Git blobs to nine entries in modular_women; they are not nine additional unique source models. |
| `assets/characters/owner/` | 4 GLB | Boy2, Girl2, GoldenDressGirl and WhiteWeddingDressGirl, plus texture/import files. These are owner-supplied character assets; the GoldenDressGirl runtime deformation issue remains documented by Atlas/Ember. |
| `assets/characters/vrm/` | 4 playable VRM GLB | Kuro, Yuna, Mika and Rin are the current VRM/J_Bip-compatible hero base set. |
| `assets/library/characters/hanieh/` | 0 GLB, 1 README | The README describes a 579,708-byte static prototype delivered in a conversation bundle, but explicitly says its binary is not committed. It has no armature or animation clips. |

## Duplicate and compatibility findings

- The nine runtime hero files under `assets/models/heroes/` have the same blob SHAs as the matching `modular_women` source files. Do not download or copy those nine again.
- The remaining `animated_woman_niitlv9nxs.glb` source entry is not installed in `assets/models/heroes/`; its listed clip set still lacks walk/run, so it is not a demonstrated player-character upgrade.
- The 71 `avatars_100_r1` files are already present in the repository. The current INDEX marks them non-animated; they should not be bulk-copied into runtime hero paths without rigging and locomotion review.
- Current `src/client/owner_heroes.gd` still defines Hanieh with `file: "rin.glb"` and material tints. This is read-only evidence from this audit; Lyra did not edit Atlas-owned hero integration.
- `assets/characters/owner/golden_girl.glb` is a separate model, but the team log records skirt/arm deformation during locomotion. It is not accepted as a verified playable replacement.
- The Hanieh README-only prototype is not a GitHub model asset and cannot be treated as downloaded/installed.

## Acquisition decision

No mass download was made. The current owner release-freeze directive (2026-11-16, reiterated in `docs/team/BOARD.md` and `docs/team/OWNER_PLAYABLE_GAME_FREEZE.md`) explicitly stops bulk asset dumps and prioritizes integrating and verifying the substantial art already in the repository. The repo is already approximately 468 MB; importing thousands of unreviewed models would add storage and import/maintenance cost without making them playable.

When the freeze is lifted or a specific game need is approved, acquire a small curated batch only: unique adult NPC/player designs, clear redistribution licence, source archive and licence preserved, dedupe by file hash, and documented skeleton/animation/scale/texture budget. Do not use sexualized or revealing character designs; prioritize varied, age-appropriate fantasy/adventure outfits and distinct silhouettes.

## Evidence

- Repository inventory: `source_assets/model_library/INDEX.md`, `assets/models/heroes/`, `assets/characters/owner/`, `assets/characters/vrm/`, `assets/library/characters/hanieh/README.md`.
- Rights: `assets/CREDITS.md` and `docs/THIRD_PARTY.md`; owner-supplied library approval is recorded there as 2026-11-14. Approval for project use is not relabelled as a public CC0 licence.
- No model binaries, owner files, runtime scripts, data files or other agents' assets were modified in this audit.
