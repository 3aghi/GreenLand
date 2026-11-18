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
