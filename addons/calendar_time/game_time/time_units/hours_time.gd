class_name HoursTime
extends Resource
## Time code in human readable format

## Whole hours represented by this time value.
@export_range(0, 24, 1, "or_greater") var hours : int = 0 :
	set(value):
		hours = max(value, 0)
		
		if value < 0:
			CalendarTimeLogger.warn("HoursTime", "Tried setting hours to negative time value, setting to 0")
## Whole minutes represented by this time value.
@export_range(0, 60, 1, "or_greater") var minutes : int = 0 :
	set(value):
		minutes = max(value, 0)
		
		if value < 0:
			CalendarTimeLogger.warn("HoursTime", "Tried setting minutes to negative time value, setting to 0")
## Seconds represented by this time value.
@export_range(0, 60, 1, "or_greater") var seconds : float = 0 :
	set(value):
		seconds = maxf(value, 0)
		
		if value < 0:
			CalendarTimeLogger.warn("HoursTime", "Tried setting seconds to negative time value, setting to 0")
			
## Format string that renders this time value as hours, minutes, and seconds.
const STRING_FORMAT = "%dh : %dm : %ds"

func _init(p_hours : float = 0, p_minutes : int = 0, p_seconds : float = 0):
	seconds = p_seconds
	minutes = p_minutes
	hours = p_hours

## Calculates the total seconds and returns it based off of the time_scale
func as_game_seconds(time_scale : TimeScale) -> float:
	var hours_seconds = time_scale.seconds_per_hour * hours
	var minutes_seconds = time_scale.seconds_per_minute * minutes
	var total = hours_seconds + minutes_seconds + seconds
	return total
	
## Converts a number of seconds to HoursTime using a given time_scale.
## The result is the time-of-day component only (hours, minutes, seconds
## within a single day). Days are discarded via fmod.
static func from_game_seconds(p_seconds : float, time_scale : TimeScale) -> HoursTime:
	# Wrap into [0, seconds_per_day) so the result is the time within
	# the current game day. Negative inputs wrap correctly.
	var remainder := fmod(p_seconds, time_scale.seconds_per_day)
	if remainder < 0:
		remainder += time_scale.seconds_per_day
	if remainder >= time_scale.seconds_per_day:
		remainder = 0.0
	var hours := int(remainder / time_scale.seconds_per_hour)
	remainder -= hours * time_scale.seconds_per_hour
	var minutes := int(remainder / time_scale.seconds_per_minute)
	remainder -= minutes * time_scale.seconds_per_minute
	return HoursTime.new(hours, minutes, remainder)

## Checks if the hours, minutes, and seconds are the same in the p_time
##
## Returns true if all time values are the same
func is_same_time(p_time : HoursTime) -> bool:
	var same_hours = p_time.hours == hours
	var same_minutes = p_time.minutes == minutes
	var same_seconds = p_time.seconds == seconds
	var same = same_hours && same_minutes && same_seconds
	return same

## True when this time is after second_time (hours > minutes > seconds scale).
func is_after(second_time : HoursTime) -> bool:
	if hours > second_time.hours: return true
	if hours < second_time.hours: return false
	if minutes > second_time.minutes: return true
	if minutes < second_time.minutes: return false
	if seconds > second_time.seconds: return true
	if seconds < second_time.seconds: return false
	
	return false

## Converts an HoursTime object to a state dictionary
func to_dict() -> Dictionary:
	var state := {
		"hours": hours,
		"minutes": minutes,
		"seconds": seconds
	} as Dictionary[String, Variant]
	return state

## Loads a state dictionary to the hours_time object.
## Coerces JSON numbers (float) to the property types so save reloads
## stay independent of [code]class_name[/code] and inspector type renames.
func from_dict(state: Dictionary) -> void:
	if state.has("hours"):
		hours = int(state["hours"])
	else:
		CalendarTimeLogger.error("HoursTime", "Hours state is null on " + str(get_path))
	if state.has("minutes"):
		minutes = int(state["minutes"])
	else:
		CalendarTimeLogger.error("HoursTime", "Minutes state is null on " + str(get_path))
	if state.has("seconds"):
		seconds = float(state["seconds"])
	else:
		CalendarTimeLogger.error("HoursTime", "Seconds state is null on " + str(get_path))

func _to_string() -> String:
	return STRING_FORMAT % [hours, minutes, seconds]
