# STATUS: DONE
# PHASE: 6
# DEPENDS: ui/item_icon_shapes.gd
# SPEC: One distinct, multi-colour, outlined icon per item (all 200+ items), drawn with CanvasItem primitives (no texture files).
#   `spec(id, category)` decides WHAT is drawn (shape + palette): a copper sword is orange, a mythril one teal, a stone club has a
#   lumpy stone head, a reef fish is not a moon koi. `draw()` paints it; the shapes live in ItemIconShapes (this file = data + dispatch).
#   Original art only: generic fantasy silhouettes, no other game's icons.
# API: ItemIcons.draw(ci, item_id, category, centre, half_size, alpha) from inside a _draw(); ItemIcons.spec(id, category).
#   UiIcons.draw understands the kind string "item:<category>:<id>" (UiIcons.item_kind) and forwards here.
class_name ItemIcons
extends RefCounted

## Metal / material tiers by name part, strongest first. [needle, colour]
const TIERS := [
	["mythril", "#4FD1C5"], ["adamant", "#9B6BD6"], ["titan", "#D7B55A"], ["storm", "#6FA8FF"], ["dragon", "#D9482B"],
	["legend", "#F2C94C"], ["tidecaller", "#3E9BD6"], ["dawn", "#F3B86A"], ["aegis", "#E9DDA8"], ["silver", "#DDE3EA"],
	["golden", "#F2C94C"], ["gold_arrow", "#F2C94C"], ["gold_bolt", "#F2C94C"], ["crystal_arrow", "#9FE3F2"], ["crystal_bolt", "#9FE3F2"], ["crystal_sniper", "#9FE3F2"], ["magma", "#E8571F"], ["gold_pickaxe", "#F2C94C"], ["gold_axe", "#F2C94C"], ["gold_sword", "#F2C94C"], ["gold_helm", "#F2C94C"], ["gold_plate", "#F2C94C"], ["gold_greaves", "#F2C94C"], ["gold_sabatons", "#F2C94C"], ["crystal_pickaxe", "#9FE3F2"], ["crystal_axe", "#9FE3F2"], ["crystal_sword", "#9FE3F2"], ["crystal_helm", "#9FE3F2"], ["crystal_plate", "#9FE3F2"], ["crystal_greaves", "#9FE3F2"], ["crystal_sabatons", "#9FE3F2"], ["obsidian", "#3B2F4A"], ["steel", "#B9C6D3"], ["iron", "#8D98A8"], ["copper", "#D98A4E"], ["stone", "#8F8F86"],
	["wooden", "#A9743F"], ["hunter", "#8A5A32"], ["heavy", "#7C8794"], ["ember", "#F28A2E"], ["frost", "#9FD8F2"],
	["thunder", "#F2D24B"], ["leather", "#A9743F"], ["hide", "#8B6B4A"], ["linen", "#E8DFC8"], ["fur", "#DAD3C6"],
	["chain", "#A7B0BB"], ["ranger", "#4F7A4A"], ["traveler", "#5F7F4F"], ["shadow", "#3E2C5C"],
]

## Exact ids: [shape, colour a, colour b, colour c]. Colours "" = derive from the tier / shape default.
const FIXED := {
	# materials
	"wood": ["log", "#A9743F", "#6E4A28", "#D9B27A"], "plank": ["planks", "#C4905A", "#8A5E34", "#E3BE8B"],
	"waterskin": ["waterskin", "#A9743F", "#6E4A28", "#D9B27A"], "large_waterskin": ["waterskin", "#8A5A32", "#4A3220", "#E3BE8B"],
	"crown_of_isles": ["crown", "#3E9BD6", "#1F5E8A", "#F2C94C"],
	"crown_of_origin": ["crown", "#F2C94C", "#B8862A", "#FFF1C2"], "captains_coat": ["cloak", "#2E4A7A", "#1B2E4F", "#F2C94C"],
	"aeronaut_goggles": ["lens", "#C9A24A", "#6B4A2F", "#9FE3FF"], "hunter_bow": ["bow", "#4F7A4A", "#2E4A2C", "#C9B866"],
	"stick": ["stick", "#8A5E34", "#5E3E22", ""], "stone": ["pebbles", "#9A9A92", "#686861", "#C7C7BE"],
	"soil": ["mound", "#6B4A2F", "#4A3220", "#4F8A3A"], "sand": ["mound", "#E3CE8F", "#BFA864", "#F4E8B8"],
	"clay": ["mound", "#B9674A", "#8A4A34", "#D9876A"], "flint": ["shard", "#5C6068", "#35383E", "#9AA0AA"],
	"fiber": ["fibers", "#C9B866", "#8E7F3E", "#E6D890"], "resin": ["drop", "#E8A23A", "#B26F1E", "#FBD98A"],
	"iron_ore": ["ore", "#B5653F", "#5C5F66", "#8A4B2C"], "copper_ore": ["ore", "#4FAE8A", "#5C5F66", "#D98A4E"],
	"gold_ore": ["ore", "#F2C94C", "#5C5F66", "#FBE08A"], "coal": ["ore", "#202228", "#383B42", "#5A5F6A"],
	"charcoal": ["coalpile", "#2A2B30", "#17181C", "#6A6F7A"],
	"iron_ingot": ["ingot", "#8D98A8", "", ""], "copper_ingot": ["ingot", "#D98A4E", "", ""], "gold_ingot": ["ingot", "#F2C94C", "", ""],
	"steel_ingot": ["ingot", "#B9C6D3", "", ""], "mythril_ingot": ["ingot", "#4FD1C5", "", ""],
	"sky_ore": ["ore", "#9FE3FF", "#5C5F66", "#D6F3FF"], "frost_salt": ["crystal", "#E8F6FF", "#B7D6E8", "#FFFFFF"],
	"glow_pearl": ["shell", "#FFE9A8", "#D9B866", "#FFFBE6"], "ember_crystal": ["crystal", "#FF6A2E", "#B53A12", "#FFC08A"],
	"star_shard": ["crystal", "#C8A6FF", "#7C55C9", "#EEDFFF"], "storm_glass": ["crystal", "#5E9BFF", "#2E5FB5", "#C2DAFF"],
	"frostfang_shard": ["crystal", "#7FFFE8", "#2FB59C", "#D4FFF7"], "origin_core": ["core", "#FFD86B", "#B8862A", "#FFF1C2"],
	"shell": ["shell", "#F0C9C0", "#C98F86", "#FFF0EA"], "hide": ["pelt", "#9A6E48", "#6B4A2F", "#C79A6E"],
	"bone": ["bone", "#EFE6D2", "#B9AE92", "#FFFFFF"], "wool": ["wool", "#F2EFE6", "#CFCABD", "#FFFFFF"],
	"rose": ["flower", "#D42A3C", "#8E1226", "#4E8E3E"], "daisy": ["flower", "#F7F5EC", "#F2C94C", "#5E9E3E"], "buttercup": ["flower", "#F5D53B", "#D9A81E", "#5E9E3E"],
	"lupine": ["flower", "#8E6BD8", "#5B3FA6", "#4E8E3E"], "amethyst_bud": ["flower", "#B58AF2", "#6D3FB5", "#3E7E6E"], "red_lily": ["flower", "#E23A2E", "#A31C14", "#4E8E3E"],
	"blue_lily": ["flower", "#5AA8F0", "#2E6DB8", "#4E8E5E"], "spotted_mushroom": ["flower", "#D8453A", "#F5EFE0", "#B9A98A"],
	"sunpetal": ["flower", "#F5C63B", "#E8892B", "#5E9E3E"], "moonbloom": ["flower", "#CFE3FF", "#8FB0E8", "#5E9E7E"],
	"rope": ["rope", "#CBB27A", "#8E7440", "#E6D3A0"], "saddle": ["saddle", "#A9743F", "#6E4A28", "#C9A24A"],
	"enchant_stone": ["runestone", "#4A4F66", "#2A2D3E", "#B76BFF"], "crystal": ["crystal", "#6FC8F2", "#3E8FC2", "#D6F3FF"],
	"leather": ["leather", "#B07A44", "#7A5230", "#D9A56C"], "feather": ["feather", "#EDEAE2", "#B9B3A4", "#FFFFFF"],
	"egg": ["egg", "#F3E6C8", "#CDBB92", "#C9A06A"], "milk": ["bottle", "#F6F6F0", "#C9CCD2", "#B9774A"],
	"slime_gel": ["slime", "#7BE08A", "#3FA85A", "#D6FFD9"], "golem_core": ["core", "#F28A2E", "#5A5A60", "#FFD28A"],
	"bear_pelt": ["pelt", "#6B4A32", "#43301F", "#8E6A4A"], "cloth": ["cloth", "#E8E2D0", "#B9B29C", "#C4564A"],
	"nails": ["nails", "#9AA0AA", "#5C6068", ""], "flour": ["sack", "#EFE9D8", "#C9C1A8", "#FFFFFF"],
	"dragon_grass": ["grass", "#C4553A", "#5E9E3E", "#F28A2E"], "frost_lotus": ["lotus", "#BFE9FF", "#7FBCE8", "#E8F8FF"],
	"glimmer_mushroom": ["mushroom", "#4FD1C5", "#2E8F9A", "#D6FFF8"], "mossback_scale": ["scale", "#5E9E5A", "#3C6E3E", "#9AD28A"],
	"hawk_feather": ["feather", "#B9774A", "#7A4A2A", "#E8B27A"], "seaweed": ["seaweed", "#3E8F5A", "#276E44", "#6FC48A"], "kelp": ["seaweed", "#6B7F2E", "#46571C", "#B2C56A"],
	"pearl": ["core", "#F4EFE6", "#C9BFB0", "#FFFFFF"], "black_pearl": ["core", "#3A3F4D", "#1B1E27", "#8A93B0"], "coral_shard": ["shard", "#F06A8C", "#B03A5C", "#FFB6C6"],
	"moss": ["moss", "#5E9E4A", "#3E6E32", "#8FCB6A"], "weathered_map": ["map", "#D9C28A", "#A58A52", "#C4564A"], "map_fragment": ["map", "#C9B07A", "#8A6F3E", "#8A3A2E"],
	"treasure_scroll": ["scroll", "#EBDDB0", "#B9A56A", "#C9A24A"], "ornamental_bait": ["bait", "#F28A5E", "#C45A3A", "#FFD9B0"],
	"rabbit_fur": ["pelt", "#E0D6C6", "#B3A692", "#FFFFFF"], "aquarium_glass": ["glass", "#BFE9F5", "#7FBCD2", "#FFFFFF"],
	"expedition_token": ["token", "#C9A24A", "#8A6A22", "#F2D98A"], "adamant_shard": ["shard", "#9B6BD6", "#5E3E94", "#D9B8FF"],
	"fang": ["fang", "#F0E8D2", "#B9AE92", "#FFFFFF"],
	"carrot_seed": ["seeds", "#E8892B", "#B9B29C", ""], "wheat_seed": ["seeds", "#E6C75A", "#B9B29C", ""], "pumpkin_seed": ["seeds", "#EFE6C8", "#B9B29C", ""],
	"sunpetal_seed": ["seeds", "#F5C63B", "#B9B29C", ""], "potato_seed": ["seeds", "#A67C52", "#B9B29C", ""], "corn_seed": ["seeds", "#F2D24B", "#B9B29C", ""],
	"soybean_seed": ["seeds", "#D9C28A", "#B9B29C", ""],
	"spiced_meat_feed": ["feedsack", "#B5493E", "#7A2E26", "#F28A5E"], "uncommon_meat_feed": ["feedsack", "#B5493E", "#7A2E26", "#E8C46A"],
	"meat_feed": ["feedsack", "#B5493E", "#7A2E26", "#F2B0A0"], "wheat_feed": ["feedsack", "#C9A24A", "#8A6A22", "#F5E08A"],
	"frost_lynx_feed": ["feedsack", "#6FA8D6", "#3E6E96", "#E8F8FF"], "mossback_feed": ["feedsack", "#5E9E5A", "#3C6E3E", "#C9E8A0"],
	"cinder_hawk_feed": ["feedsack", "#C9663A", "#8A3E22", "#FFD28A"], "glacial_wyrm_feed": ["feedsack", "#4F8FB9", "#2E5E7E", "#BFE9FF"],
	"ember_drake_feed": ["feedsack", "#C4412B", "#7A261A", "#FFB05E"],
	# food
	"fresh_water": ["bottle", "#6FB8F2", "#3E86C2", "#D6EEFF"], "milk_bottle": ["bottle", "#F6F6F0", "#C9CCD2", "#6FB8F2"],
	"berry": ["berries", "#C23A5E", "#7E2040", "#5E9E3E"], "raw_meat": ["steak", "#E0605A", "#9E3A3A", "#F6B0A8"],
	"cooked_meat": ["steak", "#9A5A32", "#5E3A22", "#D9A56C"], "berry_jam": ["jar", "#B52A52", "#7E1E3A", "#E8C4A0"],
	"apple_jam": ["jar", "#D9A23A", "#9A6E1E", "#E8C4A0"], "reef_fish": ["fish", "#F28A2E", "#3E86C2", "#FFE0B0"],
	"shore_fish": ["fish", "#9FB5C2", "#5E7A8A", "#E6F0F5"], "deep_fish": ["fish", "#3E4F8A", "#232E5A", "#F2E070"],
	"cooked_fish": ["fish", "#C98A4A", "#7A4E26", "#F2D49A"], "ember_fish": ["fish", "#F25A2E", "#9E2E1A", "#FFD24B"],
	"thunderfin": ["fish", "#F2D24B", "#3E6EC2", "#FFFFFF"], "glassfin": ["fish", "#BFEFF5", "#6FB8C8", "#FFFFFF"],
	"moon_koi": ["fish", "#F6F0E6", "#F2762E", "#FFFFFF"], "coral_betta": ["fish", "#E8487A", "#9E2A52", "#FFC4D6"],
	"wheat": ["wheat", "#E6C75A", "#B8963A", "#F5E8A0"], "carrot": ["carrot", "#F08A2E", "#B25E1A", "#5E9E3E"],
	"apple": ["apple", "#D23A3A", "#8A2222", "#5E9E3E"], "mushroom": ["mushroom", "#C2483E", "#9E8F6E", "#FFFFFF"],
	"bread": ["bread", "#D9A05A", "#9A6A2E", "#F2D49A"], "roast_egg": ["friedegg", "#F6F2E6", "#F2B22E", "#C9A06A"],
	"fish_stew": ["bowl", "#C9783A", "#8A5A32", "#F2D49A"], "mushroom_soup": ["bowl", "#C9B08A", "#8A5A32", "#FFFFFF"],
	"apple_pie": ["pie", "#D9A05A", "#9A6A2E", "#C2483E"], "hearty_stew": ["bowl", "#8A5030", "#5E3A22", "#E8A05A"],
	"pumpkin": ["pumpkin", "#F08A2E", "#B25E1A", "#5E9E3E"], "potato": ["potato", "#C49A5E", "#8A6A3A", "#E8D09A"],
	"pumpkin_soup": ["bowl", "#F29A3A", "#B25E1A", "#FFE0A0"], "baked_potato": ["bakedpotato", "#C49A5E", "#8A6A3A", "#F6E8A0"],
	"stamina_stew": ["bowl", "#7BB04A", "#4A7A2E", "#F2D24B"], "corn": ["corn", "#F2D24B", "#C9A22E", "#6FAE4A"],
	"soybean": ["pod", "#8FBC5A", "#5E8A3A", "#E8E0A0"], "sugar_cane": ["cane", "#8FBC5A", "#5E8A3A", "#E8E0A0"],
	"honey": ["honeypot", "#F2B22E", "#B27A1A", "#FFE08A"], "egg_crepe": ["crepe", "#E8B96A", "#A9783A", "#E8586A"],
	"pork_bun": ["bun", "#F6EFE0", "#CDBFA0", "#E8A05A"], "corn_soup": ["bowl", "#F2D24B", "#C9A22E", "#FFF0A0"],
	"honey_toast": ["toast", "#D9A05A", "#9A6A2E", "#F2B22E"], "glimmer_stew": ["bowl", "#4FD1C5", "#2E8F9A", "#D6FFF8"],
	"thunderfin_skewer": ["skewer", "#F2D24B", "#8A5E34", "#C9783A"], "truffle": ["truffle", "#4A3A2E", "#2A201A", "#9A8A74"],
	"burnt_food": ["burnt", "#2A2A2E", "#17171A", "#6A6A72"],
	# vessels and their parts
	"steel_gear": ["core", "#B9C6D3", "#5C6068", "#EEF2F6"], "brass_fitting": ["ingot", "#C9A24A", "", ""], "gl_silver_ingot": ["ingot", "#DDE3EA", "", ""],
	"steam_core": ["lens", "#F2762E", "#4A4F58", "#FFD27A"], "sail_cloth": ["cloth", "#F2EEE4", "#C9C1A8", "#4F7AC9"],
	"airship_envelope": ["cloth", "#C9484E", "#8A2E34", "#F2C94C"], "ship_wheel": ["compass", "#A9743F", "#6E4A28", "#C9A24A"],
	"fuel_canister": ["toolbox", "#C23A3A", "#7A2020", "#F2D24B"], "air_bubble_potion": ["potion", "#A8F0E0", "#2FA58C", "#F0FFFB"],
	"kit_skiff": ["raft", "#D8B77A", "#8A6A3A", "#F2EEE4"], "kit_sloop": ["raft", "#C9A05A", "#7A5630", "#F2EEE4"],
	"kit_galleon": ["raft", "#7A5630", "#4A3220", "#C9484E"], "kit_steam_car": ["raft", "#8D98A8", "#4A4F58", "#F2762E"],
	"kit_airship": ["raft", "#C9484E", "#8A2E34", "#F2C94C"],
	"tempest_cutlass": ["sword", "#7FD0F5", "#8A5E34", "#C9A24A"], "stormcaller_trident": ["spear", "#4FD1C5", "#8A5E34", "#C9A24A"],
	"big_sword": ["sword", "#B9C6D3", "#4A3220", "#C9A24A"], "reaper_scythe": ["sickle", "#8D98A8", "#4A3220", "#B24A4A"],
	"bowgun": ["crossbow", "#7B8290", "#6E4A28", "#F2762E"], "sniper_bow": ["greatbow", "#4FD1C5", "#6E4A28", "#F2F4F8"],
	# ammo ladder (head colour = tier; bolts are the short stubby shape)
	"silver_arrow": ["arrow", "#DDE3EA", "#8A5A32", "#FFFFFF"], "gold_arrow": ["arrow", "#F2C94C", "#8A5A32", "#FFF2B0"],
	"crystal_arrow": ["arrow", "#9FE3F2", "#8A5A32", "#E8FBFF"], "obsidian_arrow": ["arrow", "#3B2F4A", "#8A5A32", "#8E6BD6"],
	"mythril_arrow": ["arrow", "#4FD1C5", "#8A5A32", "#BFFFF6"], "wood_bolt": ["bolt", "#C9A87A", "#8A5A32", "#E8E2D0"],
	"iron_bolt": ["bolt", "#8D98A8", "#8A5A32", "#C9D0D8"], "crystal_bolt": ["bolt", "#9FE3F2", "#4A6E8A", "#E8FBFF"],
	"magma_arrow": ["arrow", "#E8571F", "#4A3220", "#FFD36B"], "crystal_sniper_arrow": ["arrow", "#9FE3F2", "#6E4A28", "#4FD1C5"],
	# convenience items
	"home_stone": ["runestone", "#8FE0A8", "#3E7A56", "#E8FFF0"], "porter_charm": ["amulet", "#C9A24A", "#6E4A28", "#F2E4B0"],
	"titan_charm": ["amulet", "#8E6BD6", "#4A2E7A", "#E8D8FF"], "spring_flask": ["waterskin", "#4FB3C9", "#2E6E8A", "#E8F8FF"],
	"harpoon": ["spear", "#7FD0F5", "#6E4A28", "#C9A24A"], "explosive_arrow": ["arrow", "#C9D0D8", "#6E4A28", "#F2762E"],
	"sniper_arrow": ["arrow", "#C9D0D8", "#6E4A28", "#4FD1C5"], "tidal_plate": ["chest", "#4FB3C9", "#2E6E8A", "#E8F8FF"],
	"tidal_greaves": ["legs", "#4FB3C9", "#2E6E8A", "#E8F8FF"],
	# consumables / misc
	"bandage": ["bandage", "#F2EEE4", "#C9C1A8", "#C23A3A"], "repair_kit": ["toolbox", "#C9663A", "#8A3E22", "#C9D0D8"],
	"master_repair_kit": ["toolbox", "#4A7AC9", "#2E4E8A", "#F2D24B"],
	"health_potion": ["potion", "#E8484E", "#9E2A32", "#FFD0D0"], "swift_potion": ["potion", "#F2D24B", "#B8963A", "#FFF6C0"],
	"strength_potion": ["potion", "#F2762E", "#B24A1A", "#FFD0A0"], "regen_potion": ["potion", "#5ED27A", "#2E8F4A", "#D6FFE0"],
	"frost_lotus_tonic": ["potion", "#7FD0F5", "#3E8FC2", "#E8F8FF"], "recall_scroll": ["scroll", "#EBDDB0", "#B9A56A", "#4F8FD6"],
	"coin": ["coin", "#C9854A", "#8A5424", "#F0C08A"], "silver_coin": ["coin", "#C9CED6", "#8A909A", "#F2F4F8"], "gold_coin": ["coin", "#F2C94C", "#B8963A", "#FFF0A0"],
	"treasure_map": ["map", "#E3CC94", "#A58A52", "#C4412B"], "raft": ["raft", "#B98A52", "#7A5630", "#CBB27A"],
	"sleeping_bag": ["sleepingbag", "#4F7AC9", "#2E4E8A", "#E8E2D0"], "home_sign": ["sign", "#B98A52", "#7A5630", "#F2E8C8"],
	"bed": ["bed", "#B98A52", "#7A5630", "#C9484E"], "floor_wood": ["floor", "#C4905A", "#8A5E34", "#E3BE8B"],
	"wall_wood": ["wall", "#B98A52", "#7A5630", "#E3BE8B"], "door_wood": ["door", "#A9743F", "#6E4A28", "#C9A24A"],
	"roof_wood": ["roof", "#B5603E", "#7A3E26", "#D98A5E"], "stairs_wood": ["stairs", "#C4905A", "#8A5E34", "#E3BE8B"],
	"production_basket": ["basket", "#C9A05A", "#8A6A32", "#E6C98A"], "torch": ["torch", "#8A5E34", "#4A3220", "#F28A2E"],
	"fishing_rod": ["rod", "#8A5E34", "#4A3220", "#C9D0D8"], "treasure_compass": ["compass", "#C9A24A", "#8A6A22", "#C23A3A"],
	"hunter_trap": ["trap", "#8D98A8", "#5C6470", "#C9A24A"], "snare": ["snare", "#CBB27A", "#8E7440", "#8A5E34"],
	"crystal_lens": ["lens", "#7FD0F5", "#C9A24A", "#FFFFFF"], "collar": ["collar", "#A9743F", "#6E4A28", "#F2C94C"],
	"valkyrie_feather": ["feather", "#E8F4FF", "#9FB8D0", "#F2C94C"], "valkyrie_helm": ["helm", "#D9E6F2", "#7A93AD", "#F2C94C"],
	"chimera_hide": ["pelt", "#C98A3E", "#7A2E1C", "#3E8F3A"], "chimera_mantle": ["cloak", "#7A2E1C", "#3A1510", "#E3B56A"],
	"lantern": ["torch", "#F2C94C", "#8A6A2E", "#FFF2B0"], "iron_fishing_rod": ["rod", "#8A8F99", "#4E525C", "#D9DEE6"], "trail_rations": ["bread", "#8A6A3E", "#4E3A1E", "#E8C98A"], "ring_of_the_wolf": ["ring", "#C9CED6", "#6E7480", "#D9A441"], "frost_ring": ["ring", "#9FD8F2", "#3E8FC2", "#FFFFFF"], "swift_draught": ["potion", "#F2A23B", "#A8661E", "#FFE9B8"],
	"fur_gloves": ["pelt", "#C9B79A", "#8A7A5E", "#F2E8D6"], "truffle_feast": ["bowl", "#6B4A2F", "#3E2A1A", "#E8C98A"], "koi_banquet": ["bowl", "#3E8FC2", "#1F5A86", "#F2B22E"], "floral_tonic": ["potion", "#D95C9E", "#8E2E66", "#FFE0F0"],
	"butter": ["bowl", "#F2D24B", "#B8963A", "#FFF2B0"], "cheese": ["bowl", "#F2B22E", "#B87A1A", "#FFE08A"], "pasta": ["bowl", "#E8D08A", "#B89A52", "#F5EBC0"], "sausage": ["pelt", "#B8523E", "#7A2E22", "#E8A08A"],
	"stormglass_shard": ["crystal", "#9AA8F2", "#5A5EC2", "#E6E8FF"], "moon_orchid_petal": ["feather", "#D9C8F5", "#8A6ACF", "#FFFFFF"], "fog_truffle": ["bowl", "#8A8F99", "#4E525C", "#E8E8E8"], "tempest_elixir": ["potion", "#7A6AF2", "#3A2E9E", "#E0D8FF"],
	"whisper_resin": ["crystal", "#E0A030", "#A8641E", "#FFE9A8"], "amber_gourd": ["pumpkin", "#E8892B", "#A8541A", "#6DC454"], "lake_pearl": ["pebbles", "#F6F2EA", "#B8C4D4", "#FFFFFF"], "glacier_moss": ["moss", "#8FD1CC", "#3E8F8A", "#E6FBFF"], "sand_rose": ["flower", "#E9A9A0", "#C9A35E", "#F6E3B0"], "cinder_bloom": ["flower", "#FF6A2E", "#8A2E14", "#FFC070"], "prism_geode": ["crystal", "#B8A8FF", "#6A58C2", "#F0ECFF"], "ghost_cap": ["mushroom", "#C9CEDA", "#8D93A0", "#FFFFFF"], "titan_heart": ["core", "#FFC24A", "#8A5A1A", "#FFF3C0"], "ram_horn": ["fang", "#E6DAC0", "#8C7A58", "#FFF6DC"], "wanderers_elixir": ["potion", "#6AD1A0", "#2E8F6A", "#E8FFF2"],
	"wayfarer_cloak": ["cloak", "#4F7A5B", "#2A4632", "#E3C77A"], "stormglass_pendant": ["amulet", "#9AA8F2", "#4A4E9E", "#F0F2FF"], "moonpetal_ring": ["ring", "#CDB8F0", "#7A58B8", "#FFFFFF"], "oak_buckler": ["shield", "#A8743E", "#5E3F1E", "#D9B36A"], "wool_gloves": ["pelt", "#E8DCC4", "#9A8A6A", "#C0504D"],
	"orchard_tart": ["bread", "#D9A05A", "#9A5A2E", "#C9484E"], "harvest_soup": ["bowl", "#E8872E", "#A8561E", "#FFD9A0"], "cheese_omelette": ["crepe", "#F2D24B", "#B88A2E", "#FFF2B0"], "veggie_hotpot": ["bowl", "#8A9A3E", "#4E5A22", "#E8872E"],
	"honey_pastry": ["bread", "#E3A83E", "#9A6A1E", "#FFE3A0"], "cheese_pasta": ["bowl", "#F2C94C", "#B88A2E", "#FFF2B0"], "sausage_stew": ["bowl", "#8A4A2E", "#4E2A1A", "#E8A06A"],
	"seafood_paella": ["bowl", "#E8A23B", "#A8661E", "#C9484E"], "chefs_feast": ["bowl", "#F2C94C", "#8A5A1E", "#C9484E"],
	"rune_fire": ["crystal", "#FF7A3D", "#9A3A12", "#FFD0A8"], "rune_frost": ["crystal", "#7FD4FF", "#3A7AA8", "#E6F8FF"], "rune_storm": ["crystal", "#B79BFF", "#5E48B5", "#EFE6FF"], "rune_ancient": ["crystal", "#E8C86A", "#8A6A1E", "#FFF2C0"],
	"bp_water_pump": ["scroll", "#CFE3F2", "#6E8CA8", "#4A9BD9"], "bp_kitchen_range": ["scroll", "#F2E2C0", "#A8895A", "#C9484E"], "bp_rune_table": ["scroll", "#E6DAFF", "#7B62C9", "#9B7BFF"],
	"wooden_flute": ["rod", "#C99A5E", "#7A5630", "#F0D9A8"], "travelers_lute": ["rod", "#B5753E", "#6A4222", "#E8C98A"], "war_drum": ["bowl", "#B5452E", "#6A2A1A", "#E8C98A"], "spyglass": ["lens", "#C9A24A", "#6E5A2A", "#BFE6FF"],
	"survival_pack": ["pack", "#6B8A4A", "#43582E", "#C9A24A"], "golden_amulet": ["amulet", "#F2C94C", "#B8963A", "#C23A5E"],
	"ring_of_vigor": ["ring", "#F2C94C", "#B8963A", "#E8484E"],
	"elixir_vigor": ["potion", "#E8484E", "#5A2A2A", "#FFF0C8"],
	"elixir_might": ["potion", "#F2762E", "#5A2A2A", "#FFF0C8"],
	"floor_stone": ["floor", "#9A9DA3", "#5E6168", "#CFD2D8"],
	"wall_stone": ["wall", "#9A9DA3", "#5E6168", "#CFD2D8"],
	"door_stone": ["door", "#9A9DA3", "#5E6168", "#CFD2D8"],
	"roof_stone": ["roof", "#9A9DA3", "#5E6168", "#CFD2D8"],
	"stairs_stone": ["stairs", "#9A9DA3", "#5E6168", "#CFD2D8"],
	"floor_royal": ["floor", "#E8D9A8", "#B8963A", "#7FD0F5"],
	"wall_royal": ["wall", "#E8D9A8", "#B8963A", "#7FD0F5"],
	"door_royal": ["door", "#E8D9A8", "#B8963A", "#7FD0F5"],
	"roof_royal": ["roof", "#E8D9A8", "#B8963A", "#7FD0F5"],
	"stairs_royal": ["stairs", "#E8D9A8", "#B8963A", "#7FD0F5"],
}

## Extra exact ids for the data-module items (ids start with gl_ / example_; the prefix is stripped before the FIXED lookup first).
const MODULE := {
	"blueberry": ["berries", "#4A5FC2", "#2E3A8A", "#5E9E3E"], "strawberry": ["berries", "#E0384E", "#9E2038", "#5E9E3E"],
	"herb": ["grass", "#5E9E4A", "#3E6E32", "#9AD28A"], "fiber_bundle": ["fibers", "#C9B866", "#8E7F3E", "#E6D890"],
	"obsidian": ["shard", "#2A2638", "#14121C", "#7A6AA8"], "silver_ore": ["ore", "#DDE3EA", "#5C5F66", "#FFFFFF"],
	"crystal_shard": ["shard", "#6FC8F2", "#3E8FC2", "#D6F3FF"], "fertilizer": ["sack", "#7A5A3A", "#4A3220", "#9AD28A"],
	"rice": ["wheat", "#F2EEDD", "#B9B29C", "#FFFFFF"], "cotton": ["wool", "#FBFBF6", "#CFCABD", "#FFFFFF"],
	"cocoa": ["pod", "#7A4A2E", "#4A2E1E", "#C9A06A"], "tomato": ["apple", "#E04032", "#9E2A22", "#5E9E3E"],
	"herbal_tea": ["bowl", "#7BB04A", "#C9B08A", "#E8F5D0"], "rope_ladder": ["rope", "#B98A52", "#7A5630", "#E3BE8B"],
	"taming_kibble": ["bun", "#9A6E48", "#6B4A2F", "#C79A6E"], "pet_biscuit": ["bread", "#C9A05A", "#8A6A32", "#F2D49A"],
	"raw_fish": ["fish", "#E8A0A0", "#B96A6A", "#FFE0E0"], "smoked_fish": ["fish", "#A9743F", "#6E4A28", "#E3BE8B"],
	"berry_pie": ["pie", "#D9A05A", "#9A6A2E", "#7A2E5E"], "berry_jam": ["jar", "#B52A52", "#7E1E3A", "#E8C4A0"],
	"mushroom": ["mushroom", "#C2483E", "#9E8F6E", "#FFFFFF"],
}

## Name-part rules for everything not in FIXED (armor, weapons, tools, ammo). Checked in order; first match wins.
const RULES := [
	["greatbow", "greatbow"], ["crossbow", "crossbow"], ["_bow", "bow"], ["storm_bolt", "bolt"], ["_arrow", "arrow"], ["arrow", "arrow"],
	["greatsword", "blade"], ["_blade", "blade"], ["saber", "saber"], ["knife", "knife"], ["_sword", "sword"],
	["_spear", "spear"], ["war_axe", "waraxe"], ["pickaxe", "pickaxe"], ["sickle", "sickle"], ["_axe", "axe"],
	["_club", "club"], ["shield", "shield"], ["gauntlet", "gauntlets"], ["cloak", "cloak"], ["crown", "crown"],
	["coif", "coif"], ["hood", "hood"], ["_cap", "cap"], ["helm", "helm"], ["helmet", "helm"],
	["sabaton", "boots"], ["boots", "boots"], ["greaves", "legs"], ["pants", "legs"],
	["plate", "chest"], ["cuirass", "chest"], ["tunic", "chest"], ["vest", "chest"], ["coat", "chest"], ["shirt", "chest"],
]

static func _hex(s: String, fallback: Color) -> Color:
	return Color(s) if not s.is_empty() else fallback

## Tier colour (metal / material) of an item id.
static func tier_color(id: String) -> Color:
	for t in TIERS:
		if id.contains(str(t[0])): return Color(str(t[1]))
	return Color("#B0B7C0")

## What to draw for an item: {shape, a, b, c, tilt}. `a` = main colour, `b` = shade / second material, `c` = accent.
static func spec(id: String, category: String = "material") -> Dictionary:
	var out := {"shape": "generic", "a": tier_color(id), "b": Color(), "c": Color("#E8D9A0"), "tilt": 0.0, "id": id, "cat": category}
	if FIXED.has(id):
		var f: Array = FIXED[id]
		var base := tier_color(id)
		out["shape"] = str(f[0])
		out["a"] = _hex(str(f[1]), base)
		out["b"] = _hex(str(f[2]), (out["a"] as Color).darkened(0.35))
		out["c"] = _hex(str(f[3]), (out["a"] as Color).lightened(0.4))
		return out
	var base := id
	for pre in ["gl_", "example_", "petui_"]:
		if id.begins_with(pre): base = id.substr(pre.length())
	if base != id and (FIXED.has(base) or MODULE.has(base)):
		var sp2 := spec(base, category)
		sp2["id"] = id
		if MODULE.has(base) and not FIXED.has(base): sp2 = _from_row(MODULE[base], id, category)
		return sp2
	if MODULE.has(base): return _from_row(MODULE[base], id, category)
	if base.ends_with("_seed"):
		var plant := spec(base.trim_suffix("_seed"), category)
		var col: Color = plant["a"] if (FIXED.has(base.trim_suffix("_seed")) or MODULE.has(base.trim_suffix("_seed"))) else Color("#D9C28A")
		out["shape"] = "seeds"
		out["a"] = col
		out["b"] = Color("#B9B29C")
		out["c"] = col.lightened(0.4)
		return out
	var shape := ""
	for r in RULES:
		if id.contains(str(r[0])):
			shape = str(r[1])
			break
	if shape.is_empty():
		match category:
			"weapon": shape = "sword"
			"tool": shape = "pickaxe"
			"armor": shape = "chest"
			"ammo": shape = "arrow"
			_: shape = "generic"
	var a: Color = out["a"]
	out["shape"] = shape
	out["b"] = a.darkened(0.38)
	out["c"] = a.lightened(0.45)
	# Weapons / tools: metal head on a wooden grip; the head carries the tier colour.
	var wood := Color("#8A5A32")
	match shape:
		"club":
			if id.contains("stone"): out["a"] = Color("#8F8F86")
			else: out["a"] = Color("#A9743F")
			out["b"] = (out["a"] as Color).darkened(0.35)
		"spear", "axe", "waraxe", "pickaxe", "sickle":
			out["b"] = wood
			out["c"] = a.lightened(0.5)
		"bow", "greatbow", "crossbow":
			if not (id.contains("storm") or id.contains("tidecaller") or id.contains("legend") or id.contains("heavy")): out["a"] = Color("#A9743F")
			out["b"] = wood
			out["c"] = Color("#E8E2D0")
		"arrow", "bolt":
			out["a"] = Color("#B9C0CA")                       # arrow head
			if id.contains("ember"): out["a"] = Color("#F25A2E")
			elif id.contains("frost"): out["a"] = Color("#9FD8F2")
			elif id.contains("iron"): out["a"] = Color("#8D98A8")
			elif id.contains("storm"): out["a"] = Color("#F2D24B")
			out["b"] = wood
			out["c"] = Color("#E8E2D0")
		"sword", "blade", "saber", "knife":
			out["b"] = Color("#C9A24A") if not id.contains("copper") else Color("#7A4E26")   # guard
			out["c"] = Color("#6E4A28")                                                       # grip
		"cloak", "hood", "cap", "coif", "chest", "legs", "boots", "shield", "gauntlets", "helm", "crown":
			if id.contains("dawn"): out["c"] = Color("#FFF0C0")
	match shape:
		"sword", "blade", "saber", "knife", "spear", "club", "axe", "waraxe", "sickle", "pickaxe", "arrow", "bolt":
			out["tilt"] = 0.7
		"rod":
			out["tilt"] = 0.0
	return out

static func _from_row(f: Array, id: String, category: String) -> Dictionary:
	var a := _hex(str(f[1]), tier_color(id))
	return {"shape": str(f[0]), "a": a, "b": _hex(str(f[2]), a.darkened(0.35)), "c": _hex(str(f[3]), a.lightened(0.4)), "tilt": 0.0, "id": id, "cat": category}

## UI kind string understood by UiIcons.draw ("item:<category>:<id>").
static func kind_for(id: String, category: String) -> String:
	return "item:%s:%s" % [category, id]

## Paint an item icon. Must be called from inside a CanvasItem's _draw().
static func draw(ci: CanvasItem, id: String, category: String, centre: Vector2, half: float, alpha: float = 1.0) -> void:
	var sp := spec(id, category)
	ItemIconShapes.paint(ci, sp, centre, half, alpha)
