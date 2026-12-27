## TimeSnapshotSerializer: stateless service that serializes one GameClock.
##
## Wired by GameClock; most users call `clock.to_dict()` / `clock.from_dict()`
## instead. Uses TimeSnapshot as the save-format DTO, which preserves the
## serialization_id / LEGACY_ID migration machinery: pre-2.0 saves with
## game_seconds or legacy game_ticks auto-migrate on load.
class_name TimeSnapshotSerializer
extends RefCounted

## Time state payload is serialized under this key.
const TIME_STATE := "time_state"

## Weak back-reference: the clock owns the serializer, so a strong ref would
## create an uncollectable `GameClock -> TimeSnapshotSerializer -> GameClock` cycle.
var _clock_ref : WeakRef
## Weakly held clock whose state this serializer reads and restores.
var clock : GameClock:
	get:
		return _clock_ref.get_ref() as GameClock if _clock_ref != null else null
	set(value):
		_clock_ref = weakref(value) if value != null else null

## Save-format DTO, created on demand so no TimeSnapshot.tres is required. The
## calendar lets legacy saves without a serialized DateTime recompute it.
func _ensure_dto() -> TimeSnapshot:
	var dto := TimeSnapshot.new()
	dto.calendar = clock.calendar if clock else null
	return dto

## Serializes the time snapshot into a plain dictionary.
func to_dict() -> Dictionary:
	if clock == null:
		return {}
	var dto := _ensure_dto()
	# Persist the canonical microseconds.
	dto.game_microseconds = clock.current_microseconds
	# Persist the exact DateTime; without it, a save/load cycle silently
	# shifted consumers that read date_time back to the epoch.
	if clock.calendar != null:
		dto.date_time = clock.date_time()
	# Persist the epoch so a non-default epoch restores the correct calendar
	# date. A fresh clock's default DateTime is still serialized for symmetry.
	if clock.epoch != null:
		dto.epoch = clock.epoch
	return { TIME_STATE: dto.to_dict() }

## Restores the time snapshot from a serialized dictionary. Returns true only
## when a payload was accepted and written; false (clock untouched) on missing,
## empty, malformed, or unsupported-schema payloads.
func from_dict(data: Dictionary) -> bool:
	if clock == null:
		return false
	var raw_time_state: Variant = data.get(TIME_STATE, null)
	if not raw_time_state is Dictionary or (raw_time_state as Dictionary).is_empty():
		return false
	var time_state_data: Dictionary = raw_time_state
	var dto := _ensure_dto()
	# A rejected payload (newer schema, missing serialization_id) leaves the
	# clock untouched instead of overwriting it with the DTO's zero microseconds.
	var loaded := dto.from_dict(time_state_data)
	if not loaded:
		return false
	clock.current_microseconds = dto.game_microseconds
	# Restore the saved epoch so date_time() reconstructs the correct date.
	if dto.epoch != null:
		clock.epoch = dto.epoch
	return true
