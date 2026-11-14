# UI / HUD reference (text replacement for the owner's Utopia Origin screenshots)

The owner does NOT want to pass the reference screenshots to later AIs, so this file records everything measured from them.
Never copy the other game's art, names, icons or code: only the *layout and feel*. All icons here are original vector drawings (`src/ui/ui_icons.gd`).

Reference frame: landscape phone, 2400x1080 px. Our design height is 720 px (scale 0.667), width expands. UI is anchored to screen corners with `UiKit.place(control, anchor, centre_offset, size)`.
NEVER set `Control.position` on an anchored control (it is not anchor-relative: that bug put the first build's joystick off-screen).

## Layout (reference px -> where it lives now)
| Element | Reference | Our node |
|---|---|---|
| Minimap: round, centre (400,160), r 135; clock "08:03" + thermometer "21C" above; area name over the map; coordinates below; mail button left-bottom, shield "Peace" badge right-bottom | top-left | `MinimapUI` + mail/peace RoundButtons in `HudUI` |
| Name bar "Name Lv.69" (x560-995,y5-60), title bar "Farmer master" under it | right of minimap | `HudUI.name_label/level_label/title_label` |
| Round shortcut row y~163: quest list (r60), home (r48), flower/events (r48), balance scale (r48, only in town) | right of title bar | `HudUI.shortcut_row` (quests, build, map, market, equipment) |
| Crafting hammer (77,370) r65; pet paw (318,458) r45 translucent | left edge under minimap | `HudUI._build_left_dock` |
| Emote balloon, chat bubble, chat group at x317, y763/883/1003 (r40); account id text under them | left, bottom | same |
| Joystick: fixed circle centre (600,808) r95, 4 small arrows, white knob | bottom-left (25% x, 75% y) | `TouchJoystick` (floating if touched elsewhere in left half) |
| Chat strip x775-1720,y888-948 with purple speaker button | above hotbar | `HudUI._build_chat_strip` |
| Hotbar y1012: 9 round slots (spacing 115) + swap arrows button + yellow backpack button (red dot when new items). Equipped slot has yellow corner brackets, tools show a durability bar, stacks show a count badge | bottom centre | `HotbarUI` (we use 10 slots) |
| Vitals y68: ping icon + "182ms" at x1620; three ring gauges (heart, stomach, water drop) at x1750/1858/1958, r~45, ring colour = value | top-right | `VitalsUI` |
| Attack: big sword button (2000,750) r110 | bottom-right | `ActionButtonsUI.attack_button` (icon changes to pickaxe / drop by target) |
| Special burst (white spiky icon) (2015,553) r75 | above attack | `interact_button` (hand/drop/burst) |
| Beast/skill wheel (three animal heads) (1793,640) r80 | left of attack | `pets_button` |
| Wing/jump (2162,510) r55; double-chevron sprint (1800,425) r55 | right of burst | `jump_button`, `sprint_button` |
| Horseshoe = mount button (2090,345) r70 (shows shield-with-red-X in safe towns) | top right of cluster | `mount_button` |
| Eye button (1773,347) r32 | | `camera_button` (cycles camera distance) |
| FPS counter bottom-right | | `HudUI.fps_label` |

Style: translucent teal circles (#1F6B6B, alpha .8) with light-teal ring for menu buttons; dark green circles with light-green ring for combat buttons; purple rarity ring on hotbar slots; white text with black outline. Day/night tint of the whole scene is visible in the screenshots (night = deep blue).
Gameplay seen in the screenshots: third-person camera behind the character, farm animals (pigs, roosters) wandering, red "-6" damage numbers popping above hit targets, scythe/sword/bow in the hotbar, pet companion floating next to the player, two players walking hand in hand (co-op), big white stone city with towers and a harbour at night.
