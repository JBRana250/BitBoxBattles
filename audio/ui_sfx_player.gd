class_name UiSfxPlayer
extends Node
## Lightweight non-autoload UI audio helper playing click, confirm, back and hover SFX.
## Connects to BaseButton and OptionButton controls under a root node and cleans up on exit.

#region Constants
const DEFAULT_CLICK_PATH: String = "res://audio/ui/ui_click.wav"
const DEFAULT_CONFIRM_PATH: String = "res://audio/ui/ui_confirm.wav"
const DEFAULT_BACK_PATH: String = "res://audio/ui/ui_back.wav"
const DEFAULT_HOVER_PATH: String = "res://audio/ui/ui_hover.wav"
#endregion

#region Properties
@export var click_sfx: AudioStream
@export var confirm_sfx: AudioStream
@export var back_sfx: AudioStream
@export var hover_sfx: AudioStream
@export var volume_db: float = -7.0
@export var hover_volume_db: float = -16.0
@export var enabled: bool = true
@export var auto_bind_parent: bool = true

var _player: AudioStreamPlayer
var _hover_player: AudioStreamPlayer
var _bound_root: Node
var _button_press_cbs: Dictionary[int, Dictionary] = {}
var _button_hover_cbs: Dictionary[int, Dictionary] = {}
var _option_cbs: Dictionary[int, Dictionary] = {}
#endregion

#region Lifecycle
func _ready() -> void:
	_ensure_defaults()
	_ensure_players()
	if auto_bind_parent and get_parent() != null:
		bind_controls_in(get_parent())


func _exit_tree() -> void:
	cleanup()


func _ensure_defaults() -> void:
	if click_sfx == null:
		click_sfx = load(DEFAULT_CLICK_PATH) as AudioStream
	if confirm_sfx == null:
		confirm_sfx = load(DEFAULT_CONFIRM_PATH) as AudioStream
	if back_sfx == null:
		back_sfx = load(DEFAULT_BACK_PATH) as AudioStream
	if hover_sfx == null:
		hover_sfx = load(DEFAULT_HOVER_PATH) as AudioStream


func _ensure_players() -> void:
	if _player == null:
		_player = AudioStreamPlayer.new()
		_player.bus = &"Master"
		add_child(_player)
	if _hover_player == null:
		_hover_player = AudioStreamPlayer.new()
		_hover_player.bus = &"Master"
		add_child(_hover_player)
#endregion

#region Control Binding & Cleanup
func bind_controls_in(root: Node) -> void:
	cleanup()
	if not is_instance_valid(root):
		return
	_bound_root = root
	_bind_recursive(root)
	if root.is_inside_tree() and root.get_tree() != null:
		if not root.get_tree().node_added.is_connected(_on_tree_node_added):
			root.get_tree().node_added.connect(_on_tree_node_added)


func cleanup() -> void:
	if is_inside_tree() and get_tree() != null and get_tree().node_added.is_connected(_on_tree_node_added):
		get_tree().node_added.disconnect(_on_tree_node_added)
	for entry: Dictionary in _button_press_cbs.values():
		if entry["node"] == null || entry["cb"] == null:
			continue
		var btn: BaseButton = entry["node"] as BaseButton
		var cb: Callable = entry["cb"] as Callable
		if is_instance_valid(btn) and btn.pressed.is_connected(cb):
			btn.pressed.disconnect(cb)
	for entry: Dictionary in _button_hover_cbs.values():
		if entry["node"] == null || entry["cb"] == null:
			continue
		var btn: BaseButton = entry["node"] as BaseButton
		var cb: Callable = entry["cb"] as Callable
		if is_instance_valid(btn) and btn.mouse_entered.is_connected(cb):
			btn.mouse_entered.disconnect(cb)
	for entry: Dictionary in _option_cbs.values():
		if entry["node"] == null || entry["cb"] == null:
			continue
		var opt: OptionButton = entry["node"] as OptionButton
		var cb: Callable = entry["cb"] as Callable
		if is_instance_valid(opt) and opt.item_selected.is_connected(cb):
			opt.item_selected.disconnect(cb)
	_button_press_cbs.clear()
	_button_hover_cbs.clear()
	_option_cbs.clear()
	_bound_root = null


func _on_tree_node_added(node: Node) -> void:
	if not is_instance_valid(_bound_root) or not is_instance_valid(node):
		return
	if node == _bound_root or _bound_root.is_ancestor_of(node):
		_bind_single(node)


func _bind_recursive(node: Node) -> void:
	_bind_single(node)
	for child: Node in node.get_children():
		_bind_recursive(child)


func _bind_single(node: Node) -> void:
	if node is BaseButton:
		var btn: BaseButton = node as BaseButton
		var key: int = btn.get_instance_id()
		if not _button_press_cbs.has(key):
			var press_cb: Callable = _on_button_pressed.bind(btn)
			btn.pressed.connect(press_cb)
			_button_press_cbs[key] = {"node": btn, "cb": press_cb}
		if not _button_hover_cbs.has(key):
			var hover_cb: Callable = _on_button_hovered.bind(btn)
			btn.mouse_entered.connect(hover_cb)
			_button_hover_cbs[key] = {"node": btn, "cb": hover_cb}
	if node is OptionButton:
		var opt: OptionButton = node as OptionButton
		var opt_key: int = opt.get_instance_id()
		if not _option_cbs.has(opt_key):
			var sel_cb: Callable = _on_option_selected
			opt.item_selected.connect(sel_cb)
			_option_cbs[opt_key] = {"node": opt, "cb": sel_cb}
#endregion

#region Playback
func play_click() -> void:
	_play(click_sfx, volume_db, randf_range(0.97, 1.03))


func play_confirm() -> void:
	_play(confirm_sfx, volume_db, 1.0)


func play_back() -> void:
	_play(back_sfx, volume_db, 1.0)


func play_hover() -> void:
	if not enabled or hover_sfx == null or not is_instance_valid(_hover_player):
		return
	_hover_player.stream = hover_sfx
	_hover_player.volume_db = hover_volume_db
	_hover_player.pitch_scale = randf_range(0.96, 1.05)
	if _hover_player.is_inside_tree():
		_hover_player.play()


func _play(stream: AudioStream, db: float, pitch: float) -> void:
	if not enabled or stream == null or not is_instance_valid(_player):
		return
	_player.stream = stream
	_player.volume_db = db
	_player.pitch_scale = pitch
	if _player.is_inside_tree():
		_player.play()


func _on_button_pressed(btn: BaseButton) -> void:
	if not is_instance_valid(btn):
		return
	var label: String = ""
	if btn is Button:
		label = (btn as Button).text.to_lower()
	var node_name: String = String(btn.name).to_lower()
	if (
		"back" in node_name or "quit" in node_name or "close" in node_name
		or "delete" in node_name or "clean" in node_name or "cancel" in node_name
		or label.begins_with("<") or label == "quit" or label == "x" or label == "close"
	):
		play_back()
	elif (
		"save" in node_name or "start" in node_name or "confirm" in node_name
		or "use" in node_name or "sandbox" in node_name
	):
		play_confirm()
	else:
		play_click()


func _on_button_hovered(btn: BaseButton) -> void:
	if not is_instance_valid(btn) or btn.disabled:
		return
	play_hover()


func _on_option_selected(_index: int) -> void:
	play_click()
#endregion
