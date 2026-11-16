# STATUS: EXPERIMENTAL
# PHASE: world-scale audit
# DEPENDS: terrain_sampler.gd, player_controller.gd
# SPEC: Estimate the longest connected on-foot route on the currently authored terrain grid.
extends SceneTree
## Audits the currently authored walkable landmass and compares its traversable
## diameter with the owner's 8–9 hour on-foot world-scale target.
## Run: godot --headless --path . -s res://tools/bench/world_scale_audit.gd
##
## This is a measurement aid, not a terrain generator or a claim that the target
## has been reached. It uses the same water predicate as player movement.
const GRID_STEP := 8.0
const WALK_SPEED_MPS := 4.6
const TARGET_MIN_HOURS := 8.0
const TARGET_MAX_HOURS := 9.0
const SEARCH_RADIUS := TerrainSampler.ISLAND_RADIUS + TerrainSampler.SHORE_WIDTH + GRID_STEP

func _initialize() -> void:
	var points: Array[Vector2i] = []
	var walkable: Dictionary = {}
	var min_cell := -int(ceil(SEARCH_RADIUS / GRID_STEP))
	var max_cell := int(ceil(SEARCH_RADIUS / GRID_STEP))
	for z in range(min_cell, max_cell + 1):
		for x in range(min_cell, max_cell + 1):
			var world_x := float(x) * GRID_STEP
			var world_z := float(z) * GRID_STEP
			if TerrainSampler.is_water(12345, world_x, world_z):
				continue
			var cell := Vector2i(x, z)
			walkable[cell] = true
			points.append(cell)

	var remaining := {}
	for cell in points:
		remaining[cell] = true
	var components: Array[Array] = []
	while not remaining.is_empty():
		var start: Vector2i = remaining.keys()[0]
		var component := _flood_component(start, remaining)
		components.append(component)
		for cell in component:
			remaining.erase(cell)

	components.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	var largest: Array = components[0] if not components.is_empty() else []
	var diameter_cells := 0
	if not largest.is_empty():
		var first := _farthest(largest[0], walkable)
		var second := _farthest(first.cell, walkable)
		diameter_cells = int(second.distance)
	var route_m := float(diameter_cells) * GRID_STEP
	var walk_minutes := route_m / WALK_SPEED_MPS / 60.0
	var target_min_m := WALK_SPEED_MPS * TARGET_MIN_HOURS * 3600.0
	var target_max_m := WALK_SPEED_MPS * TARGET_MAX_HOURS * 3600.0

	print("WORLD_SCALE_AUDIT seed=12345 grid_step_m=%.1f" % GRID_STEP)
	print("walkable_cells=%d land_components=%d largest_component_cells=%d" % [points.size(), components.size(), largest.size()])
	print("largest_component_4way_diameter_m=%.1f estimated_walk_minutes=%.2f" % [route_m, walk_minutes])
	print("owner_target_distance_m=%.0f..%.0f at_walk_speed_mps=%.2f" % [target_min_m, target_max_m, WALK_SPEED_MPS])
	print("target_ratio=%.4f..%.4f" % [route_m / target_max_m, route_m / target_min_m])
	print("NOTE: 4-neighbour grid diameter is an approximation; it excludes ocean crossings, mounts, flight and shortcuts.")
	print("NOTE: run again after canonical multi-island terrain is implemented; compare the same seed and grid step.")
	quit()

func _flood_component(start: Vector2i, remaining: Dictionary) -> Array:
	var component: Array = []
	var queue: Array[Vector2i] = [start]
	var head := 0
	remaining.erase(start)
	while head < queue.size():
		var cell := queue[head]
		head += 1
		component.append(cell)
		for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + offset
			if remaining.has(next):
				remaining.erase(next)
				queue.append(next)
	return component

func _farthest(start: Vector2i, walkable: Dictionary) -> Dictionary:
	var distances := {start: 0}
	var queue: Array[Vector2i] = [start]
	var head := 0
	var best_cell := start
	var best_distance := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		var distance: int = distances[cell]
		if distance > best_distance:
			best_distance = distance
			best_cell = cell
		for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + offset
			if walkable.has(next) and not distances.has(next):
				distances[next] = distance + 1
				queue.append(next)
	return {"cell": best_cell, "distance": best_distance}
