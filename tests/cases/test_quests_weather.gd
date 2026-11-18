extends RefCounted
## Data-driven quest completion and weather cycle initialization.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "content loads for quest test")
	var sim := Simulation.new(data)
	sim.add_player("quester", "Quester")
	var player: Dictionary = sim.world.players["quester"]
	player["inv"] = {}
	player["inv"]["wood"] = 5
	player["gathered"] = {"wood": 5}
	for i in Simulation.TICK_RATE: sim.step()
	t.check(bool(player.get("quests", {}).get("first_wood", {}).get("completed", false)), "first wood quest auto-completes")
	t.eq(int(player["inv"].get("fiber", 0)), 3, "quest rewards are granted")
	t.eq(str(sim.world.flags.get("weather", "")), "clear", "new world starts with clear weather")

	var calm_rain := WeatherView.rain_direction_for_wind(Vector2.ZERO)
	var gust_rain := WeatherView.rain_direction_for_wind(Vector2(0.6, -0.4))
	t.check(calm_rain.is_equal_approx(Vector3.DOWN), "calm rain falls vertically")
	t.check(is_equal_approx(gust_rain.length(), 1.0), "wind-driven rain preserves particle speed")
	t.check(gust_rain.y < 0.0 and Vector2(gust_rain.x, gust_rain.z).length() > 0.0, "wind gust tilts rain while it continues falling")
	var clear_fog := SkyView.weather_fog_profile("clear")
	var rain_fog := SkyView.weather_fog_profile("rain")
	var storm_fog := SkyView.weather_fog_profile("storm")
	var dense_fog := SkyView.weather_fog_profile("fog")
	var sky_coarse := SkyView.new()
	var sky_fine := SkyView.new()
	sky_coarse.set_weather("storm")
	sky_fine.set_weather("storm")
	sky_coarse._update_weather_blend(0.1)
	for i in 10:
		sky_fine._update_weather_blend(0.01)
	t.check(is_equal_approx(sky_coarse._weather_fog_multiplier, sky_fine._weather_fog_multiplier), "weather fog transition is frame-rate independent")
	t.check(sky_coarse._weather_fog_color.is_equal_approx(sky_fine._weather_fog_color), "weather fog color transition is frame-rate independent")
	t.check(is_equal_approx(sky_coarse._weather_ambient_energy_multiplier, sky_fine._weather_ambient_energy_multiplier), "weather ambient transition is frame-rate independent")
	sky_coarse.free()
	sky_fine.free()
	t.check(float(rain_fog["fog_multiplier"]) > float(clear_fog["fog_multiplier"]), "rain increases atmospheric depth gently")
	t.check(float(storm_fog["fog_multiplier"]) > float(rain_fog["fog_multiplier"]), "storm atmosphere is denser than rain")
	t.check(float(dense_fog["fog_multiplier"]) > float(storm_fog["fog_multiplier"]), "fog weather has the strongest world fog")
	t.eq(SkyView.normalise_weather("UNKNOWN"), "clear", "unknown weather falls back to clear atmosphere")
	t.check(WeatherView.rain_particle_count("clear", "high") == 0, "clear weather allocates no active rain particles")
	t.check(WeatherView.rain_particle_count("fog", "high") == 0, "fog weather does not emit rain")
	t.check(WeatherView.rain_particle_count("rain", "low") == 160, "low quality rain respects the existing particle budget")
	t.check(WeatherView.rain_particle_count("storm", "low") == 256, "low quality storm scales its rain budget predictably")
	t.check(WeatherView.rain_particle_count("storm", "high") > WeatherView.rain_particle_count("storm", "low"), "storm particle budget follows graphics quality")
	var first_flash := WeatherView.lightning_flash_at(0.0)
	var between_flashes := WeatherView.lightning_flash_at(0.08)
	var secondary_flash := WeatherView.lightning_flash_at(0.11)
	t.check(first_flash > 0.9, "storm lightning begins with a bright primary flash")
	t.check(secondary_flash > between_flashes, "storm lightning includes a distinct secondary pulse")
	t.check(is_zero_approx(WeatherView.lightning_flash_at(0.5)), "storm lightning returns to darkness after the short strike")
	var test_tree := Engine.get_main_loop() as SceneTree
	t.check(test_tree != null, "weather view lifecycle test has a SceneTree")
	if test_tree != null:
		var weather_view := WeatherView.new()
		test_tree.root.add_child(weather_view) # _ready runs in-tree, matching the real AppFlow lifecycle
		t.check(weather_view.rain.mesh is BoxMesh, "rain particles use a visible lightweight streak mesh")
		t.check((weather_view.rain.mesh as BoxMesh).material != null, "rain streak mesh has its own render material")
		weather_view.set_quality("low")
		weather_view.set_weather("storm")
		t.check(weather_view.rain.emitting and weather_view.rain.amount == 256, "storm rain uses the low-quality particle budget")
		weather_view.set_weather("fog")
		t.check(not weather_view.rain.emitting and weather_view.rain.amount >= 1, "fog stops rain without assigning an invalid zero particle amount")
		test_tree.root.remove_child(weather_view)
		weather_view.free()
