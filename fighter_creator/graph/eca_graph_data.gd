class_name EcaGraphData
extends Resource
## Serializable Fighter Creator graph model kept strictly separate from visual GraphNodes.
## Manages node definitions, typed connections and unique node ID allocation.

#region Properties
@export var format_version: int = 1
@export var nodes: Array[EcaNodeDefinition] = []
@export var connections: Array[EcaGraphConnection] = []
#endregion

#region Node Operations
func add_node(node: EcaNodeDefinition) -> bool:
	if node == null or node.node_id.strip_edges().is_empty():
		return false
	if find_node(node.node_id) != null:
		return false
	nodes.append(node)
	return true


func remove_node(node_id: String) -> bool:
	var removed: bool = false
	for i: int in range(nodes.size() - 1, -1, -1):
		if nodes[i] != null and nodes[i].node_id == node_id:
			nodes.remove_at(i)
			removed = true
	if removed:
		for i: int in range(connections.size() - 1, -1, -1):
			var conn: EcaGraphConnection = connections[i]
			if conn == null or conn.from_node_id == node_id or conn.to_node_id == node_id:
				connections.remove_at(i)
	return removed


func find_node(node_id: String) -> EcaNodeDefinition:
	for node: EcaNodeDefinition in nodes:
		if node != null and node.node_id == node_id:
			return node
	return null


func generate_node_id(prefix: String) -> String:
	var clean_prefix: String = prefix.strip_edges().to_lower().replace(" ", "_")
	if clean_prefix.is_empty():
		clean_prefix = "node"
	var index: int = 1
	while find_node("%s_%d" % [clean_prefix, index]) != null:
		index += 1
	return "%s_%d" % [clean_prefix, index]


func clear() -> void:
	nodes.clear()
	connections.clear()
#endregion

#region Connection Operations
func has_connection(
	from_node_id: String,
	from_port: int,
	to_node_id: String,
	to_port: int
) -> bool:
	for conn: EcaGraphConnection in connections:
		if conn != null and conn.matches(from_node_id, from_port, to_node_id, to_port):
			return true
	return false


func add_connection(
	from_node_id: String,
	from_port: int,
	to_node_id: String,
	to_port: int
) -> bool:
	if from_node_id == to_node_id:
		return false
	if find_node(from_node_id) == null or find_node(to_node_id) == null:
		return false
	if has_connection(from_node_id, from_port, to_node_id, to_port):
		return false
	connections.append(EcaGraphConnection.create(from_node_id, from_port, to_node_id, to_port))
	return true


func remove_connection(
	from_node_id: String,
	from_port: int,
	to_node_id: String,
	to_port: int
) -> bool:
	for i: int in range(connections.size() - 1, -1, -1):
		var conn: EcaGraphConnection = connections[i]
		if conn != null and conn.matches(from_node_id, from_port, to_node_id, to_port):
			connections.remove_at(i)
			return true
	return false


func obtain_outgoing_connections(from_node_id: String, from_port: int = -1) -> Array[EcaGraphConnection]:
	var result: Array[EcaGraphConnection] = []
	for conn: EcaGraphConnection in connections:
		if conn == null or conn.from_node_id != from_node_id:
			continue
		if from_port >= 0 and conn.from_port != from_port:
			continue
		result.append(conn)
	return result


func obtain_incoming_connections(to_node_id: String, to_port: int = -1) -> Array[EcaGraphConnection]:
	var result: Array[EcaGraphConnection] = []
	for conn: EcaGraphConnection in connections:
		if conn == null or conn.to_node_id != to_node_id:
			continue
		if to_port >= 0 and conn.to_port != to_port:
			continue
		result.append(conn)
	return result


func duplicate_isolated() -> EcaGraphData:
	var copy := EcaGraphData.new()
	copy.format_version = format_version
	for node: EcaNodeDefinition in nodes:
		if node != null:
			copy.nodes.append(node.duplicate_isolated())
	for conn: EcaGraphConnection in connections:
		if conn != null:
			copy.connections.append(conn.duplicate_isolated())
	return copy
#endregion
