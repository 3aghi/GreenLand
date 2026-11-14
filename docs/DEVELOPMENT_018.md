# GreenLand 017 development notes

## Scope

This pass extends the playable content before high-fidelity art, in line with the owner's requested order. The new content uses original GreenLand names, procedural models and recipes; Utopia: Origin is a mechanics reference only.

## Creature progression

- Frost Lynx: tameable companion in `frost_highlands`; feed is crafted from raw meat, Frost Lotus and Glimmer Mushroom.
- Mossback Turtle: tameable defensive companion in `coral_reef`; feed is crafted from Seaweed, Moss and Mossback Scale.
- Cinder Hawk: hostile flying mount in `ember_isle`; feed is crafted from Ember Fish, Cinder Hawk Feather and Honey.

Each creature uses the existing server-authoritative stun -> feed progress -> capture-tool flow. Feed counts are 6, 7 and 9 portions respectively. Existing generic pet management and saddle/snare behavior remain in place.

## Resource loops

Frost Lotus and Glimmer Mushroom are gathered in the cold mountain peak; Seaweed and Moss are harvested near shore/reef; Mossback Scale comes from the reef creature/shell resource; Cinder Hawk Feather comes from the hawk and its nest. Thunderfin is a rare coral-reef fishing catch. These resources are inputs to creature feeds, food and tonic recipes.

## 3D presentation

New creature and node forms are built with original low-poly primitive meshes in `PlaceholderFactory`, avoiding external copyrighted models. They are functional placeholders and are not final-quality rigged assets.

## UI

`RoundButton` gains clearer depth and pressed feedback. `UIThemeBuilder` gains improved borders, hover/pressed/focus and disabled states. This is a shared baseline polish, not a full redesign of every screen; inventory and pet panels still need a dedicated layout pass and device screenshots.

## Verification

`python3 tools/check_all.py` passes with zero errors. One pre-existing warning remains for hardcoded Persian text in `src/ui/world_map_ui.gd`. Godot is not installed in the work environment, so engine import, parser/runtime tests, and Android rendering remain unverified.
