# STATUS: DONE
# PHASE: 7
# DEPENDS: core/game_data.gd, data/progression.json ("carry")
# SPEC: Carry weight. Each item has "weight" in items.json (default by category). Capacity grows with
#   level, gathering skill and a mounted pet's cargo bonus. The same speed multiplier is applied by
#   client prediction and host movement validation so overweight movement cannot be exploited.
class_name Encumbrance
extends RefCounted

static func weight_of_inv(data: GameData, inv: Dictionary) -> float:
	var total := 0.0
	for item_id in inv:
		var def := data.get_def("items", str(item_id))
		total += float(def.get("weight", 0.2)) * float(inv[item_id])
	return total

static func capacity(data: GameData, player: Dictionary) -> float:
	var cfg := data.get_def("progression", "carry")
	var level := int(player.get("level", 1))
	var gather := int(player.get("skills", {}).get("gathering", 1))
	var charm := 0.0
	for item_id in player.get("inv", {}):          # porter charms: the best one in the backpack counts
		if int(player["inv"][item_id]) > 0: charm = maxf(charm, float(data.get_def("items", str(item_id)).get("carry_bonus", 0.0)))
	return charm + float(cfg.get("base_capacity", 80)) + float(cfg.get("per_level", 4)) * float(level - 1) + float(cfg.get("per_gather_level", 1.5)) * float(gather - 1) + float(player.get("petui_mount_capacity_bonus", 0.0))

## 1.0 when under capacity, falls to min_speed_mult when far over it.
static func speed_mult(data: GameData, player: Dictionary) -> float:
	var cfg := data.get_def("progression", "carry")
	var cap := capacity(data, player)
	var carried := weight_of_inv(data, player.get("inv", {}))
	if carried <= cap or cap <= 0.0: return 1.0
	var over := (carried - cap) / cap
	return maxf(float(cfg.get("min_speed_mult", 0.5)), 1.0 - float(cfg.get("slow_per_overweight", 0.5)) * over * 2.0)
