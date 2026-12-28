class_name EcaNodeDefinition
extends Resource
## Pure data model representing one node inside the Fighter Creator ECA graph.
## Stores node identity, canvas offset, catalog kind and the underlying ECA resource.

#region Types
enum Category {
	EVENT = 0,
	ACTION = 1,
	CONDITION = 2,
}
#endregion

#region Properties
@export var node_id: String = ""
@export var category: Category = Category.EVENT
@export var kind: String = ""
@export var position_offset: Vector2 = Vector2.ZERO
@export var eca_resource: Resource
#endregion

#region Creation & Isolation
static func create(
	p_node_id: String,
	p_category: Category,
	p_kind: String,
	p_resource: Resource,
	p_position: Vector2 = Vector2.ZERO
) -> EcaNodeDefinition:
	var node := EcaNodeDefinition.new()
	node.node_id = p_node_id
	node.category = p_category
	node.kind = p_kind
	node.eca_resource = p_resource
	node.position_offset = p_position
	return node


func duplicate_isolated() -> EcaNodeDefinition:
	var copy := EcaNodeDefinition.new()
	copy.node_id = node_id
	copy.category = category
	copy.kind = kind
	copy.position_offset = position_offset
	if eca_resource != null:
		copy.eca_resource = eca_resource.duplicate(true)
	return copy


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if node_id.strip_edges().is_empty():
		errors.append("node_id must not be empty")
	if kind.strip_edges().is_empty():
		errors.append("node '%s' kind must not be empty" % node_id)
	if eca_resource == null:
		errors.append("node '%s' is missing its ECA resource" % node_id)
		return errors
	match category:
		Category.EVENT:
			if not (eca_resource is EcaEvent):
				errors.append("node '%s' expected EcaEvent resource" % node_id)
		Category.ACTION:
			if not (eca_resource is EcaAction):
				errors.append("node '%s' expected EcaAction resource" % node_id)
		Category.CONDITION:
			if not (eca_resource is EcaCondition):
				errors.append("node '%s' expected EcaCondition resource" % node_id)
	return errors
#endregion
