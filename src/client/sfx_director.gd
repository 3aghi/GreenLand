# STATUS: DONE
# PHASE: 9
# DEPENDS: client/audio_manager.gd, net/game_client.gd, core/event_bus.gd
# SPEC: Plays sound effects for gameplay events (chopping, mining, hits, deaths, crafting, building, level-ups, quests, cannons,
#   damage taken, item pickups) and UI taps. Uses a small pool of players so sounds overlap, attenuates by distance to the local
#   player, and rate-limits each cue so a burst of events cannot become noise. Silent when a cue has no catalog entry.
class_name SfxDirector
extends Node

const POOL := 8
const HEAR_RADIUS := 40.0
const MIN_GAP_MS := {"chop": 90, "hit": 70, "gather": 60, "death": 120, "ui_click": 40, "hurt": 150, "craft": 120}
const DEFAULT_GAP_MS := 50

var audio: AudioManager
var client: GameClient
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}

## Pure helper (unit-tested): which cue an event makes (empty = silent).
static func cue_for(ev_type: String) -> String:
	match ev_type:
		Ids.EVT_NODE_DAMAGED: return "chop"
		Ids.EVT_NODE_DEPLETED: return "break"
		Ids.EVT_CREATURE_DAMAGED: return "hit"
		Ids.EVT_CREATURE_DIED: return "death"
		Ids.EVT_CRAFTED: return "craft"
		Ids.EVT_STRUCTURE_PLACED: return "build"
		Ids.EVT_LEVEL_UP: return "level_up"
		Ids.EVT_PLAYER_HURT: return "hurt"
		Ids.EVT_CANNON_FIRED: return "cannon"
		Ids.EVT_BOSS_SLAM: return "slam"
		Ids.EVT_INSTRUMENT: return "flute"   # the real cue comes from the event's `sound`
	return ""

## Pure helper (unit-tested): volume factor 1..0 by distance, silent beyond HEAR_RADIUS.
static func falloff(distance: float) -> float:
	if distance >= HEAR_RADIUS: return 0.0
	return 1.0 - clampf(distance / HEAR_RADIUS, 0.0, 1.0) * 0.75

func bind(p_audio: AudioManager, p_client: GameClient) -> void:
	audio = p_audio
	client = p_client
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	if client != null and not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	if not EventBus.sfx_requested.is_connected(_on_cue): EventBus.sfx_requested.connect(_on_cue)
	if not EventBus.item_gained.is_connected(_on_item_gained): EventBus.item_gained.connect(_on_item_gained)

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)
	if EventBus.sfx_requested.is_connected(_on_cue): EventBus.sfx_requested.disconnect(_on_cue)
	if EventBus.item_gained.is_connected(_on_item_gained): EventBus.item_gained.disconnect(_on_item_gained)

func _on_item_gained(_item_id: String, _count: int) -> void:
	_on_cue("gather")

func _on_cue(cue: String, volume: float = 1.0) -> void:
	if audio == null or volume <= 0.0: return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(cue, -100000)) < int(MIN_GAP_MS.get(cue, DEFAULT_GAP_MS)): return
	var path := str(audio.catalog.get("sfx", {}).get(cue, ""))
	if path.is_empty() or not ResourceLoader.exists(path): return
	var stream := load(path) as AudioStream
	if stream == null or _players.is_empty(): return
	_last[cue] = now
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.volume_db = linear_to_db(maxf(0.001, float(SettingsStore.get_value("audio", "sfx", 1.0)) * volume))
	p.play()

func _on_event(ev: Dictionary) -> void:
	if client == null: return
	var ev_type := str(ev.get("type", ""))
	var cue := str(ev.get("sound", "flute")) if ev_type == Ids.EVT_INSTRUMENT else cue_for(ev_type)
	if cue.is_empty(): return
	var me := str(client.player_id)
	# private-to-me events only count when they are mine
	if ev.has("player") and ev_type in [Ids.EVT_LEVEL_UP, Ids.EVT_PLAYER_HURT, Ids.EVT_CRAFTED] and str(ev.get("player", "")) != me: return
	var here: Vector3 = (client.mirror.players.get(me, {}) as Dictionary).get("pos", Vector3.ZERO)
	var at := here
	match ev_type:
		Ids.EVT_NODE_DAMAGED, Ids.EVT_NODE_DEPLETED: at = (client.mirror.nodes.get(str(ev.get("node", "")), {}) as Dictionary).get("pos", here)
		Ids.EVT_CREATURE_DAMAGED, Ids.EVT_CREATURE_DIED: at = (client.mirror.creatures.get(str(ev.get("creature", "")), {}) as Dictionary).get("pos", here)
		Ids.EVT_CANNON_FIRED: at = ev.get("from", here)
		Ids.EVT_BOSS_SLAM, Ids.EVT_INSTRUMENT: at = ev.get("pos", here)
		Ids.EVT_STRUCTURE_PLACED: at = (ev.get("structure", {}) as Dictionary).get("pos", here)
	_on_cue(cue, falloff(here.distance_to(at)))
	if ev_type == Ids.EVT_CANNON_FIRED:
		_on_cue("splash", falloff(here.distance_to(ev.get("to", here))))
