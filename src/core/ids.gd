# STATUS: DONE
# PHASE: 0
# DEPENDS:
# SPEC: Central string constants for command types, event types and misc keys. Never hardcode these
#   strings anywhere else. Add new constants here when adding a command or event.
class_name Ids
extends RefCounted

# ---------------------------------------------------------------------------
# Commands (client -> simulation). Always sent as {"type": CMD_*, ...args}.
# ---------------------------------------------------------------------------
const CMD_MOVE := "move"
const CMD_GATHER := "gather"
const CMD_USE_ITEM := "use_item"
const CMD_DRINK_WATER := "drink_water"
const CMD_DROP_ITEM := "drop_item"
const CMD_MOVE_ITEM := "move_item"
const CMD_CRAFT := "craft"
const CMD_COOK := "cook"
const CMD_PLACE_STRUCTURE := "place_structure"
const CMD_REMOVE_STRUCTURE := "remove_structure"
const CMD_STORAGE_PUT := "storage_put"
const CMD_STORAGE_TAKE := "storage_take"
const CMD_VESSEL_DEPLOY := "vessel_deploy"    # {item}: set a vessel kit down in front of the player
const CMD_VESSEL_FIRE := "vessel_fire"      # {target_id?}: the helmsman fires the deck cannons at the nearest hostile ahead
const CMD_VESSEL_REPAIR := "vessel_repair"   # {}: patch the hull you are aboard with planks and rope
const CMD_VESSEL_PICKUP := "vessel_pickup"    # {structure_id}: owner takes an empty vessel back as a kit
const CMD_ATTACK := "attack"
const CMD_EQUIP := "equip"
const CMD_UNEQUIP := "unequip"
const CMD_SHOW_ARMOR := "show_armor"        # value: bool - draw worn armour on the character (default on); off shows the bare body, visible to everyone nearby
const CMD_TAME_FEED := "tame_feed"
const CMD_PET_COMMAND := "pet_command"
const CMD_DIVE := "dive"                       # {on: bool} start / stop swimming + diving (DiveSystem)
const CMD_MOUNT := "mount"
const CMD_DISMOUNT := "dismount"
const CMD_INTERACT := "interact"
const CMD_SHOP_BUY := "shop_buy"
const CMD_SHOP_SELL := "shop_sell"
const CMD_MARKET_LIST := "market_list"
const CMD_MARKET_BUY := "market_buy"
const CMD_MARKET_CANCEL := "market_cancel"
const CMD_CHAT := "chat"
const CMD_FISH_CAST := "fish_cast"
const CMD_FISH_REEL := "fish_reel"
const CMD_ENCHANT := "enchant"
const CMD_UPGRADE_ITEM := "upgrade_item"   # temper the equipped item of a slot at an anvil (+10%/level)
const CMD_DUNGEON_ENTER := "dungeon_enter"
const CMD_DUNGEON_EXIT := "dungeon_exit"
const CMD_DUNGEON_ADVANCE := "dungeon_advance"   # open the sealed door of the current room (needs the room cleared)
const CMD_REPAIR := "repair"
const CMD_PLANT := "plant"                    # {structure_id, seed_id}
const CMD_USE_ABILITY := "use_ability"        # {ability_id, target_id?}
const CMD_CAST := "cast"                      # magic cast {ability_id}
const CMD_MAP_TRAVEL := "map_travel" # Legacy geographic map travel; realm switching is separate.
const CMD_RECOVER_DEATH_BAG := "recover_death_bag" # {bag_id}; owner-only (anyone after BAG_OPEN_S), atomic pickup
const CMD_TAKE_LOOT := "take_loot"                  # {pile_id}; takes everything from a loot pile on the ground (killer first, then anyone)
const CMD_CLIMB := "climb"                      # climb nearest tree {node_id?}
const CMD_BEACON_TRAVEL := "beacon_travel"    # {structure_id}
const CMD_SET_PVP := "set_pvp"                # {enabled: bool}
const CMD_ATTACK_PLAYER := "attack_player"    # {target_player}

# ---------------------------------------------------------------------------
# Events (simulation -> clients). An event with a "to" key (player id) is private.
# ---------------------------------------------------------------------------
const EVT_TIME := "time"
const EVT_NIGHT_CHANGED := "night_changed"
const EVT_PLAYER_JOINED := "player_joined"
const EVT_PLAYER_LEFT := "player_left"
const EVT_PLAYER_MOVED := "player_moved"
const EVT_PLAYER_TELEPORT := "player_teleport"
const EVT_PLAYER_DIED := "player_died"
const EVT_VITALS := "vitals"
const EVT_INVENTORY := "inventory"
const EVT_STORAGE := "storage"
const EVT_STRUCTURE_MENU := "structure_menu"  # private: {player, structure} opens the own-structure menu (demolish)
const EVT_STORAGE_OPEN := "storage_open"  # private: {player, structure, inv} opens the chest panel
const EVT_NODE_SPAWNED := "node_spawned"
const EVT_NODE_DAMAGED := "node_damaged"
const EVT_NODE_DEPLETED := "node_depleted"
const EVT_NODE_RESPAWNED := "node_respawned"
const EVT_NODE_REMOVED := "node_removed"   # far, untouched node unloaded by WorldGrowthSystem (regenerates deterministically)
const EVT_STRUCTURE_PLACED := "structure_placed"
const EVT_STRUCTURE_REMOVED := "structure_removed"
const EVT_CRAFTED := "crafted"
const EVT_CREATURE_SPAWNED := "creature_spawned"
const EVT_CREATURE_MOVED := "creature_moved"
const EVT_CREATURE_DAMAGED := "creature_damaged"
const EVT_VESSEL_HULL := "vessel_hull"   # {structure, hp, max_hp, cause} enemy fire on a hull
const EVT_CANNON_FIRED := "cannon_fired"     # {player, from: Vector3, to: Vector3, fired} a vessel cannon volley (muzzle flash, smoke, splash, boom)
const EVT_CREATURE_DIED := "creature_died"
const EVT_CREATURE_TAMED := "creature_tamed"
const EVT_MOUNTED := "mounted"
const EVT_DISMOUNTED := "dismounted"
const EVT_RIDER_UNSEATED := "rider_unseated"   # {player, creature, attacker, height, damage, from, to} shot/hooked off a flying mount
const EVT_BOSS_PHASE := "boss_phase"           # {creature, phase, hp_frac} a boss entered a new phase (1..3)
const EVT_BOSS_TELEGRAPH := "boss_telegraph"   # {creature, pos, radius, delay, phase} red ground ring: the slam lands there after `delay` s
const EVT_INSTRUMENT := "instrument"   # {player, item, sound, pos, effect} an instrument was played
const EVT_SPYGLASS := "spyglass"   # {player, landmark, dist, dir} private: the nearest landmark through the glass
const EVT_BOSS_SLAM := "boss_slam"             # {creature, pos, radius, hit:[player ids]} the slam landed
const EVT_OXYGEN := "oxygen"                   # {player, oxygen, submerged, to} private breath update while diving
const EVT_ATTACK := "attack"
const EVT_SHOT := "shot"   # public: {player, target, target_kind, from, to, ammo, weapon} projectile flight visual
const EVT_XP := "xp"            # private: {player, xp, level, skills, skill_xp, max_hp}
const EVT_LEVEL_UP := "level_up"      # private: {player, level}
const EVT_PLAYER_HURT := "player_hurt"  # {player, damage, cause}
const EVT_ITEM_BROKEN := "item_broken"  # private: {player, item, slot}
const EVT_QUEST_UPDATED := "quest_updated"
const EVT_CHAT := "chat"
const EVT_WEATHER := "weather"
const EVT_STATUS_EFFECT := "status_effect"
const EVT_EQUIPMENT := "equipment"
const EVT_LOOK := "look"                      # public: player, equip, show_armor - what other players see on this character
const EVT_DISCOVERED := "discovered"
const EVT_STRUCTURE_MOVED := "structure_moved"  # {structure: id, pos, yaw} a vessel or something on its deck moved
const EVT_STRUCTURE_UPDATED := "structure_updated"  # {structure: full dict} replace mirror entry
const EVT_PLAYER_STATE := "player_state"      # private: {player, fields: {...}} merge into mirror player
const EVT_ABILITY := "ability"                # {player, ability, ready_in} (public: play animation; private cooldown via PLAYER_STATE)
const EVT_BEACON_MENU := "beacon_menu"        # private: {player, beacons: [{id,pos}]} opens travel panel
const EVT_CREATURE_STATE := "creature_state"  # {creature, stunned, tame_progress}
const EVT_PET_LEVEL := "pet_level"            # {creature, level, max_hp}

const CMD_TAME_CAPTURE := "tame_capture"  # {creature_id} needs collar/snare after feed ready
const CMD_COLLECT_PRODUCE := "collect_produce"
