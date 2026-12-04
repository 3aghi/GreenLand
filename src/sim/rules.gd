# STATUS: DONE
# PHASE: 0
# DEPENDS:
# SPEC: Gameplay constants shared by simulation systems AND client-side prediction/UI hints
#   (reach distances, speeds). Put a number here when both sides need it. Tunable balance numbers
#   that designers will tweak belong in data/*.json instead.
class_name Rules
extends RefCounted

const GATHER_REACH := 4.0
const GATHER_REACH_V := 3.5     # vertical reach for seabed nodes
const ATTACK_REACH := 3.2
const INTERACT_REACH := 3.5
const STATION_REACH := 5.0
const BUILD_REACH := 12.0
const MAX_MOVE_SPEED := 7.0
const BOAT_SPEED := 8.5           # sailing boat top speed (m/s); only valid while player.vehicle == "boat"
const BOAT_WATER_Y := 0.05
const SWIFT_MULT := 1.25          # status effect "swift": speed multiplier (server + client)
const STRENGTH_MULT := 1.25       # status effect "strength": damage multiplier
const REGEN_PER_S_EFFECT := 2.0   # status effect "regen": extra hp per second
const MOVE_SLACK := 1.5
const PLAYER_MAX_HP := 100.0
const WATER_LEVEL := 0.0
const STAMINA_MAX := 100.0
const STAMINA_REGEN_PER_S := 8.0
const STAMINA_SPRINT_DRAIN_PER_S := 9.0   # running on foot (faster than SPRINT_DETECT_SPEED) drains stamina: ~11 s of sprint from full
const SPRINT_DETECT_SPEED := 3.4          # between the walking pace (2.4) and the sprint pace (5.8)
const STAMINA_TIRED_RESUME := 30.0        # once exhausted, you can only walk until stamina recovers to this
const TIRED_GRACE_TICKS := 40             # the host tolerates sprint speed this long after exhaustion (client learns via vitals)
const STAMINA_GATHER_COST := 6.0
const STAMINA_ATTACK_COST := 8.0
const STAMINA_BUILD_COST := 4.0
const CLIMB_HEIGHT := 3.2

const HP_PER_LEVEL := 8.0

## Max health for a player level (client HUD and simulation both use this).
static func max_hp(level: int) -> float:
	return PLAYER_MAX_HP + HP_PER_LEVEL * float(maxi(0, level - 1))

## Creature level (Utopia-style danger rating) derived from its stats: 1 for a rabbit, ~10 for a wolf, 60 for the top bosses.
static func creature_level(def: Dictionary) -> int:
	return clampi(int(round(float(def.get("hp", 1)) / 30.0 + float(def.get("damage", 0)) * 0.5)), 1, 60)
