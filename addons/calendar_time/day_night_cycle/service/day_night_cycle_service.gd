## Derives time-of-day transitions from a clock and emits
## `time_of_day_changed` / `day_night_transition_progress_changed` on its bus.
## Instantiated by `TimeHost` per clock.
##
## Reads `times_of_day` from `clock.calendar`: the calendar is the schema and
## clocks inherit its times_of_day, so this service does not own a list.
class_name DayNightCycleService
extends RefCounted

## Cycle math for the day-night service.
const DayNightCycleServiceLogic := preload("res://addons/calendar_time/day_night_cycle/service/logic/day_night_cycle_service_logic.gd")
## Validates the bound clock.
const ClockValidator := preload("res://addons/calendar_time/utils/clock_validator.gd")

## Clock whose date and time drive the day-night cycle. Set by the host.
var clock : GameClock :
	set(value):
		# Guard disconnects so rebinding is idempotent and never raises
		# "signal not connected".
		if clock != null:
			if clock.signal_bus.date_time_changed.is_connected(_on_date_time_changed):
				clock.signal_bus.date_time_changed.disconnect(_on_date_time_changed)
			if clock.signal_bus.clock_state_loaded.is_connected(_on_clock_state_loaded):
				clock.signal_bus.clock_state_loaded.disconnect(_on_clock_state_loaded)

		clock = value

		if clock != null:
			clock.signal_bus.date_time_changed.connect(_on_date_time_changed)
			clock.signal_bus.clock_state_loaded.connect(_on_clock_state_loaded)
			_logic.calendar = clock.calendar

		# Re-derive immediately so a late-bound clock exposes a sensible time_of_day.
		_recompute_time_of_day()
	get:
		return clock

## Current time-of-day; `null` when unbound or the calendar has no TODs.
var time_of_day : TimeOfDay
## Most recently entered stage, used to detect transitions.
var last_time_of_day : TimeOfDay
## Progress through the active time-of-day lighting transition.
var transition_progress : GameTimeProgress

var _logic : DayNightCycleServiceLogic

func _init(p_clock : GameClock = null) -> void:
	_logic = DayNightCycleServiceLogic.new(
		[] if p_clock == null or p_clock.calendar == null else p_clock.calendar.times_of_day,
		p_clock.calendar if p_clock != null else null,
	)
	if p_clock != null:
		clock = p_clock

## Disconnects from the source clock and clears derived state. Guarded so
## repeated rebinds never error.
func reset() -> void:
	_detach_transition_progress()
	clock = null
	time_of_day = null
	last_time_of_day = null
	if _logic != null:
		_logic.calendar = null

## Returns the time-of-day stage that precedes the given stage in the cycle.
func get_previous_time_of_day(p_tod : TimeOfDay) -> TimeOfDay:
	return _logic.get_previous_time_of_day(p_tod)

## Determines the active time-of-day stage for the given date and time.
func calculate_time_of_day(p_date_time : DateTime) -> TimeOfDay:
	return _logic.calculate_time_of_day(p_date_time)

## Determines the active time-of-day stage from an hours-time value.
func calculate_time_of_day_with_hours_time(p_hours_time : HoursTime) -> TimeOfDay:
	return _logic.calculate_time_of_day_with_hours_time(p_hours_time)

## Returns the date and time the given time-of-day stage was last entered.
func get_last_enter_time(p_tod : TimeOfDay) -> DateTime:
	return _logic.get_last_enter_time(p_tod, clock.date_time() if clock != null else DateTime.new())

## Validates that the service has a usable clock and a populated time-of-day set.
func validate() -> bool:
	var issues : Array[String] = []
	if not ClockValidator.validate_clock(clock, "DayNightCycleService"):
		issues.append("Requires a valid GameClock to be set.")
	elif not is_instance_valid(clock.calendar):
		issues.append("Requires a valid calendar to be set on the clock.")
	elif clock.calendar.times_of_day.is_empty():
		issues.append("Clock's calendar has no times_of_day set; DayNightCycleService will never emit time_of_day_changed.")

	for issue in issues:
		CalendarTimeLogger.error("DayNightCycleService", issue)

	return issues.size() == 0

func _on_date_time_changed(new : DateTime, _old : DateTime) -> void:
	_sync_calendar()
	if clock == null or _logic.calendar == null:
		_invalidate_state()
		return
	# Daily TODs depend only on time within the day, so use the cheaper
	# hours-time classification instead of date-aware calculate_time_of_day().
	var new_tod := _logic.calculate_time_of_day_with_hours_time(new.time)
	if new_tod == null:
		# Empty or all-invalid TOD list: clear stale state, do not keep the last stage.
		_invalidate_state()
		return
	if time_of_day != new_tod:
		_apply_time_of_day(new_tod, _logic.get_previous_time_of_day(new_tod))

func _on_clock_state_loaded() -> void:
	# A restore can return to the same period on an earlier day. Its old
	# transition may already be finished, so rebuild it from the saved instant.
	_invalidate_state()
	_recompute_time_of_day()

func _recompute_time_of_day() -> void:
	_sync_calendar()
	if clock == null or _logic.calendar == null:
		_invalidate_state()
		return
	var new_tod := _logic.calculate_time_of_day_with_hours_time(clock.date_time().time)
	if new_tod == null:
		_invalidate_state()
		return
	if time_of_day != new_tod:
		_apply_time_of_day(new_tod, _logic.get_previous_time_of_day(new_tod))

## Clears derived state when the source becomes unusable (no clock, no
## calendar, or empty TOD list). Does not emit `time_of_day_changed` with
## nulls: consumers cache the last TOD and a null emit would start a
## transition with null settings.
func _invalidate_state() -> void:
	_detach_transition_progress()
	time_of_day = null
	last_time_of_day = null

func _apply_time_of_day(p_new : TimeOfDay, p_last : TimeOfDay) -> void:
	last_time_of_day = p_last
	if time_of_day == p_new:
		return
	time_of_day = p_new
	if clock != null:
		clock.signal_bus.time_of_day_changed.emit(time_of_day, last_time_of_day)
	_set_transition_progress(time_of_day.create_transition_progress(clock))

func _set_transition_progress(p_progress : GameTimeProgress) -> void:
	if transition_progress != null and transition_progress != p_progress:
		transition_progress.clock = null
	transition_progress = p_progress
	if clock != null:
		clock.signal_bus.day_night_transition_progress_changed.emit(transition_progress)

## Disconnects and clears the active transition progress so replaced, reset, or
## reloaded transitions do not leak live listeners on `clock.signal_bus`.
func _detach_transition_progress() -> void:
	if transition_progress != null:
		transition_progress.clock = null
		transition_progress = null

## Keeps the logic's calendar in sync; it may only become available after binding.
func _sync_calendar() -> void:
	if clock == null:
		return
	var cal := clock.calendar
	if _logic.calendar != cal:
		_logic.calendar = cal
	# Refresh TODs so later edits to the calendar are picked up.
	if cal != null:
		_logic.times_of_day = cal.times_of_day
