## Registers AgeState ids and Resource references per clock, with save/load
## support. Each `GameClock` owns one registry (see `GameClock.age_registry`);
## there is no process-wide singleton, so two clocks never share age state and
## tests stay hermetic. `AgeService` resolves via
## `clock.age_registry.get_state_or_new()`; `AgeComponent` via its own `clock`.
class_name AgeStateRegistry

## Emits registry resolution events.
const AgeSignalBus := preload("res://addons/calendar_time/ageing/age_signal_bus.gd")
## Supplies age-state definitions to registry entries.
const AgeStateCoordinator := preload("res://addons/calendar_time/ageing/state/age_state_coordinator.gd")

## When true, logs verbose operation traces.
var debug = false

## Emits state-resolution events.
var signal_bus : AgeSignalBus
## Authored age-state definitions resolved by registry entries.
var coordinator : AgeStateCoordinator

## Default parent id for states without an explicit parent; set before creating children.
var main_age_id : String = "" :
	set(value):
		if main_age_id == value: return

		main_age_id = value
		if debug:
			prints("Main Age ID Set %s" % main_age_id)

## AgeState resources by UUID.
var _states_dict : Dictionary[String, AgeState] = {}

func _init() -> void:
	signal_bus = AgeSignalBus.new()
	coordinator = AgeStateCoordinator.new(self, signal_bus)

## Register an age state: adopts it into this registry, sets its coordinator,
## and initializes it once. States already owned here are a no-op. A state from
## another registry is detached first, so no orphan signals leak. Returns the id
## (regenerated if empty or colliding).
func register(age_state : AgeState) -> String:
	# Idempotent: already owned by this registry and already enumerated.
	if _states_dict.has(age_state.state_id) and age_state.coordinator == coordinator:
		return age_state.state_id

	# Cross-registry adoption: detach from the previous registry first.

	if age_state.coordinator != null:
		var old_registry := age_state.coordinator.get_registry()
		if old_registry != null:
			old_registry.detach(age_state)

	var use_id := age_state.state_id
	if use_id.is_empty() or _states_dict.has(use_id):
		use_id = generate_uuid()
		age_state.state_id = use_id
	_states_dict[use_id] = age_state
	age_state.coordinator = coordinator
	coordinator.initialize_state(age_state)
	signal_bus.state_registered.emit(use_id, age_state)
	return use_id

## Detach a state without emitting removal signals. Used by cross-registry
## adoption; callers wanting a removal event (e.g. save/load replacement)
## should use `remove(id)`. Public so callers can perform ownership operations
## without reaching into coordinator internals.
func detach(age_state : AgeState) -> bool:
	if not _states_dict.has(age_state.state_id):
		return false
	_disconnect_state(age_state)
	_states_dict.erase(age_state.state_id)
	# Leave the state unowned so it can be re-adopted without stale coordinator ownership.

	if age_state.coordinator == coordinator:
		age_state.coordinator = null
	return true

## Get the state with `id`, creating and registering it when missing.
func get_state_or_new(id: String, p_preset: AgePreset = null, p_parent_id: String = "") -> AgeState:
	if _states_dict.has(id):
		return _states_dict[id]

	var parent_id = p_parent_id if not p_parent_id.is_empty() else main_age_id
	var new_id = id if not id.is_empty() else generate_uuid()
	var new_state = AgeState.new(new_id, parent_id, 0.0, 0.0, 0.0, p_preset, coordinator)
	register(new_state)
	return new_state

## Get an AgeState by id.
func get_state(id : String) -> AgeState:
	return _states_dict.get(id, null)

## Registered entry count.
func get_size() -> int:
	return _states_dict.size()

## All registered AgeStates.
func get_all() -> Array[AgeState]:
	return _states_dict.values()

## Whether `p_id` is registered.
func has_state(p_id : String) -> bool:
	return _states_dict.has(p_id)

## Remove a state, emitting `state_removed`; returns true when present.
func remove(id : String) -> bool:
	var state := _states_dict.get(id)
	if state:
		_disconnect_state(state)
	var removed := _states_dict.erase(id)
	if removed:
		if main_age_id == id:
			main_age_id = ""
		signal_bus.state_removed.emit(id)
	return removed

## Drop every state, disconnecting coordinator signal subscriptions first.
func clear() -> void:
	for state : AgeState in _states_dict.values():
		_disconnect_state(state)
		if state.coordinator == coordinator:
			state.coordinator = null
	_states_dict.clear()

## Single teardown path for remove(), clear(), and save-state replacement.
func _disconnect_state(state : AgeState) -> void:
	coordinator._disconnect_parent_propagation(state)
	coordinator._disconnect_registered(state)

## Generate a UUID not already in the registry.
func generate_uuid() -> String:
	var new_id = CalendarTimeUtils.generate_uuid()

	while _states_dict.has(new_id):
		new_id = CalendarTimeUtils.generate_uuid()

	assert(_states_dict.has(new_id) == false, "After generation the ID must not already exist in the registry cache")
	return new_id

## Serializable copy: state id → serialized state.
func to_dict() -> Dictionary[String, Dictionary]:
	var save_states_dict : Dictionary[String, Dictionary] = {}
	for uuid in _states_dict:
		save_states_dict[uuid] = _states_dict[uuid].to_dict()  # Assumes AgeState has a to_dict() method

		if debug:
			prints("Saved AgeState ID %s" % uuid)

	return save_states_dict

## Replace the registry from a serialized dict. Returns true on success; on any
## malformed entry returns false without touching the live registry.
func from_dict(data: Dictionary) -> bool:
	# Time-only saves (no `age_states`) must not wipe state the running game
	# already registered: loading a legacy save would break active AgeServices.

	if data == null or data.is_empty():
		return false
	# Build every new state first: a malformed entry aborts the load without
	# wiping state the running game depends on.

	var pending : Array[AgeState] = []
	var seen_ids : Dictionary = {}
	for state_key in data.keys():
		var raw_state : Variant = data[state_key]
		if not raw_state is Dictionary:
			CalendarTimeLogger.error("AgeStateRegistry", "from_dict: entry '%s' must be a Dictionary (got %s); aborting load. Live registry left untouched." % [str(state_key), type_string(typeof(raw_state))])
			return false
		var new_state := AgeState.from_dict(raw_state as Dictionary)
		if new_state == null:
			CalendarTimeLogger.error("AgeStateRegistry", "from_dict: entry '%s' produced no AgeState; aborting load. Live registry left untouched." % str(state_key))
			return false
		# Duplicate embedded state_ids would be renamed by register() during
		# commit, invalidating age_service_state ids and parent/component
		# references. Reject the payload rather than commit a different graph.

		if seen_ids.has(new_state.state_id):
			CalendarTimeLogger.error("AgeStateRegistry", "from_dict: duplicate state_id '%s' (keys '%s' and '%s'); aborting load. Live registry left untouched." % [new_state.state_id, seen_ids[new_state.state_id], str(state_key)])
			return false
		seen_ids[new_state.state_id] = str(state_key)
		pending.append(new_state)
	clear()  # Ensure no old states remain connected to the shared bus.
	assert(_states_dict.size() == 0, "Empty after clearing.")
	# `state_key` is the dict key each serialized state lives under; in practice
	# it equals the state's `state_id` (see register()).

	for new_state in pending:
		register(new_state)
		if debug:
			prints("Created AgeState state_id %s" % new_state.state_id)
	return true
