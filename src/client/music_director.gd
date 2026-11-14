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
const MAP_COUNT := 10
const MIX_DB := -3.0               # leave headroom for sound effects

var audio: AudioManager
var client: GameClient
var world_seed := 0
var current := ""
var flying := false
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _timer := 0.0
var _tween: Tween

## Pure helper (unit-tested): which track belongs to a map / flight state.
static func track_for(map_id: int, is_flying: bool) -> String:
	if is_flying:
		return "flight"
	return "map_%d" % clampi(map_id, 1, MAP_COUNT)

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
	var want := track_for(int(me.get("map_id", 1)), flying)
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
