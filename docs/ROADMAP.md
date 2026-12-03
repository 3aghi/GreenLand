# GreenLand roadmap (set by Cedar, 2026-12-01)

Owner direction: make the existing game complete, playable and consistent — no filler features. Every thing in the world has its own level.

## Done
- Designed world (landforms, rivers, caves, explorer journal), flora that fits the ground (look_rules), region levels on the HUD.
- Tool ladder (tests/cases/test_tool_ladder.gd): stone T1 L1 -> iron T2 L10 -> silver T3 L20 -> gold T4 L30 -> crystal T5 L40 -> obsidian T6 L50 -> mythril T7 L60. Pickaxe + axe for every tier; each ore/rock node has its own `tool_tier` (silver 2, gold 3, crystal/star shard/prism 4, obsidian/ember/frostfang 5, origin core 6, ancient tree 4).

- Dec 1-3 audit fixes: storage chest panel, repair buttons, demolish menu, server toasts (were never shown), creature AI targeting, creature levels on nameplates, PvP rules, ammo classes/tiers + flight visuals + arrow recovery, war mode (15 s arming, warnings, killer loot, protected items), home stone + carry charms.

## Next goals (in order)
1. (DONE) Gear ladder: silver/gold/crystal/obsidian sword + 4 armour pieces each; iron 10-14, steel 15-19, mythril 60-64 (test_tool_ladder run_gear).
2. Creature levels: (DONE: Lv on nameplates). Left: wild creatures spawn with the REGION level (stronger far from start), XP/loot scale with level.
3. Region level on the world map; per-region quests.
4. Shelter/weather-less safety mechanic; polish animations for creatures that only have flying clips.
5. First real device pass (APK) once the repository is public: perf, touch targets, audio.
6. Audit of farming, animal husbandry, building/vessel flows for dead ends (the chest/repair/demolish class of bug): every server command needs a reachable client path and localized text.
7. Combat feel pass: hit stop/knockback per weapon class, boss telegraphs, PvP kill feed (only if it earns its place).
