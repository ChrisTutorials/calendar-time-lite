class_name TimeProgressBar
extends Control
## UI for showing and updating clock-driven progress.
##
## Driven by an explicit [GameClock] and its
## [signal TimeSignalBus.game_seconds_advanced] signal, not engine
## [code]_process(delta)[/code]. The bar stays deterministic under speed
## multipliers, pauses, manual advancement, and large single-step advances.

## Pairs with [code]GameTimeProgress.updated(progress)[/code] so consumers can
## use one uniform contract for anything with progress.
signal updated(progress : float)

## Emitted when the action finishes its timer duration successfully.
signal finished()

## Clock that drives this progress. Replacing after [method start] reconnects.
@export var clock : GameClock :
	set(value):
		if clock == value:
			return
		_disconnect_clock()
		clock = value
		_sync_clock_connection()

## How often to update progress_bar visuals, in game seconds. 0 updates on
## every clock tick.
@export_range(0.0, 1.0, 0.001, "or_greater") var update_frequency : float = 0.0

## Action duration in game seconds. Used when [code]auto_start[/code] is enabled
## or as a default for [method start].
@export_range(0.0, 86400.0, 0.001, "or_greater") var duration : float = 1.0

## If [code]true[/code], starts automatically when the node enters the tree and
## a clock is bound.
@export var auto_start : bool = false

## The progress bar this node drives. Optional.
@export var progress_bar : ProgressBar

## The total game time required to finish the action.
var _finish_time : float = 0.0

## Accumulated game time for the current run.
var _progress_time : float = 0.0

## Accumulated game time since the last visual update.
var _time_since_update : float = 0.0

# Whether `finished` already fired for the current `start()` run. Prevents the
# tick loop from re-emitting `finished` or a monotonic-disrupting ratio without
# an intervening `start()`.
var _finished_emitted : bool = false

# True while the action is actively listening to the clock.
var _is_running : bool = false

func _ready() -> void:
	if auto_start and not _is_running and clock != null:
		start(duration)

func _exit_tree() -> void:
	_disconnect_clock()

## Starts the progress timer with a duration in game seconds. A non-positive
## duration completes synchronously exactly once at ratio 1.0 and stops.
func start(p_duration : float) -> void:
	if is_queued_for_deletion():
		return
	_progress_time = 0.0
	_finish_time = p_duration
	_finished_emitted = false
	_is_running = true
	if progress_bar != null:
		progress_bar.max_value = _finish_time
		progress_bar.value = _progress_time
	if p_duration <= 0.0:
		# Complete synchronously at ratio 1.0, then stop and disconnect.
		if progress_bar != null:
			progress_bar.value = progress_bar.max_value
		updated.emit(1.0)
		_finished_emitted = true
		_is_running = false
		_disconnect_clock()
		finished.emit()
		return
	_sync_clock_connection()

## Pauses progress until [method resume] is called.
func pause() -> void:
	_is_running = false
	_sync_clock_connection()

## Resumes a paused action.
func resume() -> void:
	if _finished_emitted or is_queued_for_deletion():
		return
	_is_running = true
	_sync_clock_connection()

## Cancels the action and frees the node.
func cancel() -> void:
	_is_running = false
	_finished_emitted = true
	_disconnect_clock()
	queue_free()

## Manually refresh the progress bar and emit [code]updated[/code].
func update() -> void:
	_update_display()

func _update_display() -> void:
	if progress_bar != null:
		progress_bar.value = minf(_progress_time, _finish_time)
	_time_since_update = 0.0
	if not _finished_emitted:
		updated.emit(_compute_progress_ratio())

func _compute_progress_ratio() -> float:
	if _finish_time <= 0.0:
		return 0.0
	return clampf(_progress_time / _finish_time, 0.0, 1.0)

## Reports whether the progress bar has reached its finished state.
func is_finished() -> bool:
	return _finished_emitted or (_is_running and _progress_time >= _finish_time)

func _sync_clock_connection() -> void:
	if clock == null:
		return
	var bus := clock.signal_bus
	if _is_running:
		if not bus.game_seconds_advanced.is_connected(_on_game_seconds_advanced):
			bus.game_seconds_advanced.connect(_on_game_seconds_advanced)
	else:
		if bus.game_seconds_advanced.is_connected(_on_game_seconds_advanced):
			bus.game_seconds_advanced.disconnect(_on_game_seconds_advanced)

func _disconnect_clock() -> void:
	if clock == null:
		return
	var bus := clock.signal_bus
	if bus.game_seconds_advanced.is_connected(_on_game_seconds_advanced):
		bus.game_seconds_advanced.disconnect(_on_game_seconds_advanced)

func _on_game_seconds_advanced(p_amount : float, _p_total : float) -> void:
	if not _is_running or _finished_emitted:
		return

	_progress_time += p_amount
	_time_since_update += p_amount

	var should_update := update_frequency <= 0.0 or _time_since_update >= update_frequency
	if should_update:
		_update_display()

	if not _finished_emitted and _progress_time >= _finish_time:
		# Emit the final 1.0 ratio even when the finish tick did not cross the
		# visual update frequency threshold.
		if not should_update:
			_update_display()
		_finished_emitted = true
		_is_running = false
		_disconnect_clock()
		finished.emit()
