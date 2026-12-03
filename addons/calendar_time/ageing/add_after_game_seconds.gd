class_name AddAfterGameSeconds
extends Node
## Adds a int value to a target node with add(int) method when
## a number of game seconds have elapsed on the TimeSignalBus. [br][br]
## You can stop this node from executing by setting process_mode to disabled

## Where to receive updates to the current date time from

## `ClockValidator` is preloaded here to validate this timer's clock binding.
const ClockValidator := preload("res://addons/calendar_time/utils/clock_validator.gd")

## Elapsed game seconds from this clock drive the deferred-add timer.
@export var clock : GameClock :
	set(value):
		if clock == value:
			return

		_disconnect_clock()
		clock = value
		if clock != null:
			last_update_secs = clock.game_seconds()
			# Re-derive interval_secs: a different clock may have a
			# different calendar / time scale.
			if is_instance_valid(interval) and clock.calendar != null:
				interval_secs = interval.as_game_seconds(clock.calendar.get_scale())
			if is_inside_tree():
				_connect_clock()

## Node added as a child once the bound clock reaches the configured game-seconds threshold.
@export var target_node : Node

## Add this to the target_node per period
@export var seconds_amount = 1

## Number of age values per increase
@export var interval : GameTimeDuration :
	set(value):
		interval = value
		
		if is_instance_valid(interval) and clock != null and clock.calendar != null:
			interval_secs = interval.as_game_seconds(clock.calendar.get_scale())

## Accrued time that has no been used in adding value to the target node yet
var remainder_secs : float

## The last time in seconds that this component was updated
var last_update_secs = 0.0

## The amount of secs that should elapse between adds
var interval_secs : float

## Total number of times this component has called add on the target(s)
var total_adds = 0

func _init(p_target : Node = null, 
		p_clock : GameClock = null,
		p_interval : GameTimeDuration = null,
		p_amount : int = seconds_amount):
	target_node = p_target
	clock = p_clock
	interval = p_interval
	seconds_amount = p_amount

func _ready() -> void:
	if not ClockValidator.validate_clock(clock, "AddAfterGameSeconds '%s'" % name):
		return
	if not _validate_dependencies():
		return
	_connect_clock()

## Validate required dependencies before connecting signals or running updates.
## Returns false and leaves the node idle when a dependency is missing.
## Logs the specific missing dep so authoring errors fail fast.
func _validate_dependencies() -> bool:
	if target_node == null:
		CalendarTimeLogger.error(
			"AddAfterGameSeconds",
			"AddAfterGameSeconds '%s' has no target_node. Set `target_node` in the inspector (or pass via _init)." % name
		)
		return false
	if not target_node.has_method("add"):
		CalendarTimeLogger.error(
			"AddAfterGameSeconds",
			"AddAfterGameSeconds '%s' target_node '%s' has no `add()` method. The target must implement `add(amount)`." % [name, target_node.name]
		)
		return false
	if interval == null:
		CalendarTimeLogger.error(
			"AddAfterGameSeconds",
			"AddAfterGameSeconds '%s' has no interval. Set `interval` in the inspector (or pass via _init)." % name
		)
		return false
	if clock == null or clock.calendar == null:
		CalendarTimeLogger.error(
			"AddAfterGameSeconds",
			"AddAfterGameSeconds '%s' clock has no calendar. Bind a GameCalendar to the clock (inspector → calendar)." % name
		)
		return false
	if interval_secs <= 0.0:
		# Re-derive in case interval was set before clock/calendar
		# were bound.
		interval_secs = interval.as_game_seconds(clock.calendar.get_scale())
		if interval_secs <= 0.0:
			CalendarTimeLogger.error(
				"AddAfterGameSeconds",
				"AddAfterGameSeconds '%s' interval resolves to %s game-seconds (must be > 0)." % [name, interval_secs]
			)
			return false
	return true

func _exit_tree() -> void:
	_disconnect_clock()

func _connect_clock() -> void:
	if clock == null:
		return
	if not clock.signal_bus.game_seconds_advanced.is_connected(_on_game_seconds_advanced):
		clock.signal_bus.game_seconds_advanced.connect(_on_game_seconds_advanced)

func _disconnect_clock() -> void:
	if clock == null:
		return
	if clock.signal_bus.game_seconds_advanced.is_connected(_on_game_seconds_advanced):
		clock.signal_bus.game_seconds_advanced.disconnect(_on_game_seconds_advanced)

func _on_game_seconds_advanced(_p_change : float, p_total : float) -> void:
	update(p_total)

## Processes adding of game seconds change to this component
## and any add function calls that may be needed on the add target
## as a result
func update(p_game_seconds : float) -> int :
	if process_mode == PROCESS_MODE_DISABLED:
		return 0

	var valid_target = is_instance_valid(target_node)

	if not valid_target:
		CalendarTimeLogger.error("AddAfterGameSeconds", "No targets set. Returning 0 for no adds completed")
		return 0

	if interval_secs <= 0.0:
		# defensive guard for the divide-by-zero that the
		# _validate_dependencies() check would normally catch at
		# _ready time. If a consumer reassigns `interval` to
		# something invalid at runtime (or zero), fail loudly
		# instead of producing NaN.
		CalendarTimeLogger.error(
			"AddAfterGameSeconds",
			"AddAfterGameSeconds '%s' has interval_secs <= 0 (%s). Skipping update." % [name, interval_secs]
		)
		return 0

	# Guard against backward clock movement (e.g. load from save). Negative
	# elapsed would produce negative add counts and corrupt progression.
	var elapsed : float = p_game_seconds - last_update_secs
	if elapsed < 0.0:
		CalendarTimeLogger.warn("AddAfterGameSeconds",
			"AddAfterGameSeconds '%s' detected backward clock movement (%.2f < %.2f). Resetting." %
			[name, p_game_seconds, last_update_secs])
		last_update_secs = p_game_seconds
		remainder_secs = 0.0
		return 0

	var process_seconds = elapsed + remainder_secs

	var times_to_add = int(process_seconds / interval_secs)
	remainder_secs = process_seconds - (times_to_add * interval_secs)
	
	var times_added = 0
	
	for i in times_to_add:
		if valid_target:
			target_node.add(seconds_amount)
			
		times_added += 1
		
	last_update_secs = p_game_seconds
	total_adds += times_added

	return times_to_add
