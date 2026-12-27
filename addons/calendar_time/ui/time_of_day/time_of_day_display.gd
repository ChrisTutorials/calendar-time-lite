extends Control
## Shows the current time of day in a label

## Where to receive signals for time of day

const DayNightCycleServiceLogic := preload("res://addons/calendar_time/day_night_cycle/service/logic/day_night_cycle_service_logic.gd")

const ClockValidator := preload("res://addons/calendar_time/utils/clock_validator.gd")

@export var clock : GameClock :
	set(value):
		# Guard every disconnect so the setter is idempotent: assigning the
		# same clock twice, rebinding after an external disconnect, or a
		# teardown race must never raise "signal not connected" (lifecycle
		# contract).
		if clock != null:
			if clock.signal_bus.time_of_day_changed.is_connected(_on_time_of_day_changed):
				clock.signal_bus.time_of_day_changed.disconnect(_on_time_of_day_changed)
			if clock.signal_bus.clock_state_loaded.is_connected(_on_clock_state_loaded):
				clock.signal_bus.clock_state_loaded.disconnect(_on_clock_state_loaded)

		clock = value

		if clock != null:
			if not clock.signal_bus.time_of_day_changed.is_connected(_on_time_of_day_changed):
				clock.signal_bus.time_of_day_changed.connect(_on_time_of_day_changed)
			# A save load restores the clock without emitting `time_of_day_changed`
			# (`TimeHost.load_state` emits `clock_state_loaded` only). Subscribe so
			# the display refreshes immediately on load even when the clock is paused.
			if not clock.signal_bus.clock_state_loaded.is_connected(_on_clock_state_loaded):
				clock.signal_bus.clock_state_loaded.connect(_on_clock_state_loaded)
			# synchronize from current clock state without
			# broadcasting to unrelated consumers. Read-only: computes
			# the current time-of-day locally instead of commanding the
			# shared clock to republish.
			_sync_current_state()

@export_group("Internal Nodes")
@export var bg_rect : ColorRect
@export var time_of_day_label : Label

func _on_time_of_day_changed(p_tod : TimeOfDay, _p_last : TimeOfDay) -> void:
	# defensive null-guards on the UI nodes so a missing
	# label or bg_rect (e.g. authoring error in the scene) doesn't
	# crash the consumer when the signal fires. Log once per failure
	# and skip the update.
	if time_of_day_label == null:
		CalendarTimeLogger.error(
			"TimeOfDayDisplay",
			"TimeOfDayDisplay '%s' has no time_of_day_label. Set `time_of_day_label` in the inspector." % name
		)
		return
	if bg_rect == null:
		CalendarTimeLogger.error(
			"TimeOfDayDisplay",
			"TimeOfDayDisplay '%s' has no bg_rect. Set `bg_rect` in the inspector." % name
		)
		return
	# Guard against null TimeOfDay payload (e.g. empty times_of_day or reload transition).
	if p_tod == null:
		return
	# Set label text and colors
	time_of_day_label.text = p_tod.display_name
	bg_rect.color = p_tod.tint_color

func _on_clock_state_loaded() -> void:
	_sync_current_state()

func _ready() -> void:
	if not ClockValidator.validate_clock(clock, "TimeOfDayDisplay '%s'" % name):
		return
	# fail fast on missing UI nodes. Without this, the
	# signal handler would crash the first time the clock emits
	# `time_of_day_changed` if `bg_rect` or `time_of_day_label` is
	# unbound.
	if time_of_day_label == null:
		CalendarTimeLogger.error(
			"TimeOfDayDisplay",
			"TimeOfDayDisplay '%s' has no time_of_day_label. The label is required for display." % name
		)
	if bg_rect == null:
		CalendarTimeLogger.error(
			"TimeOfDayDisplay",
			"TimeOfDayDisplay '%s' has no bg_rect. The bg_rect is required for tint display." % name
		)
	# Retry synchronization now that all dependencies are valid.
	_sync_current_state()

## Synchronize from the current clock state without broadcasting.
## Reads clock.date_time() and finds the matching TimeOfDay from the
## calendar's times_of_day list. Pure read, no signal emission.
func _sync_current_state() -> void:
	if clock == null or clock.calendar == null:
		return
	if clock.calendar.times_of_day.is_empty():
		return
	var dt : DateTime = clock.date_time()
	var logic := DayNightCycleServiceLogic.new(clock.calendar.times_of_day, clock.calendar)
	var tod : TimeOfDay = logic.calculate_time_of_day(dt)
	if tod != null and time_of_day_label != null and bg_rect != null:
		time_of_day_label.text = tod.display_name
		bg_rect.color = tod.tint_color
