# Kenney CC0 3D model library

- **Models:** 1,883 self-contained GLB files
- **Packs:** 19
- **Total model bytes:** 67,513,420 (64.39 MiB)
- **Creator:** Kenney (kenney.nl)
- **License:** CC0 1.0 Universal; see [LICENSE.txt](LICENSE.txt)
- **Source mirror commit:** `Hidencod/tge-assets@3ddcc695adbba9fb918cf31b7c139b3f95b76910`
- **Source:** https://github.com/Hidencod/tge-assets
- **Original creator/site:** https://kenney.nl/assets

## Contents

| Pack | GLB models |
|---|---:|
| Prototype Kit | 145 |
| Platformer Kit | 153 |
| Nature Kit | 329 |
| Car Kit | 50 |
| City Kit (Commercial) | 41 |
| City Kit (Suburban) | 40 |
| City Kit (Roads) | 95 |
| Food Kit | 200 |
| Furniture Kit | 140 |
| Space Kit | 153 |
| Pirate Kit | 72 |
| Castle Kit | 76 |
| Tower Defense Kit | 160 |
| Mini Dungeon | 30 |
| Blaster Kit | 40 |
| Graveyard Kit | 91 |
| Cube Pets | 24 |
| Mini Characters | 26 |
| Blocky Characters | 18 |

## Use in GreenLand

This is a source library only. It is under `source_assets/`, which is excluded from Godot imports by `.gdignore`. Nothing here is automatically loaded into gameplay. Before promoting a model into `assets/models/`, check its visual style, orientation, scale, material setup, triangle count and mobile cost; then import it in Godot, verify it in a rendered scene, and record the game-id mapping in `docs/THIRD_PARTY.md`.

The files are converted GLB copies with textures embedded by the source mirror. Optional WebP thumbnails were intentionally omitted to keep the repository compact. The source `catalog.json` is retained with thumbnail references removed.
