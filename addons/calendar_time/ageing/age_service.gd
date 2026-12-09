## AgeService: a Resource that advances an `AgeState` as game time progresses.
## Bound to a `GameClock`; the scene-tree `AgeComponent` reads its progress.
## Owned by the clock (`clock.age_service`); one service per clock.
##
## Drive modes (see `AgeSettings.UpdateTime`):
## - `GAME_TIME_ELAPSED`: advance per `game_seconds_advanced`, the sum of game
##   seconds the clock moved.
## - `DATE_CHANGED`: advance once per crossed day boundary by the full day's
##   game seconds, so day-aligned ageing doesn't drift on sub-day frames.
## - `REAL_TIME_ELAPSED`: **not supported** on a Resource service (no per-frame
##   driver); configuring it fails validation and the service stays idle.
class_name AgeService
extends Resource

## Unique service identifier, serialized via `Keys.SERVICE_ID` and used to
## route debug output. The setter migrates the registered AgeState to the new
## key. Set before handing the service to consumers so two services don't
## collide on one clock's registry.
var _restoring_from_dict : bool = false

@export var service_id : String = "age_service":
	set(value):
		if service_id == value:
			return
		service_id = value
		if not _restoring_from_dict:
			_rebind_registry_key()

func _rebind_registry_key() -> void:
	if clock == null:
		return
	var registry := clock.age_registry
	var old_state_id : String = age_state_id
	var old_state : AgeState = null
	if not old_state_id.is_empty():
		old_state = registry.get_state(old_state_id)
	if old_state != null and old_state_id != service_id:
		# Migrate current/total/created to the state under the new id, then drop the old key.

		var new_state : AgeState = registry.get_state_or_new(service_id, starting_age, service_id)
		if new_state != old_state:
			new_state.current = old_state.current
			new_state.total = old_state.total
			new_state.created = old_state.created
		registry.detach(old_state)
		age_state_id = new_state.state_id
		registry.main_age_id = age_state_id
	else:
		var new_state : AgeState = registry.get_state_or_new(service_id, starting_age, service_id)
		age_state_id = new_state.state_id
		registry.main_age_id = age_state_id

## Starting age preset for newly created states.
@export var starting_age = AgePreset.new()

## Timing and unit settings for how the service ages.
@export var age_settings : AgeSettings

## Weak reference backing `clock`.
var _clock_ref : WeakRef
## The clock whose elapsed time and date changes drive ageing.
@export var clock : GameClock:
	get:
		return _clock_ref.get_ref() as GameClock if _clock_ref != null else null
	set(value):
		if clock == value:
			return

		var old_clock := clock

		var old_state : AgeState = null
		if old_clock != null and not age_state_id.is_empty():
			old_state = old_clock.age_registry.get_state(age_state_id)
		_disconnect_time_signals()
		_clock_ref = weakref(value) if value != null else null
		_connect_time_signals()
		if value == null:
			# Unbinding: drop orphaned state and clear the id so a later rebind registers fresh.

			if old_state != null and old_clock != null:
				if old_clock.age_registry.has_state(old_state.state_id):
					old_clock.age_registry.remove(old_state.state_id)
				if old_clock.age_registry.main_age_id == old_state.state_id:
					old_clock.age_registry.main_age_id = ""
			age_state_id = ""
			return
		# Re-register under the new registry, migrating progressed state so age
		# is preserved; the old entry is removed to avoid stale ownership.

		var new_registry := value.age_registry
		if old_state != null:
			new_registry.register(old_state)
			age_state_id = old_state.state_id
			new_registry.main_age_id = age_state_id
			# Clear the old registry's dangling main_age_id.

			if old_clock != null and old_clock.age_registry.main_age_id == age_state_id:
				old_clock.age_registry.main_age_id = ""
		else:
			_ensure_state_registered()
		# Keep clock<->service consistent: the old clock must drop its
		# back-reference, or its save entry would read this service's new registry.

		if old_clock != null and old_clock.age_service == self:
			old_clock._clear_age_service_backref()

## Register the AgeState under `service_id`; called from `_init` and the
## `clock` setter (deferred `.tres`-load path).
func _ensure_state_registered() -> void:
	if clock == null:
		return
	var registry := clock.age_registry
	if age_state_id.is_empty():
		age_state_id = registry.get_state_or_new(service_id, starting_age, service_id).state_id
	elif not registry.has_state(age_state_id):
		age_state_id = registry.get_state_or_new(age_state_id, starting_age, service_id).state_id
	registry.main_age_id = age_state_id

## Key under which this service's age state is serialized.
var age_state_id : String

func _init(p_age_settings : AgeSettings = null, p_clock : GameClock = null):
	if p_age_settings != null:
		age_settings = p_age_settings
	if p_clock != null:
		clock = p_clock
	if age_settings != null and age_settings.update_timing == AgeSettings.UpdateTime.REAL_TIME_ELAPSED:
		CalendarTimeLogger.warn("AgeService", "AgeService: REAL_TIME_ELAPSED requires a per-frame scene-tree driver; the RefCounted service will stay idle until clock emits game-time or date-changed events.")
	if clock == null:
		# No clock: no registry/state. validate() reports it; the .tres-load
		# path re-runs registration when the clock setter fires.

		return
	_ensure_state_registered()

func _connect_time_signals() -> void:
	if clock == null:
		return
	if not clock.signal_bus.game_seconds_advanced.is_connected(_on_game_seconds_advanced):
		clock.signal_bus.game_seconds_advanced.connect(_on_game_seconds_advanced)
	if not clock.signal_bus.date_changed.is_connected(_on_date_changed):
		clock.signal_bus.date_changed.connect(_on_date_changed)

func _disconnect_time_signals() -> void:
	if clock == null:
		return
	if clock.signal_bus.game_seconds_advanced.is_connected(_on_game_seconds_advanced):
		clock.signal_bus.game_seconds_advanced.disconnect(_on_game_seconds_advanced)
	if clock.signal_bus.date_changed.is_connected(_on_date_changed):
		clock.signal_bus.date_changed.disconnect(_on_date_changed)

func _on_game_seconds_advanced(p_amount : float, _p_total : float) -> void:
	if age_settings == null:
		return
	if age_settings.update_timing == AgeSettings.UpdateTime.GAME_TIME_ELAPSED:
		progress_age(p_amount)

func _on_date_changed(event : DateChangeEvent) -> void:
	if age_settings == null or clock == null:
		return
	if age_settings.update_timing == AgeSettings.UpdateTime.DATE_CHANGED:
		if clock.calendar == null:
			# Authoring error: no calendar to convert the day span.

			CalendarTimeLogger.error(
				"AgeService",
				"AgeService clock has no calendar on date-change event. Bind a GameCalendar to the clock."
			)
			return
		var seconds_change : float = event.change * clock.calendar.get_scale().seconds_per_day
		progress_age(seconds_change, true)

## Add the age change to the state. `p_whole_units_only` truncates to whole
## interval units (e.g. one whole day at a day boundary).
func progress_age(p_seconds_progressed : float, p_whole_units_only : bool = false) -> void:

	if age_settings == null:
		CalendarTimeLogger.warn("AgeService", "AgeService.progress_age called with null age_settings. Skipping.")
		return

	# intervals_per_age must be finite and positive: zero divides by zero, and
	# negative would age backwards through positive elapsed time.

	var ipa : float = age_settings.intervals_per_age
	if not is_finite(ipa) or ipa <= 0.0:
		CalendarTimeLogger.warn("AgeService", "AgeService.progress_age called with invalid intervals_per_age (%s). Skipping." % ipa)
		return

	var change_in_units : float = _seconds_to_game_units(p_seconds_progressed)

	if p_whole_units_only:
		change_in_units = change_in_units as int

	if not age_settings.allow_negative_age_changes && change_in_units < 0.0:
		CalendarTimeLogger.warn("AgeService", "Tried to add negative age but allow_negative_age_changes is false")
		return

	var change_in_age = change_in_units / ipa

	if clock == null:
		CalendarTimeLogger.warn("AgeService", "AgeService.progress_age called with null clock. Skipping.")
		return
	var registry := clock.age_registry
	var state := registry.get_state(age_state_id)
	if state == null:
		CalendarTimeLogger.warn("AgeService", "AgeService.progress_age could not find state %s in registry. Skipping." % age_state_id)
		return
	registry.coordinator.add_age(state, change_in_age)

## Convert elapsed seconds to game-time units; returns 0.0 with a warning when
## the unit is unimplemented or the clock/calendar is missing.
func _seconds_to_game_units(p_seconds_progressed : float) -> float:
	if clock == null:
		CalendarTimeLogger.warn("AgeService", "AgeService._seconds_to_game_units called with null clock. Returning 0.")
		return 0.0
	if clock.calendar == null:
		# Authoring error: no calendar to convert units.

		CalendarTimeLogger.error(
			"AgeService",
			"AgeService clock has no calendar. Bind a GameCalendar to the clock (inspector → calendar). Returning 0 game units."
		)
		return 0.0

	var scale := clock.calendar.get_scale()
	match age_settings.interval_unit:
		AgeSettings.TIME_UNIT.SECOND:
			return p_seconds_progressed
		AgeSettings.TIME_UNIT.MINUTE:
			return p_seconds_progressed / scale.seconds_per_minute
		AgeSettings.TIME_UNIT.HOUR:
			return p_seconds_progressed / scale.seconds_per_hour
		AgeSettings.TIME_UNIT.DAY:
			return p_seconds_progressed / scale.seconds_per_day
		_:
			CalendarTimeLogger.warn("AgeService", "Unimplemented interval unit %s. No change_in_units added." % age_settings.interval_unit)
			return 0.0

## Public alias preserved for tests/serialization.
func seconds_to_game_units(p_seconds_progressed : float) -> float:
	return _seconds_to_game_units(p_seconds_progressed)

## True when clock-bound, `age_settings` set, and not REAL_TIME_ELAPSED.
func validate() -> bool:
	var ok := true
	if clock == null:
		CalendarTimeLogger.warn("AgeService", "AgeService %s has no GameClock set. Can't connect to time signals." % service_id)
		ok = false
	if age_settings == null:
		CalendarTimeLogger.warn("AgeService", "AgeService %s has no [age_settings] set; required to operate." % service_id)
		ok = false
	elif age_settings.update_timing == AgeSettings.UpdateTime.REAL_TIME_ELAPSED:
		CalendarTimeLogger.error(
			"AgeService",
			"AgeService %s is configured with REAL_TIME_ELAPSED, which is not supported "
			% service_id
			+ "on a Resource service (no per-frame driver). Use GAME_TIME_ELAPSED or "
			+ "DATE_CHANGED instead. The service will stay idle."
		)
		ok = false
	return ok

## Serialize persisted state (`service_id`, `age_state_id`).
func to_dict() -> Dictionary[String, Variant]:
	return CalendarTimeStateSerializer.to_dict(self, Keys.get_keys())

## Restore persisted state, auto-migrating the legacy "id" key.
func from_dict(p_state : Dictionary) -> void:
	# Save migration: pre-2.0 saves keyed identity under "id"; re-key to
	# "service_id" so 1.x saves load transparently (MIGRATION.md §5).

	var data := CalendarTimeUtils.migrate_legacy_id(p_state, Keys.SERVICE_ID, Keys.LEGACY_ID)
	_restoring_from_dict = true
	CalendarTimeStateSerializer.from_dict(self, data, Keys.get_keys())
	_restoring_from_dict = false

class Keys: # For serialization

	## On-disk key schema version. v2 used "id"; v3 uses "service_id".
	const SCHEMA_VERSION := 3
	## Schema v3 key. Written by to_dict().
	const SERVICE_ID = "service_id"
	## Age state identifier serialized under this key.
	const AGE_STATE_ID = "age_state_id"

	## Legacy v1/v2 key, auto-migrated to SERVICE_ID (MIGRATION.md §5).
	const LEGACY_ID = "id"

	## Keys this service serializes.
	static func get_keys() -> Array[String]:
		return [SERVICE_ID, AGE_STATE_ID] 
