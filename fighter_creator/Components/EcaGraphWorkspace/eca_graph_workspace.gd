class_name EcaGraphWorkspace
extends VBoxContainer
## Coordinates the native Godot GraphEdit workspace, node creation menus and status bar.
## Keeps visual EcaGraphNodeViews synchronized with the underlying EcaGraphData resource.

#region Signals
signal graph_changed()
#endregion

#region Properties
@export_group("Scene References")
@export var add_event_menu: MenuButton
@export var add_action_menu: MenuButton
@export var add_condition_menu: MenuButton
@export var arrange_button: Button
@export var validate_button: Button
@export var clear_button: Button
@export var graph_edit: GraphEdit
@export var status_label: Label

var _graph_data: EcaGraphData = EcaGraphData.new()
var _node_views: Dictionary[String, EcaGraphNodeView] = {}
var _event_kinds: Array[String] = []
var _action_kinds: Array[String] = []
var _condition_kinds: Array[String] = []
var _initialized: bool = false
#endregion

#region Initialization & Cleanup
func _ready() -> void:
	if Engine.is_editor_hint():
		return
	initialize()


func initialize() -> bool:
	if _initialized:
		return true
	if not _validate_dependencies():
		return false

	_populate_menu(add_event_menu, EcaNodeCatalog.get_event_entries(), _event_kinds, _on_add_event_id)
	_populate_menu(add_action_menu, EcaNodeCatalog.get_action_entries(), _action_kinds, _on_add_action_id)
	_populate_menu(add_condition_menu, EcaNodeCatalog.get_condition_entries(), _condition_kinds, _on_add_condition_id)

	graph_edit.right_disconnects = true
	graph_edit.minimap_enabled = false
	graph_edit.show_grid = true
	graph_edit.grid_pattern = GraphEdit.GRID_PATTERN_DOTS
	graph_edit.add_valid_connection_type(EcaGraphConnection.PORT_TYPE_ACTION_FLOW, EcaGraphConnection.PORT_TYPE_ACTION_FLOW)
	graph_edit.add_valid_connection_type(EcaGraphConnection.PORT_TYPE_CONDITION_GATE, EcaGraphConnection.PORT_TYPE_CONDITION_GATE)

	graph_edit.connection_request.connect(_on_connection_request)
	graph_edit.disconnection_request.connect(_on_disconnection_request)
	graph_edit.delete_nodes_request.connect(_on_delete_nodes_request)
	arrange_button.pressed.connect(_on_arrange_pressed)
	validate_button.pressed.connect(_on_validate_pressed)
	clear_button.pressed.connect(_on_clear_pressed)

	_initialized = true
	_refresh_status()
	return true


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(add_event_menu, "EcaGraphWorkspace", "add_event_menu")
		and RequiredDependency.validate(add_action_menu, "EcaGraphWorkspace", "add_action_menu")
		and RequiredDependency.validate(add_condition_menu, "EcaGraphWorkspace", "add_condition_menu")
		and RequiredDependency.validate(arrange_button, "EcaGraphWorkspace", "arrange_button")
		and RequiredDependency.validate(validate_button, "EcaGraphWorkspace", "validate_button")
		and RequiredDependency.validate(clear_button, "EcaGraphWorkspace", "clear_button")
		and RequiredDependency.validate(graph_edit, "EcaGraphWorkspace", "graph_edit")
		and RequiredDependency.validate(status_label, "EcaGraphWorkspace", "status_label")
	)


func _exit_tree() -> void:
	if is_instance_valid(graph_edit):
		if graph_edit.connection_request.is_connected(_on_connection_request):
			graph_edit.connection_request.disconnect(_on_connection_request)
		if graph_edit.disconnection_request.is_connected(_on_disconnection_request):
			graph_edit.disconnection_request.disconnect(_on_disconnection_request)
		if graph_edit.delete_nodes_request.is_connected(_on_delete_nodes_request):
			graph_edit.delete_nodes_request.disconnect(_on_delete_nodes_request)
	if is_instance_valid(arrange_button) and arrange_button.pressed.is_connected(_on_arrange_pressed):
		arrange_button.pressed.disconnect(_on_arrange_pressed)
	if is_instance_valid(validate_button) and validate_button.pressed.is_connected(_on_validate_pressed):
		validate_button.pressed.disconnect(_on_validate_pressed)
	if is_instance_valid(clear_button) and clear_button.pressed.is_connected(_on_clear_pressed):
		clear_button.pressed.disconnect(_on_clear_pressed)
	_initialized = false
#endregion

#region Graph Sync & Compilation
func load_graph_data(data: EcaGraphData) -> void:
	if not _initialized and not initialize():
		return
	_graph_data = data.duplicate_isolated() if data != null else EcaGraphData.new()
	_rebuild_visual_graph()
	_refresh_status()


func get_graph_data() -> EcaGraphData:
	_sync_positions_from_views()
	return _graph_data.duplicate_isolated()


func compile() -> EcaGraphCompiler.CompileResult:
	_sync_positions_from_views()
	var result: EcaGraphCompiler.CompileResult = EcaGraphCompiler.compile(_graph_data)
	_display_compile_result(result)
	return result


func _rebuild_visual_graph() -> void:
	graph_edit.clear_connections()
	for node_id: String in _node_views.keys():
		var view: EcaGraphNodeView = _node_views[node_id]
		if is_instance_valid(view):
			graph_edit.remove_child(view)
			view.queue_free()
	_node_views.clear()

	for node_def: EcaNodeDefinition in _graph_data.nodes:
		if node_def != null:
			_spawn_node_view(node_def)

	for conn: EcaGraphConnection in _graph_data.connections:
		_connect_visual_connection(conn)


func _connect_visual_connection(conn: EcaGraphConnection) -> void:
	if conn == null:
		return
	if not _node_views.has(conn.from_node_id) or not _node_views.has(conn.to_node_id):
		return
	if conn.from_port != EcaGraphConnection.PORT_INDEX_DEFAULT or conn.to_port != EcaGraphConnection.PORT_INDEX_DEFAULT:
		ProjectLog.warning(
			"EcaGraphWorkspace",
			"Skipped connection '%s' (%d) -> '%s' (%d): port index out of bounds" % [
				conn.from_node_id,
				conn.from_port,
				conn.to_node_id,
				conn.to_port,
			]
		)
		return
	graph_edit.connect_node(conn.from_node_id, conn.from_port, conn.to_node_id, conn.to_port)


func _spawn_node_view(node_def: EcaNodeDefinition) -> void:
	var view := EcaGraphNodeView.new()
	if not view.setup(node_def):
		view.queue_free()
		return
	view.definition_changed.connect(_on_node_definition_changed)
	view.delete_requested.connect(_on_single_node_delete_requested)
	view.dragged.connect(func(_from: Vector2, to_pos: Vector2) -> void:
		node_def.position_offset = to_pos
		graph_changed.emit()
	)
	graph_edit.add_child(view)
	_node_views[node_def.node_id] = view


func _sync_positions_from_views() -> void:
	for node_id: String in _node_views.keys():
		var view: EcaGraphNodeView = _node_views[node_id]
		if is_instance_valid(view) and view.definition != null:
			view.definition.position_offset = view.position_offset
#endregion

#region Menu & Graph Callbacks
func _populate_menu(
	menu_button: MenuButton,
	entries: Array[Dictionary],
	kind_list: Array[String],
	handler: Callable
) -> void:
	var popup: PopupMenu = menu_button.get_popup()
	popup.clear()
	kind_list.clear()
	for i: int in range(entries.size()):
		var entry: Dictionary = entries[i]
		kind_list.append(str(entry["kind"]))
		popup.add_item(str(entry["label"]), i)
	if not popup.id_pressed.is_connected(handler):
		popup.id_pressed.connect(handler)


func _on_add_event_id(id: int) -> void:
	if id >= 0 and id < _event_kinds.size():
		_add_new_node(_event_kinds[id], 40.0)


func _on_add_action_id(id: int) -> void:
	if id >= 0 and id < _action_kinds.size():
		_add_new_node(_action_kinds[id], 360.0)


func _on_add_condition_id(id: int) -> void:
	if id >= 0 and id < _condition_kinds.size():
		_add_new_node(_condition_kinds[id], 720.0)


func _add_new_node(kind: String, column_x: float) -> void:
	var category: EcaNodeDefinition.Category = EcaNodeCatalog.get_category_for_kind(kind)
	var node_id: String = _graph_data.generate_node_id(kind)
	var resource: Resource = EcaNodeCatalog.create_default_resource(kind, node_id)
	if resource == null:
		return
	var offset_y: float = 40.0 + float(_graph_data.nodes.size() % 5) * 44.0
	var spawn_pos: Vector2 = Vector2(column_x, offset_y) + graph_edit.scroll_offset * 0.15
	var node_def: EcaNodeDefinition = EcaNodeDefinition.create(node_id, category, kind, resource, spawn_pos)
	if not _graph_data.add_node(node_def):
		return
	_spawn_node_view(node_def)
	_refresh_status()
	graph_changed.emit()


func _on_connection_request(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	var reason: String = EcaGraphCompiler.can_connect(
		_graph_data,
		String(from_node),
		from_port,
		String(to_node),
		to_port
	)
	if not reason.is_empty():
		_set_status(reason, true)
		return
	if _graph_data.add_connection(String(from_node), from_port, String(to_node), to_port):
		graph_edit.connect_node(from_node, from_port, to_node, to_port)
		_refresh_status()
		graph_changed.emit()


func _on_disconnection_request(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	if _graph_data.remove_connection(String(from_node), from_port, String(to_node), to_port):
		graph_edit.disconnect_node(from_node, from_port, to_node, to_port)
		_refresh_status()
		graph_changed.emit()


func _on_delete_nodes_request(nodes: Array[StringName]) -> void:
	var removed_any: bool = false
	for node_name: StringName in nodes:
		if _remove_single_node(String(node_name)):
			removed_any = true
	if removed_any:
		_refresh_status()
		graph_changed.emit()


func _on_single_node_delete_requested(node_id: String) -> void:
	if _remove_single_node(node_id):
		_refresh_status()
		graph_changed.emit()


func _remove_single_node(node_id: String) -> bool:
	var removed: bool = _graph_data.remove_node(node_id)
	if not removed:
		return false
	graph_edit.clear_connections()
	if _node_views.has(node_id):
		var view: EcaGraphNodeView = _node_views[node_id]
		_node_views.erase(node_id)
		if is_instance_valid(view):
			graph_edit.remove_child(view)
			view.queue_free()
	for conn: EcaGraphConnection in _graph_data.connections:
		_connect_visual_connection(conn)
	return true


func _on_node_definition_changed(_node_id: String) -> void:
	_refresh_status()
	graph_changed.emit()


func _on_arrange_pressed() -> void:
	_sync_positions_from_views()
	EcaGraphCompiler.auto_layout(_graph_data)
	for node_def: EcaNodeDefinition in _graph_data.nodes:
		if node_def != null and _node_views.has(node_def.node_id):
			_node_views[node_def.node_id].position_offset = node_def.position_offset
	graph_changed.emit()


func _on_validate_pressed() -> void:
	compile()


func _on_clear_pressed() -> void:
	_graph_data.clear()
	_rebuild_visual_graph()
	_refresh_status()
	graph_changed.emit()
#endregion

#region Status
func _refresh_status() -> void:
	var result: EcaGraphCompiler.CompileResult = EcaGraphCompiler.compile(_graph_data)
	_display_compile_result(result)


func _display_compile_result(result: EcaGraphCompiler.CompileResult) -> void:
	if not result.is_valid():
		_set_status("Invalid: %s" % result.errors[0], true)
		return
	var warning_suffix: String = " (%d warning)" % result.warnings.size() if not result.warnings.is_empty() else ""
	_set_status("Graph OK · %d events · %d nodes%s" % [result.events.size(), _graph_data.nodes.size(), warning_suffix], false)


func _set_status(text: String, is_error: bool) -> void:
	if status_label == null:
		return
	status_label.text = text
	status_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.62, 0.56, 1.0) if is_error else Color(0.549, 0.878, 0.702, 1.0)
	)
#endregion
