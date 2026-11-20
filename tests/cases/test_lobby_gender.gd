# STATUS: DONE
# PHASE: 9
# DEPENDS: ui/lobby_heroes.gd, client/owner_heroes.gd
# SPEC: The lobby male/female switch lists only that gender's heroes; each gender has its own showcase animations.
extends RefCounted

func run(t: TestCtx) -> void:
	for g in ["male", "female"]:
		var list := LobbyHeroes.indices_for(g)
		t.check(list.size() >= 2, g + " has heroes to pick")
		for i in list:
			var hg := LobbyHeroes.gender_of(i)
			t.check(hg == g or hg == "both", "%s list holds only %s/custom (got %s for %s)" % [g, g, hg, LobbyHeroes.entry(i)["id"]])
		var idx: int = LobbyHeroes.index_of(OwnerHeroes.default_id(g))
		for k in 30:
			idx = LobbyHeroes.step_in(idx, 1, g)
			t.check(LobbyHeroes.matches(idx, g), g + " carousel never leaves its gender")
	t.check(not LobbyHeroes.matches(LobbyHeroes.index_of("kuro"), "female"), "kuro is not shown for female")
	t.check(not LobbyHeroes.matches(LobbyHeroes.index_of("yuna"), "male"), "yuna is not shown for male")
	t.check(OwnerHeroes.PREVIEW_MOVES_MALE != OwnerHeroes.PREVIEW_MOVES_FEMALE, "genders have their own showcase animations")
	t.check(not OwnerHeroes.PREVIEW_MOVES_MALE.has("dance"), "male showcase has no dance")
	t.check(not OwnerHeroes.PREVIEW_MOVES_FEMALE.has("slash"), "female showcase has no sword slash")
