# Reference UI notes — supplied screenshots (handoff 012)

These notes preserve the useful information from the two user-supplied Utopia: Origin screenshots so future AI sessions do not need the original images. Use the layout and interaction ideas only; keep GreenLand's own colors, icons, names, models and typography.

## Backpack / equipment screen

Observed layout:
- A top header with a bag title and carried-weight / capacity text (example visible in the reference: `26.577 / 58.737 kg`).
- A large left inventory grid with square item cards, stack counts, rarity-colored frames, and small lock/marker overlays on some items.
- A right character/equipment area with `Clothes` and `Armor` tabs.
- A full-body 3D character preview on the right.
- Equipment slots grouped around the character: head, chest/body, legs, feet, plus accessory/extra slots.
- A `Show Armor` toggle.
- A bottom quickbar showing consumables, tools, weapons and stack counts.

GreenLand implementation in 012:
- Item grid, category filters, stack counts, item detail/actions and weight/capacity are in `src/ui/inventory_ui.gd`.
- A selected item opens a procedural 3D item preview using `ItemModelFactory`; the 2D vector icon remains visible on each inventory tile.
- A procedural player preview and equipment slot tiles are on the right. The existing world HUD still owns the hotbar.
- Mount cargo bonus is included in the displayed and movement-calculated carry capacity.

Still needed:
- Visually verified responsive 5-column layout at actual phone resolution.
- Proper character armor attachment / removal in the preview model (currently equipment slots are functional, but gear is not fully rigged onto the UI preview).
- Item-specific 3D models replacing generic category silhouettes; `ItemModelFactory` is a safe swappable baseline, not final art.
- Sorting, item lock/favorite, split stack, discard quantity, storage transfer and drag/drop.

## Pet / mount screen

Observed layout:
- Top tabs: `My pet` and `Pet Merge`.
- A left collection panel with `Companion` and `Mount` tabs, creature cards, selected-card frame and empty slots / add control.
- A central 3D preview of the selected creature and quick controls such as manual/automatic, apply star and set free.
- A right stat card with custom pet name + level, experience bar, maximum level, HP factor, attack factor, defense factor, magic damage factor and a row of star diamonds.
- A skill tab and a large `Call` button.
- Small health / hunger / thirst status indicators near the top.

GreenLand implementation in 012:
- Companion, mount and merge tabs with a creature roster and procedural 3D preview.
- Level / EXP / maximum level, star rank and derived HP / attack / defense / magic factors.
- Follow / stay, ride / dismount, feed, rename, release, pounce and mend controls. Taming now uses a role-specific final capture item: reusable saddle for mounts, consumed snare for companions, consumed collar for farm animals.
- Server-authoritative star fusion, pet feeding XP/health, skill cooldowns and mount cargo capacity.

Still needed:
- Pet hunger/happiness decay and the top status rings.
- Manual/automatic command modes beyond follow/stay.
- Evolution visuals, pet skill tree, pet inventory/storage, farm production, gathering/carry jobs and expeditions.
- Better creature models, rigging and animation.

## Interaction rules

- UI is a client only: every mutation is sent as a command and validated by the host.
- Never let the client award pet XP, merge stars, consume items, grant mount capacity or release a pet locally.
- Fusion is destructive: always explain the sacrifice and require the user to choose both pets; the server verifies ownership/species/role/star rank and consumes only the selected sacrifice.
- Keep UI controls touch-sized and avoid relying on drag/drop for essential actions.
