# GreenLand 020 — Gathering interaction and item icon pass

## Goal
Keep the project intentionally lightweight while making the core survival loop feel tactile and readable on a phone. World resources remain 3D placeholders; inventory representations are clean 2D vector pictograms.

## Implemented
- `ActionButtonsUI` keeps the sword button dedicated to combat. When `InteractionFinder` selects a gatherable resource, the separate context button switches to a highlighted hand icon.
- Pressing the context hand calls the existing authoritative `CMD_GATHER` command. The server remains responsible for reach, tool requirements, node HP, drops, inventory capacity and respawn validation.
- Gathering plays a short original reach/pick animation through `AnimationDriver` and `PlayerController`.
- Context hand is also used for feeding and structure interaction; drinking uses the drop icon.
- `UiIcons.item_icon()` now chooses semantic 2D silhouettes for item families including plants/herbs, mushrooms, fish, ores/ingots, stone/clay/sand, wood/planks, crystals, shells, feathers, eggs, bottles, grains/seeds, dragon feed and common food/material types.
- `ItemTile` already draws icons through `UiIcons`; therefore the new pictograms automatically appear in backpack/crafting/pet-related item tiles without creating heavy image textures.
- Existing 3D world resource and creature models are untouched. The icon and world-model pipelines remain separate.
- Roadmap records researched gaps still to implement: treasure maps, ornamental fish/aquariums, farm-animal production frames, pet expeditions, additional dungeons/bosses, permanent elixirs, weapon transformations and online tribe/city-state systems.

## Research references
- Official Utopia: Origin site: resource, mount, pet, cooking and construction guides.
- Official app-store feature notes: ornamental fish, partner expeditions, treasure hunts and additional world exploration.
- Community guide references: craft-menu/facility progression, fishing ingredients and mount capture loop.
- These are mechanic references only. GreenLand uses original names, data and artwork.

## Validation
- `python3 tools/check_all.py`: PASS — zero data errors, zero GDScript lint errors; one pre-existing localization warning remains.
- Godot import/runtime, animation viewing and Android touch-layout tests were not run because Godot is not installed in this environment.

## Next
1. In Godot, confirm hand button target changes on plants, trees, rocks, ores and water-side resources.
2. Add subtle plant pickup feedback (brief shrink/fade) and a small item-acquired toast with the same 2D icon.
3. Add treasure-map clue -> buried chest -> reward loop.
4. Add ornamental fish collection/tank and animal production frames.
5. Continue expanding gameplay before replacing low-poly placeholder art.
