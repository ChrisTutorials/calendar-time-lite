class_name GameTimeProgress
extends RefCounted
# Timed progress that updates with the game_seconds on the TimeSignalBus.

## Emitted when the tracked time progress reaches completion.
signal finished()
## Emitted whenever the progress value changes, carrying the new fraction.
signal updated(progress : float)

## Ratio towards being finished between 0.0 and 1.0
var progress : float :
	set(value):
		if progress == value:
			return
		
		progress = value
		updated.emit(progress)
		is_finished = progress >= 1.0

## The clock this progress runs off of. Subscribes to its bus for
## game_seconds_advanced (continuous flow) and date_time_changed (jumps or
## publishes that move the instant without advancing).
var clock : GameClock :
	set(value):
		if clock != value:
			if clock != null:
				_disconnect_from_clock()
			clock = value
			if clock != null and not is_finished:
				clock.signal_bus.game_seconds_advanced.connect(_on_game_seconds_advanced)
				clock.signal_bus.date_time_changed.connect(_on_date_time_changed)

## When the expected amount of game time has occured, is_finished is true
## Emits [signal finished] only on the false -> true transition.
var is_finished : bool :
	set(value):
		if value != is_finished:
			is_finished = value

			if is_finished:
				# Completion is permanent: disconnect both subscriptions so a
				# finished object stops reacting to clock signals, and so a
				# rebind/restart requires an explicit reset rather than a
				# spurious re-completion.
				_disconnect_from_clock()
				finished.emit()

## Start time in total game seconds
var start_seconds : float

## End time in total game seconds
var end_seconds : float

func _init(p_start_time_secs : float,
			p_end_time_secs : float,
			p_clock : GameClock) -> void:
	start_seconds = p_start_time_secs
	end_seconds = p_end_time_secs
	clock = p_clock
	update_progress(clock.game_seconds())

## Updates the progress by calculating the ratio of time elapsed to total duration in seconds
## and sets the progress property
## Returns the updated progress value
func update_progress(p_game_time : float) -> float:
	var time_after_start = p_game_time - start_seconds
	var duration = get_duration()
	if duration <= 0.0:
		progress = 1.0
		return progress
	progress = clampf(time_after_start / duration, 0.0, 1.0)
	
	return progress

## Total transition window in game seconds (`end_seconds` − `start_seconds`); 0 or negative means already finished.
func get_duration() -> float:
	return end_seconds - start_seconds

## Disconnect both clock signal subscriptions. Called on permanent completion
## and on clock rebinding.
func _disconnect_from_clock() -> void:
	if clock == null:
		return
	var bus := clock.signal_bus
	if bus.game_seconds_advanced.is_connected(_on_game_seconds_advanced):
		bus.game_seconds_advanced.disconnect(_on_game_seconds_advanced)
	if bus.date_time_changed.is_connected(_on_date_time_changed):
		bus.date_time_changed.disconnect(_on_date_time_changed)

func _on_game_seconds_advanced(_p_change : float, p_total : float) -> void:
	if not is_finished:
		update_progress(p_total)

## Re-anchor after jumps that skip game_seconds_advanced.
## Teleports and publish_current_state move the instant without the tick signal.
## Consumers like lights need the updated ratio, not the stale pre-jump one.
func _on_date_time_changed(_new : DateTime, _old : DateTime) -> void:
	if clock != null and not is_finished:
		update_progress(clock.game_seconds())
