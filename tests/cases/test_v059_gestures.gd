extends RefCounted
## v059: finger-drawn magic shapes are recognised despite wobble, size, offset, tilt, direction and start point.

const TRIALS := 60

static func _stroke(id: String, rng: RandomNumberGenerator, noise: float, tilt_deg: float) -> PackedVector2Array:
	var g := GestureRecognizer.guide(id)
	var closed := id == "circle" or id == "triangle"
	var scale := rng.randf_range(110.0, 320.0)
	var offset := Vector2(rng.randf_range(40, 400), rng.randf_range(40, 400))
	var tilt := deg_to_rad(rng.randf_range(-tilt_deg, tilt_deg))
	var pts := PackedVector2Array()
	# dense polyline with a finger-like point spacing
	var total := GestureRecognizer.path_length(g)
	var steps := 80
	var acc := PackedVector2Array()
	var seg_i := 1
	var travelled := 0.0
	var prev := g[0]
	acc.append(prev)
	for k in range(1, steps + 1):
		var want := total * float(k) / float(steps)
		while seg_i < g.size() and travelled + prev.distance_to(g[seg_i]) < want:
			travelled += prev.distance_to(g[seg_i])
			prev = g[seg_i]
			seg_i += 1
		if seg_i >= g.size():
			acc.append(g[g.size() - 1])
			continue
		var f := (want - travelled) / maxf(0.0001, prev.distance_to(g[seg_i]))
		acc.append(prev + (g[seg_i] - prev) * f)
	var start := rng.randi_range(0, acc.size() - 2) if closed else 0
	var order: Array[int] = []
	for i in acc.size() - 1:
		order.append((start + i) % (acc.size() - 1) if closed else i)
	if closed:
		order.append(start)
	if rng.randf() < 0.5:
		order.reverse()
	for idx in order:
		var p: Vector2 = acc[idx]
		p = p.rotated(tilt) * scale + offset
		p += Vector2(rng.randfn(0.0, noise), rng.randfn(0.0, noise)) * scale
		pts.append(p)
	return pts

func run(t: TestCtx) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5902
	for id in GestureRecognizer.IDS:
		var ok := 0
		for i in TRIALS:
			var r := GestureRecognizer.recognize(_stroke(id, rng, 0.03, 12.0))
			if r["id"] == id:
				ok += 1
		t.check(ok >= int(TRIALS * 0.93), "%s recognised %d/%d with wobble, tilt and random direction" % [id, ok, TRIALS])

	# a clearly sloppier hand still works most of the time, and nothing is mistaken for another shape
	for id in GestureRecognizer.IDS:
		var good := 0
		var wrong := 0
		for i in TRIALS:
			var r := GestureRecognizer.recognize(_stroke(id, rng, 0.055, 18.0))
			if r["id"] == id:
				good += 1
			elif r["id"] != "":
				wrong += 1
		t.check(good >= int(TRIALS * 0.75), "%s sloppy: %d/%d recognised" % [id, good, TRIALS])
		t.check(wrong <= int(TRIALS * 0.06), "%s sloppy: only %d/%d mistaken for another shape" % [id, wrong, TRIALS])

	# rejects non-shapes
	var line := PackedVector2Array()
	for i in 40:
		line.append(Vector2(50 + i * 7.0, 200.0 + rng.randfn(0.0, 2.0)))
	t.check(GestureRecognizer.recognize(line)["id"] == "", "a straight line is not a spell")
	var dot := PackedVector2Array()
	for i in 12:
		dot.append(Vector2(100 + rng.randf() * 5.0, 100 + rng.randf() * 5.0))
	t.check(GestureRecognizer.recognize(dot)["id"] == "", "a tap is not a spell")
	t.check(GestureRecognizer.recognize(PackedVector2Array())["id"] == "", "an empty stroke is not a spell")
	var scribbles := 0
	for k in 40:
		var walk := PackedVector2Array()
		var p := Vector2(200, 200)
		for i in 60:
			p += Vector2(rng.randfn(0.0, 22.0), rng.randfn(0.0, 22.0))
			walk.append(p)
		if GestureRecognizer.recognize(walk)["id"] != "":
			scribbles += 1
	t.check(scribbles <= 4, "random scribbles are almost never accepted (%d/40)" % scribbles)

	for key in ["magic.title", "magic.hint", "magic.fail", "magic.lightning", "magic.circle", "magic.triangle", "magic.v"]:
		for lang in ["en", "fa"]:
			Localization.language = lang
			Localization._loaded_lang = ""
			t.check(Localization.tr_key(key) != key, "%s: %s translated" % [lang, key])
	Localization.language = "en"
	Localization._loaded_lang = ""
