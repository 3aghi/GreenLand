# GreenLand — 012 development report

## Goal
Use the user's two reference screenshots to make the backpack and pet management screens more like a full survival RPG interface, then add several Utopia: Origin-inspired gameplay rules as original GreenLand systems.

## Screenshot interpretation preserved for future sessions
See `docs/REFERENCE_UI_012.md`. The first screenshot describes a bag with a dense item grid, weight/capacity, clothes/armor tabs, a 3D avatar and equipment slots. The second describes companion/mount collections, pet merge, 3D pet preview, level/EXP/stats/stars, skills, call and release controls.

## Implemented

### Backpack
- Left inventory grid with category tabs, stack counts, rarity frames, selection, detail, use/equip and drop actions.
- Weight and capacity display includes mount cargo bonus and shows overweight warning.
- Right-side player preview, clothes/armor tabs and equipment slot tiles.
- Selected item displays a generated 3D stand-in via `ItemModelFactory.make`; each item still has its 2D vector icon on the tile.

### Pet stable
- Companion, mount and merge tabs with pet cards and a 3D preview.
- Shows level, EXP, max level, HP factor, attack factor, defense factor, magic damage factor and star rank.
- Follow/stay, ride/dismount, feed, rename, release and two star-gated companion skills.
- Pet feeding restores health, grants XP and bond; star fusion consumes one matching pet and raises the target by one star (maximum five).
- Companion star rank increases damage and max HP; a nearby follow-mode companion provides a defensive guard aura.

### Taming and capture loop
- Feeding no longer instantly makes the creature owned.
- At full taming progress the creature remains safely stunned and becomes capture-ready.
- Final capture requires a role-specific tool: a reusable saddle for mounts (also required for riding), a consumed snare for companions, or a consumed collar for farm animals.
- New snare/collar recipes are craftable at the workbench; existing saddle recipe is reused.

### Mount / inventory gameplay
- Mount profiles add carry capacity; the value is included in `Encumbrance.capacity()` and affects the backpack readout plus both client-predicted and host-validated overweight movement speed.
- Existing mounted movement speed logic is preserved.

## Public research
Official Utopia: Origin pages were checked for mechanics, not assets or text:
- https://utopia.herogame.com/detail/715.html
- https://utopia.herogame.com/m/info/2018/1112/674.html
- https://utopia.herogame.com/gl/724.html
- https://apps.apple.com/xk/app/utopia-origin/id1433399529

## Data and test inventory
- Merged data: 169 items, 90 recipes, 30 resource nodes, 26 creatures, 27 buildings, 15 crops and 6 abilities.
- Added `test_petui_management.gd` and updated `test_taming_farming.gd` for role-specific capture.

## Static validation
`python3 tools/check_all.py` passes: 0 indentation fixes, 0 static lint errors/warnings, 0 data/localization validation errors. This is not Godot runtime verification.

## Not verified
No Godot executable was available. The new GDScript has not been imported/compiled; the test runner has not executed. New UI must be checked on an actual landscape phone, especially the 820x610 and 860x610 modal sizes, SubViewport 3D previews, RTL text, and touch target sizes.

## Next AI — do these first
1. Install Godot 4.3+ and run `godot --headless --path . --import`.
2. Run `godot --headless --path . -s res://tests/run_tests.gd`; fix any parser/runtime failures, especially `PetManagementSystem`, `ModelPreview`, and `test_petui_management.gd`.
3. Render inventory and pets screenshots at phone landscape resolution; fix clipping/overlap.
4. Continue pet hunger/happiness, farm-pet production, pet storage, expeditions and mount stamina/skills.
5. Do not start a high-quality graphics pass until the gameplay systems are tested.
