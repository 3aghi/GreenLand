# Model library (not imported by Godot — `source_assets/` has a `.gdignore`)

Ready-made GLB models for the team. To use one in the game: copy it to `assets/models/<creatures|plants|structures>/<game_id>.glb` (see `assets/models/README.md`; creatures from these packs need `<id>.rot` containing `180`, they face +Z), run the Godot import, check it loads and looks right, then add the mapping to `docs/THIRD_PARTY.md`.

Owner confirmation (2026-11-14): every model in this supplied library is approved for use in GreenLand. Where an archive has no named public licence or author, do not infer one; retain known source/author credits. See `docs/THIRD_PARTY.md`.

Ideas: `rpg_items` (weapons/armor/potions for item previews), `modular_women` (female character candidates), `pirate_kit` (ship, cannon, barrels, palm trees), `animated_fish` (fishing + aquarium), `ultimate_food` (crop/food icons or nodes), `ultimate_fantasy_rts` (town buildings, walls, towers), `homely_house_set` (house + fence pieces).


## animated_animals

| file | KB | triangles | animated | clips (short) |
|---|---|---|---|---|
| alpaca | 1029 | 2060 | yes | Attack_Headbutt, Attack_Kick, Death, Eating, Gallop, Gallop_Jump |
| bull | 1014 | 2418 | yes | Attack_Headbutt, Attack_Kick, Death, Eating, Gallop, Gallop_Jump |
| cow | 1004 | 2450 | yes | Attack_Headbutt, Attack_Kick, Death, Eating, Gallop, Gallop_Jump |
| deer | 983 | 2096 | yes | Attack_Headbutt, Attack_Kick, Death, Eating, Gallop, Gallop_Jump |
| donkey | 1068 | 2000 | yes | Attack_Headbutt, Attack_Kick, Death, Eating, Gallop, Gallop_Jump |
| fox | 937 | 1848 | yes | Attack, Death, Eating, Gallop, Gallop_Jump, Idle |
| horse | 1082 | 2182 | yes | Attack_Headbutt, Attack_Kick, Death, Eating, Gallop, Gallop_Jump |
| husky | 905 | 1920 | yes | Attack, Death, Eating, Gallop, Gallop_Jump, Idle |
| shiba_inu | 831 | 1950 | yes | Attack, Death, Eating, Gallop, Gallop_Jump, Idle |
| stag | 1019 | 3667 | yes | Attack_Headbutt, Attack_Kick, Death, Eating, Gallop, Gallop_Jump |
| white_horse | 1083 | 2182 | yes | Attack_Headbutt, Attack_Kick, Death, Eating, Gallop, Gallop_Jump |
| wolf | 963 | 1962 | yes | Attack, Death, Eating, Gallop, Gallop_Jump, Idle |

## animated_fish

| file | KB | triangles | animated | clips (short) |
|---|---|---|---|---|
| anglerfish | 178 | 1870 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| armored_catfish | 154 | 1466 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| betta | 152 | 1456 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| black_lion_fish | 208 | 1974 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| blobfish | 141 | 1316 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| blue_goldfish | 173 | 1590 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| blue_tang | 144 | 1342 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| boat | 13 | 224 | no |  |
| butterfly_fish | 148 | 1374 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| cardinal_fish | 147 | 1388 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| clownfish | 162 | 1530 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| coral_grouper | 166 | 1588 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| cowfish | 149 | 1390 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| dock_long | 90 | 1688 | no |  |
| dock_long_no_rope | 79 | 1484 | no |  |
| dock_stairs | 34 | 628 | no |  |
| dock_wide | 90 | 1688 | no |  |
| fishing_rod | 17 | 308 | no |  |
| fishing_rod_0yar0lg58p | 28 | 522 | no |  |
| fishing_rod_9aohhrphe7 | 48 | 898 | no |  |
| fishing_rod_aoabqwh68m | 63 | 1174 | no |  |
| fishing_rod_ldlwqjn9zg | 49 | 910 | no |  |
| flatfish | 156 | 1638 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| flower_horn | 158 | 1490 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| goblin_shark | 137 | 1270 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| goldfish | 173 | 1590 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| humphead | 150 | 1410 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| koi | 160 | 1494 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| lionfish | 202 | 1938 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| lure | 51 | 878 | no |  |
| lure_2dkfirm95d | 49 | 872 | no |  |
| lure_3pcaourgtu | 49 | 872 | no |  |
| lure_h6fxsojx9b | 52 | 872 | no |  |
| lure_jknxyvhxtd | 51 | 878 | no |  |
| lure_swjbrn0kvz | 52 | 872 | no |  |
| mandarin_fish | 176 | 1378 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| moorish_idol | 150 | 1428 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| parrot_fish | 146 | 1352 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| piranha | 170 | 1676 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| puffer | 232 | 2142 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| red_snapper | 151 | 1416 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| royal_gramma | 144 | 1378 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| shark | 139 | 1310 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| sunfish | 153 | 1430 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| swordfish | 147 | 1384 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| tang | 161 | 1520 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| tetra | 182 | 1386 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| tuna | 186 | 1446 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| turbot | 153 | 1626 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| worm | 16 | 240 | no |  |
| yellow_tang | 143 | 1342 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |
| zebra_clown_fish | 160 | 1530 | yes | Attack, Death, Out_Of_Water, Swimming_Fast, Swimming_Impulse, Swimming_Normal |

Runtime selection (2026-11-18; compatibility update 2026-11-21): `clownfish` (1,530 tris), `blue_tang` (1,342) and `butterfly_fish` (1,374) are copied from this source bundle to `assets/models/creatures/` with `.rot=180` sidecars. Runtime copies preserve all original clips and add `Fish_Armature|Idle`/`|Walk` aliases for `Swimming_Normal` and `|Run` for `Swimming_Fast`, matching the current generic `ModelOverride` state names. Species registration and authored habitats remain pending; `Swimming_Impulse` and `Out_Of_Water` remain available but are not bound to a dedicated aquatic state.

## avatars_100_r1

| file | KB | triangles | animated | clips (short) |
|---|---|---|---|---|
| adventurer | 213 | 3893 | no |  |
| alien | 1165 | 3886 | no |  |
| alien_a5t5a6j6tl | 1644 | 3006 | no |  |
| alien_small_odd | 557 | 2520 | no |  |
| astronaut | 131 | 2284 | no |  |
| astronaut_wvliq38ejz | 182 | 3478 | no |  |
| avatar_dmaerldo | 293 | 152 | no |  |
| avocado_character | 99 | 2960 | no |  |
| baby_odd | 943 | 4056 | no |  |
| big_t | 1209 | 4572 | no |  |
| blank_woman | 683 | 2450 | no |  |
| block_girl | 2712 | 4176 | no |  |
| buff_guy | 1041 | 5144 | no |  |
| burn_victim | 353 | 3988 | no |  |
| butter_character | 800 | 3672 | no |  |
| cactus_character | 872 | 3560 | no |  |
| can_character | 750 | 3232 | no |  |
| candy_bar_character | 739 | 3212 | no |  |
| candy_cane_character | 977 | 3472 | no |  |
| carrot_character | 763 | 3272 | no |  |
| chilli_character | 623 | 3204 | no |  |
| christmas_present_character | 1038 | 4500 | no |  |
| christmas_tree_character | 1014 | 4912 | no |  |
| circle_face_character | 814 | 3176 | no |  |
| coffee_character | 681 | 3088 | no |  |
| cool_bannana_guy | 770 | 3564 | no |  |
| eggplant_character | 115 | 3600 | no |  |
| female_character_base | 435 | 2474 | no |  |
| fork_character | 669 | 2748 | no |  |
| frog_man | 894 | 2890 | no |  |
| ghost_character | 792 | 3468 | no |  |
| gingerbread | 237 | 7024 | no |  |
| gnome | 749 | 3684 | no |  |
| hotdog_character | 952 | 4916 | no |  |
| ice_cream_cone_character | 688 | 3464 | no |  |
| jacket | 361 | 592 | no |  |
| lil_dude | 142 | 2480 | no |  |
| man | 170 | 3140 | no |  |
| man_2g9qulymft | 856 | 3336 | no |  |
| man_ctmziz406v | 925 | 4712 | no |  |
| man_nblbtjmg0b | 930 | 3928 | no |  |
| marshmallow_character | 896 | 3168 | no |  |
| mask_woman | 321 | 2662 | no |  |
| milk_character | 752 | 3388 | no |  |
| mushroom_character | 822 | 3132 | no |  |
| o | 281 | 2256 | no |  |
| old_guy | 632 | 3364 | no |  |
| pickle_character | 830 | 3966 | no |  |
| pirate_woman | 537 | 4750 | no |  |
| purple_guy | 1178 | 4904 | no |  |
| robot | 244 | 2005 | no |  |
| santa | 1007 | 4990 | no |  |
| shape_guy | 599 | 3064 | no |  |
| skeleton_boy | 730 | 3196 | no |  |
| skeleton_costume | 160 | 2232 | no |  |
| snowman | 936 | 4940 | no |  |
| tall_dude | 63 | 576 | no |  |
| tall_woman | 101 | 2854 | no |  |
| toothpaste_character | 723 | 2992 | no |  |
| triangle_character | 2781 | 4960 | no |  |
| tribal_man | 958 | 3226 | no |  |
| vegetal | 686 | 3012 | no |  |
| watermelon_character | 124 | 3735 | no |  |
| wine_character | 672 | 3488 | no |  |
| wine_character_y7zjhrdccf | 729 | 3452 | no |  |
| witch | 824 | 3586 | no |  |
| wizard | 961 | 3416 | no |  |
| wizard_gnome | 131 | 3160 | no |  |
| woman | 115 | 3592 | no |  |
| woman_mecwbyseve | 696 | 3020 | no |  |
| woman_usazvwbh0y | 143 | 3396 | no |  |

## cube_world_kit

| file | KB | triangles | animated | clips (short) |
|---|---|---|---|---|
| axe_stone | 16 | 236 | no |  |
| bamboo | 25 | 400 | no |  |
| bamboo_mid | 39 | 656 | no |  |
| bamboo_xbpj13w3jq | 66 | 1200 | no |  |
| big_crystal | 32 | 590 | no |  |
| blank_block | 9 | 108 | no |  |
| brick_block | 27 | 540 | no |  |
| bush | 77 | 1707 | no |  |
| button | 11 | 174 | no |  |
| cat | 233 | 2448 | yes | Death, Headbutt, Idle, Idle_Eating, Jump_Loop, Jump_Start |
| cheese_block | 37 | 968 | no |  |
| chest_open | 130 | 2914 | no |  |
| chick | 153 | 1924 | yes | Attack, Death, Idle, Idle_Peck, Run |
| chicken | 168 | 2140 | yes | Attack, Death, Idle, Idle_Peck, Run |
| coal_block | 52 | 624 | no |  |
| crate | 22 | 324 | no |  |
| crystal | 17 | 264 | no |  |
| crystal_block | 123 | 1651 | no |  |
| cube_guy_character | 334 | 3122 | yes | Death, Duck, HitReact, Idle, Idle_Attack, Idle_Hold |
| cube_woman_character | 548 | 3596 | yes | Death, Death.001, Duck, Duck.001, HitReact, HitReact.001 |
| dead_tree | 30 | 562 | no |  |
| dead_tree_4e3ioactvf | 39 | 765 | no |  |
| dead_tree_9dgxs7grwc | 46 | 933 | no |  |
| demon | 215 | 3292 | yes | Attack, Death, HitRecieve, Idle, Jump, Run |
| diamond_axe | 16 | 236 | no |  |
| diamond_block | 131 | 2388 | no |  |
| diamond_pickaxe | 19 | 328 | no |  |
| diamond_shovel | 13 | 170 | no |  |
| dirt_block | 7 | 36 | no |  |
| dog | 289 | 3604 | yes | Death, Headbutt, Idle, Idle_Eating, Jump_Loop, Jump_Start |
| fence_center | 10 | 100 | no |  |
| fence_corner | 11 | 102 | no |  |
| fence_end | 10 | 82 | no |  |
| fence_t | 14 | 146 | no |  |
| flowers | 117 | 1504 | no |  |
| flowers_0mxlgkye9p | 131 | 2080 | no |  |
| giant | 239 | 3812 | yes | Attack, Death, HitRecieve, Idle, Jump, Run |
| goblin | 210 | 2912 | yes | Attack, Death, HitRecieve, Idle, Jump, Run |
| gold_axe | 16 | 236 | no |  |
| gold_sword | 11 | 118 | no |  |
| grass | 16 | 264 | no |  |
| grass_block | 7 | 36 | no |  |
| grass_small | 10 | 132 | no |  |
| grey_bricks | 49 | 1296 | no |  |
| hedgehog | 105 | 1472 | yes | Attack, Death, Idle |
| horse | 231 | 2652 | yes | Death, Headbutt, Idle, Idle_Eating, Jump_Loop, Jump_Start |
| ice_block | 7 | 36 | no |  |
| key | 19 | 472 | no |  |
| lever | 22 | 488 | no |  |
| metal_block | 44 | 636 | no |  |
| metal_door | 10 | 72 | no |  |
| minecart | 7 | 28 | no |  |
| mushroom | 42 | 1080 | no |  |
| pickaxe_gold | 19 | 328 | no |  |
| pickaxe_wood | 19 | 328 | no |  |
| pig | 293 | 2816 | yes | Death, Headbutt, Idle, Idle_Eating, Jump_Loop, Jump_Start |
| plant | 21 | 432 | no |  |
| plant_n31pjuy6ra | 40 | 856 | no |  |
| raccoon | 232 | 2876 | yes | Death, Headbutt, Idle, Idle_Eating, Jump_Loop, Jump_Start |
| rail_corner | 13 | 144 | no |  |
| rail_incline | 10 | 92 | no |  |
| rail_straight | 10 | 64 | no |  |
| rock | 9 | 108 | no |  |
| rock_xx1jkg77vj | 16 | 324 | no |  |
| sheep | 218 | 2528 | yes | Death, Headbutt, Idle, Idle_Eating, Jump_Loop, Jump_Start |
| shovel_gold | 13 | 170 | no |  |
| skeleton | 473 | 6854 | yes | Attack, Death, HitRecieve, Idle, Jump, Run |
| snow_block | 7 | 36 | no |  |
| stone_block | 6 | 12 | no |  |
| stone_pickaxe | 19 | 328 | no |  |
| stone_shovel | 13 | 170 | no |  |
| sword_diamond | 11 | 118 | no |  |
| sword_stone | 11 | 118 | no |  |
| tree | 52 | 1135 | no |  |
| tree_ahbew2rrgq | 37 | 778 | no |  |
| tree_s8xdt4fozz | 50 | 1090 | no |  |
| wolf | 247 | 2740 | yes | Death, Headbutt, Idle, Idle_Eating, Jump_Loop, Jump_Start |
| wood_axe | 16 | 236 | no |  |
| wood_chest | 130 | 2914 | no |  |
| wood_planks_block | 31 | 628 | no |  |
| wood_shovel | 13 | 170 | no |  |
| wooden_sword | 11 | 118 | no |  |
| yeti | 210 | 3070 | yes | Attack, Death, HitRecieve, Idle, Jump, Run |
| zombie | 233 | 3550 | yes | Attack, Death, HitRecieve, Idle, Jump, Run |

## homely_house_set

| file | KB | triangles | animated | clips (short) |
|---|---|---|---|---|
| bench_a | 52 | 676 | no |  |
| bench_b | 32 | 204 | no |  |
| boots | 45 | 644 | no |  |
| cobblestones | 46 | 484 | no |  |
| doormat | 30 | 180 | no |  |
| fence_corner | 36 | 344 | no |  |
| fence_open | 25 | 88 | no |  |
| fence_open_long | 28 | 144 | no |  |
| fence_open_wide_long | 25 | 88 | no |  |
| fence_post | 24 | 56 | no |  |
| fence_rails | 23 | 32 | no |  |
| fence_rails_long | 23 | 32 | no |  |
| fence_straight | 28 | 144 | no |  |
| fence_straight_long | 30 | 200 | no |  |
| fence_wide_long | 28 | 144 | no |  |
| floor_base | 27 | 196 | no |  |
| foliage_a | 31 | 260 | no |  |
| foliage_b | 36 | 390 | no |  |
| gate_double_left | 36 | 376 | no |  |
| gate_double_right | 36 | 376 | no |  |
| gate_single | 40 | 456 | no |  |
| house | 210 | 3759 | no |  |
| letter | 26 | 100 | no |  |
| mailbox | 48 | 508 | no |  |
| package | 34 | 220 | no |  |
| tree | 32 | 276 | no |  |
| tree_large | 36 | 384 | no |  |

## modular_women

| file | KB | triangles | animated | clips (short) |
|---|---|---|---|---|
| adventurer | 1548 | 6808 | yes | Death, Gun_Shoot, HitRecieve, HitRecieve_2, Idle, Idle_Gun |
| animated_woman | 1494 | 6424 | yes | Death, Gun_Shoot, HitRecieve, HitRecieve_2, Idle, Idle_Gun |
| animated_woman_niitlv9nxs | 1456 | 6108 | yes | Death, Gun_Shoot, HitRecieve, HitRecieve_2, Idle, Idle_Gun |
| medieval | 1561 | 7276 | yes | Death, Gun_Shoot, HitRecieve, HitRecieve_2, Idle, Idle_Gun |
| punk | 1440 | 5956 | yes | Death, Gun_Shoot, HitRecieve, HitRecieve_2, Idle, Idle_Gun |
| sci_fi_character | 1642 | 8037 | yes | Death, Gun_Shoot, HitRecieve, HitRecieve_2, Idle, Idle_Gun |
| soldier | 1664 | 7900 | yes | Death, Gun_Shoot, HitRecieve, HitRecieve_2, Idle, Idle_Gun |
| suit | 1501 | 6482 | yes | Death, Gun_Shoot, HitRecieve, HitRecieve_2, Idle, Idle_Gun |
| witch | 1552 | 6872 | yes | Death, Gun_Shoot, HitRecieve, HitRecieve_2, Idle, Idle_Gun |
| worker | 1464 | 6112 | yes | Death, Gun_Shoot, HitRecieve, HitRecieve_2, Idle, Idle_Gun |

## pirate_kit

| file | KB | triangles | animated | clips (short) |
|---|---|---|---|---|
| anchor | 41 | 544 | no |  |
| anne | 670 | 12368 | yes | , CharacterArmature, Dea, Duck, Idle, Jump |
| axe | 48 | 1174 | no |  |
| axe_fkzz6i1zjt | 58 | 1436 | no |  |
| axe_rifle | 56 | 1408 | no |  |
| barrel | 38 | 640 | no |  |
| bird | 47 | 1204 | no |  |
| bomb | 28 | 686 | no |  |
| bucket | 35 | 532 | no |  |
| bucket_of_fish | 142 | 3860 | no |  |
| cannon | 95 | 2362 | no |  |
| chest_closed | 100 | 1636 | no |  |
| chest_gold | 300 | 7368 | no |  |
| chicken_leg | 26 | 620 | no |  |
| coins | 88 | 2024 | no |  |
| cutlass | 31 | 566 | no |  |
| dagger | 28 | 494 | no |  |
| dock | 83 | 1912 | no |  |
| dock_broken | 92 | 2052 | no |  |
| fish_mackerel | 44 | 888 | no |  |
| fish_tuna | 50 | 1040 | no |  |
| gem_blue | 14 | 44 | no |  |
| gem_green | 14 | 62 | no |  |
| gem_pink | 13 | 44 | no |  |
| gold_bag | 161 | 3954 | no |  |
| gold_ore | 44 | 1130 | no |  |
| henry | 624 | 11062 | yes | , CharacterArmature, Dea, Duck, Idle, Jump |
| house | 314 | 4958 | no |  |
| house_2kytqgs4rh | 679 | 9172 | no |  |
| house_g7esjlfi4v | 793 | 11878 | no |  |
| large_bone | 79 | 1680 | no |  |
| lute | 40 | 710 | no |  |
| mako | 861 | 13170 | yes | , CharacterArmature, Dea, Duck, Idle, Jump |
| palm_tree | 113 | 3208 | no |  |
| palm_tree_a6ckjyfsib | 115 | 3134 | no |  |
| palm_tree_p0tgwyxbgr | 109 | 2924 | no |  |
| paper | 22 | 304 | no |  |
| pirate_captain | 650 | 10576 | yes | , CharacterArmature, Dea, Duck, Idle, Jump |
| pistol | 57 | 1394 | no |  |
| post | 24 | 524 | no |  |
| prop_bottle | 24 | 204 | no |  |
| prop_bottle_urzqb8lopz | 24 | 204 | no |  |
| red_x | 23 | 312 | no |  |
| rifle | 62 | 1534 | no |  |
| rock | 27 | 763 | no |  |
| rock_4vhwf8xubn | 26 | 709 | no |  |
| rock_6cyts1cpil | 26 | 709 | no |  |
| rock_bvlfuhfaui | 76 | 3072 | no |  |
| rock_cg6ybeddtz | 27 | 713 | no |  |
| rock_kvxsmwoftt | 26 | 716 | no |  |
| rocks | 28 | 626 | no |  |
| rocks_38eda0gjwz | 463 | 19960 | no |  |
| rocks_e1rgb5i2kf | 203 | 8596 | no |  |
| rocks_fy3szrmvue | 546 | 23714 | no |  |
| rocks_ifu6cm2xow | 446 | 19141 | no |  |
| sawmill | 40 | 830 | no |  |
| shark | 515 | 6604 | yes | Swim, Swim_Bite, Swim_Fast |
| sharky | 732 | 14594 | yes | , CharacterArmature, Dea, Duck, Idle, Jump |
| ship | 906 | 20632 | no |  |
| shotgun | 70 | 1682 | no |  |
| skeleton | 646 | 11668 | yes | , CharacterArmatur, CharacterArmature, Dea, Duck, Idle |
| skeleton_yq5atpujst | 773 | 14260 | yes | , CharacterArmatur, CharacterArmature, Dea, Duck, Idle |
| skull | 35 | 734 | no |  |
| skull_vgtstnrf2o | 91 | 3132 | no |  |
| small_ship | 237 | 5578 | no |  |
| sword | 25 | 418 | no |  |
| sword_ds2bjini5w | 32 | 566 | no |  |
| swords | 37 | 732 | no |  |
| tentacle | 297 | 3874 | yes | TentacleArma, TentacleArmat, TentacleArmatur |
| wheat_icon | 31 | 306 | no |  |
| wood | 24 | 420 | no |  |

## rpg_items

| file | KB | triangles | animated | clips (short) |
|---|---|---|---|---|
| armor_golden | 56 | 1040 | no |  |
| armor_leather | 17 | 288 | no |  |
| armor_metal | 38 | 704 | no |  |
| arrow | 16 | 224 | no |  |
| axe_double | 82 | 1556 | no |  |
| axe_small | 53 | 966 | no |  |
| backpack | 211 | 3960 | no |  |
| bag | 68 | 1232 | no |  |
| bone | 16 | 304 | no |  |
| book | 39 | 668 | no |  |
| book_h3wh4fxsqx | 60 | 1060 | no |  |
| book_lc0w7vi75u | 20 | 332 | no |  |
| book_open | 28 | 520 | no |  |
| chalice | 21 | 380 | no |  |
| chest | 92 | 1696 | no |  |
| claymore | 53 | 1031 | no |  |
| coin | 21 | 396 | no |  |
| coin_pouch | 24 | 414 | no |  |
| crown | 46 | 840 | no |  |
| dagger | 41 | 726 | no |  |
| doublesided_hammer | 103 | 1918 | no |  |
| fish_bone | 32 | 588 | no |  |
| glove | 39 | 456 | no |  |
| gold_ingots | 35 | 648 | no |  |
| key | 16 | 284 | no |  |
| key_bg6e1lfnso | 37 | 688 | no |  |
| key_h5nke04hrd | 40 | 744 | no |  |
| key_mul40qpevv | 28 | 512 | no |  |
| knife | 39 | 736 | no |  |
| mineral | 88 | 896 | no |  |
| necklace | 58 | 792 | no |  |
| necklace_jvhs8dcndz | 60 | 824 | no |  |
| open_book | 34 | 592 | no |  |
| open_book_1a07ai9j2d | 26 | 472 | no |  |
| open_book_jedmpg0uir | 24 | 464 | no |  |
| padlock | 33 | 584 | no |  |
| parchment | 32 | 592 | no |  |
| potion_bottle | 30 | 1584 | no |  |
| potion_bottle_wjxyta4z96 | 31 | 1328 | no |  |
| scroll | 53 | 956 | no |  |
| scythe | 73 | 1310 | no |  |
| shield_celtic_golden | 46 | 832 | no |  |
| shield_heater | 61 | 1272 | no |  |
| shield_heater_xohsnojsbg | 95 | 1948 | no |  |
| shield_round | 67 | 1204 | no |  |
| shield_round_lwajrvxcna | 59 | 1056 | no |  |
| skull | 19 | 336 | no |  |
| skull_coin | 30 | 568 | no |  |
| skull_exzmhoijka | 89 | 1664 | no |  |
| snowflake | 36 | 668 | no |  |
| spear | 68 | 1202 | no |  |
| star_coin | 24 | 452 | no |  |
| sword | 48 | 830 | no |  |
| sword_9llmh8et4k | 46 | 872 | no |  |
| wooden_bow | 38 | 660 | no |  |

## ultimate_fantasy_rts

| file | KB | triangles | animated | clips (short) |
|---|---|---|---|---|
| archery_building | 432 | 7152 | no |  |
| archery_second_age_le | 372 | 5984 | no |  |
| archery_towers | 390 | 5632 | no |  |
| archery_towers_ia5qojiait | 610 | 10012 | no |  |
| archery_training_grounds | 245 | 3740 | no |  |
| archery_training_grounds_5dwpau7c3k | 313 | 4496 | no |  |
| barracks | 77 | 1466 | no |  |
| barracks_a1c1l8gjtx | 134 | 2632 | no |  |
| barracks_dvlksxgxwc | 475 | 6900 | no |  |
| barracks_lnyadhesva | 221 | 3104 | no |  |
| barracks_pud1kbv4kf | 267 | 3976 | no |  |
| barracks_uxcowrbsxx | 570 | 8352 | no |  |
| business_building | 517 | 8556 | no |  |
| castle | 465 | 7050 | no |  |
| castle_fortress | 579 | 9750 | no |  |
| castle_gate | 144 | 2064 | no |  |
| castle_y15ye6kwly | 532 | 8460 | no |  |
| crops | 1930 | 35076 | no |  |
| dock | 17 | 296 | no |  |
| dock_xvikobh2un | 18 | 388 | no |  |
| docks | 461 | 7438 | no |  |
| farm | 139 | 2552 | no |  |
| farm_91wmlb9kko | 225 | 4162 | no |  |
| farm_dirt | 17 | 800 | no |  |
| farm_o4wptlsfin | 121 | 6376 | no |  |
| fortress | 41 | 970 | no |  |
| gold_rocks | 48 | 988 | no |  |
| house | 56 | 1028 | no |  |
| house_k6tp5nfud2 | 176 | 4012 | no |  |
| house_nihggju7dw | 75 | 1548 | no |  |
| house_ojjirwv6bo | 105 | 2336 | no |  |
| house_rswoyslblu | 153 | 3504 | no |  |
| house_vz1clbwmsx | 149 | 2716 | no |  |
| house_yladpcju8u | 48 | 964 | no |  |
| houses | 110 | 2404 | no |  |
| houses_gejac1uvvu | 256 | 5948 | no |  |
| houses_vcodg5hfyi | 160 | 3492 | no |  |
| hut | 23 | 404 | no |  |
| hut_4mjwbyd6vw | 35 | 632 | no |  |
| hut_wxi3kau5ey | 93 | 1724 | no |  |
| huts | 90 | 1734 | no |  |
| logs | 27 | 940 | no |  |
| market_stalls | 139 | 3896 | no |  |
| market_stalls_4zahrv2tlg | 336 | 4864 | no |  |
| market_stalls_compact | 964 | 14164 | no |  |
| market_stalls_old8vu6lpl | 572 | 8396 | no |  |
| market_stalls_puzz5f91oe | 243 | 6064 | no |  |
| mine | 138 | 2294 | no |  |
| mountain | 16 | 194 | no |  |
| mountain_group | 57 | 717 | no |  |
| mountain_xy4ej3zg3i | 46 | 628 | no |  |
| mountains | 150 | 2008 | no |  |
| pine_trees | 97 | 3666 | no |  |
| port | 292 | 4676 | no |  |
| port_4se6lmhgpf | 401 | 6672 | no |  |
| resource_gold | 49 | 1016 | no |  |
| rock | 8 | 162 | no |  |
| rock_jmfmh7ztl9 | 27 | 588 | no |  |
| rock_rtlrqyjfms | 29 | 632 | no |  |
| rocks | 20 | 426 | no |  |
| shack | 43 | 804 | no |  |
| shack_huzljcbud2 | 57 | 1048 | no |  |
| shipping_port | 214 | 3364 | no |  |
| shipping_port_rdx8w8uqip | 213 | 3352 | no |  |
| small_farm | 124 | 2232 | no |  |
| small_watch_tower | 37 | 588 | no |  |
| stone_tower | 200 | 3216 | no |  |
| stone_tower_djlad6p90f | 212 | 3564 | no |  |
| stone_wall | 17 | 216 | no |  |
| stone_wall_towers | 122 | 1792 | no |  |
| storage_house | 538 | 8744 | no |  |
| storage_hut | 195 | 4088 | no |  |
| storage_shed | 349 | 7488 | no |  |
| storage_shed_fktsddpqaa | 501 | 8160 | no |  |
| temple | 26 | 443 | no |  |
| temple_ce2mn7lh6a | 285 | 5412 | no |  |
| temple_first_age_leve | 619 | 11076 | no |  |
| temple_nr264crtsr | 271 | 4828 | no |  |
| temple_v36ujierxs | 122 | 2292 | no |  |
| tower_house | 225 | 3824 | no |  |
| town_center | 48 | 772 | no |  |
| town_center_76gtksh4km | 234 | 5408 | no |  |
| town_center_coerw5nfde | 155 | 3334 | no |  |
| town_center_cuqufjeifh | 171 | 4604 | no |  |
| town_center_second_age | 389 | 11830 | no |  |
| trees | 90 | 4776 | no |  |
| trees_cut | 30 | 968 | no |  |
| trees_cut_zhm3d5kkrh | 24 | 736 | no |  |
| village_market | 376 | 6986 | no |  |
| wall_towers | 81 | 1420 | no |  |
| wall_towers_door_seco | 130 | 1920 | no |  |
| watch_tower | 51 | 700 | no |  |
| watch_tower_cmxuj2gt7d | 185 | 3200 | no |  |
| watch_tower_vjzzw37vsk | 94 | 1324 | no |  |
| windmill | 123 | 1714 | no |  |
| windmill_jphoi9xdlg | 133 | 2090 | no |  |
| wodden_temple | 332 | 5908 | no |  |
| wonder_first_age_leve | 618 | 11364 | no |  |
| wooden_encampment | 230 | 4100 | no |  |
| wooden_fortress | 465 | 8372 | no |  |
| wooden_fortress_gate | 88 | 1528 | no |  |
| wooden_house_tower | 117 | 1848 | no |  |
| wooden_monument | 239 | 4272 | no |  |
| wooden_wall | 18 | 404 | no |  |
| wooden_wall_l0txlurnes | 60 | 1380 | no |  |

## ultimate_food

| file | KB | triangles | animated | clips (short) |
|---|---|---|---|---|
| apple_green | 34 | 440 | no |  |
| avocado | 17 | 256 | no |  |
| bacon | 34 | 564 | no |  |
| banana | 20 | 348 | no |  |
| bottle | 15 | 220 | no |  |
| bottle_pc8dm9ja4v | 15 | 220 | no |  |
| bread | 28 | 412 | no |  |
| bread_slice | 28 | 368 | no |  |
| broccoli | 20 | 270 | no |  |
| burger | 55 | 847 | no |  |
| carrot | 48 | 864 | no |  |
| cheeseburger | 37 | 588 | no |  |
| chicken_leg | 17 | 288 | no |  |
| chocolate_bar | 23 | 436 | no |  |
| chopsticks | 24 | 440 | no |  |
| cooking_pot | 14 | 260 | no |  |
| cooking_pot_lmedeomg9l | 14 | 260 | no |  |
| corndog | 17 | 284 | no |  |
| croissant | 8 | 132 | no |  |
| cupcake | 26 | 412 | no |  |
| donut | 57 | 984 | no |  |
| double_cheeseburger | 52 | 860 | no |  |
| egg | 21 | 288 | no |  |
| egg_fried | 7 | 101 | no |  |
| eggplant | 22 | 368 | no |  |
| fries | 20 | 324 | no |  |
| frying_pan | 13 | 214 | no |  |
| hotdog | 57 | 988 | no |  |
| ice_cream | 73 | 1278 | no |  |
| ketchup_bottle | 13 | 236 | no |  |
| lettuce | 32 | 592 | no |  |
| mushroom_sliced | 7 | 92 | no |  |
| pancakes_stack | 51 | 896 | no |  |
| pepper_green | 45 | 808 | no |  |
| pizza | 59 | 1200 | no |  |
| pizza_slice | 22 | 392 | no |  |
| plate_square | 11 | 204 | no |  |
| popsicle | 10 | 120 | no |  |
| popsicle_chocolate | 6 | 84 | no |  |
| pumpkin | 36 | 644 | no |  |
| soda | 27 | 472 | no |  |
| spoon | 10 | 128 | no |  |
| steak | 24 | 412 | no |  |
| sushi | 11 | 140 | no |  |
| sushi_nigiri | 12 | 196 | no |  |
| tentacle | 34 | 612 | no |  |
| tomato | 26 | 344 | no |  |
| tomato_slice | 35 | 670 | no |  |
| turnip | 55 | 976 | no |  |
| waffle | 58 | 1112 | no |  |

## ultimate_monsters

| file | KB | triangles | animated | clips (short) |
|---|---|---|---|---|
| alien | 122 | 2616 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| alien_rrlisqbp7r | 469 | 7676 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |
| alpaking | 143 | 2508 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| alpaking_evolved | 242 | 4684 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| armabee | 140 | 2280 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| armabee_evolved | 179 | 3200 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| birb | 166 | 3164 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| blue_demon | 429 | 5800 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |
| bunny | 525 | 8284 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |
| cactoro | 137 | 2388 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| cactoro_ign9lhdama | 460 | 6398 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |
| cat | 109 | 1772 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| chicken | 136 | 2904 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| demon | 313 | 4784 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| demon_lnfizikv4o | 474 | 6712 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |
| dino | 394 | 5414 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |
| dragon | 245 | 4562 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| dragon_evolved | 425 | 7438 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| fish | 153 | 3344 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| fish_ypeyhcimab | 450 | 6854 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |
| frog | 370 | 5016 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |
| ghost | 198 | 3192 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| ghost_skull | 226 | 3144 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| glub | 144 | 2528 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| glub_evolved | 206 | 4452 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| goleling | 212 | 3696 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| goleling_evolved | 303 | 5864 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| green_blob | 73 | 1520 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| green_spiky_blob | 181 | 4888 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| hywirl | 196 | 3296 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| monkroose | 411 | 5824 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |
| mushnub | 66 | 1248 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| mushnub_evolved | 146 | 3072 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| mushroom_king | 433 | 6044 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |
| ninja | 114 | 2160 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| ninja_xgymedpftu | 446 | 5964 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |
| orc | 500 | 7344 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |
| orc_enemy | 142 | 2296 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| pigeon | 107 | 2184 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| pink_blob | 61 | 1030 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| squidle | 301 | 4880 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| tribal | 322 | 5252 | yes | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No |
| wizard | 87 | 1674 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| yeti | 108 | 2136 | yes | Bite_Front, Dance, Death, HitRecieve, Idle, Jump |
| yeti_cerhrn8hhe | 413 | 6094 | yes | Death, Duck, HitReact, Idle, Jump, Jump_Idle |

## wizard_tower

| file | KB | triangles | animated | clips (short) |
|---|---|---|---|---|
| wizard_tower | 2848 | 24744 | no |  |

## flora_cc_by (CC BY 4.0 — credit required, see assets/CREDITS.md)

Whole packs as downloaded: `stylized_plant_pack`, `nature_asset_pack_handpainted`, `low_poly_flower_bed`, `free_forest_bits`, `dreamweaver_flower`, `stylized_flower`, `hand_painted_lotus_plant`, `fantasy_collection/` (gltf, 211k triangles — use single pieces only). Ready single plants are already split in `assets/models/flora/` (list: `data/flora.json`). To add another piece: add a line to `SPECS` in `tools/flora/export_flora.gd` and run `godot --headless --path . -s res://tools/flora/export_flora.gd`; to see what is in a pack use `tools/shot/model_shot.tscn`.

## owner_characters (owner-supplied FBX, 2026-11-16 — owner-approved for GreenLand use on 2026-11-14; public licence not asserted)

Four very high-detail anime-style characters as delivered (binary FBX, **no skeleton, no animation, no embedded textures**; the textures `*_basecolor/metallic/normal/roughness.jpg` they reference — in `<Name>.fbm\` folders — were not included, so they are currently untextured). Each is ONE mesh of ~0.97 M triangles (500-660 k vertices), 1 UV set, normalised to 1.0 unit tall, T-pose, facing +X. Far too heavy for a phone: the game uses the optimised, rigged versions built by `tools/owner_chars/` into `assets/characters/owner/` (see `tools/owner_chars/README.md`).

| file | MB | triangles | look |
|---|---|---|---|
| Boy2.fbx | 27 | 974808 | young man, long dark coat |
| Girl2.fbx | 25 | 942120 | girl, short layered dress, long twin tails, boots |
| GoldenDressGirl.fbx | 27 | 968466 | girl, golden gown with long tail, high heels |
| WhiteWeddingDressGirl.fbx | 27 | 972598 | girl, white wedding dress with wide sleeves |

If you have the texture files, put them in `source_assets/model_library/owner_characters/textures/<Name>/` (any of `*_basecolor.jpg`, `*_normal.jpg`, `*_roughness.jpg`, `*_metallic.jpg`) and re-run `tools/owner_chars/build_all.sh`.

## cooking_assets (owner-supplied GLB kitchen set, 2026-11-16 — owner-approved for GreenLand use on 2026-11-14; public licence not asserted)

130 small kitchen props (knives, pans, pots, glasses, stoves, fridge, appliances, utensils), static, mostly low poly. Library only so far — candidates for a cooking station / kitchen decor / food-crafting item previews. Files renamed to snake_case; duplicates got a `_2`/`_3` suffix; the original file name is in the last column. Heavy ones: `mesh_strainer` (24 k tris), `strainer` (12 k), `grater` (10 k), `box_grater` (9.5 k), `rice_cooker` (7 k) — decimate before using in game.

| file | KB | triangles | original name |
|---|---|---|---|
| beer_mug | 8 | 220 | Beer Mug.glb |
| big_spoon | 21 | 582 | Big Spoon-sq7hMbCwna.glb |
| big_spoon_2 | 11 | 310 | Big Spoon.glb |
| blender | 41 | 890 | Blender.glb |
| boning_knife | 23 | 596 | Boning Knife.glb |
| bottle_opener | 11 | 256 | Bottle Opener.glb |
| box_grater | 356 | 9504 | Box Grater.glb |
| bread_knife | 81 | 1570 | Bread Knife.glb |
| brush | 18 | 592 | Brush.glb |
| bullet_blender | 32 | 724 | Bullet Blender.glb |
| butter_knife | 8 | 198 | Butter Knife-BKnBHbosy0.glb |
| butter_knife_2 | 8 | 214 | Butter Knife.glb |
| can_opener | 36 | 926 | Can Opener.glb |
| casserole_pot | 17 | 372 | Casserole Pot.glb |
| cast_iron_skillet | 10 | 174 | Cast Iron Skillet.glb |
| ceramic_pot_large | 13 | 440 | Ceramic Pot Large.glb |
| champagne_flute | 8 | 230 | Champagne Flute.glb |
| charcuterie_board | 13 | 380 | Charcuterie Board.glb |
| chef_knife | 16 | 372 | Chef Knife.glb |
| chopsticks | 17 | 408 | Chopsticks.glb |
| cleaver | 29 | 828 | Cleaver.glb |
| cloche | 17 | 526 | Cloche.glb |
| cocktail_glass | 8 | 230 | Cocktail Glass.glb |
| cognac_glass | 9 | 268 | Cognac Glass.glb |
| cooler_box | 64 | 2282 | Cooler Box.glb |
| cutensils_asian_turn | 11 | 306 | Cutensils Asian Turn.glb |
| cutting_board | 10 | 132 | Cutting Board-eyGrmZeG0C.glb |
| cutting_board_2 | 4 | 92 | Cutting Board-inI21Gcs8E.glb |
| cutting_board_3 | 8 | 144 | Cutting Board.glb |
| dutch_oven | 16 | 372 | Dutch Oven.glb |
| electric_oven | 37 | 608 | Electric Oven.glb |
| filleting_knife | 25 | 636 | Filleting Knife.glb |
| food_processor | 37 | 840 | Food Processor.glb |
| food_thermometer | 11 | 330 | Food Thermometer.glb |
| footed_pilsner | 5 | 76 | Footed Pilsner.glb |
| fork | 18 | 408 | Fork.glb |
| frying_pan | 16 | 342 | Frying Pan.glb |
| funnel | 10 | 250 | Funnel.glb |
| glass | 5 | 76 | Glass.glb |
| goblet | 7 | 172 | Goblet.glb |
| grater | 353 | 10512 | Grater.glb |
| hurricane_glass | 11 | 354 | Hurricane Glass.glb |
| ice_cream_scooper | 12 | 296 | Ice cream Scooper.glb |
| immersion_blender | 17 | 448 | Immersion Blender.glb |
| induction_stove | 17 | 350 | Induction Stove.glb |
| irish_coffee_glass | 15 | 580 | Irish Coffee Glass.glb |
| juicer | 54 | 1466 | Juicer-u163YY9Vc1.glb |
| juicer_2 | 28 | 1076 | Juicer.glb |
| kettle | 24 | 618 | Kettle.glb |
| laddle | 13 | 392 | Laddle-M4oByFc7tv.glb |
| laddle_2 | 7 | 224 | Laddle.glb |
| loaf_pan | 4 | 94 | Loaf Pan.glb |
| margarita_glass | 9 | 210 | Margarita Glass.glb |
| measuring_cup | 11 | 282 | Measuring Cup-q6i3XL52ge.glb |
| measuring_cup_2 | 11 | 282 | Measuring Cup.glb |
| measuring_spoon | 7 | 124 | Measuring Spoon-QivyLZPgyP.glb |
| measuring_spoon_2 | 23 | 688 | Measuring Spoon-ZQxVJBNhzt.glb |
| measuring_spoon_3 | 24 | 688 | Measuring Spoon-jswx1SrKlY.glb |
| measuring_spoon_4 | 9 | 242 | Measuring Spoon.glb |
| measuring_spoons | 40 | 1184 | Measuring Spoons-32oypFuMuX.glb |
| measuring_spoons_2 | 74 | 2152 | Measuring Spoons-CYDutjpiBg.glb |
| measuring_spoons_3 | 37 | 1164 | Measuring Spoons-IfAc3pnISo.glb |
| measuring_spoons_4 | 31 | 968 | Measuring Spoons.glb |
| meat_mallet | 31 | 518 | Meat Mallet.glb |
| melon_baller | 11 | 296 | Melon Baller.glb |
| mesh_strainer | 609 | 23786 | Mesh Strainer.glb |
| microwave | 42 | 736 | Microwave.glb |
| misc_hanger | 24 | 934 | Misc Hanger.glb |
| misc_ice_tray | 37 | 1214 | Misc Ice Tray.glb |
| mixing_bowl | 9 | 320 | Mixing Bowl.glb |
| mortar_and_pestle | 8 | 248 | Mortar and pestle.glb |
| muffin_tray | 45 | 1402 | Muffin Tray.glb |
| mug | 9 | 232 | Mug-54cOZNS04L.glb |
| mug_2 | 12 | 412 | Mug.glb |
| naikiri_knife | 18 | 430 | Naikiri Knife.glb |
| oven_mitts | 19 | 744 | Oven mitts.glb |
| pan | 11 | 196 | Pan.glb |
| pan_saute_pan | 19 | 452 | Pan Saute Pan.glb |
| pan_skillet | 20 | 480 | Pan Skillet.glb |
| pan_wok | 19 | 512 | Pan Wok.glb |
| paring_knife | 17 | 388 | Paring Knife.glb |
| pasta_spoon | 39 | 1088 | Pasta Spoon.glb |
| peeler | 15 | 392 | Peeler.glb |
| peeling_knife | 18 | 436 | Peeling Knife-SwX8v2Epgo.glb |
| peeling_knife_2 | 20 | 474 | Peeling Knife-hrjJOzkYs2.glb |
| peeling_knife_3 | 18 | 436 | Peeling Knife.glb |
| pepper_grinder | 53 | 1625 | Pepper Grinder.glb |
| pizza_cutter | 15 | 426 | Pizza Cutter.glb |
| plate_oval | 11 | 252 | Plate Oval-06WhCScuAF.glb |
| plate_oval_2 | 11 | 252 | Plate Oval.glb |
| plate_rectangle | 5 | 52 | Plate Rectangle.glb |
| pot_holder | 27 | 1060 | Pot Holder.glb |
| refrigerator | 101 | 2082 | Refrigerator.glb |
| rice_cooker | 264 | 7312 | Rice Cooker.glb |
| rice_paddle | 9 | 324 | Rice Paddle.glb |
| rolling_pin | 9 | 308 | Rolling Pin.glb |
| rubber_spatula | 11 | 318 | Rubber Spatula.glb |
| salmon_knife | 15 | 340 | Salmon Knife.glb |
| salt_shaker | 18 | 418 | Salt Shaker.glb |
| santoku_knife | 18 | 448 | Santoku Knife.glb |
| sauce_pan | 19 | 448 | Sauce Pan-4oMIMFY6l5.glb |
| sauce_pan_2 | 18 | 428 | Sauce Pan.glb |
| scissors | 18 | 596 | Scissors.glb |
| serving_bowl | 13 | 296 | Serving Bowl-3T563uwrc2.glb |
| serving_bowl_2 | 12 | 296 | Serving Bowl-u03bgUQiBI.glb |
| serving_bowl_3 | 13 | 296 | Serving Bowl.glb |
| shot_glass | 5 | 92 | Shot Glass.glb |
| skimmer | 139 | 4068 | Skimmer.glb |
| spatula | 24 | 666 | Spatula-7Dtbkkz9pe.glb |
| spatula_2 | 10 | 290 | Spatula.glb |
| spoon | 11 | 324 | Spoon.glb |
| steak_knife | 16 | 364 | Steak Knife.glb |
| stock_pot | 22 | 472 | Stock Pot.glb |
| stove | 34 | 672 | Stove.glb |
| stove_oven | 118 | 2462 | Stove Oven.glb |
| stovetop | 21 | 392 | Stovetop.glb |
| strainer | 342 | 12512 | Strainer.glb |
| teacup | 13 | 450 | Teacup.glb |
| toaster | 26 | 660 | Toaster.glb |
| toaster_oven | 30 | 668 | Toaster Oven.glb |
| tomato_knife | 23 | 553 | Tomato Knife.glb |
| tongs | 18 | 402 | Tongs-zQfZF9oMga.glb |
| tongs_2 | 19 | 402 | Tongs.glb |
| utility_knife | 22 | 556 | Utility Knife.glb |
| vodka_glass | 5 | 76 | Vodka Glass.glb |
| weizen_glass | 6 | 140 | Weizen Glass.glb |
| whisk | 41 | 1682 | Whisk.glb |
| wine_glass | 6 | 140 | Wine Glass.glb |
| wooden_pad | 8 | 168 | Wooden Pad.glb |
| wooden_spoon | 6 | 152 | Wooden Spoon.glb |


## vroid_samples (anime humanoids, VRM rig, textured faces)
4 playable heroes: kuro (male), mika, yuna, rin (female). See `vroid_samples/README.md` for licences. Used by `src/client/owner_heroes.gd`.


## GreenLand original signature models (Lyra, 2026-11-19)

The following project-authored low-poly models are runtime overrides, not third-party pack entries. Source/role/triangle counts are recorded in `source_assets/model_library/greenland_original/README.md` and `manifest.json`; attribution is also in `assets/CREDITS.md`.

| Runtime model | Triangles | Role |
|---|---:|---|
| `assets/models/plants/sky_ore_vein.glb` | 110 | Aurelia sky ore |
| `assets/models/plants/frost_salt_deposit.glb` | 126 | Borealis frost salt |
| `assets/models/plants/glow_oyster.glb` | 188 | Pearl Atoll glow pearl |
| `assets/models/plants/ember_crystal_node.glb` | 110 | Pyrrhos ember crystal |
| `assets/models/plants/star_shard_node.glb` | 142 | Sunken Observatory star shard |
| `assets/models/plants/storm_glass_cluster.glb` | 110 | Stormcape storm glass |
| `assets/models/plants/frostfang_ice_node.glb` | 110 | Frostfang Reach ice shard |
| `assets/models/plants/origin_core_node.glb` | 236 | Origin Peak core |
| `assets/models/creatures/harbor_trader.glb` | 586 | Static event merchant NPC |



## Runtime selection — dungeon door and exit (Lyra, 2026-11-19)

- `cube_world_kit/metal_door.glb` (72 triangles) is installed unchanged as `assets/models/structures/dungeon_door.glb` for Cedar's existing `dungeon_door` building ID.
- `ultimate_fantasy_rts/castle_gate.glb` (2,064 triangles) is installed as `assets/models/structures/dungeon_exit.glb` by reusing the same blob as the already-installed `assets/models/structures/map_portal.glb`; no second copy of the binary data is stored.
- Both source packs are owner-approved for GreenLand use (2026-11-14). Their public licences are not inferred when absent from the supplied archive. Facing/scale appearance still needs Godot model-viewer verification.

## owner_uploads_20261122 (owner-supplied GLB, 2026-11-22 — owner-approved; public licence not asserted)

| file | MB | meshes | triangles | bones | notes |
|---|---|---|---|---|---|
| alfa_romeo_stradale_1967 | 23.0 | 104 | 414574 | 0 | **in the game** as `vessel_steam_car` (assets/models/structures). Front = +Z. |
| woman-base-character | 13.3 | 1 | 305702 | 0 | adult base body, grey sports top/shorts, PBR. **Static, A-pose, no skeleton → needs a rig.** |
| female_character | 13.7 | 2 | 25575 | 0 | stylized horned character, orange jacket. **Static T-pose, no skeleton → needs a rig.** |
| stylized_female_character__rig-_ready_3d_model | 28.6 | 47 | 516980 | 0 | detailed fantasy outfit, T-pose, named "rig-ready" but ships NO skeleton → needs a rig. Very heavy for phones. |
| fantasy_low_poly_female_character | 0.9 | 1 | 4124 | 53 (3ds Max Biped "Bip001 …", Z-up, wings/tail bones) | has skeleton, but the mesh renders empty in Godot (even unskinned) — unresolved, see docs/team/TEAM_RIGGING_TASK.md |
| just_a_girl | 6.1 | 9 | 77725 | 0 | baked seated pose with props; not a walk-cycle character |
| blue_archivekasumizawa_miyu | 12.0 | 34 | 87264 | 180 | rigged, but a third-party franchise character (Blue Archive); not adopted |
