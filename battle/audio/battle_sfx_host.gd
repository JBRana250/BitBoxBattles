class_name BattleSfxHost
extends Node
## Plays pooled battle sound effects requested through a battle-scoped BattleEventBus.
## Keeps zero global state and cleans up all connections and players on battle reset.

#region Constants
const SFX_COLLISION: String = "collision"
const SFX_HIT: String = "hit"
const SFX_BIG_HIT: String = "big_hit"
#endregion

#region Properties
@export var collision_sfx: AudioStream
@export var hit_sfx: AudioStream
@export var big_hit_sfx: AudioStream
@export_range(1, 16, 1) var pool_size: int = 8
@export_range(0.0, 0.25, 0.01) var pitch_jitter: float = 0.06
@export var default_volume_db: float = -3.0

var _event_bus: BattleEventBus
var _players: Array[AudioStreamPlayer] = []
var _next_player_index: int = 0
var _last_played_id: String = ""
var _played_count: int = 0
var _initialized: bool = false
#endregion

#region Initialization & Cleanup
func initialize(event_bus: BattleEventBus) -> bool:
	cleanup()
	if not RequiredDependency.validate(event_bus, "BattleSfxHost", "event_bus"):
		return false

	_event_bus = event_bus
	_ensure_player_pool()
	_event_bus.sfx_requested.connect(_on_sfx_requested)
	_initialized = true
	return true


func cleanup() -> void:
	if _event_bus != null and _event_bus.sfx_requested.is_connected(_on_sfx_requested):
		_event_bus.sfx_requested.disconnect(_on_sfx_requested)
	for player: AudioStreamPlayer in _players:
		if is_instance_valid(player):
			player.stop()
	_event_bus = null
	_initialized = false


func _exit_tree() -> void:
	cleanup()


func _ensure_player_pool() -> void:
	var target_count: int = maxi(pool_size, 1)
	while _players.size() < target_count:
		var player := AudioStreamPlayer.new()
		player.bus = &"Master"
		add_child(player)
		_players.append(player)
#endregion

#region Playback
func _on_sfx_requested(sfx_id: String, volume_db: float, pitch_scale: float) -> void:
	play_sfx(sfx_id, volume_db, pitch_scale)


func play_sfx(sfx_id: String, volume_db: float = 0.0, pitch_scale: float = 1.0) -> bool:
	var stream: AudioStream = get_stream(sfx_id)
	if stream == null:
		return false

	_last_played_id = sfx_id
	_played_count += 1

	if _players.is_empty():
		return true
	var player: AudioStreamPlayer = _players[_next_player_index]
	_next_player_index = (_next_player_index + 1) % _players.size()
	if not is_instance_valid(player):
		return false

	player.stream = stream
	player.volume_db = default_volume_db + volume_db
	var jitter: float = randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0
	player.pitch_scale = maxf(pitch_scale + jitter, 0.25)
	if player.is_inside_tree():
		player.play()
	return true


func get_stream(sfx_id: String) -> AudioStream:
	match sfx_id.strip_edges().to_lower():
		SFX_COLLISION:
			return collision_sfx
		SFX_HIT:
			return hit_sfx
		SFX_BIG_HIT:
			return big_hit_sfx
	return null


func get_last_played_sfx_id() -> String:
	return _last_played_id


func get_played_count() -> int:
	return _played_count


func reset_stats() -> void:
	_last_played_id = ""
	_played_count = 0
#endregion
