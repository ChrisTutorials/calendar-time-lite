class_name CalendarUnits
extends Resource
## Authored calendar-unit structure: the shape of in-game time
# See issue #318.
##
## This is the calendar-unit base of `TimeScale`. It defines how many seconds
## make a minute, hour, and day. Runtime pacing (the engine-to-game rate) is
## exposed separately by `ClockPacing`, while the current `GameCalendar` export
## remains the compatibility `TimeScale` resource.

## Number of seconds in a gameplay minute.
@export var seconds_per_minute = 60

## Number of minutes in an hour.
@export var minutes_per_hour = 60

## Number of hours in a day.
@export var hours_per_day = 24

## Returns a single hour measured in seconds.
var seconds_per_hour :
	get:
		return seconds_per_minute * minutes_per_hour

## Returns a single day measured in seconds.
var seconds_per_day : float :
	get:
		return seconds_per_minute * minutes_per_hour * hours_per_day
