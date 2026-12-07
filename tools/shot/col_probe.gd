extends Node3D
## Pushes the hair springs to their extreme angles and counts frames where a chain ends up inside the body table.
## usage: godot --headless --path . res://tools/shot/col_probe.tscn
func _ready() -> void:
	var ch := OwnerHeroes.build("lyra")
	add_child(ch)
	var sync := ch.get_node("RigSync") as RigSync
	var sk := sync.skeleton
	sync._process(0.016)
	# rest: nothing may collide
	for g in sync._col_groups:
		print("rest hits ", (g["sp"] as Array).size(), " ", sync._chain_hits(g))
	var worst := 0
	for a in [-0.55, -0.3, 0.0, 0.3, 0.55]:
		for b in [-0.55, 0.0, 0.55]:
			for sp in sync.springs:
				sp["x"] = Vector2(a, b); sp["v"] = Vector2.ZERO
				sync._apply_spring(sp)
			var hit := 0
			for g in sync._col_groups:
				if sync._chain_hits(g): hit += 1
			sync._resolve_collisions()
			var after := 0
			for g in sync._col_groups:
				if sync._chain_hits(g): after += 1
			var names := []
			for g in sync._col_groups:
				if sync._chain_hits(g): names.append(str(sync.springs[g["sp"][0]]["name"]) + str(sync.springs[g["sp"][0]]["x"]))
			print(names)
			print("x=", a, " y=", b, " hits before=", hit, " after=", after)
			worst = maxi(worst, after)
	print("WORST_AFTER ", worst)
	get_tree().quit()
