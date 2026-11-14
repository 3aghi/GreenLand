# GreenLand — 013 development report

## Goal
Continue from handoff 012 by turning the pet stable into a living gameplay system, with persistent care needs and collectable farm-animal products. Preserve all existing systems and keep logic authoritative in the simulation.

## Audit findings before changes
- `PetManagementSystem` already handled capture, feeding, merging, naming, release, companion skills, guard aura and mount cargo bonus.
- Pet feeding restored HP and granted XP/bond, but there were no persistent hunger, happiness or stamina values.
- Farm animals had no per-animal product storage or collection command. The old animal-pen wool routine counted every farm-role creature as wool-producing, including chickens and cows.
- `PetsUI` showed combat/progression stats but not care values or stored farm products.

## Implemented in this pass
- Added persistent pet state fields: `pet_hunger`, `pet_happiness`, `pet_stamina`, `pet_products` and `pet_last_product_tick`. They live on creature dictionaries and therefore travel with normal world snapshots/saves.
- Added a deterministic care tick every 60 simulation seconds: hunger falls, low hunger reduces happiness, and stamina regenerates. Values are clamped to 0–100.
- Feeding now restores hunger and happiness in addition to its existing heal, bond and XP behavior.
- Chickens store eggs and cows store milk every five in-game minutes while sufficiently fed and happy. Stored output is capped at 20 units per pet.
- Added host-authoritative `petui_collect_products` command. It verifies ownership and farm role, transfers only valid known item IDs into the owner's inventory, clears the pet store and emits inventory/pet update events.
- Updated PetsUI to show localized hunger, happiness, stamina and stored product counts, with a Collect action for farm-role pets.
- Fixed animal-pen wool production so only woolpuff creatures contribute wool; chickens/cows no longer generate wool by being assigned the generic farm role. Woolpuff wool remains collected through the existing pen mechanic.
- Added test coverage for care decay, timed egg production, collection, inventory transfer and clearing pet storage.

## Files changed
- `src/sim/modules/petui_management_system.gd`
- `src/sim/systems/farming_system.gd`
- `src/ui/pets_ui.gd`
- `tests/cases/test_petui_management.gd`
- `data/localization/en.json`
- `data/localization/fa.json`
- `docs/03_NETWORKING.md`
- `docs/DECISIONS.md`
- `PROMPT.txt`, `NEXT_AI_PROMPT.txt`, `HANDOFF_LOG.txt`, `docs/DEVELOPMENT_013.md`, `docs/VERSION.txt`

## Contract changes
- New namespaced command: `petui_collect_products(creature_id)`.
- Pet care and product fields are part of the existing public creature record; no new event type was introduced. Existing `EVT_CREATURE_SPAWNED` full-record upsert updates the pet mirror. Inventory transfer uses the existing private `EVT_INVENTORY` event.
- See decision D032 and `docs/03_NETWORKING.md`.

## Validation
- `python3 tools/check_all.py`: PASS — 156 GDScript files, 0 static lint errors/warnings, 0 data/localization validation errors.
- Added GDScript tests, but the Godot test runner was NOT executed in this environment because no Godot executable is installed. Parser/import/runtime and Android visual checks remain unverified.
- Static lint success is not a substitute for Godot compilation or gameplay verification.

## Known gaps / next steps
1. Install Godot 4.3+ and run import plus the complete test suite. Fix any parser/type/runtime issues before adding more features.
2. Verify the new care/production test and the entire pet-management suite in Godot.
3. Add a proper animal stable/coop building with capacity, feed trough and UI; currently product generation is per owned farm pet and does not require a pen.
4. Add manure/compost and sheep/goat production profiles after balancing.
5. Add mount stamina consumption, jump, swim/fly capability profiles and recovery while dismounted.
6. Add companion work assignments (gathering, guarding, expeditions) and a persistent pet storage UI.
7. Only after gameplay passes, improve original models, rigging, animations and audio.

## Important balance note
The care interval is one in-game minute and the production interval is five in-game minutes. These are initial gameplay values, not final economy balance. Adjust only after playtesting and preserve save compatibility.
