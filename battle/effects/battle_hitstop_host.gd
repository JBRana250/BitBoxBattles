class_name BattleHitstopHost
extends Node
## Battle-scoped controller for real-time hitstop and smooth death slowdown via Engine.time_scale.
## Always restores Engine.time_scale to 1.0 on pause, cleanup or exit so time never sticks.

#region Properties
var _event_bus: BattleEventBus
var _initialized: bool = false
var _active: bool = false
var _remaining_realtime: float = 0.0
var _ramp_total: float = 0.0
var _ramp_remaining: float = 0.0
var _active_time_scale: float = 1.0
var _last_tick_usec: int = 0
var _triggered_count: int = 0
#endregion

#region Initialization & Cleanup
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func initialize(event_bus: BattleEventBus) -> bool:
	if _initialized:
		cleanup()
	if not RequiredDependency.validate(event_bus, "BattleHitstopHost", "event_bus"):
		return false
	_event_bus = event_bus
	_event_bus.hitstop_requested.connect(_on_hitstop_requested)
	_event_bus.slowdown_requested.connect(_on_slowdown_requested)
	_initialized = true
	_triggered_count = 0
	return true


func cleanup() -> void:
	if _event_bus != null:
		if _event_bus.hitstop_requested.is_connected(_on_hitstop_requested):
			_event_bus.hitstop_requested.disconnect(_on_hitstop_requested)
		if _event_bus.slowdown_requested.is_connected(_on_slowdown_requested):
			_event_bus.slowdown_requested.disconnect(_on_slowdown_requested)
	cancel_hitstop()
	_event_bus = null
	_initialized = false


func _exit_tree() -> void:
	cleanup()
#endregion

#region Hitstop & Slowdown Control
func _on_hitstop_requested(duration_seconds: float, slow_time_scale: float) -> void:
	if not _initialized or duration_seconds <= 0.0:
		return
	var clamped_scale: float = clampf(slow_time_scale, 0.01, 0.5)
	_triggered_count += 1
	if _active:
		_remaining_realtime = maxf(_remaining_realtime, duration_seconds)
		_active_time_scale = minf(_active_time_scale, clamped_scale)
	else:
		_active = true
		_remaining_realtime = duration_seconds
		_ramp_total = 0.0
		_ramp_remaining = 0.0
		_active_time_scale = clamped_scale
		_last_tick_usec = Time.get_ticks_usec()
	Engine.time_scale = _active_time_scale


func _on_slowdown_requested(hold_seconds: float, ramp_seconds: float, slow_time_scale: float) -> void:
	if not _initialized:
		return
	var safe_hold: float = maxf(hold_seconds, 0.0)
	var safe_ramp: float = maxf(ramp_seconds, 0.0)
	if safe_hold <= 0.0 and safe_ramp <= 0.0:
		return
	var clamped_scale: float = clampf(slow_time_scale, 0.02, 0.65)
	_triggered_count += 1
	if _active:
		_remaining_realtime = maxf(_remaining_realtime, safe_hold)
		_ramp_total = maxf(_ramp_total, safe_ramp)
		_ramp_remaining = maxf(_ramp_remaining, safe_ramp)
		_active_time_scale = minf(_active_time_scale, clamped_scale)
	else:
		_active = true
		_remaining_realtime = safe_hold
		_ramp_total = safe_ramp
		_ramp_remaining = safe_ramp
		_active_time_scale = clamped_scale
		_last_tick_usec = Time.get_ticks_usec()
	Engine.time_scale = _active_time_scale


func cancel_hitstop() -> void:
	_active = false
	_remaining_realtime = 0.0
	_ramp_total = 0.0
	_ramp_remaining = 0.0
	_active_time_scale = 1.0
	Engine.time_scale = 1.0


func _process(_delta: float) -> void:
	if not _active:
		return
	var now_usec: int = Time.get_ticks_usec()
	var real_delta: float = maxf(float(now_usec - _last_tick_usec) / 1000000.0, 0.0)
	_last_tick_usec = now_usec
	advance_realtime(real_delta)


func advance_realtime(real_delta: float) -> void:
	if not _active or real_delta < 0.0:
		return
	var leftover: float = real_delta
	if _remaining_realtime > 0.0:
		var consumed: float = minf(_remaining_realtime, leftover)
		_remaining_realtime -= consumed
		leftover -= consumed
		Engine.time_scale = _active_time_scale
		if _remaining_realtime > 0.0:
			return
	if _ramp_total > 0.0 and _ramp_remaining > 0.0:
		_ramp_remaining = maxf(_ramp_remaining - leftover, 0.0)
		var progress: float = clampf(1.0 - (_ramp_remaining / _ramp_total), 0.0, 1.0)
		# Smooth ease-in-out curve back to normal speed for dramatic KO recovery.
		var eased: float = progress * progress * (3.0 - 2.0 * progress)
		Engine.time_scale = lerpf(_active_time_scale, 1.0, eased)
		if _ramp_remaining <= 0.0:
			cancel_hitstop()
		return
	cancel_hitstop()


func is_hitstop_active() -> bool:
	return _active


func get_remaining_seconds() -> float:
	return _remaining_realtime + _ramp_remaining


func get_triggered_count() -> int:
	return _triggered_count
#endregion
