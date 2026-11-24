# STATUS: DONE
# PHASE: 7
# DEPENDS: client/audio_manager.gd, net/game_client.gd, core/terrain_sampler.gd
# SPEC: Chooses the soundtrack. One loop per map (map_1..map_10, see tools/music) and a special flight theme while
#   riding a flying mount above the ground. Crossfades between tracks and follows the saved music volume.
class_name MusicDirector
extends Node

const FADE_SECONDS := 1.8
const CHECK_INTERVAL := 0.4
const FLIGHT_ENTER_HEIGHT := 1.5   # metres above terrain to start the flight theme
const FLIGHT_EXIT_HEIGHT := 0.6    # hysteresis: stay in the flight theme until we are almost on the ground
const MAP_COUNT := 13
const MIX_DB := -3.0               # leave headroom for sound effects

var audio: AudioManager
var client: GameClient
var world_seed := 0
var current := ""
var flying := false
var _boss_on := false
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _timer := 0.0
var _tween: Tween

## Pure helper (unit-tested): which track belongs to a map / flight state.
static func track_for(map_id: int, is_flying: bool) -> String:
	if is_flying:
		return "flight"
	return "map_%d" % clampi(map_id, 1, MAP_COUNT)

## Soundtrack per canonical-world island (the realm's map id is always 1 now, so the island decides the theme).
const ISLAND_TRACKS := {
	"aurelia": "map_1", "borealis": "map_8", "pyrrhos": "map_4", "pearl_atoll": "map_2", "hawk_spire": "map_9",
	"lantern_shoals": "map_6", "sunken_observatory": "map_5", "frostfang_reach": "map_8", "stormcape": "map_9", "origin_peak": "map_10",
	"lumera_sky": "map_11", "tarnus_caldera": "map_12", "colora_reach": "map_13", "dragon_tree_isle": "grove", "valhalla_heights": "valhalla",
}
## Gentle islands switch to the quiet night theme after dark; eerie/harsh ones keep their own music.
const CALM_NIGHT_ISLANDS := ["aurelia", "pearl_atoll", "lumera_sky", "dragon_tree_isle", "colora_reach"]
const BOSS_RADIUS := 45.0
const BOSS_LEAVE_RADIUS := 65.0   # hysteresis: stay in the fight theme until clearly away

## Pure helper (unit-tested): the theme for where you are. A boss close by overrides everything but flight keeps priority.
static func track_at(island_id: String, map_id: int, is_flying: bool, boss_near: bool, night: bool = false) -> String:
	if is_flying: return "flight"
	if boss_near: return "boss"
	if night and CALM_NIGHT_ISLANDS.has(island_id): return "night"   # calm, drum-less night theme (a boss or flight still wins)
	if map_id == 1 and ISLAND_TRACKS.has(island_id): return str(ISLAND_TRACKS[island_id])
	return track_for(map_id, false)

## Pure helper (unit-tested): is a live, untamed boss within BOSS_RADIUS (horizontal) of `pos`?
static func boss_near(creatures: Dictionary, pos: Vector3, radius: float = BOSS_RADIUS) -> bool:
	for cid in creatures:
		var c: Dictionary = creatures[cid]
		if not bool(c.get("boss", false)) or not bool(c.get("alive", true)) or bool(c.get("tamed", false)): continue
		var cp: Vector3 = c.get("pos", Vector3(1e9, 0, 1e9))
		if Vector2(cp.x - pos.x, cp.z - pos.z).length() <= radius: return true
	return false

## Pure helper (unit-tested): flying = riding a flying mount that is off the ground. `was_flying` adds hysteresis.
static func flying_state(player: Dictionary, ground_y: float, was_flying: bool) -> bool:
	if str(player.get("mount_id", "")).is_empty() or not bool(player.get("mount_can_fly", false)):
		return false
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var height := pos.y - ground_y
	return height >= (FLIGHT_EXIT_HEIGHT if was_flying else FLIGHT_ENTER_HEIGHT)

static func target_db() -> float:
	var music := float(SettingsStore.get_value("audio", "music", 1.0))
	return linear_to_db(maxf(0.001, music)) + MIX_DB

func bind(p_audio: AudioManager, p_client: GameClient, p_world_seed: int) -> void:
	audio = p_audio
	client = p_client
	world_seed = p_world_seed

func _ready() -> void:
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		player.volume_db = -60.0
		add_child(player)
		_players.append(player)

func _process(delta: float) -> void:
	_timer += delta
	if _timer < CHECK_INTERVAL:
		return
	_timer = 0.0
	if audio == null or client == null:
		return
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	if me.is_empty():
		return
	var pos: Vector3 = me.get("pos", Vector3.ZERO)
	var ground := TerrainSampler.height_at(world_seed, pos.x, pos.z)
	flying = flying_state(me, ground, flying)
	_boss_on = boss_near(client.mirror.creatures, pos, BOSS_LEAVE_RADIUS if _boss_on else BOSS_RADIUS)
	var want := track_at(TerrainSampler.island_at(world_seed, pos.x, pos.z), int(me.get("map_id", 1)), flying, _boss_on, TimeSystem.is_night(client.mirror.hour))
	if want != current:
		play(want)
	elif _tween == null or not _tween.is_running():
		_players[_active].volume_db = target_db()   # follow the settings slider live

## Crossfades to a track. Safe to call with an unknown id (keeps the current music).
func play(track_id: String) -> void:
	if audio == null:
		return
	var stream := audio.music_stream(track_id)
	if stream == null:
		return
	current = track_id
	var old := _players[_active]
	_active = 1 - _active
	var incoming := _players[_active]
	incoming.stream = stream
	incoming.volume_db = -60.0
	incoming.play()
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(incoming, "volume_db", target_db(), FADE_SECONDS)
	if old.playing:
		_tween.tween_property(old, "volume_db", -60.0, FADE_SECONDS)
	_tween.chain().tween_callback(func():
		if old != _players[_active]:
			old.stop())
