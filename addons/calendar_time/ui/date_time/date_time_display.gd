class_name DateTimeDisplay
extends Control
## Shows the current date time represented in text labels

# Resource where to connect to date time signals from

## `ClockValidator` is preloaded here to validate the clock bound to this display.
const ClockValidator := preload("res://addons/calendar_time/utils/clock_validator.gd")

## Format rules used to render the displayed time and date text.
@export var time_format : TimeFormat

## Defaults to global if unset
@export var clock : GameClock :
	set(value):
		# Guard every disconnect so the setter is idempotent: assigning the
		# same clock twice, rebinding after an external disconnect, or a
		# teardown race must never raise "signal not connected". Mirrors the
		# guarded pattern used by DayNightCycleService and TimeEventMessenger
		# (lifecycle contract).
		if clock != null:
			if clock.signal_bus.date_time_changed.is_connected(_on_date_time_changed):
				clock.signal_bus.date_time_changed.disconnect(_on_date_time_changed)
			if clock.signal_bus.clock_state_loaded.is_connected(_on_clock_state_loaded):
				clock.signal_bus.clock_state_loaded.disconnect(_on_clock_state_loaded)

		clock = value

		if clock != null:
			if not clock.signal_bus.date_time_changed.is_connected(_on_date_time_changed):
				clock.signal_bus.date_time_changed.connect(_on_date_time_changed)
			# A load restores the clock without emitting `date_time_changed`:
			# `TimeHost.load_state` calls `publish_state_loaded()`, which emits
			# `clock_state_loaded` only. Without this connection the display keeps
			# the pre-load text until the clock happens to tick again, and a paused
			# clock never does, so a loaded save showed the old date indefinitely.
			if not clock.signal_bus.clock_state_loaded.is_connected(_on_clock_state_loaded):
				clock.signal_bus.clock_state_loaded.connect(_on_clock_state_loaded)
			# Synchronize after the scene has assigned all exported properties.
			# Scene instantiation applies properties in file order, so validating
			# here can report false errors before time_format and label paths exist.
			if is_node_ready():
				_sync_current_state()

## When true, the time display includes a seconds component.
@export var show_seconds : bool = true

@export_group("Internal Nodes")
## Label node that shows the current time.
@export var time_label : Label
## Label node that shows the current date.
@export var date_label : Label

func _ready() -> void:
	if not _validate_dependencies():
		return
	# Retry synchronization now that all dependencies are valid.
	# The clock setter may have run before _ready (scene-authored
	# binding), when time_format/labels weren't assigned yet.
	_sync_current_state()

## Synchronize from the current clock state without waiting for a
## signal. Used when the clock is assigned after the host has already
## published its initial state
func _sync_current_state() -> void:
	if not _validate_dependencies():
		return
	var dt : DateTime = clock.date_time()
	update_time_label(dt.time)
	update_date_label(dt.date)

## Refreshes the time label from the given hours-time value.
func update_time_label(p_hours_time : HoursTime) -> void:
	time_label.text = time_format.get_formatted_time(p_hours_time, show_seconds)
	
## Refreshes the date label from the given game date.
func update_date_label(p_game_date : GameDate) -> void:
	var formatted = time_format.get_formatted_date(p_game_date, clock.calendar)
	date_label.text = formatted

func _on_date_time_changed(p_new : DateTime, p_old : DateTime) -> void:
	if not _validate_dependencies():
		return
	update_time_label(p_new.time)
	update_date_label(p_new.date)

## Repaint from the restored clock state after a save is loaded.
func _on_clock_state_loaded() -> void:
	_sync_current_state()

func _validate_dependencies() -> bool:
	if not ClockValidator.validate_clock(clock, "DateTimeDisplay '%s'" % name):
		return false

	if not is_instance_valid(clock.calendar):
		CalendarTimeLogger.error("DateTimeDisplay", "DateTimeDisplay '%s' requires GameClock.calendar to be set. Please assign a GameCalendar to your GameClock resource." % name)
		return false
	
	if not is_instance_valid(time_format):
		CalendarTimeLogger.error("DateTimeDisplay", "DateTimeDisplay '%s' requires a TimeFormat resource. Please assign it in the Inspector." % name)
		return false
	
	if not is_instance_valid(time_label):
		CalendarTimeLogger.error("DateTimeDisplay", "DateTimeDisplay '%s' requires a time_label Label. Please assign it in the Inspector." % name)
		return false
	
	if not is_instance_valid(date_label):
		CalendarTimeLogger.error("DateTimeDisplay", "DateTimeDisplay '%s' requires a date_label Label. Please assign it in the Inspector." % name)
		return false
	
	return true
