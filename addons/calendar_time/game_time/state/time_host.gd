## TimeHost: Node and engine→game bridge. Drives every clock in `clocks`
## each frame via `drive_mode`, and composes the save/load facade
## (`ClockGroupSerializer`) plus one `DayNightCycleService` per clock in
## `_ready`. No clock ownership, no primary-clock concept.
##
## Drive modes (see `DriveMode` and
## `addons/calendar_time/guides/timescale-and-drive-modes.md`):
## - `PROCESS` (default): `_process(delta)` advances every clock from engine
##   delta × `time_scale.delta_multiplier` with fractional-µs carry.
## - `PHYSICS_PROCESS`: the same on the physics tick, for game-time
##   calibration locked to the physics frame rate (e.g. 60 Hz).
## - `MANUAL`: no auto-advance; the game calls `drive_microseconds()` /
##   `drive_seconds()` itself (tests, replays, fixed-step simulations).
class_name TimeHost
extends Node

## Drive mode for automatic clock advancement; `PROCESS` is the default and
## matches prior behaviour. `MANUAL` is the documented manual path (see
## `addons/calendar_time/guides/timescale-and-drive-modes.md`).
enum DriveMode {
	PROCESS,         ## Advance from _process(delta). Default.
	PHYSICS_PROCESS, ## Advance from _physics_process(delta).
	MANUAL,          ## Do not auto-advance. Call host.drive_microseconds() / drive_seconds().
}

## The clocks this host advances. Drag `GameClock` `.tres` resources here;
## this list drives advancement, save/load, and day/night services. Replacing
## it at runtime rebuilds the clock group. Ships preassigned to the bundled
## Four Seasons clock in `default_time_host.tscn`.
@export var clocks : Array[GameClock] = []:
	set(value):
		clocks = value
		_rebuild_clock_group()
		if _ready_done and is_inside_tree():
			_recompose_day_night_services()

@export_group("Host pace")
## Game time per real time: `delta_multiplier` multiplies each engine frame's
## delta in PROCESS and PHYSICS_PROCESS modes (1000.0 = 1000 game seconds per
## real second). This is the host-wide rate; it does not change the calendar's
## unit schema. Distinct from `GameCalendar.time_scale`.
@export var time_scale : TimeScale:
	set(value):
		time_scale = value
		_pending_delta_microseconds = 0.0
		if time_scale != null and not is_finite(time_scale.delta_multiplier):
			CalendarTimeLogger.warn("TimeHost", "TimeHost.time_scale.delta_multiplier is non-finite (%s). Resetting to %s." % [str(time_scale.delta_multiplier), str(ClockPacing.DEFAULT_DELTA_MULTIPLIER)])
			time_scale.delta_multiplier = ClockPacing.DEFAULT_DELTA_MULTIPLIER
		_propagate_time_scale_to_clocks()

## How the clocks advance. PROCESS (default) advances from engine delta each
## frame; PHYSICS_PROCESS on the physics tick; MANUAL never auto-advances and
## expects `drive_microseconds()` / `drive_seconds()` calls.
@export var drive_mode : DriveMode = DriveMode.PROCESS

## Backward-compatible boolean alias for `drive_mode`: true ≡ PROCESS,
## false ≡ MANUAL. Kept for pre-rename scenes and tests.
var auto_increment_time : bool = true:
	get:
		return drive_mode != DriveMode.MANUAL
	set(value):
		drive_mode = DriveMode.PROCESS if value else DriveMode.MANUAL

## Save/load facade composing time + age per clock, namespaced under the
## group's `save_key`. See `ClockGroupSerializer`.
var group_serializer : ClockGroupSerializer

## One DayNightCycleService per clock, composed by the host in `_ready`.
## Each reads `times_of_day` from its own clock's calendar.
var day_night_cycle_services : Array[DayNightCycleService] = []

# Internal, never exported. Constructed in `_enter_tree` from `clocks` plus
# any self-registered clocks.
var _clock_group : ClockGroup

## True once `_ready` ran, so runtime `clocks` reassignment recomposes services.
var _ready_done : bool = false

## Fractional game-microseconds carried between engine ticks, so total elapsed
## µs matches the input duration, not the tick count (60 × 1/60 vs 30 × 1/30).
var _pending_delta_microseconds : float = 0.0

func _enter_tree() -> void:
	_ensure_save_facade()
	if _ready_done and day_night_cycle_services.is_empty():
		_recompose_day_night_services()

## Lazily build the ClockGroup and serializer for code-constructed and
## scene-placed hosts. Idempotent.
func _ensure_save_facade() -> void:
	if _clock_group == null:
		_clock_group = ClockGroup.new()
		for clock in clocks:
			if clock != null and clock not in _clock_group.clocks:
				_clock_group.clocks.append(clock)
	if group_serializer == null:
		group_serializer = ClockGroupSerializer.new()
		group_serializer.clock_group = _clock_group

## Rebuild the ClockGroup from `clocks`; called from `_enter_tree` and the
## `clocks` setter so driving, save/load, and serialization stay in sync.
## Pre-`_enter_tree` calls are no-ops.
func _rebuild_clock_group() -> void:
	if _clock_group == null:
		return
	_clock_group.clocks.clear()
	for clock in clocks:
		if clock != null and clock not in _clock_group.clocks:
			_clock_group.clocks.append(clock)
	# Propagate pacing so newly added clocks don't fall back to the implicit 1000x.

	if time_scale != null:
		_propagate_time_scale_to_clocks()

func _ready() -> void:
	# Mark ready unconditionally so post-ready clock reassignments still
	# trigger a DayNightCycleService recompose.

	_ready_done = true
	# Resolve pacing so clocks added after _ready share the host's delta_multiplier.

	if time_scale == null:
		time_scale = _resolve_default_time_scale()
	else:
		_propagate_time_scale_to_clocks()
	if _clock_group == null or _clock_group.clocks.is_empty():
		CalendarTimeLogger.error("TimeHost", "TimeHost has no clocks. Bind `clocks` in the Inspector. The host will not advance time.")
		return
	_compose_day_night_services()
	_publish_initial_state()

func _exit_tree() -> void:
	for dnc in day_night_cycle_services:
		if dnc != null:
			dnc.reset()
	day_night_cycle_services.clear()

## Build one DayNightCycleService per clock; each reads TODs from its own
## calendar (no TODs means an empty service).
func _compose_day_night_services() -> void:
	day_night_cycle_services.clear()
	for clock in _clock_group.clocks:
		if clock != null:
			day_night_cycle_services.append(DayNightCycleService.new(clock))

## Publish each clock's starting instant so bus consumers initialize without
## waiting for the first drive.
func _publish_initial_state() -> void:
	for clock in _clock_group.clocks:
		if clock != null:
			clock.publish_current_state()

## Rebuild DNC services to match the clock group, resetting old ones so
## replacing `clocks` after `_ready` leaks nothing.
func _recompose_day_night_services() -> void:
	for dnc in day_night_cycle_services:
		if dnc != null:
			dnc.reset()
	day_night_cycle_services.clear()
	if _clock_group == null or _clock_group.clocks.is_empty():
		return
	_compose_day_night_services()
	if time_scale != null:
		_propagate_time_scale_to_clocks()
	_publish_initial_state()

## The clock group; multi-clock save/load consumers iterate this.
func get_clock_group() -> ClockGroup:
	return _clock_group

## The save facade; `to_dict()` / `from_dict(data)` cover every clock in the
## group (time + age, namespaced under `save_key`).
func get_group_serializer() -> ClockGroupSerializer:
	_ensure_save_facade()
	return group_serializer

## Load through the facade and publish `clock_state_loaded` only on clocks
## whose time state was actually restored; missing entries, rejected payloads,
## and unknown clock_ids stay silent.
func load_state(data : Dictionary) -> void:
	_ensure_save_facade()
	if group_serializer == null:
		CalendarTimeLogger.error("TimeHost", "TimeHost.load_state called before _enter_tree wired the serializer.")
		return
	var restored : Array[GameClock] = group_serializer.from_dict(data)
	if not restored.is_empty():
		_pending_delta_microseconds = 0.0
	for clock in restored:
		clock.publish_state_loaded()

## Advance every clock by an exact integer microsecond count. Available in all
## drive modes; useful for tests, replays, and fixed-step simulations.
func drive_microseconds(p_microseconds : int) -> void:
	if _clock_group == null:
		return
	for clock in _clock_group.clocks:
		if clock != null:
			clock.advance_microseconds(p_microseconds)

## Drive every clock by float game-seconds, rounded once at the seam to the
## same clock-owned emit path as `drive_microseconds`.
func drive_seconds(p_seconds : float) -> void:
	if not is_finite(p_seconds):
		CalendarTimeLogger.warn("TimeHost", "TimeHost.drive_seconds received non-finite value %s. Ignoring." % str(p_seconds))
		return
	drive_microseconds(CalendarTimeUtils.round_to_microseconds(p_seconds))

func _process(delta : float) -> void:
	if drive_mode != DriveMode.PROCESS:
		return
	_advance_from_engine_delta(delta)

func _physics_process(delta : float) -> void:
	if drive_mode != DriveMode.PHYSICS_PROCESS:
		return
	_advance_from_engine_delta(delta)

## Shared tick body for `_process` and `_physics_process`: engine delta ×
## `time_scale.delta_multiplier` with fractional-µs carry.
func _advance_from_engine_delta(delta : float) -> void:
	if _clock_group == null:
		return
	var multiplier := ClockPacing.DEFAULT_DELTA_MULTIPLIER if time_scale == null else time_scale.delta_multiplier
	if not is_finite(multiplier):
		# A non-finite rate would poison the fractional carry permanently.
		_pending_delta_microseconds = 0.0
		return
	if multiplier <= 0.0:
		return  # host-wide pause: no advancement
	if not is_finite(delta) or delta <= 0.0:
		return
	var added_microseconds : float = delta * multiplier * CalendarTimeUtils.MICROSECONDS_PER_SECOND
	if not is_finite(added_microseconds):
		_pending_delta_microseconds = 0.0
		return
	_pending_delta_microseconds += added_microseconds
	var delta_microseconds := int(floor(_pending_delta_microseconds))
	_pending_delta_microseconds -= float(delta_microseconds)
	if delta_microseconds > 0:
		_clock_group.advance_all(delta_microseconds)

## Default 1000x TimeScale for a host with none authored. Not the calendar's
## TimeScale, which is the unit schema, not the runtime rate.
func _resolve_default_time_scale() -> TimeScale:
	var default := TimeScale.new()
	# TimeScale.new() already defaults delta_multiplier to ClockPacing.DEFAULT_DELTA_MULTIPLIER.
	return default

func _propagate_time_scale_to_clocks() -> void:
	if _clock_group == null:
		return
	for clock in _clock_group.clocks:
		if clock != null:
			clock.time_scale = time_scale
