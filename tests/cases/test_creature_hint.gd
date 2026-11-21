extends RefCounted
## Creature inspector line: tameable wild animals show their favourite foods; others show nothing.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "hint: data loads")
	var h := ActionButtonsUI.creature_hint(data, "white_horse", false, false)
	t.check(h.contains(Localization.tr_key(str(data.get_def("items", "apple").get("name_key", "")))), "horse hint names its favourite feed")
	t.check(h.contains("\n"), "an unstunned horse reminds you to stun it first")
	t.check(not ActionButtonsUI.creature_hint(data, "white_horse", false, true).contains("\n"), "stunned animals need no stun reminder")
	t.eq(ActionButtonsUI.creature_hint(data, "white_horse", true, false), "", "tamed animals show nothing")
	t.eq(ActionButtonsUI.creature_hint(data, "rock_golem", false, false), "", "non-tameable creatures show nothing")
