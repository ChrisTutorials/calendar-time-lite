## Binds a game object's AgeState from its clock's registry.
class_name AgeComponent
extends Node

const AgeSignalBus := preload("res://addons/calendar_time/ageing/age_signal_bus.gd")

## Emitted when this component's current age state moves from one stage to another.
signal age_state_changed(new : AgeState, old : AgeState)

## Age stages, thresholds, and visuals for this component.
@export var age_preset: AgePreset

## The clock this component ages with. Two components bound to different
## clocks see different age states.
@export var clock : GameClock:
	set(value):
		if clock == value:
			return

		var old_registry := _registry

		var carried_state := age_state
		clock = value
		_registry = null
		# Adopt carried state into the new clock's registry so ownership stays
		# consistent. State is created lazily in _ready() when none exists yet.

		if value != null and carried_state != null:
			_registry = _resolve_registry()
			if _registry != null and old_registry != _registry:
				# register() detaches from the old coordinator. This is a
				# rebind, not a transfer, so _transferred_ownership stays false
				# and _exit_tree still removes the state from the new registry.

				var adopted_id := _registry.register(carried_state)
				age_state = _registry.get_state(adopted_id)
		elif value != null and is_node_ready():
			# Bound after _ready(): no state was created at ready time, so create
			# it now rather than leaving the component permanently unaged.
			_registry = _resolve_registry()
			if _registry != null and age_state == null and not _is_loading:
				age_state = _registry.get_state_or_new("", age_preset, "")
		elif value == null and carried_state != null and old_registry != null and not _transferred_ownership:
			# Unbinding: drop the state from the old registry or it keeps
			# progressing orphaned. _exit_tree returns early on _registry == null,
			# so clean up here; age_state keeps its reference for a later rebind.

			if old_registry.has_state(carried_state.state_id):
				old_registry.remove(carried_state.state_id)

## This component's AgeState.
var age_state : AgeState :
	set(value):
		if age_state == value:
			return

		var old := age_state
		age_state = value

		if old != null && old != age_state: # This component owns the state reference, so unsetting removes it from the registry
			_registry.remove(old.state_id)

		age_state_changed.emit(age_state, old)

## True once the state's ownership moved to another component.
var _transferred_ownership := false

## True while from_dict is restoring state.
var _is_loading = false

var _registry : AgeStateRegistry

func _init(p_preset: AgePreset = null, p_clock : GameClock = null):
	age_preset = p_preset
	clock = p_clock

func _ready() -> void:
	_registry = _resolve_registry()
	if _registry == null:
		# _resolve_registry() already logged; _exit_tree handles the null case too.

		return
	if not _is_loading && age_state == null:
		age_state = _registry.get_state_or_new("", age_preset, "")
		assert(_registry.has_state(age_state.state_id), "State must be in the registry.")
		assert(age_state != null, "AgeComponent should hold a valid AgeState reference.")

## Resolve the registry for `clock`; returns null and logs when no clock is
## bound (fail fast).
func _resolve_registry() -> AgeStateRegistry:
	if clock == null:
		CalendarTimeLogger.error("AgeComponent", "AgeComponent has no clock bound — bind `clock = ExtResource(\"my_clock.tres\")` in the Inspector or pass `p_clock` in `_init()`. The component will not age and reads/writes will fail loudly.")
		return null
	return clock.age_registry

## Resolve the registry if needed; true when available.
func ensure_registry_resolved() -> bool:
	if _registry == null:
		_registry = _resolve_registry()
	return _registry != null

## True when an age registry is resolved.
func has_age_registry() -> bool:
	return ensure_registry_resolved()

## Age signal bus, or null when no registry resolves.
func get_age_signal_bus() -> AgeSignalBus:
	if not ensure_registry_resolved():
		return null
	return _registry.signal_bus

func _exit_tree() -> void:
	if not _transferred_ownership:
		if _registry == null or age_state == null:
			return
		_registry.remove(age_state.state_id)

## Copy this component's age state onto a target, seeding initial current age.
## Cross-clock transfers work via registry adoption.
func transfer_state(p_target : AgeComponent, p_initial_current_age : float ) -> void:
	if _registry == null:
		CalendarTimeLogger.error("AgeComponent", "AgeComponent.transfer_state: registry not resolved (clock not bound). Aborting.")
		return
	if not p_target.has_age_registry():
		CalendarTimeLogger.error("AgeComponent", "AgeComponent.transfer_state: target has no registry (clock not bound). Aborting.")
		return
	var transferring_state := age_state
	_registry.coordinator.transfer_current(transferring_state, p_initial_current_age)
	# Adopt through the target registry so the target's coordinator and signal
	# bus own the state; the registry detaches it from the old owner.

	var adopted_id := p_target._registry.register(transferring_state)
	p_target.age_state = p_target._registry.get_state(adopted_id)
	_transferred_ownership = true

#region Serialization

## Serialize the age state; empty dict when unbound.
func to_dict() -> Dictionary[String, Variant]:
	if age_state == null:
		CalendarTimeLogger.warn("AgeComponent", "AgeComponent.to_dict: age_state is null (clock may not be bound). Returning empty dict.")
		return {}
	var state : Dictionary[String, Variant] = {
		Serialize.AGE_STATE_ID: age_state.state_id
	}
	return state

## Restore age state from a serialized dict.
func from_dict(p_state: Dictionary) -> void:
	_is_loading = true
	if _registry == null:
		_registry = _resolve_registry()
	if _registry == null:
		_is_loading = false
		return
	var state_id := p_state.get(Serialize.AGE_STATE_ID)
	age_state = _registry.get_state(state_id)
	assert(age_state != null, "State must resolve from the registry. Load the registry first and then resolve AgeComponent.")
	_is_loading = false

class Serialize:
	## Age state identifier is serialized under this key.
	const AGE_STATE_ID := "age_state_id"

	## Keys this component serializes.
	static func get_keys() -> Array[String]:
		return [AGE_STATE_ID]

#endregion
