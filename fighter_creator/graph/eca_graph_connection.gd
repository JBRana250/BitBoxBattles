class_name EcaGraphConnection
extends Resource
## Pure data model representing one directed connection between two ECA graph nodes.
## Port index 0 is the single left/right slot port; port types distinguish Action Flow (0) from Condition Gate (1).

#region Constants
const PORT_INDEX_DEFAULT: int = 0
const PORT_TYPE_ACTION_FLOW: int = 0
const PORT_TYPE_CONDITION_GATE: int = 1
#endregion

#region Properties
@export var from_node_id: String = ""
@export var from_port: int = 0
@export var to_node_id: String = ""
@export var to_port: int = 0
#endregion

#region Creation & Helpers
static func create(
	p_from_node_id: String,
	p_from_port: int,
	p_to_node_id: String,
	p_to_port: int
) -> EcaGraphConnection:
	var conn := EcaGraphConnection.new()
	conn.from_node_id = p_from_node_id
	conn.from_port = p_from_port
	conn.to_node_id = p_to_node_id
	conn.to_port = p_to_port
	return conn


func matches(
	p_from_node_id: String,
	p_from_port: int,
	p_to_node_id: String,
	p_to_port: int
) -> bool:
	return (
		from_node_id == p_from_node_id
		and from_port == p_from_port
		and to_node_id == p_to_node_id
		and to_port == p_to_port
	)


func duplicate_isolated() -> EcaGraphConnection:
	return EcaGraphConnection.create(from_node_id, from_port, to_node_id, to_port)
#endregion
