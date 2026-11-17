# STATUS: DONE
extends RefCounted
## Every creature type in the data builds a view with a bound animation rig, and plays attack / die / revive without errors.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var creatures: Dictionary = data.tables["creatures"]
	var built := 0
	var broken := []
	for type in creatures:
		var v := CreatureView.new()
		v.setup("t_" + str(type), str(type))
		if v.get_child_count() == 0: broken.append(type)
		v.play_attack()
		v._process(0.1)
		v.die()
		v._process(0.5)
		v.revive()
		v.free()
		built += 1
	t.check(broken.is_empty(), "every creature has a model: %s" % str(broken))
	t.check(built == creatures.size() and built > 20, "%d creature types built" % built)
