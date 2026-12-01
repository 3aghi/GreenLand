extends RefCounted
## Every server toast must be a localization key present in both languages (nothing English-only, nothing dropped).

func _scan(dir: String, out: Dictionary) -> void:
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gd"): continue
		var text := FileAccess.get_file_as_string(dir + "/" + f)
		var rx := RegEx.create_from_string("\"(toast\\.[a-z0-9_]+)\"")
		for m in rx.search_all(text): out[m.get_string(1)] = dir + "/" + f
	for d in DirAccess.get_directories_at(dir): _scan(dir + "/" + d, out)

func run(t: TestCtx) -> void:
	var keys := {}
	_scan("res://src/sim", keys)
	for lv in [5, 10, 15, 20, 25, 30, 40, 50, 60, 70, 80, 90, 100]: keys["toast.unlock_%d" % lv] = "progression"
	keys.erase("toast.stat_")
	for stat in ["vigor", "might"]: keys["toast.stat_" + stat] = "elixir"
	for boss in BossKitsSystem.KITS:
		for phase in (BossKitsSystem.KITS[boss].get("toast", {}) as Dictionary): keys["toast.boss_%s_%d" % [boss, phase]] = "boss"
	for i in 8: keys["toast.tip_%d" % i] = "tutorial"
	t.check(keys.size() > 30, "found the toast keys (%d)" % keys.size())
	for lang in ["en", "fa"]:
		Localization.set_language(lang)
		for k in keys:
			t.check(Localization.tr_key(k) != k, "%s has %s" % [lang, k])
	Localization.set_language("fa")
