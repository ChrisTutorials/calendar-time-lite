class_name DateChangeSpawner
extends DateChangeRandomizer
## Creates instance one options child node
## on date change

## Maps each candidate scene to its relative spawn weight.
@export var options_weights : Dictionary[PackedScene, float]


## Runs the spawn logic when the calendar reaches a new date.
func act(p_new : GameDate) -> void:
	var selection = get_random_selection(options_weights)
	spawn(selection)


## Instantiates the given scene as the date-change spawn result.
func spawn(p_scene : Variant) -> void:
	if not p_scene is PackedScene:
		CalendarTimeLogger.error("DateChangeSpawner", "Selection must be a PackedScene before spawning. Node: %s Selection: %s" % [get_path(), p_scene])
		return
	var instance = p_scene.instantiate()
	if not is_instance_valid(instance):
		CalendarTimeLogger.error("DateChangeSpawner", "PackedScene failed to instantiate. Node: %s Scene: %s" % [get_path(), p_scene])
		return
	if _node_has_property(instance, &"clock"):
		instance.set(&"clock", clock)
	add_child(instance)


func _node_has_property(p_node : Object, p_property : StringName) -> bool:
	for property in p_node.get_property_list():
		if property.get("name") == String(p_property):
			return true
	return false
