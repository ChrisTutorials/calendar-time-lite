class_name AgeState
extends RefCounted
## Age of one or more objects, such as a game world or an object in the scene.
## Share the object to reference the same data as it changes.
const AgeStateCoordinator := preload("res://addons/calendar_time/ageing/state/age_state_coordinator.gd")

## Current age, advanced by the owning age system.
var current : float = 0.0

## Total accumulated including all past scene versions.
var total : float = 0.0

## World age when this state was created.
var created : float = 0.0

## State this object exists within; generally a world AgeState.
var parent_id : String = ""

## Unique identifier for serialization (see Keys.STATE_ID).
var state_id : String

## Coordinator that owns and advances this state.
var coordinator : AgeStateCoordinator

func _init(
	p_state_id: String,
	p_parent_id: String = "",
	p_current: float = 0.0,
	p_total: float = 0.0,
	p_created: float = 0.0,
	p_preset: AgePreset = null,
	p_coordinator : AgeStateCoordinator = null
):
	state_id = p_state_id
	parent_id = p_parent_id
	current = p_current
	total = p_total
	created = p_created
	# A state is either adopted by a real coordinator (via register()) or stays
	# unowned and hermetic; standalone construction must not allocate
	# infrastructure an external registry cannot clean up.
	coordinator = p_coordinator
	if p_preset:
		current = p_preset.current
		total = p_preset.total
	# Canonical single-initialization: initialize only when a coordinator was
	# supplied up front; otherwise the state stays unowned until register().
	if coordinator != null:
		coordinator.initialize_state(self)

## Adds age, updating both current and total.
func add_age(amount : float) -> void:
	if coordinator != null:
		coordinator.add_age(self, amount)
		return
	# Unowned state is hermetic: mutate locally, no bus propagation.
	current += amount
	total += amount

func get_total_elapsed() -> float:
	return total - created

func _on_parent_age_progressed(emitter : AgeState, _age : float, difference : float) -> void:
	# The bus is shared; only react to our own parent's age changes.
	if emitter.state_id != parent_id:
		return
	add_age(difference)

## Serializes this age state into a dictionary for persistence.
func to_dict() -> Dictionary[String, Variant]:
	return CalendarTimeStateSerializer.to_dict(self, Keys.get_keys())

## Constructs an AgeState from saved dictionary data.
static func from_dict(dict: Dictionary) -> AgeState:
	# Pre-2.0 saves keyed the state under "id"; re-key it to "state_id".
	# Lossless rename, so 1.x saves load transparently (see MIGRATION.md §5).
	var data := CalendarTimeUtils.migrate_legacy_id(dict, Keys.STATE_ID, Keys.LEGACY_ID)

	var resolved_state_id : String = data.get(Keys.STATE_ID, "")
	if resolved_state_id.is_empty():
		CalendarTimeLogger.error("AgeState", "Cannot reconstruct an AgeState with no state_id.")
		return null
	return AgeState.new(
		resolved_state_id,
		data.get(Keys.PARENT_ID, ""),
		data.get(Keys.CURRENT, 0.0),
		data.get(Keys.TOTAL, 0.0),
		data.get(Keys.CREATED, 0.0)
	)

# Resolve the parent once it registers, then stop listening.
func _on_state_registered(created_id: String, state : AgeState) -> void:
	if created_id != parent_id:
		return
	if coordinator._would_create_cycle(self):
		CalendarTimeLogger.error("AgeState", "Cycle detected when parent '%s' registered for state '%s'; refusing parent link." % [created_id, state_id])
		coordinator._disconnect_registered(self)
		return
	if created == 0.0:
		coordinator.set_created(self, state.total)
	coordinator._connect_parent_propagation(self)
	if coordinator._signal_bus.state_registered.is_connected(_on_state_registered):
		coordinator._signal_bus.state_registered.disconnect(_on_state_registered)

class Keys:
	const CURRENT := "current"
	const TOTAL := "total"
	const CREATED := "created"
	const PARENT_ID := "parent_id"
	## Bumped when an on-disk key changes shape. v2 stored the UUID under
	## "id"; v3 stores it under "state_id".
	const SCHEMA_VERSION := 3
	## Schema v3 key, written by to_dict().
	const STATE_ID := "state_id"
	## Legacy v1/v2 key, read-only. from_dict() migrates it to STATE_ID when
	## STATE_ID is absent (see MIGRATION.md §5).
	const LEGACY_ID := "id"

	static func get_keys() -> Array[String]:
		return [CURRENT, TOTAL, CREATED, PARENT_ID, STATE_ID]
