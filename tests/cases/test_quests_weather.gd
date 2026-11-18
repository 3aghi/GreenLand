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
	t.check(float(rain_fog["fog_multiplier"]) > float(clear_fog["fog_multiplier"]), "rain increases atmospheric depth gently")
	t.check(float(storm_fog["fog_multiplier"]) > float(rain_fog["fog_multiplier"]), "storm atmosphere is denser than rain")
	t.check(float(dense_fog["fog_multiplier"]) > float(storm_fog["fog_multiplier"]), "fog weather has the strongest world fog")
	t.eq(SkyView.normalise_weather("UNKNOWN"), "clear", "unknown weather falls back to clear atmosphere")
	t.check(WeatherView.rain_particle_count("clear", "high") == 0, "clear weather allocates no active rain particles")
	t.check(WeatherView.rain_particle_count("fog", "high") == 0, "fog weather does not emit rain")
	t.check(WeatherView.rain_particle_count("rain", "low") == 160, "low quality rain respects the existing particle budget")
	t.check(WeatherView.rain_particle_count("storm", "low") == 256, "low quality storm scales its rain budget predictably")
	t.check(WeatherView.rain_particle_count("storm", "high") > WeatherView.rain_particle_count("storm", "low"), "storm particle budget follows graphics quality")
	var weather_view := WeatherView.new()
	weather_view._ready()
	t.check(weather_view.rain.mesh is BoxMesh, "rain particles use a visible lightweight streak mesh")
	t.check((weather_view.rain.mesh as BoxMesh).material != null, "rain streak mesh has its own render material")
	weather_view.set_quality("low")
	weather_view.set_weather("storm")
	t.check(weather_view.rain.emitting and weather_view.rain.amount == 256, "storm rain uses the low-quality particle budget")
	weather_view.set_weather("fog")
	t.check(not weather_view.rain.emitting, "fog weather does not leave rain particles running")
	weather_view.free()
