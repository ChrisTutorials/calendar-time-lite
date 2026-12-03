class_name AgeSceneReplacement
extends Node
## Replaces a target node with an instance of a PackedScene at an age threshold.
const AgeSignalBus := preload("res://addons/calendar_time/ageing/age_signal_bus.gd")

## Emitted after an aged node is swapped for its replacement scene instance.
signal replacement_created(replacement: Node, target_being_freed: Node)

## AgeState context. Defaults to the parent node when unset.
@export var age_component : AgeComponent

## Filesystem path to the scene that replaces the target at its age threshold.
@export_file var replacement_scene_path: String:
	set(value):
		if replacement_scene_path == value:
			return
		replacement_scene_path = value
		replacement_scene = load(replacement_scene_path)

## Path to the node replaced when its age threshold is crossed.
@export var target_path: NodePath
## Age value at which the target node is swapped for the replacement scene.
@export var age_threshold: float = 10.0

## Packed scene loaded from the replacement path and instantiated on crossing.
var replacement_scene: PackedScene
var _replaced := false

var _pending_target: Node = null
var _pending_replacement: Node = null
var _signal_bus : AgeSignalBus

func _ready():
	if age_component == null:
		age_component = get_parent()

	if age_component == null:
		CalendarTimeLogger.error("AgeSceneReplacement", "AgeComponent must be set in the Inspector or be the parent node.")
		return

	# _ready order is not guaranteed (children can fire before the parent), so
	# connect to `age_state_changed` and pull `_signal_bus` lazily.
	age_component.age_state_changed.connect(_on_age_state_changed)

	if age_component.age_state:
		_connect_signals(age_component.age_state)

## Resolves the per-component signal bus on demand, so nodes bound to
## different clocks never share bus state.
func _resolve_signal_bus() -> AgeSignalBus:
	if age_component == null:
		CalendarTimeLogger.error("AgeSceneReplacement", "age_component must be set before resolving the age signal bus.")
		return null
	return age_component.get_age_signal_bus()

func _exit_tree() -> void:
	if age_component != null and age_component.age_state_changed.is_connected(_on_age_state_changed):
		age_component.age_state_changed.disconnect(_on_age_state_changed)
	if _signal_bus != null and _signal_bus.age_progressed.is_connected(_on_state_age_progressed):
		_signal_bus.age_progressed.disconnect(_on_state_age_progressed)

## True once the replacement is possible and p_current_age has crossed the threshold.
func is_ready_to_replace(p_caller: Node, p_current_age: float) -> bool:
	if _replaced:
		return false
	if p_current_age < age_threshold:
		return false
	return validate(p_caller)

## Instantiates the replacement without adding it to the scene yet.
func start(p_caller: Node) -> Node:
	var target: Node = p_caller.get_node(target_path)
	if not is_instance_valid(target):
		CalendarTimeLogger.error("AgeSceneReplacement", "Invalid target for replacement.")
		return null

	var instance := replacement_scene.instantiate()
	assert(instance != null, "Failed to instantiate replacement scene from: %s" % replacement_scene_path)

	_pending_target = target
	_pending_replacement = instance
	return instance

## Adds the replacement to the scene and frees the target. Removes the target
## first so the replacement can take its name without sibling collision.
func finish() -> void:
	if not is_instance_valid(_pending_target) or not is_instance_valid(_pending_replacement):
		CalendarTimeLogger.error("AgeSceneReplacement", "Cannot finish replacement; one or both nodes are invalid.")
		_replaced = true
		_pending_target = null
		_pending_replacement = null
		return

	var target := _pending_target
	var replacement := _pending_replacement
	var parent := target.get_parent()
	var target_name := target.name
	var target_owner := target.get_owner()
	# Capture the sibling index so the replacement restores it; add_child
	# always appends and would otherwise change UI/2D draw order.
	var target_index := target.get_index()

	# Remove the target first so the replacement can take its name without
	# sibling collision. The target is freed at the end.
	parent.remove_child(target)
	replacement.name = target_name
	parent.add_child(replacement)
	parent.move_child(replacement, target_index)
	replacement.owner = target_owner

	_copy_transform_values(target, replacement)

	replacement_created.emit(replacement, target)
	target.queue_free()

	_replaced = true
	_pending_target = null
	_pending_replacement = null

## Validates whether this resource is ready to replace a target from the caller context.
func validate(p_caller: Node) -> bool:
	var issues: Array[String] = []

	if not is_instance_valid(replacement_scene):
		issues.append("Replacement scene is not loaded or invalid. Check 'replacement_scene_path' or ensure 'replacement_scene' is set.")

	var target: Node = p_caller.get_node(target_path)
	if not target:
		issues.append("Target node not found at path '%s' relative to caller '%s'." % [str(target_path), p_caller.name])
	elif not is_instance_valid(target):
		issues.append("Target node at path '%s' is invalid (possibly freed)." % str(target_path))

	for issue in issues:
		CalendarTimeLogger.error("AgeSceneReplacement", issue)

	return issues.is_empty()

## Copies age component data from the outgoing node onto the incoming replacement.
func transfer_age_data(p_target_root: Node, p_minus_to_current: float) -> void:
	var age_components = p_target_root.find_children("", "AgeComponent", true, false)

	if age_components.size() > 0:
		var target : AgeComponent = age_components[0]
		age_component.transfer_state(target, p_minus_to_current)
	else:
		CalendarTimeLogger.warn("AgeSceneReplacement", "Trying to transfer age target to %s but found no AgeComponents" % p_target_root)

## Copies position, rotation, and scale when source and target belong to a
## compatible family (Node2D, Node3D, or Control). Exact class equality is not
## required, e.g. CharacterBody2D to Node2D works. Returns true if copied.
func _copy_transform_values(p_source: Node, p_target: Node) -> bool:
	if p_source is Node2D:
		if not (p_target is Node2D):
			return false
		p_target.position = p_source.position
		p_target.rotation = p_source.rotation
		p_target.scale = p_source.scale
		return true
	if p_source is Node3D:
		if not (p_target is Node3D):
			return false
		p_target.position = p_source.position
		p_target.rotation = p_source.rotation
		p_target.scale = p_source.scale
		return true
	if p_source is Control:
		if not (p_target is Control):
			return false
		p_target.position = p_source.position
		p_target.rotation = p_source.rotation
		p_target.scale = p_source.scale
		return true
	return false

func _on_state_age_progressed(_state : AgeState, _p_current: float, _p_change: float) -> void:
	# Wake from the registry bus, but evaluate the threshold against the
	# component-local stage age: a fresh StageTwo must dwell its own threshold
	# instead of skipping because the world AgeState is already large. The
	# _replaced guard prevents re-entrant swaps within one tick.
	if _replaced:
		return
	var local_current_age : float = age_component.age_state.current
	if is_ready_to_replace(self, local_current_age):
		var new_scene_root: Node = start(self)
		if new_scene_root == null:
			return
		_replaced = true
		var carried_current_age : float = max(0.0, local_current_age - age_threshold)
		transfer_age_data(new_scene_root, carried_current_age)
		finish()

func _on_age_state_changed(new : AgeState, old : AgeState) -> void:
	if new == old:
		return

	if old && _signal_bus != null && _signal_bus.age_progressed.is_connected(_on_state_age_progressed):
		_signal_bus.age_progressed.disconnect(_on_state_age_progressed)

	if new:
		_connect_signals(new)

func _connect_signals(p_state : AgeState) -> void:
	_signal_bus = _resolve_signal_bus()
	if p_state != null && _signal_bus != null && not _signal_bus.age_progressed.is_connected(_on_state_age_progressed):
		_signal_bus.age_progressed.connect(_on_state_age_progressed)
