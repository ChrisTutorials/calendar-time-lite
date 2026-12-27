## The runtime clock consumers reference: a Resource holding the canonical
## microsecond count, calendar, signal bus, serializer, and age service.
## `date_time()` is derived from the count via the calendar, never stored.
class_name GameClock
extends Resource

const ProjectionRange := preload("res://addons/calendar_time/utils/projection_range.gd")

# Dependency direction: GameClock → TimeSignalBus → consumers (UI, lighting,
# day/night); `clock.age_service` is optional and the clock drives nothing.
# Every mutation goes through `advance_microseconds`, which fires the clock's
# own bus, so a driver can't desync consumers. Multi-clock saves use a
# `ClockGroup` Resource (see `clock_group.gd`).

## Canonical elapsed game-microseconds, source of truth for all derived time.
## Not @export; runtime state saved via TimeSnapshot.
var current_microseconds : int = 0

## Per-clock rate: final advance is engine delta × host time scale × this
## multiplier. Values <= 0 pause this clock and stop boundary events (direct
## `date_time()` reads are unaffected); it never touches `Engine.time_scale`.
## Watch `clock_speed_changed` to pause tweens/animations.
@export var speed_multiplier : float = 1.0:
	set(value):
		if not is_finite(value):
			CalendarTimeLogger.warn("GameClock", "GameClock.speed_multiplier received non-finite value %s. Ignoring." % str(value))
			return
		var crosses_zero := (speed_multiplier <= 0.0) != (value <= 0.0)
		if not crosses_zero and is_equal_approx(speed_multiplier, value):
			return
		speed_multiplier = value
		signal_bus.clock_speed_changed.emit(speed_multiplier)

## Gives this clock its shape of time: months, days, event days, and the unit
## schema. Duplicate the bundled Four Seasons calendar to customize.
@export var calendar : GameCalendar

@export_group("Advanced - Inherited visual pace")
## Leave unset. TimeHost supplies this scale to animation consumers. It does
## not advance this clock. Use [member speed_multiplier] for per-clock speed.
@export var time_scale : TimeScale:
	set(value):
		time_scale = value
		# Consumers poll `clock.time_scale.delta_multiplier` lazily; no
		# separate signal is fanned out here.

@export_group("")
## Optional start date; `date_time()` counts forward from here, making it the
## in-game "day one". Defaults to the calendar's epoch.
@export var epoch : DateTime = DateTime.new()

## Stable UUID identifying this clock in save files; empty derives one
## automatically. Keep it stable: changing it breaks existing saves.
## Duplicating a `.tres` copies the UUID, so use "Regenerate Persistent ID"
## on the duplicate; "Assign Persistent ID" sets one only when missing.
@export var persistent_id : String = "":
	set(value):
		persistent_id = value
		# Re-resolve on next clock_id access.
		_clock_id_explicit = false
		_clock_id_resolved = &""

## Advanced: fixed, readable id for save files, e.g. cross-project references.
## Empty derives automatically; prefer the editor's persistent-ID actions.
@export var clock_id_override : StringName = &"":
	set(value):
		clock_id_override = value
		# Re-resolve on next clock_id access.
		_clock_id_explicit = false
		_clock_id_resolved = &""

## Clock event bus, created eagerly so consumers can subscribe before the
## host's `_ready`. All boundary events emit here from `advance_microseconds`.
var signal_bus : TimeSignalBus = TimeSignalBus.new()

## Age service bound to this clock's time. Optional. Not @export: Godot cannot
## resolve a custom Resource @export here. Assign from the `.tres` or at
## runtime; the setter wires `age_service.clock = self`.
var age_service : AgeService:
	set(value):
		if age_service == value:
			return
		# Unbind the previous service so it stops progressing orphaned state.

		if age_service != null and age_service.clock == self:
			age_service.clock = null
		age_service = value
		if age_service != null:
			age_service.clock = self

## Clears the age_service back-reference without unbinding the service's new
## clock; used when the service migrates, where the setter would unbind it.
func _clear_age_service_backref() -> void:
	age_service = null

## Time serializer constructed in `_init` and wired to self.
var time_snapshot_serializer : TimeSnapshotSerializer

## Per-clock `AgeStateRegistry`: age state is hermetic to this clock, with no
## process singleton, so two clocks never see each other's states. Constructed
## in `_init`; lifetime matches the clock resource.
var age_registry : AgeStateRegistry

func _init(p_calendar : GameCalendar = null, p_epoch : DateTime = null) -> void:
	if p_calendar != null:
		calendar = p_calendar
	if p_epoch != null:
		epoch = p_epoch
	time_snapshot_serializer = TimeSnapshotSerializer.new()
	time_snapshot_serializer.clock = self
	age_registry = AgeStateRegistry.new()
	# Resolve clock_id once at construction so later reads in the session are
	# stable (the lazy getter caches against a session-reset static counter).

	var _init_resolved_id : StringName = clock_id

## Stable id used by ClockGroupSerializer for save/load identity. Cached after

## first resolution; reassigning `persistent_id` or `clock_id_override` clears
## the cache. Priority: `clock_id_override` (durable across
## sessions) → `persistent_id` (durable across renames, restarts, machines) →
## `resource_path` hash (same `.tres` shipped) → runtime counter (session-local).
var clock_id : StringName:
	get:
		# Drop the cache when a resource_path appears after a runtime id was
		# cached (e.g. ResourceLoader.take_over_path).

		if not _clock_id_explicit and (_clock_id_resolved == &"" or (
			not _clock_id_resolved.begins_with(&"path:")
			and resource_path != ""
			and resource_path != "<null>"
			and not resource_path.begins_with("@")
		)):
			_clock_id_resolved = _derive_clock_id()
		return _clock_id_resolved
	set(value):
		_clock_id_resolved = value
		_clock_id_explicit = value != &""

var _clock_id_resolved : StringName = &""
var _clock_id_explicit : bool = false

## Resolve the authoritative id through the priority chain above.
func _derive_clock_id() -> StringName:
	if clock_id_override != &"":
		return clock_id_override
	if persistent_id != "":
		return persistent_id
	return _derive_clock_id_legacy()

## Pre-persistent_id derivation, used by ClockGroupSerializer to build
## path-hash aliases for legacy saves. Priority:
## clock_id_override → resource_path → runtime counter.
func _derive_clock_id_legacy() -> StringName:
	if clock_id_override != &"":
		return clock_id_override
	var path : String = resource_path
	if path != "" and path != "<null>" and not path.begins_with("@"):
		# Hash the path, clipped to 32 bits so the StringName stays short.

		var seed : int = 0
		for i in range(path.length()):
			seed = (seed * 31 + path.unicode_at(i)) & 0x7fffffff
		return &"path:%s:%x" % [path.get_file(), seed]
	# Runtime-only clock: mix a session-stable seed with a monotonic counter so
	# same-session clocks get distinct ids and ids don't collide across
	# processes (the counter alone resets each process).

	_runtime_clock_id_counter += 1
	if _runtime_session_seed == 0:
		_runtime_session_seed = _compute_session_seed()
	return &"runtime:%x:%d" % [_runtime_session_seed, _runtime_clock_id_counter]

# Process-wide counter for anonymous GameClock.new() ids, mixed with the
# session seed for globally distinct ids that stay stable across save/load.

static var _runtime_clock_id_counter : int = 0

# Session seed hashed from project path + process start time + PID. PID is
# included because get_ticks_msec() alone can repeat across processes spawned
# in the same millisecond, which collided anonymous ids across process boundaries.

static var _runtime_session_seed : int = 0

func _compute_session_seed() -> int:
	var seed_str : String = (
		str(OS.get_executable_path())
		+ "|"
		+ str(OS.get_process_id())
		+ "|"
		+ str(Time.get_ticks_msec())
	)
	var h : int = 0
	for i in range(seed_str.length()):
		h = (h * 31 + seed_str.unicode_at(i)) & 0x7fffffff
	return h | 1  # Ensure non-zero.

## Assign a fresh UUID when `persistent_id` is empty; idempotent once set.
## Use for runtime clocks needing durable persistence; the editor "Assign
## Persistent ID" action calls this and saves the resource. Returns the id.
func assign_persistent_id() -> String:
	if persistent_id == "":
		persistent_id = CalendarTimeUtils.generate_uuid()
	return persistent_id

## Force-assign a new UUID, replacing any existing one; repairs a duplicated
## resource whose UUID was copied. `assign_persistent_id()` is the idempotent
## variant. Returns the new `persistent_id`.
func regenerate_persistent_id() -> String:
	persistent_id = CalendarTimeUtils.generate_uuid()
	return persistent_id

## Wind the clock by an exact integer microsecond count; deterministic, and the
## single mutation/emit point for TimeHost, replay, and save-load.
##
## Consolidated semantics (pinned): a jump crossing N day boundaries emits one
## consolidated `date_changed` / `day_finished` pair with the full signed span.
## `event_day_started` is evaluated only at the destination date.
## Intermediate boundaries are not enumerated; use
## `advance_through_microseconds()` for those.
func advance_microseconds(p_microseconds : int) -> void:
	var bus : TimeSignalBus = signal_bus
	var old_dt : DateTime = date_time()

	current_microseconds += p_microseconds

	var new_dt : DateTime = date_time()
	var seconds_advanced : float = CalendarTimeUtils.microseconds_to_seconds(p_microseconds)

	# 1) game_seconds_advanced always: the canonical "time moved" tick.
	bus.game_seconds_advanced.emit(seconds_advanced, game_seconds())

	# 2) date_time_changed always; consumers that care about equality can no-op.
	bus.date_time_changed.emit(new_dt, old_dt)

	# 3) date_changed / day_finished only when the date portion changed.
	if not new_dt.date.is_same_date(old_dt.date):
		var days_between : int = 0
		if calendar != null:
			days_between = calendar.get_days_between(old_dt.date, new_dt.date)
		bus.date_changed.emit(DateChangeEvent.new(new_dt.date, old_dt.date, days_between, calendar))
		bus.day_finished.emit(old_dt.date)

		# 4) event_day_started: evaluate authored events only on a date change.

		if calendar != null:
			var new_event : EventDay = calendar.get_event_day(new_dt.date)
			var old_event : EventDay = calendar.get_event_day(old_dt.date)
			# Identity, not date: the same authored EventDay on consecutive days
			# is one continuing event, so it does not start again.
			if new_event != null and new_event != old_event:
				bus.event_day_started.emit(new_event)

## Wind the clock by an exact integer microsecond count, enumerating every
## crossed day boundary. Opt-in catch-up path for offline progression, daily
## rewards, and deterministic replay; `advance_microseconds()` is unchanged.
##
## Emit order: `game_seconds_advanced` (total) once, then `date_time_changed`
## once. Then per crossed boundary in travel direction: `date_changed` (±1 day),
## `day_finished`, and `event_day_started` on entering an event day. Backward
## jumps walk in reverse via `get_previous_date`, bounded by `get_days_between`.
## `current_microseconds` is already at the destination when signals fire;
## per-boundary dates are in the payloads. Reentrancy is unsupported: handlers
## must not advance this clock during enumeration. Work is O(N) in boundaries
## crossed, so chunk very large spans. Returns the boundary count, 0 when the
## advance stays within one date.
func advance_through_microseconds(p_microseconds : int) -> int:
	var bus : TimeSignalBus = signal_bus
	var old_dt : DateTime = date_time()

	# Land on the destination first so handlers observe post-advance state.

	current_microseconds += p_microseconds
	var new_dt : DateTime = date_time()

	# 1) game_seconds_advanced (total): canonical "time moved" tick, once.
	bus.game_seconds_advanced.emit(
		CalendarTimeUtils.microseconds_to_seconds(p_microseconds), game_seconds()
	)
	# 2) date_time_changed (destination, old), once.
	bus.date_time_changed.emit(new_dt, old_dt)

	# Stayed within one date (or no calendar): no boundaries.
	if calendar == null or new_dt.date.is_same_date(old_dt.date):
		return 0

	# 3) Enumerate boundaries in travel direction over a local cursor, so the
	# walk is deterministic and bounded regardless of handler side effects.

	var days_between : int = calendar.get_days_between(old_dt.date, new_dt.date)
	var direction : int = 1 if days_between > 0 else -1
	var steps : int = absi(days_between)
	var cursor : GameDate = old_dt.date
	for _step in range(steps):
		var next_date : GameDate = (
			calendar.get_next_day(cursor) if direction > 0
			else calendar.get_previous_date(cursor)
		)
		bus.date_changed.emit(DateChangeEvent.new(next_date, cursor, direction, calendar))
		bus.day_finished.emit(cursor)
		var next_event : EventDay = calendar.get_event_day(next_date)
		var cursor_event : EventDay = calendar.get_event_day(cursor)
		if next_event != null and next_event != cursor_event:
			bus.event_day_started.emit(next_event)
		cursor = next_date
	return steps

## Apply `speed_multiplier` to a host/group delta; the only reader of that
## field. Uses engine-driven time flow; for manual deterministic ticks already
## in game-time microseconds call `advance_microseconds()` directly.
func advance_scaled_microseconds(p_microseconds : int) -> void:
	if speed_multiplier <= 0.0:
		return
	advance_microseconds(CalendarTimeUtils.round_to_microseconds(
		CalendarTimeUtils.microseconds_to_seconds(p_microseconds) * speed_multiplier
	))

## Wind forward by float game-seconds, rounding at the seam. Thin wrapper over
## `advance_microseconds`, sharing the single emit path.
func progress_time(p_seconds : float) -> void:
	if not is_finite(p_seconds):
		CalendarTimeLogger.warn("GameClock", "GameClock.progress_time received non-finite value %s. Ignoring." % str(p_seconds))
		return
	advance_microseconds(CalendarTimeUtils.round_to_microseconds(p_seconds))

## Advance to the next calendar day, optionally landing on a specific
## HoursTime; each clock defines its own day. Group operations advance every
## clock by elapsed time only.
func advance_to_next_day(p_desired_time : HoursTime = null) -> void:
	if calendar == null:
		CalendarTimeLogger.warn("GameClock", "GameClock.advance_to_next_day: calendar is null. Cannot compute target day.")
		return
	var old_dt : DateTime = date_time()
	var target_dt : DateTime = calendar.get_next_date_time(old_dt, p_desired_time)
	var delta_seconds : float = (
		calendar.get_seconds_from_date_time(target_dt)
		- calendar.get_seconds_from_date_time(old_dt)
	)
	advance_microseconds(CalendarTimeUtils.round_to_microseconds(delta_seconds))

## Publish the current DateTime so bus consumers initialize without waiting
## for an advance (`old == new`). The host calls this once in `_ready`.
func publish_current_state() -> void:
	var dt : DateTime = date_time()
	signal_bus.date_time_changed.emit(dt, dt)

## Publish `clock_state_loaded` after restoring from a save, so consumers can
## recompute derived state for the restored instant.
func publish_state_loaded() -> void:
	signal_bus.clock_state_loaded.emit()

## This clock's time serializer. Save via `to_dict()` or `clock.to_dict()`;
## restore via `from_dict()`.
func get_time_snapshot_serializer() -> TimeSnapshotSerializer:
	return time_snapshot_serializer

## Serialize this clock via its time serializer.
func to_dict() -> Dictionary:
	return time_snapshot_serializer.to_dict()

## Restore the microsecond count from a save dict, publishing `state_loaded`
## only on acceptance. Returns true when state was restored.
func from_dict(p_data : Dictionary) -> bool:
	var loaded : bool = time_snapshot_serializer.from_dict(p_data)
	if loaded:
		publish_state_loaded()
	return loaded

## Current DateTime computed from `current_microseconds` via the calendar;
## never stored, so it cannot drift.

##
## Float projection is loss-free only within `ProjectionRange.MAX_SAFE_MICROSECONDS`.
## Unsafe values return the default DateTime with a warning.
## Wider spans need the integer day/month span APIs. `current_microseconds`
## is never mutated by this check.
func date_time() -> DateTime:
	if calendar == null:
		return DateTime.new()
	# The only scale primitive the projection consumes.
	var seconds_per_day: float = calendar.get_scale().seconds_per_day if calendar.get_scale() != null else 0.0
	var check := ProjectionRange.check_microseconds(current_microseconds, seconds_per_day, clock_id)
	if not check.ok:
		CalendarTimeLogger.warn("GameClock", check.reason)
		return DateTime.new()
	return calendar.advance_date_time(epoch, check.seconds)

## Elapsed game time in seconds: a float view of the canonical µs.
func game_seconds() -> float:
	return CalendarTimeUtils.microseconds_to_seconds(current_microseconds)
