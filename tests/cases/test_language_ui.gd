extends RefCounted
## The lobby/settings UI must be fully Persian in fa and fully English in en.

func _texts(n: Node, out: Array) -> void:
	if n is Label or n is Button: out.append(str(n.text))
	if n is OptionButton:
		for i in n.item_count: out.append(n.get_item_text(i))
	if n is LineEdit: out.append(str(n.placeholder_text))
	for c in n.get_children(): _texts(c, out)

func run(t: TestCtx) -> void:
	var latin := RegEx.create_from_string("[A-Za-z]{3,}")
	var persian := RegEx.create_from_string("[؀-ۿ]")
	var scripts := ["res://src/ui/main_menu_ui.gd", "res://src/ui/lobby_ui.gd", "res://src/ui/settings_ui.gd"]
	for lang in ["fa", "en"]:
		Localization.set_language(lang)
		for path in scripts:
			var node: Control = load(path).new()
			node._ready()
			var out: Array = []
			_texts(node, out)
			t.check(out.size() > 3, "%s %s has texts" % [lang, path.get_file()])
			for s in out:
				var txt: String = str(s).replace("GL1", "").replace("PORT", "").replace("IP", "").replace("Wi-Fi", "").replace("3AGHI", "")
				if txt == "English" or txt == "فارسی": continue
				if lang == "fa": t.check(latin.search(txt) == null, "fa has English text: " + str(s))
				else: t.check(persian.search(txt) == null, "en has Persian text: " + str(s))
			node.free()
	Localization.set_language("fa")
