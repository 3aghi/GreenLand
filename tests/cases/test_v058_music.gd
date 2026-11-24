extends RefCounted
## v058: the soundtrack (tools/music) — every map has a loop, the flight theme exists, MusicDirector picks correctly.

func run(t: TestCtx) -> void:
	t.check(MusicDirector.track_for(1, false) == "map_1", "map 1 -> map_1")
	t.check(MusicDirector.track_for(10, false) == "map_10", "map 10 -> map_10")
	t.check(MusicDirector.track_for(0, false) == "map_1", "map ids below 1 clamp to map_1")
	t.check(MusicDirector.track_for(99, false) == "map_13", "map ids above 13 clamp to map_13")
	t.check(MusicDirector.track_for(5, true) == "flight", "flying always plays the flight theme")

	var riding := {"mount_id": "c1", "mount_can_fly": true, "pos": Vector3(0, 10.0, 0)}
	t.check(MusicDirector.flying_state(riding, 5.0, false), "5 m above ground on a flying mount starts flight music")
	t.check(not MusicDirector.flying_state(riding, 9.3, false), "0.7 m above ground does not start flight music")
	t.check(MusicDirector.flying_state(riding, 9.3, true), "hysteresis keeps flight music just above the ground")
	t.check(not MusicDirector.flying_state(riding, 10.0, true), "landing ends flight music")
	t.check(not MusicDirector.flying_state({"mount_id": "", "mount_can_fly": true, "pos": Vector3(0, 50, 0)}, 0.0, false), "no mount -> no flight music")
	t.check(not MusicDirector.flying_state({"mount_id": "c1", "mount_can_fly": false, "pos": Vector3(0, 50, 0)}, 0.0, false), "ground mount -> no flight music")

	var file := FileAccess.open("res://assets/audio/catalog.json", FileAccess.READ)
	t.check(file != null, "audio catalog exists")
	if file == null:
		return
	var catalog: Dictionary = JSON.parse_string(file.get_as_text())
	var music: Dictionary = catalog.get("music", {})
	var wanted: Array[String] = ["flight"]
	for i in range(1, MusicDirector.MAP_COUNT + 1):
		wanted.append("map_%d" % i)
	for id in wanted:
		t.check(music.has(id), "catalog lists %s" % id)
		var path := str(music.get(id, ""))
		t.check(ResourceLoader.exists(path), "%s is importable (%s)" % [id, path])
		var stream := load(path) as AudioStreamOggVorbis
		t.check(stream != null, "%s loads as an Ogg Vorbis stream" % id)
		if stream != null:
			t.check(stream.get_length() > 30.0, "%s is a full-length loop (%.0fs)" % [id, stream.get_length()])
	var maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps.json"))
	for map_id in maps:
		t.check(music.has("map_%d" % int(map_id)), "map %s has its own music" % map_id)
	# Island themes + boss fight music
	t.eq(MusicDirector.track_at("tarnus_caldera", 1, false, false), "map_12", "Tarnus plays its own theme")
	t.eq(MusicDirector.track_at("valhalla_heights", 1, false, false), "valhalla", "Valhalla plays its own theme")
	t.eq(MusicDirector.track_at("dragon_tree_isle", 1, false, false), "grove", "Dragon Tree Isle plays the grove theme")
	t.eq(MusicDirector.track_at("", 1, false, false), "map_1", "open sea falls back to the starter theme")
	t.eq(MusicDirector.track_at("aurelia", 1, false, false, true), "night", "calm islands play the quiet night theme after dark")
	t.eq(MusicDirector.track_at("tarnus_caldera", 1, false, false, true), "map_12", "eerie islands keep their own theme at night")
	t.eq(MusicDirector.track_at("aurelia", 1, false, true, true), "boss", "a boss beats the night theme")
	t.eq(MusicDirector.track_at("aurelia", 1, true, false, true), "flight", "flying beats the night theme")
	t.check(FileAccess.file_exists("res://assets/audio/music/night.ogg"), "night track is shipped")
	t.eq(MusicDirector.track_at("aurelia", 1, false, true), "boss", "a boss nearby switches to the fight theme")
	t.eq(MusicDirector.track_at("aurelia", 1, true, true), "flight", "flying keeps priority")
	t.check(MusicDirector.boss_near({"a": {"boss": true, "alive": true, "pos": Vector3(10, 0, 0)}}, Vector3.ZERO), "boss within radius")
	t.check(not MusicDirector.boss_near({"a": {"boss": true, "alive": true, "pos": Vector3(200, 0, 0)}}, Vector3.ZERO), "far boss ignored")
	t.check(not MusicDirector.boss_near({"a": {"boss": true, "alive": false, "pos": Vector3(1, 0, 0)}}, Vector3.ZERO), "dead boss ignored")
	var cat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/catalog.json"))
	for k in MusicDirector.ISLAND_TRACKS.values() + ["boss"]:
		t.check((cat["music"] as Dictionary).has(k) and ResourceLoader.exists(str(cat["music"][k])), "track %s exists" % k)

