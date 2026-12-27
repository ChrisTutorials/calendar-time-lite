## Calendar resource: unit conversions, date arithmetic, and year structure.
class_name GameCalendar
extends Resource

# Internal coordinators (#319): loaded by explicit path, no global class_name.

const CalendarLogic := preload("res://addons/calendar_time/game_time/game_calendar/calendar_logic.gd")

const CalendarStructure := preload("res://addons/calendar_time/game_time/game_calendar/calendar_structure.gd")

const CalendarValidator := preload("res://addons/calendar_time/game_time/game_calendar/calendar_validator.gd")

const CalendarConfiguration := preload("res://addons/calendar_time/game_time/game_calendar/calendar_configuration.gd")

## UI display name.
@export var display_name : StringName = &""

## Years the calendar represents, recycled in sequence after the last. At
## least one is required.
@export var years: Array[GameYear] = [] :
	set(value):
		years = value
		_invalidate_calendar_logic()

		if years.is_empty():
			CalendarTimeLogger.warn("GameCalendar", "Game calendar %s must have at least one game year set." % resource_name)

## Number of days in one week for this calendar.
@export var days_per_week: int = 7:
	set(value):
		days_per_week = value
		_invalidate_calendar_logic()

## The array index that the first day of the week starts at
@export var start_day_of_week_index: int = 0:
	set(value):
		start_day_of_week_index = value
		_invalidate_calendar_logic()

@export_group("Calendar units")
## Sets seconds per minute, minutes per hour and hours per day. The calendar
## ignores Delta Multiplier. Set the rate on [member TimeHost.time_scale].
@export var time_scale: TimeScale = TimeScale.new():
	set(value):
		time_scale = value
		_invalidate_calendar_logic()

@export_group("")
## Named phases of a day (dawn, day, dusk, night). Each `TimeOfDay` has an
## `HoursTime` enter-time; `DayNightCycleService` derives transitions from this
## list. Calendars own the schedule, so clocks sharing a calendar share phases.
@export var times_of_day : Array[TimeOfDay] = [] :
	set(value):
		times_of_day = value
		if not times_of_day.is_empty():
			times_of_day.sort_custom(TimeOfDay.sort_ascending_enter_time)

## Date that the calendar treats as its epoch or first day.
var start_date = GameDate.new(1, 1, 1) :
	set(value):
		if not is_instance_valid(start_date):
			start_date = value
			_invalidate_calendar_logic()
			notify_property_list_changed()
		else:
			CalendarTimeLogger.error("GameCalendar", "Start date is read-only and cannot be changed after the script starts.")

func _init(p_years : Array[GameYear] = [], p_time_scale : TimeScale = null):
	if not p_years.is_empty():
		years = p_years

	if p_time_scale:
		time_scale = p_time_scale

var _calendar_logic: CalendarLogic :
	get:
		if _calendar_logic == null: # Lazy initialization.
			# Fail safe: malformed calendar/time-scale resources resolve to
			# deterministic defaults instead of crashing.

			var structure: CalendarStructure = null
			if not years.is_empty():
				structure = CalendarStructure.new(years)

			var safe := CalendarValidator.resolve_safe(structure, time_scale)
			if safe["fallback_used"]:
				CalendarTimeLogger.warn("GameCalendar", "Calendar/time-scale resource for '%s' was malformed; using deterministic safe fallback." % resource_name)
			# Non-positive days_per_week would modulo-by-zero in WeekManager; clamp to 7.

			var safe_days_per_week := days_per_week if days_per_week > 0 else 7
			if safe_days_per_week != days_per_week:
				CalendarTimeLogger.error("GameCalendar", "days_per_week must be > 0 (got %d); using 7." % days_per_week)
			_calendar_logic = CalendarLogic.new(safe["scale"], start_date, safe["structure"].years, safe_days_per_week, start_day_of_week_index)

		return _calendar_logic

func _invalidate_calendar_logic() -> void:
	_calendar_logic = null

## Advance a DateTime by game seconds.
func advance_date_time(p_start_date_time: DateTime, p_advance_seconds: float) -> DateTime:
	return _calendar_logic.advance_date_time(p_start_date_time, p_advance_seconds)

## GameYear for `year_number`.
func get_game_year(year_number: int) -> GameYear:
	return _calendar_logic.get_game_year(year_number)

## EventDay for `p_date`, if any.
func get_event_day(p_date : GameDate) -> EventDay:
	return _calendar_logic.get_event_day(p_date)

## GameMonth for a date's year and month values.
func get_game_month(date: GameDate) -> GameMonth:
	return _calendar_logic.get_game_month(date)

## Day-of-week index for `p_date`.
func get_day_of_week_index(p_date: GameDate) -> int:
	return _calendar_logic.get_day_of_week_index(p_date)

## Days per week.
func get_days_per_week() -> int:
	return _calendar_logic.days_per_week

## Number of whole days from `p_old` to `p_new` (negative when `p_new` is earlier).
func get_days_between(p_old : GameDate, p_new : GameDate) -> int:
	return _calendar_logic.get_days_between(p_old, p_new)

## Number of whole months from `p_start_date` to `p_end_date` (negative when earlier).
func get_months_between(p_start_date : GameDate, p_end_date : GameDate) -> int:
	return _calendar_logic.get_months_between(p_start_date, p_end_date)

## Days elapsed in `p_date`'s year.
func get_days_into_year(p_date : GameDate) -> int:
	return _calendar_logic.get_days_into_year(p_date)

## Day after `p_date`.
func get_next_day(p_date : GameDate) -> GameDate:
	return _calendar_logic.get_next_day(p_date)

## Next day, optionally at `p_desired_time`.
func get_next_date_time(p_current : DateTime, p_desired_time : HoursTime = null) -> DateTime:
	return _calendar_logic.get_next_date_time(p_current, p_desired_time)

## The GameDate immediately before `p_date` (handles month and year rollover).
func get_previous_date(p_date : GameDate) -> GameDate:
	return _calendar_logic.get_previous_date(p_date)

## Game seconds at the start of `p_date`.
func get_seconds_from_date(p_date : GameDate) -> float:
	return _calendar_logic.get_seconds_from_date(p_date)

## Game seconds of `p_moment`'s most recent occurrence before `p_current_dt`.
func get_last_hours_time_as_secs(p_moment : HoursTime, p_current_dt : DateTime) -> float:
	return _calendar_logic.get_last_hours_time_as_secs(p_moment, p_current_dt)

## Most recent DateTime at which `p_moment` occurred (yesterday's when later in the day).
func get_last_hours_time_as_date_time(p_moment : HoursTime, p_current_dt : DateTime) -> DateTime:
	return _calendar_logic.get_last_hours_time_as_date_time(p_moment, p_current_dt)

## Runtime validation.
func validate_runtime() -> bool:
	return _calendar_logic.validate_runtime()

## The active time scale.
func get_scale() -> TimeScale:
	return _calendar_logic.get_scale()

## Game seconds for a DateTime.
func get_seconds_from_date_time(p_date_time: DateTime) -> float:
	return _calendar_logic.get_seconds_from_date_time(p_date_time)

## Canonical versioned configuration descriptor for compatibility checks;
## JSON-safe, with no Resource or Node references.
func configuration_descriptor() -> Dictionary:
	return CalendarConfiguration.descriptor(self)

## SHA-256 fingerprint of the authored configuration for save-compat checks.
func configuration_hash() -> String:
	return CalendarConfiguration.fingerprint(self)

## Whether a saved descriptor or hash matches this calendar.
func is_configuration_compatible(p_saved_configuration : Variant) -> bool:
	return CalendarConfiguration.matches(self, p_saved_configuration)

## Compact deterministic fingerprint of this calendar's configuration, used by
## TimeSnapshot to detect incompatible changes. Captures what affects
## microsecond-to-date mapping: year structure, days-per-week, start day, and
## unit scale. It intentionally omits the start date and time-of-day phases.
## Prefer `configuration_hash()` for the complete versioned descriptor.
func get_config_identity() -> String:
	var parts : PackedStringArray = []

	for year in years:
		if year == null:
			continue
		var month_days : PackedInt32Array = []
		for m in year.months:
			if m != null:
				month_days.append(m.days)
		parts.append("y:%d:%s" % [year.months.size(), ",".join(PackedStringArray(str(month_days).split(",")))])
	parts.append("dpw:%d" % days_per_week)
	parts.append("dow:%d" % start_day_of_week_index)
	if time_scale != null:
		parts.append("ts:%d:%d:%d" % [time_scale.seconds_per_minute, time_scale.minutes_per_hour, time_scale.hours_per_day])

	var raw := "|".join(parts)
	var h : int = 0
	for i in range(raw.length()):
		h = (h * 31 + raw.unicode_at(i)) & 0x7fffffff
	return "%x" % h
