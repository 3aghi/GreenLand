# GreenLand 019 — Dragon progression

The project now has two original dragon mounts. Ember Drake remains the first fire-dragon progression creature. Its feed recipe now uses three meaningful ingredients: Dragon Grass, Ember Fish and Uncommon Meat Feed. Uncommon Meat Feed is a rare drop from dangerous creatures, so the player must explore and fight rather than craft every taming ingredient from common materials.

Glacial Wyrm is a second, later-game ice dragon found in the Frost Highlands. It has an original procedural low-poly silhouette, 10-feed taming requirement, and a feed recipe using Frost Lotus, Deep Fish and Uncommon Meat Feed. It follows the existing host-authoritative stun -> feed -> saddle capture flow.

This follows the official Utopia: Origin Molten Dragon guide's three-ingredient feed pattern (Elf Fish + Dragon Grass + Uncommon Meat Feed) as a mechanics reference only. GreenLand names, creature design, recipe balance and 3D model are original.

Validation: `python3 tools/check_all.py` passes with zero data errors and zero GDScript lint errors. One pre-existing Persian hardcoded-string warning remains in `src/ui/world_map_ui.gd`. Godot import, runtime tests and Android visual inspection were not possible because Godot is not installed in the current environment.
