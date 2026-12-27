class_name DateChangeRandomizer
extends Node
## Abstract base for a script makes a random selection and acts on DateChangeEvents

## `ClockValidator` is preloaded here to confirm the bound clock before randomizing.
const ClockValidator := preload("res://addons/calendar_time/utils/clock_validator.gd")

## Date changes on this clock trigger randomized option selection.
@export var clock : GameClock:
	set(value):
		_disconnect_clock()
		clock = value
		_connect_clock()

## Whether a random option is allowed to be enabled even on event days
@export var allow_on_event_days : bool = false

## Whether to make a random selection as soon as the script loads
@export var select_on_ready : bool = false

## Random number generator used to weight option selection.
var rng := RandomNumberGenerator.new()

func _enter_tree() -> void:
	_connect_clock()

func _ready():
	if not ClockValidator.validate_clock(clock, "DateChangeRandomizer '%s'" % name):
		return
	if select_on_ready:
		act(clock.date_time().date)

func _exit_tree() -> void:
	_disconnect_clock()

func _connect_clock() -> void:
	if clock != null and is_inside_tree() and not is_queued_for_deletion():
		if not clock.signal_bus.date_changed.is_connected(_on_date_changed):
			clock.signal_bus.date_changed.connect(_on_date_changed)

func _disconnect_clock() -> void:
	if clock != null and clock.signal_bus.date_changed.is_connected(_on_date_changed):
		clock.signal_bus.date_changed.disconnect(_on_date_changed)
		
## Perform the randomized action for a given game date
func act(p_date : GameDate) -> void:
	CalendarTimeLogger.warn("DateChangeRandomizer", "%s is an abstract class. Implement act in extended script." % get_path())

## Picks one option from a weight map using the random generator.
## Rejects empty, non-positive-total, and non-finite/negative weight maps.
## Zero-weight entries are never selected.
func get_random_selection(p_option_weights : Dictionary) -> Variant:
	if p_option_weights.is_empty():
		CalendarTimeLogger.warn("DateChangeRandomizer", "There are no options in option_weights. Selection not made at %s" % get_path())
		return null

	var total_weight := 0.0
	# Build a filtered list of (option, weight) pairs, skipping
	# zero, negative, and non-finite weights.
	var valid := []
	for option in p_option_weights:
		var w := p_option_weights[option] as float
		if not is_finite(w) or w <= 0.0:
			continue
		valid.append([option, w])
		total_weight += w

	if valid.is_empty():
		CalendarTimeLogger.warn("DateChangeRandomizer", "No valid positive weights in option_weights. Selection not made at %s" % get_path())
		return null

	var random_num := rng.randf_range(0.0, total_weight)
	var weight_passed := 0.0

	for entry in valid:
		weight_passed += entry[1]
		if weight_passed >= random_num:
			return entry[0]

	CalendarTimeLogger.error("DateChangeRandomizer", "No selection made from valid weights. Should not be possible.")
	return null
	
## Sum the values in a weighted-option dictionary. Expects `Dictionary[K, float]`
## (callers `DateChangeSpawner` and `DateChangeRandomToggler` use typed
## `Dictionary[PackedScene, float]` and `Dictionary[Node, float]`). GDScript
## can't express a generic constraint, so the parameter is the common base
## `Dictionary`; values are assumed to be numeric.
func get_total_weight(p_weight_dictionary : Dictionary) -> float:
	var total : float = 0.0

	for value in p_weight_dictionary.values():
		total += value

	return total
	
## Whether the randomizer is allowed to make a selection for the given date
func is_selection_allowed(new : GameDate) -> bool:
	if not ClockValidator.validate_clock(clock, "DateChangeRandomizer '%s'" % name):
		return false
	if allow_on_event_days: return true
	
	var event_day : EventDay = clock.calendar.get_event_day(new)
	
	if event_day == null:
		return true
	else:
		return false

func _on_date_changed(event : DateChangeEvent) -> void:
	if is_queued_for_deletion() or not is_inside_tree():
		return
	if not is_selection_allowed(event.new_date):
		return
	act(event.new_date)
