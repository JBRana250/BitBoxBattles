class_name EcaGraphJsonSerializer
extends RefCounted
## Serializes and reconstructs Fighter Creator EcaGraphData layouts as versioned JSON.
## Validates format version, node categories, embedded ECA resources and connection endpoints.

#region Constants
const FORMAT_VERSION: int = 1
#endregion

#region Types
class LoadResult extends RefCounted:
	var graph: EcaGraphData
	var errors: PackedStringArray = PackedStringArray()

	func is_valid() -> bool:
		return graph != null and errors.is_empty()
#endregion

#region Serialization
static func to_dict(graph: EcaGraphData) -> Dictionary:
	var nodes_payload: Array[Dictionary] = []
	var connections_payload: Array[Dictionary] = []
	if graph != null:
		for node: EcaNodeDefinition in graph.nodes:
			if node == null:
				continue
			var resource_dict: Dictionary = {}
			if node.eca_resource is EcaEvent:
				resource_dict = EcaJsonSerializer.event_to_dict(node.eca_resource as EcaEvent)
			elif node.eca_resource is EcaAction:
				resource_dict = EcaJsonSerializer.action_to_dict(node.eca_resource as EcaAction)
			elif node.eca_resource is EcaCondition:
				resource_dict = EcaJsonSerializer.condition_to_dict(node.eca_resource as EcaCondition)
			nodes_payload.append({
				"node_id": node.node_id,
				"category": _category_to_string(node.category),
				"kind": node.kind,
				"position_offset": EcaJsonSerializer.vector2_to_dict(node.position_offset),
				"eca_resource": resource_dict,
			})
		for conn: EcaGraphConnection in graph.connections:
			if conn == null:
				continue
			connections_payload.append({
				"from_node_id": conn.from_node_id,
				"from_port": conn.from_port,
				"to_node_id": conn.to_node_id,
				"to_port": conn.to_port,
			})
	return {
		"format_version": FORMAT_VERSION,
		"nodes": nodes_payload,
		"connections": connections_payload,
	}


static func to_json_string(graph: EcaGraphData) -> String:
	return JSON.stringify(to_dict(graph), "\t")
#endregion

#region Deserialization
static func from_json_string(json_text: String) -> LoadResult:
	var result := LoadResult.new()
	var json := JSON.new()
	var parse_err: Error = json.parse(json_text)
	if parse_err != OK:
		result.errors.append("Invalid graph JSON (line %d): %s" % [json.get_error_line(), json.get_error_message()])
		return result
	if not (json.data is Dictionary):
		result.errors.append("Graph JSON root must be an object")
		return result
	return from_dict(json.data as Dictionary)


static func from_dict(data: Dictionary) -> LoadResult:
	var result := LoadResult.new()
	var raw_version: Variant = data.get("format_version", null)
	if not (raw_version is int or raw_version is float):
		result.errors.append("Graph format_version is missing or invalid")
		return result
	var version: int = int(raw_version)
	if version != FORMAT_VERSION:
		result.errors.append("Unsupported graph format_version %d (expected %d)" % [version, FORMAT_VERSION])
		return result

	if not (data.get("nodes", null) is Array):
		result.errors.append("Graph 'nodes' must be an array")
		return result
	if not (data.get("connections", null) is Array):
		result.errors.append("Graph 'connections' must be an array")
		return result

	var graph := EcaGraphData.new()
	graph.format_version = version

	var raw_nodes: Array = data["nodes"] as Array
	for i: int in range(raw_nodes.size()):
		if not (raw_nodes[i] is Dictionary):
			result.errors.append("nodes[%d] must be an object" % i)
			continue
		var node_dict: Dictionary = raw_nodes[i] as Dictionary
		var node_id: String = str(node_dict.get("node_id", "")).strip_edges()
		var kind: String = str(node_dict.get("kind", "")).strip_edges()
		var cat_int: int = _string_to_category(str(node_dict.get("category", "")))
		if node_id.is_empty() or kind.is_empty() or cat_int < 0:
			result.errors.append("nodes[%d] has invalid node_id, kind, or category" % i)
			continue

		var pos_offset: Vector2 = Vector2.ZERO
		var raw_pos: Variant = node_dict.get("position_offset", null)
		if raw_pos is Dictionary:
			var pos_dict: Dictionary = raw_pos as Dictionary
			if (pos_dict.get("x", 0.0) is int or pos_dict.get("x", 0.0) is float) and (pos_dict.get("y", 0.0) is int or pos_dict.get("y", 0.0) is float):
				pos_offset = Vector2(float(pos_dict.get("x", 0.0)), float(pos_dict.get("y", 0.0)))

		var raw_res: Variant = node_dict.get("eca_resource", null)
		if not (raw_res is Dictionary):
			result.errors.append("nodes[%d] is missing eca_resource object" % i)
			continue
		var category: EcaNodeDefinition.Category = cat_int as EcaNodeDefinition.Category
		var decode_res: EcaJsonSerializer.DecodeResult = _decode_node_resource(category, raw_res as Dictionary)
		if not decode_res.is_valid() or decode_res.resource == null:
			result.errors.append("nodes[%d]: %s" % [i, "; ".join(decode_res.errors)])
			continue

		var node_def: EcaNodeDefinition = EcaNodeDefinition.create(node_id, category, kind, decode_res.resource, pos_offset)
		if not graph.add_node(node_def):
			result.errors.append("Duplicate node_id '%s'" % node_id)

	var raw_conns: Array = data["connections"] as Array
	for i: int in range(raw_conns.size()):
		if not (raw_conns[i] is Dictionary):
			result.errors.append("connections[%d] must be an object" % i)
			continue
		var c: Dictionary = raw_conns[i] as Dictionary
		var from_id: String = str(c.get("from_node_id", ""))
		var to_id: String = str(c.get("to_node_id", ""))
		var from_port: int = int(c.get("from_port", 0))
		var to_port: int = int(c.get("to_port", 0))
		if not graph.add_connection(from_id, from_port, to_id, to_port):
			result.errors.append("connections[%d] references missing, duplicate, or self node ('%s' -> '%s')" % [i, from_id, to_id])

	if result.errors.is_empty():
		result.graph = graph
	return result


static func _decode_node_resource(category: EcaNodeDefinition.Category, data: Dictionary) -> EcaJsonSerializer.DecodeResult:
	match category:
		EcaNodeDefinition.Category.EVENT:
			return EcaJsonSerializer.event_from_dict(data, false)
		EcaNodeDefinition.Category.ACTION:
			return EcaJsonSerializer.action_from_dict(data)
		EcaNodeDefinition.Category.CONDITION:
			return EcaJsonSerializer.condition_from_dict(data)
	var err_res := EcaJsonSerializer.DecodeResult.new()
	err_res.errors.append("unknown node category")
	return err_res


static func _category_to_string(category: EcaNodeDefinition.Category) -> String:
	match category:
		EcaNodeDefinition.Category.EVENT:
			return "event"
		EcaNodeDefinition.Category.ACTION:
			return "action"
		EcaNodeDefinition.Category.CONDITION:
			return "condition"
	return "event"


static func _string_to_category(raw: String) -> int:
	match raw.strip_edges().to_lower():
		"event":
			return EcaNodeDefinition.Category.EVENT
		"action":
			return EcaNodeDefinition.Category.ACTION
		"condition":
			return EcaNodeDefinition.Category.CONDITION
	return -1
#endregion
