# Development 014 — character lobby and expandable minimap

## Implemented
- Replaced the plain title menu with a landscape-first fantasy character lobby.
- Added a live 3D SubViewport preview using the existing `CharacterBuilder` rig; gender and outfit changes refresh the preview and continue to use the existing settings keys.
- Added profile/name controls, settings and LAN/online entry points, side navigation placeholders, footer navigation and a prominent Start Adventure action. Existing `AppFlow` signals and save/continue flow remain the integration contract.
- Made the round minimap touch/mouse interactive. Tapping expands it into a centered large circular map with a dimmed backdrop; tapping again collapses it to its original top-left HUD position. Expanded map radius shows a wider terrain area and scales marker projection accordingly.
- No simulation, save format, command/event, or network protocol changes.

## Validation
- `python3 tools/check_all.py`: PASS — 156 GDScript files, 0 static lint errors/warnings, 0 data/localization errors.
- Godot import, parser/runtime, test runner, rendered screenshot and physical Android landscape validation: NOT RUN (Godot executable unavailable in this environment).

## Known follow-up
- Run Godot 4.3+ headless import and full tests before release. Verify SubViewport rendering, character framing, touch handling, 16:9 and narrow landscape layouts, and Persian RTL behavior on device.
- The rankings, daily rewards, VIP and missions entries are navigation placeholders, not completed online services.
- The lobby is a UI/3D preview screen; it does not yet create a persistent multiplayer party/character-selection service.
