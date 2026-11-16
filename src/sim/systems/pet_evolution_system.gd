# STATUS: DONE
# PHASE: 8
# DEPENDS: data/pet_evolution.json, sim/systems/pet_system.gd, sim/modules/petui_management_system.gd
# SPEC: (1) Owner XP sharing: every XP point the owner earns (farming, gathering, mining, chopping,
#   cooking, kills ...) is also credited to the owner's companion pets near them.
#   (2) Evolution: a companion of a family's base species is fused with a partner pet (consumed) through
#   up to 5 stages. Each stage needs species + minimum levels, adds skills and stat bonuses. Stage 5 turns
#   the pet into a special final form (maiden) that heals the owner with an aura.
class_name PetEvolutionSystem
extends SimSystem

const CMD_EVOLVE := "pet_evolve"
const EVT_EVOLVED := "pet_evolved"

var _last_xp: Dictionary = {}

func setup(sim: Simulation) -> void:
	sim.register_command(CMD_EVOLVE, _cmd_evolve)


func tick(sim: Simulation, _dt: float) -> void:
	var cfg := sim.data.get_def("pet_evolution", "xp_share")
	var every := maxi(1, int(cfg.get("check_every_ticks", 5)))
	if sim.world.tick % every == 0:
		_share_xp(sim, cfg)
	var aura := sim.data.get_def("pet_evolution", "aura")
	var aura_ticks := maxi(1, int(float(aura.get("interval_s", 6.0)) * Simulation.TICK_RATE))
	if sim.world.tick % aura_ticks == 0:
		_aura(sim, aura)


func _share_xp(sim: Simulation, cfg: Dictionary) -> void:
	var ratio := float(cfg.get("ratio", 1.0))
	var rng := float(cfg.get("range", 48.0))
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		var xp := int(p.get("xp", 0))
		if not _last_xp.has(pid):
			_last_xp[pid] = xp
			continue
		var delta := xp - int(_last_xp[pid])
		_last_xp[pid] = xp
		if delta <= 0: continue
		var amount := maxi(1, int(round(float(delta) * ratio)))
		var ppos: Vector3 = p.get("pos", Vector3.ZERO)
		for cid in sim.world.creatures:
			var pet: Dictionary = sim.world.creatures[cid]
			if not is_companion_of(pet, str(pid)): continue
			var pos: Vector3 = pet.get("pos", Vector3.ZERO)
			if Vector2(pos.x - ppos.x, pos.z - ppos.z).length() > rng: continue
			grant_pet_xp(sim, str(cid), pet, amount)


func _aura(sim: Simulation, aura: Dictionary) -> void:
	var rng := float(aura.get("range", 14.0))
	var per := float(aura.get("heal_per_stage", 1.5))
	for cid in sim.world.creatures:
		var pet: Dictionary = sim.world.creatures[cid]
		var stage := int(pet.get("pet_form", 0))
		if stage < 3 or not is_companion_of(pet, str(pet.get("owner", ""))): continue
		var owner_id := str(pet.get("owner", ""))
		if not sim.world.players.has(owner_id): continue
		var p: Dictionary = sim.world.players[owner_id]
		var pos: Vector3 = pet.get("pos", Vector3.ZERO)
		var ppos: Vector3 = p.get("pos", Vector3.ZERO)
		if Vector2(pos.x - ppos.x, pos.z - ppos.z).length() > rng: continue
		var max_hp := float(p.get("max_hp", 100.0))
		var hp := float(p.get("hp", max_hp))
		if hp >= max_hp or hp <= 0.0: continue
		p["hp"] = minf(max_hp, hp + per * float(stage - 2))
		sim.emit_event({"type": "pet_aura_heal", "player": owner_id, "creature": str(cid), "hp": p["hp"], "to": owner_id})


static func is_companion_of(pet: Dictionary, owner_id: String) -> bool:
	return bool(pet.get("tamed", false)) and bool(pet.get("alive", true)) \
		and str(pet.get("owner", "")) == owner_id and (pet.get("expedition", {}) as Dictionary).is_empty()


## Adds xp to one pet and handles level-ups (shared by xp sharing and kills).
static func grant_pet_xp(sim: Simulation, cid: String, pet: Dictionary, amount: int) -> void:
	var cfg := sim.data.get_def("progression", "pets")
	var per_level := maxi(1, int(cfg.get("xp_per_level", 40)))
	var max_level := maxi(1, int(cfg.get("max_level", 10)))
	var level := int(pet.get("pet_level", 1))
	if level >= max_level: return
	pet["pet_xp"] = int(pet.get("pet_xp", 0)) + amount
	var new_level := mini(max_level, 1 + int(pet["pet_xp"]) / per_level)
	if new_level > level:
		pet["pet_level"] = new_level
		recalc_hp(sim, pet)
		pet["hp"] = pet["max_hp"]
		sim.emit_event({"type": Ids.EVT_PET_LEVEL, "creature": cid, "level": new_level, "max_hp": pet["max_hp"], "owner": str(pet.get("owner", ""))})
		sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": pet.duplicate(true)})


static func recalc_hp(sim: Simulation, pet: Dictionary) -> void:
	var cfg := sim.data.get_def("progression", "pets")
	var base_hp := float(pet.get("base_max_hp", pet.get("max_hp", 20.0)))
	pet["base_max_hp"] = base_hp
	var level := int(pet.get("pet_level", 1))
	var star := int(pet.get("pet_star", 0))
	pet["max_hp"] = roundf(base_hp * (1.0 + float(cfg.get("hp_per_level", 0.1)) * float(level - 1)) * (1.0 + 0.12 * float(star)) * hp_mult(sim, pet))


static func hp_mult(sim: Simulation, pet: Dictionary) -> float:
	var b := sim.data.get_def("pet_evolution", "stage_bonus")
	return 1.0 + float(b.get("hp_per_stage", 0.2)) * float(int(pet.get("pet_form", 0)))


static func damage_mult(sim: Simulation, pet: Dictionary) -> float:
	var b := sim.data.get_def("pet_evolution", "stage_bonus")
	return 1.0 + float(b.get("damage_per_stage", 0.25)) * float(int(pet.get("pet_form", 0)))


## The family {id, def} a species belongs to. Species without a custom family get the generic one (same-species partner).
static func family_of(sim: Simulation, species: String) -> Dictionary:
	var fams: Dictionary = sim.data.get_def("pet_evolution", "families")
	for fid in fams:
		var fam: Dictionary = fams[fid]
		if species in (fam.get("base_species", []) as Array):
			return {"id": str(fid), "def": fam}
	var gen: Dictionary = sim.data.table("pet_evolution").get("generic", {})
	if gen.is_empty() or species.is_empty(): return {}
	var steps: Array = []
	for st in gen.get("steps", []):
		var s: Dictionary = (st as Dictionary).duplicate(true)
		s["partner_species"] = [species]
		steps.append(s)
	return {"id": species, "def": {"base_species": [species], "steps": steps}}


## The step needed to evolve this pet next ({} when it is not evolvable or already final).
static func next_step(sim: Simulation, pet: Dictionary) -> Dictionary:
	var species := str(pet.get("origin_type", pet.get("type", "")))
	var fam := family_of(sim, species)
	if fam.is_empty(): return {}
	var steps: Array = fam["def"].get("steps", [])
	var stage := int(pet.get("pet_form", 0))
	if stage >= steps.size(): return {}
	return steps[stage]


func _cmd_evolve(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var tid := str(cmd.get("target_id", ""))
	var sid := str(cmd.get("partner_id", ""))
	if tid.is_empty() or sid.is_empty() or tid == sid: return Simulation.fail("bad_merge_pair")
	if not sim.world.creatures.has(tid) or not sim.world.creatures.has(sid): return Simulation.fail("not_your_pet")
	var target: Dictionary = sim.world.creatures[tid]
	var partner: Dictionary = sim.world.creatures[sid]
	if not is_companion_of(target, pid) or not is_companion_of(partner, pid): return Simulation.fail("not_your_pet")
	if str(target.get("mounted_by", "")) != "" or str(partner.get("mounted_by", "")) != "": return Simulation.fail("pet_is_mounted")
	var step := next_step(sim, target)
	if step.is_empty():
		return Simulation.fail("pet_max_form" if int(target.get("pet_form", 0)) > 0 else "pet_not_evolvable")
	if int(target.get("pet_level", 1)) < int(step.get("min_level", 1)): return Simulation.fail("pet_level_too_low")
	if int(partner.get("pet_level", 1)) < int(step.get("partner_min_level", 1)): return Simulation.fail("partner_level_too_low")
	if not (str(partner.get("type", "")) in (step.get("partner_species", []) as Array)): return Simulation.fail("wrong_partner_species")
	var fam := family_of(sim, str(target.get("type", "")))
	var fid := str(target.get("pet_family", fam.get("id", "")))
	var stage := int(target.get("pet_form", 0)) + 1
	target["pet_family"] = fid
	target["pet_form"] = stage
	target["pet_form_id"] = str(step.get("form", ""))
	var skills: Array = (target.get("pet_form_skills", []) as Array).duplicate()
	for s in step.get("skills", []):
		if not (s in skills): skills.append(s)
	target["pet_form_skills"] = skills
	var final_type := str(step.get("final_type", ""))
	if not final_type.is_empty():
		target["origin_type"] = str(target.get("type", ""))
		target["origin_role"] = str(target.get("role", ""))
		target["role"] = "companion"   # the maiden always follows and fights beside the owner
		target["type"] = final_type
		var fdef := sim.data.get_def("creatures", final_type)
		if fdef.has("hp"): target["base_max_hp"] = float(fdef["hp"])
	recalc_hp(sim, target)
	target["hp"] = target["max_hp"]
	sim.world.creatures.erase(sid)
	sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": target.duplicate(true)})
	sim.emit_event({"type": Ids.EVT_CREATURE_DIED, "creature": sid, "petui_consumed": true})
	sim.emit_event({"type": EVT_EVOLVED, "creature": tid, "owner": pid, "stage": stage, "form": str(step.get("form", "")), "final": not final_type.is_empty(), "to": pid})
	return Simulation.ok({"stage": stage, "form": str(step.get("form", ""))})
