class_name GameMonth
extends Resource

## Human-readable name of this month, shown in calendars and UI.
@export var display_name = ""
## Number of days this month contains.
@export_range(0,9999) var days := 30

## Defines special days during the month that events can occur
##
## Event days will be emitted on TimeSignalBus when entered.
@export var event_days : Dictionary[int, EventDay]

func _init(p_days : int = 30, p_name : String = ""):
	days = p_days
	display_name = p_name
