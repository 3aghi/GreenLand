# STATUS: DONE
# PHASE: 2
# DEPENDS:
# SPEC: Optional SFX/music playback from an audio catalog with silent fallback and saved volume.
class_name AudioManager
extends Node

const CATALOG_PATH := "res://assets/audio/catalog.json"
var catalog: Dictionary = {}
var music_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Master"
	add_child(music_player)
	sfx_player = AudioStreamPlayer.new()
	sfx_player.bus = "Master"
	add_child(sfx_player)
	_load_catalog()
	_apply_volumes()

func play_sfx(event_id: String) -> void:
	var path := str(catalog.get("sfx", {}).get(event_id, ""))
	if path.is_empty() or not ResourceLoader.exists(path): return
	var stream := load(path) as AudioStream
	if stream == null: return
	sfx_player.stream = stream
	sfx_player.volume_db = linear_to_db(maxf(0.001, float(SettingsStore.get_value("audio", "sfx", 1.0))))
	sfx_player.play()

## Loads a music loop from the catalog (null when missing). Ogg loops are flagged to repeat seamlessly.
func music_stream(track_id: String) -> AudioStream:
	var path := str(catalog.get("music", {}).get(track_id, ""))
	if path.is_empty() or not ResourceLoader.exists(path): return null
	var stream := load(path) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	return stream

func play_music(track_id: String) -> void:
	var stream := music_stream(track_id)
	if stream == null: return
	music_player.stream = stream
	music_player.volume_db = linear_to_db(maxf(0.001, float(SettingsStore.get_value("audio", "music", 1.0))))
	music_player.play()

func stop_music() -> void:
	music_player.stop()

func _load_catalog() -> void:
	if not FileAccess.file_exists(CATALOG_PATH): return
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null: return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary: catalog = parsed

func _apply_volumes() -> void:
	var music := float(SettingsStore.get_value("audio", "music", 1.0))
	var sfx := float(SettingsStore.get_value("audio", "sfx", 1.0))
	music_player.volume_db = linear_to_db(maxf(0.001, music))
	sfx_player.volume_db = linear_to_db(maxf(0.001, sfx))
