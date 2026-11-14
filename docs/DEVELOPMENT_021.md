# GreenLand 021 development notes

This handoff prioritizes a small-but-playable feature loop and modest low-poly polish before a high-resolution art pass.

## New loops

1. Craft ornamental bait from fiber and berries, fish near water, and occasionally catch Glassfin, Moon Koi or Coral Betta.
2. Craft aquarium glass at a furnace and an aquarium from planks, glass and stone. Stock up to six ornamental fish; retrieve a fish from the activities panel.
3. Craft a treasure scroll, weathered map and compass. Decode the map to reveal a randomized coordinate marker, travel there, then dig for coins, ore and a small rare-plant chance.
4. Dispatch a tamed companion for 180 seconds of simulation time. Claim resources and a chance of a new map. Companion is set to stay while away and restored to follow when claimed.
5. Pigs and rabbits join chickens/cows as farm-role producers through the existing pet-care cadence.

## Visual pass

The regular PlayerView creates its model through `PlaceholderFactory.make_player()` and `CharacterBuilder.build()`. The placeholder path now also has a backpack and improved facial/limb details. The generic creature fallback has additional muzzle, ear, paw and tail silhouette cues. Oak canopy, herb patch and terrain mesh sampling received inexpensive low-poly improvements. No imported high-resolution art was added.

## Known limits

- Aquarium tank's fish species are stored authoritatively, but the in-world display currently shows a stylized decorative fish trio, not a live per-species animation for each stored count.
- Treasure navigation currently displays the generated coordinates in World Activities; a full compass needle/overworld minimap route remains for a later pass.
- Expeditions are a timed abstract activity loop, not a separate explorable mission instance.
- Godot runtime and touch-device checks were not available in the container. Run `godot --headless -s res://tests/run_tests.gd` in Godot 4.3+ before publishing.
