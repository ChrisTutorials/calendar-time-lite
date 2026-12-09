class_name DateChangeEvent
extends RefCounted
## Transient payload for `date_changed`: reference counted, so it is freed once
## the emit returns and its handlers drop it. Handlers may retain it.

## The new calendar date after the transition.
var new_date : GameDate

## The calendar date before the transition.
var old_date : GameDate

## Signed whole-day difference from `old_date` to `new_date`.
var change : int

## Calendar whose date changed. Null is allowed for manually-created events.
var calendar : GameCalendar

func _init(p_new : GameDate, p_old : GameDate, p_days_change : int, p_calendar : GameCalendar = null):
	new_date = p_new
	old_date = p_old
	change = p_days_change
	calendar = p_calendar
