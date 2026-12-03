extends RefCounted

const AgeSignalBus := preload("res://addons/calendar_time/ageing/age_signal_bus.gd")

## The registry owns this coordinator. Keep the back-reference weak so the
## pair can be released by normal RefCounted teardown.
var _registry_ref : WeakRef
var _registry : AgeStateRegistry:
	get:
		return _registry_ref.get_ref() as AgeStateRegistry if _registry_ref != null else null
	set(value):
		_registry_ref = weakref(value) if value != null else null
var _signal_bus : AgeSignalBus

func _init(p_registry : AgeStateRegistry, p_signal_bus : AgeSignalBus = null):
	assert(p_registry != null, "AgeStateCoordinator requires a registry — there is no per-process default; pass `clock.age_registry` explicitly.")
	_registry = p_registry
	_signal_bus = p_signal_bus if p_signal_bus != null else _registry.signal_bus


## The registry that owns this coordinator. Used by registry-level ownership
## operations to perform cross-registry detach/adopt without reaching into
## private coordinator state.
func get_registry() -> AgeStateRegistry:
	return _registry

func initialize_state(state : AgeState) -> void:
	_resolve_parent(state)

func set_current(state : AgeState, value : float) -> void:
	if value == state.current:
		return
	var last_age := state.current
	state.current = value
	var difference := state.current - last_age
	_signal_bus.age_progressed.emit(state, state.current, difference)
	if int(last_age) != int(state.current):
		_signal_bus.age_reached.emit(state, state.current)

func set_total(state : AgeState, value : float) -> void:
	if state.total == value:
		return
	var last_age := state.total
	state.total = value
	_signal_bus.total_age_progressed.emit(state, state.total)
	if int(last_age) != int(value):
		_signal_bus.total_age_reached.emit(state, value)

func set_created(state : AgeState, value : float) -> void:
	if value == state.created:
		return
	state.created = value
	_signal_bus.created_age_progressed.emit(state, state.created)

func set_parent_id(state : AgeState, value : String) -> void:
	state.parent_id = value
	_resolve_parent(state)

func add_age(state : AgeState, amount : float) -> void:
	set_current(state, state.current + amount)
	set_total(state, state.total + amount)

func transfer_current(state : AgeState, value : float) -> void:
	set_current(state, value)

func _resolve_parent(state : AgeState) -> void:
	assert(not state.state_id.is_empty(), "Do not call before state_id is set.")
	# No parent, or a self-cycle guard.
	if state.parent_id == "" or state.parent_id == state.state_id:
		return

	var parent_state := _registry.get_state(state.parent_id)
	if parent_state:
		if state.created == 0.0:
			set_created(state, parent_state.total)
		_connect_parent_propagation(state)
		_disconnect_registered(state)
	else:
		_connect_registered(state)

## Connects the child to the shared bus so it ages when its parent ages.
## Filters by parent id in AgeState._on_parent_age_progressed to avoid cross-talk.
func _connect_parent_propagation(state : AgeState) -> void:
	if not _signal_bus.age_progressed.is_connected(state._on_parent_age_progressed):
		_signal_bus.age_progressed.connect(state._on_parent_age_progressed)

func _disconnect_parent_propagation(state : AgeState) -> void:
	if _signal_bus.age_progressed.is_connected(state._on_parent_age_progressed):
		_signal_bus.age_progressed.disconnect(state._on_parent_age_progressed)

func _connect_registered(state : AgeState) -> void:
	if not _signal_bus.state_registered.is_connected(state._on_state_registered):
		_signal_bus.state_registered.connect(state._on_state_registered)

func _disconnect_registered(state : AgeState) -> void:
	if _signal_bus.state_registered.is_connected(state._on_state_registered):
		_signal_bus.state_registered.disconnect(state._on_state_registered)
