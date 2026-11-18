# STATUS: DONE
# PHASE: 6
# DEPENDS: client/creature_models.gd
# SPEC: Procedural models for the sea creatures: silver_dolphin, ink_octopus, tempest_serpent (flies / swims / walks) and the kraken boss.
#   Same rig contract as CreatureModels (origin at the feet, front = -Z, meta "parts" with root/body/head/tail/wing_l/wing_r/leg_*): the
#   fins are the wing parts, so AnimationDriver's creature poses flap them; tentacles are the leg parts.
# API: AquaticModels.make(id) -> Node3D (null when unknown), AquaticModels.IDS
class_name AquaticModels
extends RefCounted

const IDS := ["silver_dolphin", "ink_octopus", "tempest_serpent", "kraken"]

static func make(id: String) -> Node3D:
	match id:
		"silver_dolphin": return _dolphin()
		"ink_octopus": return _octopus(false)
		"kraken": return _octopus(true)
		"tempest_serpent": return _serpent()
	return null

static func _tentacle(parent: Node3D, from: Vector3, dir: Vector3, length: float, thick: float, col: Color, curl: float = 0.5) -> void:
	var n := 7
	var pos := from
	var d := dir.normalized()
	for i in n:
		var t := float(i) / float(n - 1)
		var r := thick * (1.0 - 0.8 * t)
		CreatureModels.ell(parent, Vector3(r, r, length / float(n) * 0.75), col.lerp(col.lightened(0.25), t), pos, Vector3(0, atan2(-d.x, -d.z), 0))
		pos += d * (length / float(n))
		d = (d + Vector3(0, -curl * 0.12, 0)).normalized()

static func _dolphin() -> Node3D:
	var back := Color("#8FA6BA"); var belly := Color("#E8EEF2"); var dark := Color("#6B8197")
	var root := Node3D.new()
	var rig := CreatureModels._pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * 1.9
	var body := CreatureModels._pivot(rig, "body", Vector3(0, 0.5, 0))
	CreatureModels.ell(body, Vector3(0.28, 0.27, 0.78), back, Vector3.ZERO)
	CreatureModels.ell(body, Vector3(0.24, 0.17, 0.7), belly, Vector3(0, -0.1, -0.02))
	CreatureModels.cone(body, 0.09, 0.3, dark, Vector3(0, 0.34, 0.05), Vector3(-0.5, 0, 0), 0.0, 5)           # dorsal fin
	var head := CreatureModels._pivot(body, "head", Vector3(0, 0.04, -0.7))
	CreatureModels.ell(head, Vector3(0.2, 0.19, 0.26), back, Vector3(0, 0, -0.04))
	CreatureModels.ell(head, Vector3(0.09, 0.07, 0.24), belly, Vector3(0, -0.06, -0.3))                        # beak
	for sx in [-1.0, 1.0]: CreatureModels._eye(head, 0.035, Vector3(float(sx) * 0.17, 0.05, -0.1))
	var tail := CreatureModels._pivot(body, "tail", Vector3(0, 0.0, 0.74))
	CreatureModels.ell(tail, Vector3(0.14, 0.12, 0.32), back, Vector3(0, 0, 0.2))
	for sx in [-1.0, 1.0]: CreatureModels.ell(tail, Vector3(0.3, 0.035, 0.12), dark, Vector3(float(sx) * 0.24, 0, 0.5), Vector3(0, float(sx) * 0.4, 0))   # flukes
	var parts := {"root": rig, "body": body, "head": head, "tail": tail}
	for sx in [-1.0, 1.0]:
		var fin := CreatureModels._pivot(body, "wing_l" if sx < 0.0 else "wing_r", Vector3(float(sx) * 0.24, -0.12, -0.3))
		CreatureModels.ell(fin, Vector3(0.2, 0.03, 0.12), dark, Vector3(float(sx) * 0.16, -0.02, 0.04), Vector3(0, float(sx) * 0.4, float(sx) * -0.3))
		parts["wing_l" if sx < 0.0 else "wing_r"] = fin
	root.set_meta("parts", parts)
	return root

static func _octopus(boss: bool) -> Node3D:
	var skin := Color("#8A2A3A") if boss else Color("#B0547A")
	var belly := skin.lightened(0.3)
	var root := Node3D.new()
	var rig := CreatureModels._pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * (3.4 if boss else 1.1)
	var body := CreatureModels._pivot(rig, "body", Vector3(0, 0.55, 0))
	CreatureModels.ell(body, Vector3(0.34, 0.48, 0.34), skin, Vector3(0, 0.3, 0.1), Vector3(-0.3, 0, 0))      # mantle
	CreatureModels.ell(body, Vector3(0.3, 0.26, 0.3), skin.lightened(0.08), Vector3(0, 0.0, -0.1))
	var head := CreatureModels._pivot(body, "head", Vector3(0, 0.02, -0.28))
	for sx in [-1.0, 1.0]:
		CreatureModels._eye(head, 0.07 if not boss else 0.08, Vector3(float(sx) * 0.2, 0.12, -0.12), Color("#E8B93A") if boss else Color("#15110F"), 1.2 if boss else 0.0)
	if boss: CreatureModels.cone(head, 0.07, 0.14, Color("#2A1A1E"), Vector3(0, -0.14, -0.14), Vector3(PI * 0.5, 0, 0), 0.0, 6)    # beak
	var parts := {"root": rig, "body": body, "head": head}
	var names := ["leg_l", "leg_r", "leg_bl", "leg_br"]
	for i in 8:
		var a := TAU * float(i) / 8.0
		var holder: Node3D = CreatureModels._pivot(body, names[i] if i < 4 else "tent_%d" % i, Vector3(cos(a) * 0.22, -0.12, sin(a) * 0.22))
		_tentacle(holder, Vector3.ZERO, Vector3(cos(a), -0.35, sin(a)), 0.85 if not boss else 1.0, 0.075, belly if i % 2 == 0 else skin, 0.6)
		if i < 4: parts[names[i]] = holder
	if boss:
		for i in 6: CreatureModels.cone(body, 0.04, 0.2, Color("#F2E0B0"), Vector3(-0.2 + 0.08 * float(i), 0.55 + 0.06 * float(i % 2), 0.0), Vector3.ZERO, 0.0, 5)   # spines
	root.set_meta("parts", parts)
	return root

static func _serpent() -> Node3D:
	var scale_c := Color("#3A8FA8"); var belly := Color("#E8D88A"); var glow := Color("#9BF2FF"); var membrane := Color("#274A7A")
	var root := Node3D.new()
	var rig := CreatureModels._pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * 2.1
	var body := CreatureModels._pivot(rig, "body", Vector3(0, 0.9, 0))
	var segs := 12
	for i in segs:
		var t := float(i) / float(segs - 1)
		var r := 0.26 * (1.0 - 0.55 * t) + 0.06
		var z := 0.2 + t * 1.6
		var y := sin(t * 5.0) * 0.12
		CreatureModels.ell(body, Vector3(r, r * 0.95, 0.17), scale_c.lerp(scale_c.darkened(0.2), t), Vector3(sin(t * 4.0) * 0.1, y, z))
		CreatureModels.ell(body, Vector3(r * 0.7, r * 0.45, 0.15), belly, Vector3(sin(t * 4.0) * 0.1, y - r * 0.55, z))
	CreatureModels.ell(body, Vector3(0.3, 0.28, 0.45), scale_c, Vector3.ZERO)
	var head := CreatureModels._pivot(body, "head", Vector3(0, 0.12, -0.48))
	CreatureModels.ell(head, Vector3(0.2, 0.17, 0.3), scale_c.lightened(0.1), Vector3(0, 0, -0.1))
	CreatureModels.ell(head, Vector3(0.12, 0.08, 0.16), belly, Vector3(0, -0.08, -0.32))
	for sx in [-1.0, 1.0]:
		CreatureModels._eye(head, 0.045, Vector3(float(sx) * 0.15, 0.07, -0.18), glow, 1.5)
		CreatureModels.cone(head, 0.035, 0.28, Color("#E8F6FF"), Vector3(float(sx) * 0.12, 0.2, 0.06), Vector3(-0.7, 0, float(sx) * -0.4), 0.0, 5, 0.5)
	var tail := CreatureModels._pivot(body, "tail", Vector3(0, 0, 1.8))
	CreatureModels.cone(tail, 0.08, 0.5, scale_c.darkened(0.2), Vector3(0, 0, 0.25), Vector3(PI * 0.5, 0, 0), 0.0, 5)
	var parts := {"root": rig, "body": body, "head": head, "tail": tail}
	for sx in [-1.0, 1.0]:
		var wing := CreatureModels._pivot(body, "wing_l" if sx < 0.0 else "wing_r", Vector3(float(sx) * 0.28, 0.2, 0.1))
		CreatureModels.ell(wing, Vector3(0.85, 0.03, 0.4), membrane, Vector3(float(sx) * 0.8, 0.0, 0.1), Vector3(0, 0, float(sx) * -0.12))
		CreatureModels.ell(wing, Vector3(0.7, 0.02, 0.07), glow, Vector3(float(sx) * 0.75, 0.03, -0.14), Vector3(0, 0, float(sx) * -0.12), 1.0)
		parts["wing_l" if sx < 0.0 else "wing_r"] = wing
	root.set_meta("parts", parts)
	return root
