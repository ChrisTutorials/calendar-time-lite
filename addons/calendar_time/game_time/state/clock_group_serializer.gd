## `ClockGroupSerializer`: save/load facade for a `ClockGroup`.
## Produces one namespaced dict per clock combining time and age state.
## Per-clock shape: clock_id, persistent_id, time_state, age_states, age_service_state.
## Top-level shape: { group.save_key: { clock_id: per-clock dict } }.
## Identity is `clock_id` (which honors `persistent_id` when set), not array index.
## Saves restore by id regardless of `host.clocks` order.
## See `addons/calendar_time/guides/multi-clock-save-identity.md` for identity resolution.
class_name ClockGroupSerializer
extends RefCounted

## `AgeStateSerializer` is preloaded here for use during group serialization.
const AgeStateSerializer := preload("res://addons/calendar_time/ageing/age_state_serializer.gd")

## Time state payload is serialized under this key.
const TIME_STATE := "time_state"
## Age states payload is serialized under this key.
const AGE_STATES := "age_states"
## Age service state payload is serialized under this key.
const AGE_SERVICE_STATE := "age_service_state"
## World age system state payload is serialized under this key.
const WORLD_AGE_SYSTEM_STATE := "world_age_system_state"
## Clock identifier is serialized under this key.
const CLOCK_ID := "clock_id"
## Authored persistent UUID is serialized under this key
# See issue #424.
## Present only when the clock's `persistent_id` is non-empty.
const PERSISTENT_ID := "persistent_id"

## The group this serializer aggregates. Must be set before calling
## to_dict() / from_dict(); fail fast otherwise.
var clock_group : ClockGroup

## Serializes the clock group and its members into a dictionary.
func to_dict() -> Dictionary:
	if clock_group == null:
		CalendarTimeLogger.error("ClockGroupSerializer", "ClockGroupSerializer.to_dict: clock_group is null. Bind it before saving.")
		return {}
	if clock_group.clocks.is_empty():
		return {}
	var nested : Dictionary = {}
	var duplicates : Array[String] = []
	var first_index_by_id : Dictionary = {}
	var persistent_id_duplicates : Array[String] = []
	var persistent_ids_seen : Dictionary = {}
	for i in clock_group.clocks.size():
		var clock : GameClock = clock_group.clocks[i]
		if clock == null:
			continue
		var id : StringName = clock.clock_id
		if id == &"":
			CalendarTimeLogger.warn(
				"ClockGroupSerializer",
				"Skipping clock at index %d: empty clock_id (no resource_path and never inspected)." % i
			)
			continue
		if clock.persistent_id != "":
			if persistent_ids_seen.has(clock.persistent_id):
				persistent_id_duplicates.append(clock.persistent_id)
				CalendarTimeLogger.error(
					"ClockGroupSerializer",
					"Duplicate persistent_id '%s' at index %d (previously written at index %d). "
					% [clock.persistent_id, i, persistent_ids_seen[clock.persistent_id]]
					+ "Two clocks share the same persistent UUID; both remain saved when their clock_ids differ, but UUID fallback is ambiguous."
				)
			else:
				persistent_ids_seen[clock.persistent_id] = i
		var id_str := String(id)
		if nested.has(id_str):
			duplicates.append(id_str)
			CalendarTimeLogger.error(
				"ClockGroupSerializer",
				"Duplicate clock_id '%s' at index %d (previously written at index %d). " % [id_str, i, first_index_by_id.get(id_str, -1)]
				+ "Dropping the later occurrence from the save. "
				+ "Set distinct clock_id_override values or persistent_id to fix this."
			)
			continue
		nested[id_str] = _clock_to_dict(clock)
		first_index_by_id[id_str] = i
	var anonymous_clocks : Array[String] = []
	for key in nested.keys():
		if String(key).begins_with("runtime:"):
			anonymous_clocks.append(key)
	var result : Dictionary = { clock_group.save_key: nested }
	if not duplicates.is_empty():
		result["duplicates_detected"] = duplicates
	if not persistent_id_duplicates.is_empty():
		result["persistent_id_duplicates_detected"] = persistent_id_duplicates
	if not anonymous_clocks.is_empty():
		result["anonymous_clocks"] = anonymous_clocks
		CalendarTimeLogger.warn(
			"ClockGroupSerializer",
			"Save contains %d anonymous runtime clock(s) with session-specific ids: %s. "
			% [anonymous_clocks.size(), ", ".join(anonymous_clocks)]
			+ "These ids will not match after a process restart. "
			+ "Set clock_id_override on each anonymous clock for durable persistence."
		)
	return result

## Restores the clock group state from a serialized dictionary.
## Matched entries are validated first on isolated staging clocks. If any
## matched entry rejects, no live clock is changed. Unknown id-keyed entries
## retain the existing skip policy and are outside the atomic set.
func from_dict(data : Dictionary) -> Array[GameClock]:
	var restored : Array[GameClock] = []
	if clock_group == null:
		CalendarTimeLogger.error("ClockGroupSerializer", "ClockGroupSerializer.from_dict: clock_group is null. Bind it before loading.")
		return restored
	if clock_group.clocks.is_empty() or data.is_empty():
		return restored
	var nested : Variant = data.get(clock_group.save_key, {})
	if _is_true_legacy_1x_save(data):
		nested = { 0: _legacy_1x_entry_to_clock_entry(data) }
	if not nested is Dictionary:
		return restored
	var nested_dict : Dictionary = nested
	var clocks_by_id : Dictionary = {}
	var first_index_by_id : Dictionary = {}
	var first_index_by_persistent_id : Dictionary = {}
	var clocks_by_legacy_id : Dictionary = {}
	var clocks_by_persistent_id : Dictionary = {}
	var ambiguous_persistent_ids : Dictionary = {}
	for i in clock_group.clocks.size():
		var c : GameClock = clock_group.clocks[i]
		if c == null:
			continue
		if c.persistent_id != "":
			if clocks_by_persistent_id.has(c.persistent_id):
				ambiguous_persistent_ids[c.persistent_id] = true
				clocks_by_persistent_id.erase(c.persistent_id)
				CalendarTimeLogger.error(
					"ClockGroupSerializer",
					"Duplicate persistent_id '%s' in host.clocks (indices %d and %d). " % [
						c.persistent_id,
						first_index_by_persistent_id.get(c.persistent_id, -1),
						i,
					]
					+ "Persistent-ID fallback is disabled for this ambiguous UUID; use distinct clock_id_override values for direct restoration."
				)
			elif not ambiguous_persistent_ids.has(c.persistent_id):
				clocks_by_persistent_id[c.persistent_id] = c
				first_index_by_persistent_id[c.persistent_id] = i
		var c_id_str := String(c.clock_id)
		if clocks_by_id.has(c_id_str):
			CalendarTimeLogger.error(
				"ClockGroupSerializer",
				"Duplicate clock_id '%s' in host.clocks (indices %d and %d). " % [c_id_str, first_index_by_id.get(c_id_str, -1), i]
				+ "The earlier clock will receive any id-keyed save entries; the later clock is unreachable from this group's saves."
			)
			continue
		clocks_by_id[c_id_str] = c
		first_index_by_id[c_id_str] = i
		if c.persistent_id != "":
			var legacy_id := String(c._derive_clock_id_legacy())
			if legacy_id != "" and not clocks_by_legacy_id.has(legacy_id):
				clocks_by_legacy_id[legacy_id] = c

	var pending : Array[Dictionary] = []
	var pending_targets : Dictionary = {}
	var positional_index : int = 0
	for key in nested_dict.keys():
		var entry : Variant = nested_dict.get(key)
		if not entry is Dictionary:
			continue
		var resolved_clock : GameClock = null
		if entry.has(CLOCK_ID):
			var raw_saved_id : Variant = entry[CLOCK_ID]
			if not (raw_saved_id is String or raw_saved_id is StringName):
				CalendarTimeLogger.warn(
					"ClockGroupSerializer",
					"Skipping saved clock with non-string clock_id '%s'." % str(raw_saved_id)
				)
				continue
			var saved_id : String = String(raw_saved_id)
			var raw_persistent_id : Variant = entry.get(PERSISTENT_ID, "")
			var saved_persistent_id : String = String(raw_persistent_id) if (raw_persistent_id is String or raw_persistent_id is StringName) else ""
			if clocks_by_id.has(saved_id):
				resolved_clock = clocks_by_id[saved_id]
			elif saved_persistent_id != "" and not ambiguous_persistent_ids.has(saved_persistent_id) and clocks_by_persistent_id.has(saved_persistent_id):
				resolved_clock = clocks_by_persistent_id[saved_persistent_id]
			elif clocks_by_legacy_id.has(saved_id):
				resolved_clock = clocks_by_legacy_id[saved_id]
			else:
				CalendarTimeLogger.warn(
					"ClockGroupSerializer",
					"Skipping saved clock with unknown clock_id '%s'. " % saved_id
					+ "No matching clock in the current host. (id-keyed save entries are not loaded positionally.)"
				)
				continue
		else:
			while positional_index < clock_group.clocks.size():
				var candidate : GameClock = clock_group.clocks[positional_index]
				positional_index += 1
				if candidate != null:
					resolved_clock = candidate
					break
		if resolved_clock != null:
			var target_id := String(resolved_clock.clock_id)
			if pending_targets.has(target_id):
				CalendarTimeLogger.error(
					"ClockGroupSerializer",
					"Atomic group restore rejected: multiple saved entries resolve to clock '%s'. No matched clocks were changed."
					% target_id
				)
				return restored
			var entry_dict : Dictionary = entry
			if not _can_restore_clock(resolved_clock, entry_dict):
				CalendarTimeLogger.error(
					"ClockGroupSerializer",
					"Atomic group restore rejected: matched clock '%s' has invalid time/age state. No matched clocks were changed."
					% target_id
				)
				return restored
			pending_targets[target_id] = true
			pending.append({ "clock": resolved_clock, "entry": entry_dict })

	for item in pending:
		var clock : GameClock = item["clock"]
		var entry : Dictionary = item["entry"]
		if not _clock_from_dict(clock, entry):
			CalendarTimeLogger.error(
				"ClockGroupSerializer",
				"Atomic group restore commit unexpectedly failed for clock '%s' after successful staging."
				% String(clock.clock_id)
			)
			return []
		restored.append(clock)
	return restored

## Per-clock save dict combining id, time, and age.
func _clock_to_dict(clock : GameClock) -> Dictionary:
	var dict : Dictionary = clock.get_time_snapshot_serializer().to_dict()
	dict[CLOCK_ID] = String(clock.clock_id)
	if clock.persistent_id != "":
		dict[PERSISTENT_ID] = clock.persistent_id
	if clock.age_service != null:
		var age_serializer := AgeStateSerializer.new()
		age_serializer.age_service = clock.age_service
		dict.merge(age_serializer.to_dict())
	return dict

func _clock_from_dict(clock : GameClock, data : Dictionary) -> bool:
	if not clock.get_time_snapshot_serializer().from_dict(data):
		return false
	if clock.age_service == null:
		return true
	var age_serializer := AgeStateSerializer.new()
	age_serializer.age_service = clock.age_service
	return age_serializer.from_dict(data)

## Validate one entry by applying it to an isolated clock configured like the
## target. This reuses the existing serializers instead of duplicating schema
## rules and keeps live clocks untouched until every matched entry is valid.
func _can_restore_clock(source : GameClock, data : Dictionary) -> bool:
	var staged := GameClock.new(source.calendar, source.epoch)
	if source.age_service != null:
		var staged_age := AgeService.new()
		staged_age.service_id = source.age_service.service_id
		staged_age.starting_age = source.age_service.starting_age
		staged_age.age_settings = source.age_service.age_settings
		staged_age.age_state_id = source.age_service.age_state_id
		staged.age_service = staged_age
	return _clock_from_dict(staged, data)

func _is_true_legacy_1x_save(data : Dictionary) -> bool:
	return data.has(TIME_STATE) and not data.has(clock_group.save_key)

func _legacy_1x_entry_to_clock_entry(data : Dictionary) -> Dictionary:
	var entry : Dictionary = { TIME_STATE: data.get(TIME_STATE, {}) }
	if data.has(AGE_STATES):
		entry[AGE_STATES] = data[AGE_STATES]
	if data.has(WORLD_AGE_SYSTEM_STATE):
		entry[AGE_SERVICE_STATE] = data[WORLD_AGE_SYSTEM_STATE]
	return entry
