## After the ageing component's age_state increased a number of times,
## call add(int) on a target node and/or resource
## to add some value to those targets
class_name AddWhenAged
extends Node

## Context for the AgeState. Can set path in inspector or defaults to parent node.

## `AgeSignalBus` is preloaded here to subscribe this node to age events.
const AgeSignalBus := preload("res://addons/calendar_time/ageing/age_signal_bus.gd")

## Age component whose transition into an aged stage triggers the added node.
@export var age_component : AgeComponent

var _signal_bus : AgeSignalBus

func _disconnect_from_age_state(state : AgeState) -> void:
	if state != null && _signal_bus != null && _signal_bus.age_reached.is_connected(_on_age_reached):
		_signal_bus.age_reached.disconnect(_on_age_reached)

## Connects the age_reached signal for this component's state.
func _connect_to_age_state(state : AgeState) -> void:
	_signal_bus = _resolve_signal_bus()
	if state != null && _signal_bus != null && not _signal_bus.age_reached.is_connected(_on_age_reached):
		_signal_bus.age_reached.connect(_on_age_reached)
		last_update_age = state.current

## Resolve the per-component registry's signal bus on demand (per-clock
## via the component's clock). Defers resolution when _ready ordering
## fires this node before its parent AgeComponent has resolved.
func _resolve_signal_bus() -> AgeSignalBus:
	if age_component == null:
		CalendarTimeLogger.error("AddWhenAged", "age_component must be set before resolving the age signal bus.")
		return null
	return age_component.get_age_signal_bus()

## The receipient of add(amount : float) function calls
## It must implement some version of add(amount : float)
@export var target_node : Node

## Target that is a resource instead of a node.
## The receipient must implement add(amount : float)
@export var target_age_state_resource : Resource

## Add this value to the target_node and / or target_age_state_resource when the period
## elapses
@export var age_amount : float = 1.0

## Number of age increases that must occur between add calls
@export var period : int = 1

## The last age_state that this component used to calculate adds
var last_update_age : float = 0.0

## Number of adds this component has performed
var total_adds = 0

func _init(
	p_age_component : AgeComponent = null, 
	p_target_node : Node = null,		p_amount : float = 1.0, 
		p_period : int = 1):
		age_component = p_age_component
		target_node = p_target_node
		age_amount = p_amount
		period = p_period
		
func _ready() -> void:
	if age_component == null:
		age_component = get_parent()

	if age_component == null:
		CalendarTimeLogger.error("AddWhenAged", "AgeComponent must be set in the Inspector or be the parent node.")
		return

	# Defer registry/signal-bus resolution to `_connect_to_age_state`
	# (called when `age_state_changed` fires or the component already has a
	# state). _ready ordering isn't guaranteed for child → parent.
	age_component.age_state_changed.connect(_on_age_state_changed)
	if age_component.age_state:
		_connect_to_age_state(age_component.age_state)

func _exit_tree() -> void:
	if age_component:
		if age_component.age_state_changed.is_connected(_on_age_state_changed):
			age_component.age_state_changed.disconnect(_on_age_state_changed)
		_disconnect_from_age_state(age_component.age_state)

func _on_age_reached(state : AgeState, total : float) -> void:
	# Yield timers are scoped to this component's carried/local stage age.
	# The shared registry bus also emits the AgeService world/main state's
	# thresholds; reacting to those would backfill yield when a crop enters a
	# final stage after world age is already high.
	if age_component == null or state != age_component.age_state:
		return
	handle_total_age_progressed(total)

## Calculates how many adds the age_state change since last call requires.
## Returns how many times add() ran on the target_node.
func handle_total_age_progressed(total_age : float) -> int:
	if process_mode == PROCESS_MODE_DISABLED:
		return 0
		
	var target_node_set = _can_add_to_target(target_node, "target_node")
	var target_resource_set = _can_add_to_target(target_age_state_resource, "target_age_state_resource")
	
	if not target_node_set && not target_resource_set:
		CalendarTimeLogger.error("AddWhenAged", "No targets set. Returning 0 for no adds completed")
		return 0
	
	var ages_since_update = total_age - last_update_age

	# Guard: period must be finite and strictly positive. Zero → division by
	# zero; negative → last_update_age moves the wrong way and consumes
	# progression without corresponding adds.
	if not is_finite(period) or period <= 0:
		CalendarTimeLogger.error("AddWhenAged", "AddWhenAged has invalid period (%s); skipping adds." % period)
		return 0

	var times_to_add = int(ages_since_update / period)
	var num_times_added = 0
	
	for i in times_to_add:
		if target_node_set:

			target_node.add(age_amount)
		
		if target_resource_set:
			target_age_state_resource.add(age_amount)
			
		num_times_added += 1
		last_update_age += period
	
	total_adds += num_times_added
	
	return num_times_added

func _can_add_to_target(target : Object, label : String) -> bool:
	if not is_instance_valid(target):
		return false
	if not target.has_method("add"):
		CalendarTimeLogger.error("AddWhenAged", "%s must implement add(amount). Invalid target: %s" % [label, target])
		return false
	return true

## Update connects for the new AgeState
func _on_age_state_changed(new_state: AgeState, old_state: AgeState) -> void:
	if old_state:
		_disconnect_from_age_state(old_state)
	if new_state:
		last_update_age = new_state.total
		_connect_to_age_state(new_state)
