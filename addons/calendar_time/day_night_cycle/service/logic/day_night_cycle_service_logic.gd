extends RefCounted

var times_of_day : Array[TimeOfDay]
## The calendar used for all date math. Sourced from the GameClock by the owning
## DayNightCycleService and refreshed once the clock's calendar is available.
var calendar : GameCalendar

func _init(p_times_of_day : Array[TimeOfDay], p_calendar : GameCalendar = null):
	times_of_day = p_times_of_day
	times_of_day.sort_custom(TimeOfDay.sort_ascending_enter_time)
	calendar = p_calendar

## Returns the time of day in the times_of_day array that comes just before the
## parameter p_tod. Returns null when the list is empty or p_tod is not in it
## (negative indexing would otherwise wrap to an invalid entry).
func get_previous_time_of_day(p_tod : TimeOfDay) -> TimeOfDay:
	if times_of_day.is_empty() or p_tod == null:
		return null
	var current_index : int = times_of_day.find(p_tod)
	if current_index < 0:
		return null

	for i in range(current_index - 1, -1, -1):
		var candidate : TimeOfDay = times_of_day[i]
		if candidate != null and candidate.validate():
			return candidate

	return _last_valid_tod()

## Get the time of day that starts on or after the current p_date_time
## that comes before the next one that hasn't started yet
func calculate_time_of_day(p_date_time : DateTime) -> TimeOfDay:
	var matching_tod : TimeOfDay
	var closest_before : int = -1
	var closest_seconds_in_past = INF
	var num_tods = times_of_day.size()
	var found_valid : bool = false

	var current_dt_secs = calendar.get_seconds_from_date_time(p_date_time)

	for i in range(num_tods):
		var tod = times_of_day[i]
		if tod == null || not tod.validate():
			continue
		found_valid = true

		var last_occurance_secs = calendar.get_last_hours_time_as_secs(tod.enter_time, p_date_time)
		var seconds_in_past = current_dt_secs - last_occurance_secs

		if seconds_in_past >= 0 and seconds_in_past < closest_seconds_in_past:
			closest_seconds_in_past = seconds_in_past
			closest_before = i
		elif closest_before == -1 and seconds_in_past < 0:
			# If no TOD has started yet today, track the latest TOD from yesterday
			var seconds_until_today = -seconds_in_past
			if seconds_until_today < closest_seconds_in_past:
				closest_seconds_in_past = seconds_until_today
				closest_before = i

	if closest_before != -1:
		return times_of_day[closest_before]
	elif found_valid:
		# Valid entries exist but none matched/started: fall back to the
		# first VALID entry (index of the earliest valid TOD), not
		# times_of_day[0] which may be an invalid entry.
		for i in range(num_tods):
			var tod = times_of_day[i]
			if tod != null and tod.validate():
				return tod
		return null
	else:
		# Empty list OR every entry is null/invalid: never return an
		# invalid entry as if it were a stage.
		return null

## Using hours time, find the appropriate time of day that matches by
## enter time in the times_of_day array
func calculate_time_of_day_with_hours_time(p_hours_time: HoursTime) -> TimeOfDay:
	var current_seconds = p_hours_time.as_game_seconds(calendar.get_scale())
	var previous_tod: TimeOfDay = null

	for i in range(times_of_day.size()):
		var tod = times_of_day[i]
		if tod == null or not tod.validate():
			continue

		var enter_seconds = tod.enter_time.as_game_seconds(calendar.get_scale())

		if enter_seconds == current_seconds:
			return tod

		if enter_seconds < current_seconds:
			previous_tod = tod
			continue

		# First valid TOD is later than the current time: wrap to the LAST valid
		# entry (yesterday's stage). Never times_of_day.back(), which may
		# be an invalid entry in a partially-valid list.
		if previous_tod == null:
			return _last_valid_tod()

		break

	return previous_tod

## Last VALID entry in the list (or null when none). Skips null/invalid
## entries so callers never receive an unusable TimeOfDay.
func _last_valid_tod() -> TimeOfDay:
	for i in range(times_of_day.size() - 1, -1, -1):
		var tod = times_of_day[i]
		if tod != null and tod.validate():
			return tod
	return null

## Gets the last game DateTime when a valid TimeOfDay was entered, relative to
## the given current DateTime.
func get_last_enter_time(p_tod : TimeOfDay, p_current_dt : DateTime) -> DateTime:
	if not times_of_day.has(p_tod):
		CalendarTimeLogger.error("DayNightCycleServiceLogic", "Logic does not have %s so it has never occurred. Use Times of Day set on the Day Night Cycle Service." % p_tod)
		return DateTime.new()

	var already_occurred = p_tod.enter_time.is_after(p_current_dt.time)
	var last_enter : DateTime

	if already_occurred:
		var previous_date = calendar.get_previous_date(p_current_dt.date)
		last_enter = DateTime.new(previous_date, p_tod.enter_time)
	else:
		last_enter = DateTime.new(p_current_dt.date, p_tod.enter_time)

	return last_enter
