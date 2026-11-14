extends RefCounted
## Clip lookup for drop-in models: exact names beat partial ones, packs' own names (Gallop, Punch, HitReact) are mapped.

func _player(names: Array) -> AnimationPlayer:
	var ap := AnimationPlayer.new()
	var lib := AnimationLibrary.new()
	for n in names: lib.add_animation(n, Animation.new())
	ap.add_animation_library("", lib)
	return ap

func run(t: TestCtx) -> void:
	var ap := _player(["Attack_Headbutt", "Death", "Gallop", "Idle_HitReact_Left", "Walk", "Idle"])
	t.check(ModelOverride.pick_clip(ap, "idle") == "Idle", "idle prefers exact Idle over Idle_HitReact_Left")
	t.check(ModelOverride.pick_clip(ap, "walk") == "Walk", "walk clip")
	t.check(ModelOverride.pick_clip(ap, "run") == "Gallop", "run maps to Gallop")
	t.check(ModelOverride.pick_clip(ap, "attack") == "Attack_Headbutt", "attack maps to Attack_Headbutt")
	t.check(ModelOverride.pick_clip(ap, "gather") == "Attack_Headbutt", "gather uses attack clip")
	t.check(ModelOverride.pick_clip(ap, "hurt") == "Idle_HitReact_Left", "hurt maps to HitReact")
	t.check(ModelOverride.pick_clip(ap, "death") == "Death", "death clip")
	ap.free()
	var ap2 := _player(["CharacterArmature|Idle", "CharacterArmature|Punch"])
	t.check(ModelOverride.pick_clip(ap2, "idle") == "CharacterArmature|Idle", "prefixed idle")
	t.check(ModelOverride.pick_clip(ap2, "attack") == "CharacterArmature|Punch", "prefixed punch")
	ap2.free()
	var ap3 := _player([])
	t.check(ModelOverride.pick_clip(ap3, "idle") == "", "no clips -> empty")
	ap3.free()
