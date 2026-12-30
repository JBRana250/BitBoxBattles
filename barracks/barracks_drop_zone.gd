class_name BarracksDropZone
extends PanelContainer
## Thin drop-target wrapper for the Barracks roster strip so idle gladiators can be dragged home.

#region Signals & Properties
signal gladiator_dropped(gladiator_id: String)

var _can_accept_cb: Callable = Callable()
#endregion

#region Configuration & Drop Handling
func configure(can_accept_cb: Callable) -> void:
	_can_accept_cb = can_accept_cb


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var payload: Dictionary = data as Dictionary
	if str(payload.get("type", "")) != "gladiator":
		return false
	var gladiator_id: String = str(payload.get("gladiator_id", ""))
	if gladiator_id.is_empty():
		return false
	if _can_accept_cb.is_valid():
		return bool(_can_accept_cb.call(gladiator_id))
	return true


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var payload: Dictionary = data as Dictionary
	var gladiator_id: String = str(payload.get("gladiator_id", ""))
	if not gladiator_id.is_empty():
		gladiator_dropped.emit(gladiator_id)
#endregion
