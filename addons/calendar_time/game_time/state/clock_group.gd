## ClockGroup: save/load coordination across multiple clocks.
## Owned by TimeHost; not a separately-authored `.tres`.
##
## Holds `Array[GameClock]` and provides save_all, load_all, and advance_all.
## Not a save target itself; see `GameClock.advance_to_next_day` for per-clock days.
class_name ClockGroup
extends RefCounted

## The clocks this group aggregates. Order is preserved in save/load.
var clocks : Array[GameClock] = []


## The key under which this group's clock dicts are namespaced in the
## save dict. Defaults to `"clocks"` so a single-group game gets correct
## namespacing by default. Set to a per-group unique string when you have
## multiple `ClockGroup`s whose save dicts might be merged.
var save_key : String = "clocks"

## Serialize every clock in this group into one Dictionary.
## Each dict is keyed by stable `clock_id`, not array position.
## Saves stay reorder-safe across add, remove, and rearrange.
func save_all() -> Dictionary:
	if clocks.is_empty():
		return {}
	var nested : Dictionary = Dictionary()
	# Track the index of each id we've written so duplicate-id diagnostics
	# report the actual first writer matching
	# ClockGroupSerializer's first-index tracking.
	var first_index_by_id : Dictionary = {}
	for i in clocks.size():
		var clock : GameClock = clocks[i]
		if clock == null:
			continue
		var id : StringName = clock.clock_id
		if id == &"":
			continue
		var id_str : String = String(id)
		if nested.has(id_str):
			# Duplicate clock_id. The first writer wins;
			# the later clock is dropped so no state is silently
			# overwritten. Callers that care should set distinct
			# clock_id_override values.
			CalendarTimeLogger.error(
				"ClockGroup",
				"Duplicate clock_id '%s' at index %d (previously written at index %d). Dropping the later occurrence." % [id_str, i, first_index_by_id.get(id_str, -1)]
			)
			continue
		var entry : Dictionary = clock.to_dict()
		# Embed the id inside the entry so ClockGroupSerializer restores by
		# identity instead of falling back to array position.
		entry[ClockGroupSerializer.CLOCK_ID] = id_str
		nested[id_str] = entry
		first_index_by_id[id_str] = i
	return { save_key: nested }

## Restore every clock in this group from a save Dictionary. Looks up
## each clock by `clock_id` (not array position), so reordered clocks
## still load the correct state. Unknown ids in the save data are
## silently skipped.
func load_all(p_data : Dictionary) -> void:
	if clocks.is_empty() or p_data.is_empty():
		return
	var raw_nested : Variant = p_data.get(save_key, null)
	if not raw_nested is Dictionary:
		return
	var nested : Dictionary = raw_nested
	# Build a per-id lookup so we can restore regardless of order.
	var clocks_by_id : Dictionary = {}
	for clock in clocks:
		if clock == null:
			continue
		var id_str : String = String(clock.clock_id)
		if not clocks_by_id.has(id_str):
			clocks_by_id[id_str] = clock
	for key in nested.keys():
		if key is String or key is StringName:
			var clock : GameClock = clocks_by_id.get(key)
			if clock != null and nested[key] is Dictionary:
				clock.from_dict(nested[key])

## Pump `delta_microseconds` of engine→game delta into every clock in
## the group. The host's `_process(delta)` calls this each frame (after
## applying `TimeScale.delta_multiplier`). Null clocks are skipped
## silently.
##
## This is the **delta pump**: it advances every clock by the same
## real-time delta. It is NOT a group-wide "next day" operation. Each
## clock defines its own day semantics; callers that care about a
## particular clock's day boundary call `clock.advance_to_next_day()`
## directly.
func advance_all(p_delta_microseconds : int) -> void:
	for clock in clocks:
		if clock == null:
			continue
		clock.advance_scaled_microseconds(p_delta_microseconds)
