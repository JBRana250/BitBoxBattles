class_name EcaGraphCompiler
extends RefCounted
## Validates and compiles EcaGraphData into isolated runtime Array[EcaEvent] definitions,
## and reconstructs EcaGraphData from existing FighterProfile.eca_events for editing.

#region Types
class CompileResult extends RefCounted:
	var events: Array[EcaEvent] = []
	var errors: PackedStringArray = PackedStringArray()
	var warnings: PackedStringArray = PackedStringArray()

	func is_valid() -> bool:
		return errors.is_empty()
#endregion

#region Connection Validation
static func can_connect(
	graph: EcaGraphData,
	from_node_id: String,
	from_port: int,
	to_node_id: String,
	to_port: int
) -> String:
	if graph == null:
		return "Graph data is null"
	if from_node_id == to_node_id:
		return "Cannot connect a node to itself"
	var from_node: EcaNodeDefinition = graph.find_node(from_node_id)
	var to_node: EcaNodeDefinition = graph.find_node(to_node_id)
	if from_node == null or to_node == null:
		return "Both connected nodes must exist"
	if from_port != to_port:
		return "Port types do not match"
	if from_node.category == EcaNodeDefinition.Category.EVENT:
		if to_node.category != EcaNodeDefinition.Category.ACTION or from_port != EcaGraphConnection.PORT_ACTION_FLOW:
			return "Events can only connect to Actions"
		if not graph.obtain_incoming_connections(to_node_id, EcaGraphConnection.PORT_ACTION_FLOW).is_empty():
			return "Action '%s' is already connected to an Event" % to_node_id
		return ""
	if from_node.category == EcaNodeDefinition.Category.ACTION:
		if to_node.category != EcaNodeDefinition.Category.CONDITION or from_port != EcaGraphConnection.PORT_CONDITION_GATE:
			return "Actions can only connect to Conditions"
		if not graph.obtain_incoming_connections(to_node_id, EcaGraphConnection.PORT_CONDITION_GATE).is_empty():
			return "Condition '%s' is already connected to an Action" % to_node_id
		return ""
	return "Conditions cannot output connections"
#endregion

#region Compilation
static func compile(graph: EcaGraphData) -> CompileResult:
	var result := CompileResult.new()
	if graph == null:
		result.errors.append("Graph data is null")
		return result

	var node_map: Dictionary[String, EcaNodeDefinition] = {}
	for node: EcaNodeDefinition in graph.nodes:
		if node == null:
			result.errors.append("Graph contains a null node definition")
			continue
		if node_map.has(node.node_id):
			result.errors.append("Duplicate node_id '%s'" % node.node_id)
			continue
		for err: String in node.validate():
			result.errors.append(err)
		node_map[node.node_id] = node

	var connected_targets: Dictionary[String, int] = {}
	for conn: EcaGraphConnection in graph.connections:
		if conn == null:
			result.errors.append("Graph contains a null connection")
			continue
		var from_node: EcaNodeDefinition = node_map.get(conn.from_node_id, null)
		var to_node: EcaNodeDefinition = node_map.get(conn.to_node_id, null)
		if from_node == null or to_node == null:
			result.errors.append("Connection references missing node '%s' -> '%s'" % [conn.from_node_id, conn.to_node_id])
			continue
		if conn.from_node_id == conn.to_node_id:
			result.errors.append("Self-connection on node '%s' is not allowed" % conn.from_node_id)
			continue
		var valid_edge: bool = (
			(
				from_node.category == EcaNodeDefinition.Category.EVENT
				and to_node.category == EcaNodeDefinition.Category.ACTION
				and conn.from_port == EcaGraphConnection.PORT_ACTION_FLOW
				and conn.to_port == EcaGraphConnection.PORT_ACTION_FLOW
			)
			or (
				from_node.category == EcaNodeDefinition.Category.ACTION
				and to_node.category == EcaNodeDefinition.Category.CONDITION
				and conn.from_port == EcaGraphConnection.PORT_CONDITION_GATE
				and conn.to_port == EcaGraphConnection.PORT_CONDITION_GATE
			)
		)
		if not valid_edge:
			result.errors.append("Invalid connection from '%s' (port %d) to '%s' (port %d)" % [
				conn.from_node_id,
				conn.from_port,
				conn.to_node_id,
				conn.to_port,
			])
			continue
		var prev_count: int = connected_targets.get(conn.to_node_id, 0)
		connected_targets[conn.to_node_id] = prev_count + 1
		if prev_count >= 1:
			result.errors.append("Node '%s' has multiple parent connections (duplicate the node instead)" % conn.to_node_id)

	var event_nodes: Array[EcaNodeDefinition] = []
	for node: EcaNodeDefinition in node_map.values():
		if node.category == EcaNodeDefinition.Category.EVENT:
			event_nodes.append(node)
		elif not connected_targets.has(node.node_id):
			result.warnings.append("Unconnected node '%s' is ignored on compile" % node.node_id)

	_sort_nodes_by_position(event_nodes)
	for event_node: EcaNodeDefinition in event_nodes:
		var source_event: EcaEvent = event_node.eca_resource as EcaEvent
		if source_event == null:
			continue
		var compiled_event: EcaEvent = source_event.duplicate(true) as EcaEvent
		var compiled_actions: Array[EcaAction] = []
		var action_nodes: Array[EcaNodeDefinition] = _collect_child_nodes(
			graph,
			node_map,
			event_node.node_id,
			EcaGraphConnection.PORT_ACTION_FLOW,
			EcaNodeDefinition.Category.ACTION
		)
		_sort_nodes_by_position(action_nodes)

		for action_node: EcaNodeDefinition in action_nodes:
			var source_action: EcaAction = action_node.eca_resource as EcaAction
			if source_action == null:
				continue
			var compiled_action: EcaAction = source_action.duplicate(true) as EcaAction
			var compiled_conditions: Array[EcaCondition] = []
			var cond_nodes: Array[EcaNodeDefinition] = _collect_child_nodes(
				graph,
				node_map,
				action_node.node_id,
				EcaGraphConnection.PORT_CONDITION_GATE,
				EcaNodeDefinition.Category.CONDITION
			)
			_sort_nodes_by_position(cond_nodes)

			for cond_node: EcaNodeDefinition in cond_nodes:
				var source_cond: EcaCondition = cond_node.eca_resource as EcaCondition
				if source_cond == null:
					continue
				compiled_conditions.append(source_cond.duplicate(true) as EcaCondition)

			compiled_action.conditions = compiled_conditions
			compiled_actions.append(compiled_action)

		compiled_event.actions = compiled_actions
		result.events.append(compiled_event)

	var runtime_errors: PackedStringArray = EcaEventValidator.validate_all(result.events)
	for err: String in runtime_errors:
		result.errors.append(err)
	return result


static func _collect_child_nodes(
	graph: EcaGraphData,
	node_map: Dictionary[String, EcaNodeDefinition],
	parent_id: String,
	port: int,
	expected_category: EcaNodeDefinition.Category
) -> Array[EcaNodeDefinition]:
	var children: Array[EcaNodeDefinition] = []
	for conn: EcaGraphConnection in graph.obtain_outgoing_connections(parent_id, port):
		var target: EcaNodeDefinition = node_map.get(conn.to_node_id, null)
		if target != null and target.category == expected_category:
			children.append(target)
	return children


static func _sort_nodes_by_position(nodes: Array[EcaNodeDefinition]) -> void:
	nodes.sort_custom(func(a: EcaNodeDefinition, b: EcaNodeDefinition) -> bool:
		if not is_equal_approx(a.position_offset.y, b.position_offset.y):
			return a.position_offset.y < b.position_offset.y
		if not is_equal_approx(a.position_offset.x, b.position_offset.x):
			return a.position_offset.x < b.position_offset.x
		return a.node_id < b.node_id
	)
#endregion

#region Decompilation & Auto-Layout
static func from_events(events: Array[EcaEvent]) -> EcaGraphData:
	var graph := EcaGraphData.new()
	for event_index: int in range(events.size()):
		var ev: EcaEvent = events[event_index]
		if ev == null:
			continue
		var ev_kind: String = EcaNodeCatalog.infer_kind(ev)
		if ev_kind.is_empty():
			ProjectLog.warning("EcaGraphCompiler", "Skipped unrecognized event at index %d" % event_index)
			continue
		var ev_copy: EcaEvent = ev.duplicate(true) as EcaEvent
		ev_copy.actions = []
		var ev_id: String = graph.generate_node_id(ev_kind)
		graph.add_node(EcaNodeDefinition.create(ev_id, EcaNodeDefinition.Category.EVENT, ev_kind, ev_copy))

		for action_index: int in range(ev.actions.size()):
			var act: EcaAction = ev.actions[action_index]
			if act == null:
				continue
			var act_kind: String = EcaNodeCatalog.infer_kind(act)
			if act_kind.is_empty():
				ProjectLog.warning("EcaGraphCompiler", "Skipped unrecognized action '%s'" % act.action_id)
				continue
			var act_copy: EcaAction = act.duplicate(true) as EcaAction
			act_copy.conditions = []
			var act_id: String = graph.generate_node_id(act_kind)
			graph.add_node(EcaNodeDefinition.create(act_id, EcaNodeDefinition.Category.ACTION, act_kind, act_copy))
			graph.add_connection(ev_id, EcaGraphConnection.PORT_ACTION_FLOW, act_id, EcaGraphConnection.PORT_ACTION_FLOW)

			for cond_index: int in range(act.conditions.size()):
				var cond: EcaCondition = act.conditions[cond_index]
				if cond == null:
					continue
				var cond_kind: String = EcaNodeCatalog.infer_kind(cond)
				if cond_kind.is_empty():
					ProjectLog.warning("EcaGraphCompiler", "Skipped unrecognized condition at index %d" % cond_index)
					continue
				var cond_copy: EcaCondition = cond.duplicate(true) as EcaCondition
				var cond_id: String = graph.generate_node_id(cond_kind)
				graph.add_node(EcaNodeDefinition.create(cond_id, EcaNodeDefinition.Category.CONDITION, cond_kind, cond_copy))
				graph.add_connection(act_id, EcaGraphConnection.PORT_CONDITION_GATE, cond_id, EcaGraphConnection.PORT_CONDITION_GATE)

	auto_layout(graph)
	return graph


static func auto_layout(graph: EcaGraphData) -> void:
	if graph == null:
		return
	var event_y: float = 40.0
	var placed: Dictionary[String, bool] = {}

	var events: Array[EcaNodeDefinition] = []
	for node: EcaNodeDefinition in graph.nodes:
		if node != null and node.category == EcaNodeDefinition.Category.EVENT:
			events.append(node)
	_sort_nodes_by_position(events)

	for ev_node: EcaNodeDefinition in events:
		var action_conns: Array[EcaGraphConnection] = graph.obtain_outgoing_connections(
			ev_node.node_id,
			EcaGraphConnection.PORT_ACTION_FLOW
		)
		var action_y: float = event_y
		var branch_bottom: float = event_y + 180.0
		for act_conn: EcaGraphConnection in action_conns:
			var act_node: EcaNodeDefinition = graph.find_node(act_conn.to_node_id)
			if act_node == null or placed.has(act_node.node_id):
				continue
			placed[act_node.node_id] = true
			act_node.position_offset = Vector2(360.0, action_y)

			var cond_conns: Array[EcaGraphConnection] = graph.obtain_outgoing_connections(
				act_node.node_id,
				EcaGraphConnection.PORT_CONDITION_GATE
			)
			var cond_y: float = action_y
			for cond_conn: EcaGraphConnection in cond_conns:
				var cond_node: EcaNodeDefinition = graph.find_node(cond_conn.to_node_id)
				if cond_node == null or placed.has(cond_node.node_id):
					continue
				placed[cond_node.node_id] = true
				cond_node.position_offset = Vector2(720.0, cond_y)
				cond_y += 155.0

			action_y = maxf(action_y + 185.0, cond_y + 20.0)
			branch_bottom = maxf(branch_bottom, action_y)

		ev_node.position_offset = Vector2(40.0, event_y)
		placed[ev_node.node_id] = true
		event_y = branch_bottom + 36.0

	var stray_y: float = event_y + 20.0
	for node: EcaNodeDefinition in graph.nodes:
		if node == null or placed.has(node.node_id):
			continue
		var col_x: float = 40.0
		if node.category == EcaNodeDefinition.Category.ACTION:
			col_x = 360.0
		elif node.category == EcaNodeDefinition.Category.CONDITION:
			col_x = 720.0
		node.position_offset = Vector2(col_x, stray_y)
		stray_y += 165.0
#endregion
