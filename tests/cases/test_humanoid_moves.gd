extends RefCounted
## Action animations of humanoid rigs: every move runs to completion on every hero, stays finite and grounded,
## the right weapon maps to the right move, and fishing holds the rod until the player walks away.

func run(t) -> void:
	t.eq(PlayerView.action_anim("sword", false), "slash", "sword swings slash")
	t.eq(PlayerView.action_anim("bow", false), "bow", "bow draws")
	t.eq(PlayerView.action_anim("gun", false), "shoot", "crossbow / gun shoots")
	t.eq(PlayerView.action_anim("spear", false), "thrust", "spear thrusts")
	t.eq(PlayerView.action_anim("pickaxe", true), "mine", "pickaxe mines")
	t.eq(PlayerView.action_anim("axe", true), "chop", "axe chops")
	t.eq(PlayerView.action_anim("rod", true), "fish_cast", "rod fishes")
	t.eq(PlayerView.action_anim("", false), "attack", "bare hands punch")
	var moves := ["jump", "look", "stretch", "climb", "cheer", "flex", "curtsy", "dance", "handshake", "swim", "sit", "sleep", "slash", "thrust", "smash", "chop", "mine", "punch", "bow", "shoot", "fish_cast", "fish_catch", "sickle", "hammer", "gather", "eat", "cast", "attack"]
	for hero in ["kuro", "yuna"]:
		var c := OwnerHeroes.build(hero)
		if c == null:
			t.check(false, "%s builds" % hero)
			continue
		var parts := c.get_meta("parts") as Dictionary
		var drv := AnimationDriver.new()
		drv.bind(parts)
		var root := parts["root"] as Node3D
		for m in moves:
			drv.set_state(m, 1.0)
			var ok := true
			var lowest := 0.0
			var steps := int(ceil(drv.one_shot_time(m) * 60.0)) + 4
			for i in steps:
				drv.update(1.0 / 60.0)
				for k in parts:
					if parts[k] is Node3D:
						var r := (parts[k] as Node3D).rotation
						if not (is_finite(r.x) and is_finite(r.y) and is_finite(r.z)): ok = false
				lowest = minf(lowest, root.position.y)
			t.check(ok, "%s %s: finite pose" % [hero, m])
			t.check(lowest > (-1.3 if m in ["swim", "sit", "sleep"] else -0.3), "%s %s: body stays near its standing height (%.2f)" % [hero, m, lowest])
			t.check(not drv.is_busy(), "%s %s: finishes" % [hero, m])
			drv.set_state("idle", 0.0)
			drv.update(0.5)
		# fishing: the cast chains into the wait loop, standing still keeps it, walking cancels it
		drv.set_state("idle", 0.0)
		drv.update(0.5)
		drv.set_state("fish_cast", 1.0)
		for i in 90: drv.update(1.0 / 60.0)
		t.eq(drv.state, "fish_wait", "%s: cast chains into fish_wait" % hero)
		drv.set_state("idle", 0.0)
		t.eq(drv.state, "fish_wait", "%s: standing still keeps the rod out" % hero)
		drv.set_state("walk", 2.4)
		t.eq(drv.state, "walk", "%s: walking cancels fishing" % hero)
		# sword combo alternates
		var c0 := drv.combo
		drv.set_state("idle", 0.0); drv.update(0.5)
		drv.set_state("slash", 1.0)
		t.check(drv.combo == c0 + 1, "%s: each sword swing advances the combo" % hero)
		c.free()
