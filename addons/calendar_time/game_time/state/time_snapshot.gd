## In-memory save DTO for a GameClock: an identifier, the canonical integer
## microsecond count, and the derived DateTime. The serializer fills it from
## the clock's current_microseconds, stores via to_dict(), and restores via
## from_dict().
class_name TimeSnapshot
extends RefCounted

## Identifier in serialized saves (`Keys.SERIALIZATION_ID`); the literal
## `"time_state"` is the preserved legacy 1.x dict-key (MIGRATION.md §5).
var serialization_id : String = "time_state_default"

## Used only by from_dict() to recompute date_time for legacy game_seconds
## saves; v3+ saves the DateTime directly.
var calendar : GameCalendar

## DateTime captured in the save (v3+ serializes it; legacy saves recompute it).
var date_time := DateTime.new()

## Optional save-time epoch. Persisted with the canonical µs so `date_time()`
## reconstructs the same date; without it a custom epoch reverts on load.
var epoch : DateTime

## Canonical elapsed game time as exact integer microseconds: the persisted
## source of truth; game_seconds and dates derive from it.
var game_microseconds : int = 0

## Float view of `game_microseconds`; writes round to whole microseconds.
var game_seconds : float :
	get:
		return CalendarTimeUtils.microseconds_to_seconds(game_microseconds)
	set(value):
		game_microseconds = CalendarTimeUtils.round_to_microseconds(value)

func _init(p_calendar : GameCalendar = null):
	if p_calendar != null:
		calendar = p_calendar
	validate()

## Warn about unset required fields.
func validate() -> bool:
	var issues : Array[String] = []
	if serialization_id.is_empty():
		issues.append("TimeSnapshot serialization_id should be set on %s" % self)
	for issue in issues:
		CalendarTimeLogger.warn("TimeSnapshot", issue)
	return issues.size() == 0

## Load a serialization_id-keyed dict; returns false on a rejected payload.
func from_dict(p_state : Dictionary) -> bool:
	# Save migration: pre-2.0 saves keyed identity under "id"; re-key to
	# "serialization_id" so 1.x saves load transparently (MIGRATION.md §5).

	var data := CalendarTimeUtils.migrate_legacy_id(p_state, Keys.SERIALIZATION_ID, Keys.LEGACY_ID)

	if not data.has(Keys.SERIALIZATION_ID):
		CalendarTimeLogger.error("TimeSnapshot", "Missing required serialization_id key in dictionary for TimeSnapshot")
		return false

	var resolved_serialization_id : String = str(data.get(Keys.SERIALIZATION_ID, ""))
	if resolved_serialization_id == "":
		CalendarTimeLogger.error("TimeSnapshot", "serialization_id is empty on %s" % self)
		return false

	# Unversioned payloads are legacy (version 0); future versions are rejected
	# with an actionable diagnostic.

	var raw_version : Variant = data.get(Keys.SCHEMA_VERSION_KEY, 0)
	if not (raw_version is int or raw_version is float) or not is_finite(float(raw_version)):
		CalendarTimeLogger.error("TimeSnapshot", "Save payload has invalid schema_version value '%s'. Rejecting payload." % str(raw_version))
		return false
	var saved_version : int = int(raw_version)
	if saved_version > Keys.SCHEMA_VERSION:
		CalendarTimeLogger.error(
			"TimeSnapshot",
			"Save payload has schema version %d, which is newer than the supported version %d. "
			% [saved_version, Keys.SCHEMA_VERSION]
			+ "This save was written by a newer version of Calendar Time. Update the plugin to load it."
		)
		return false

	# Validate time field and optional sub-dicts before mutating the DTO so
	# corrupt payloads never crash or silently overwrite the clock with 0.
	var parsed_microseconds : int = 0
	if data.has(Keys.GAME_MICROSECONDS):
		var raw_us : Variant = data[Keys.GAME_MICROSECONDS]
		if not (raw_us is int or raw_us is float) or not is_finite(float(raw_us)):
			CalendarTimeLogger.error("TimeSnapshot", "Save payload has invalid '%s' value '%s'. Rejecting payload." % [Keys.GAME_MICROSECONDS, str(raw_us)])
			return false
		parsed_microseconds = int(raw_us)
	elif data.has(Keys.GAME_SECONDS):
		var raw_secs : Variant = data[Keys.GAME_SECONDS]
		if not (raw_secs is int or raw_secs is float) or not is_finite(float(raw_secs)):
			CalendarTimeLogger.error("TimeSnapshot", "Save payload has invalid '%s' value '%s'. Rejecting payload." % [Keys.GAME_SECONDS, str(raw_secs)])
			return false
		parsed_microseconds = CalendarTimeUtils.round_to_microseconds(float(raw_secs))
	elif data.has(Keys.GAME_TICKS):
		var raw_ticks : Variant = data[Keys.GAME_TICKS]
		if not (raw_ticks is int or raw_ticks is float) or not is_finite(float(raw_ticks)):
			CalendarTimeLogger.error("TimeSnapshot", "Save payload has invalid '%s' value '%s'. Rejecting payload." % [Keys.GAME_TICKS, str(raw_ticks)])
			return false
		parsed_microseconds = int(raw_ticks) * CalendarTimeUtils.MICROSECONDS_PER_SECOND
	else:
		CalendarTimeLogger.error(
			"TimeSnapshot",
			"Save payload has no time field (expected '%s', '%s', or '%s'). "
			% [Keys.GAME_MICROSECONDS, Keys.GAME_SECONDS, Keys.GAME_TICKS]
			+ "Rejecting payload — clock retains its current value."
		)
		return false

	if data.has(Keys.DATE_TIME) and not data[Keys.DATE_TIME] is Dictionary:
		CalendarTimeLogger.error("TimeSnapshot", "Save payload has non-Dictionary '%s'. Rejecting payload." % Keys.DATE_TIME)
		return false
	if data.has(Keys.EPOCH) and not data[Keys.EPOCH] is Dictionary:
		CalendarTimeLogger.error("TimeSnapshot", "Save payload has non-Dictionary '%s'. Rejecting payload." % Keys.EPOCH)
		return false

	serialization_id = resolved_serialization_id

	# Calendar identity mismatch means the calendar configuration changed since
	# the save: elapsed microseconds stay valid, but the derived date may differ.
	# Warn and continue.

	if data.has(Keys.CALENDAR_IDENTITY) and calendar != null:
		var raw_identity : Variant = data[Keys.CALENDAR_IDENTITY]
		if raw_identity is String or raw_identity is StringName:
			var saved_identity : String = String(raw_identity)
			var current_identity : String = calendar.get_config_identity()
			if saved_identity != current_identity:
				CalendarTimeLogger.warn(
					"TimeSnapshot",
					"Calendar configuration mismatch: save was written with identity '%s' "
					% saved_identity
					+ "but the current calendar has identity '%s'. " % current_identity
					+ "The elapsed microsecond count is preserved, but the derived date "
					+ "may differ from what was saved. If this is intentional, ignore this warning."
				)

	# Canonical clock: prefer game_microseconds (v3+), migrating legacy
	# game_seconds or whole-second game_ticks. See MIGRATION.md §5.
	game_microseconds = parsed_microseconds

	date_time = DateTime.new()
	if data.has(Keys.DATE_TIME):
		date_time.from_dict(data[Keys.DATE_TIME])
	elif calendar != null:
		date_time = calendar.advance_date_time(DateTime.new(), game_seconds)
	else:
		CalendarTimeLogger.error("TimeSnapshot", "Date time state is null on %s" % self)

	# Restore the saved epoch so `date_time()` reconstructs the same calendar
	# date after load.

	if data.has(Keys.EPOCH):
		epoch = DateTime.new()
		epoch.from_dict(data[Keys.EPOCH])
	return true

## Serialize to a save dict; the canonical clock persists as exact integer
## game-microseconds, so saves reload to the exact instant.
func to_dict() -> Dictionary:
	var dict : Dictionary = {
		Keys.SCHEMA_VERSION_KEY: Keys.SCHEMA_VERSION,
		Keys.SERIALIZATION_ID: serialization_id,
		Keys.DATE_TIME: date_time.to_dict(),
		Keys.GAME_MICROSECONDS: game_microseconds,
	} as Dictionary[String, Variant]
	# Calendar identity lets load detect incompatible calendar changes.

	if calendar != null:
		dict[Keys.CALENDAR_IDENTITY] = calendar.get_config_identity()
	# Persist a custom epoch; otherwise it silently reverts on load and
	# produces wrong dates despite preserved microseconds.

	if epoch != null:
		dict[Keys.EPOCH] = epoch.to_dict()
	return dict

class Keys: # For Serialization

	## On-disk key schema version. v2 used "id"; v3 "serialization_id"; v4 adds
	## schema_version and calendar_identity.
	const SCHEMA_VERSION := 4
	## Schema v4 key for the version number itself.
	const SCHEMA_VERSION_KEY = "schema_version"
	## Schema v3 key. Written by to_dict().
	const SERIALIZATION_ID = "serialization_id"
	## Date-time value is serialized under this key.
	const DATE_TIME = "date_time"
	## Schema v3 canonical clock: exact integer game-microseconds.
	const GAME_MICROSECONDS = "game_microseconds"

	## Calendar fingerprint used to interpret elapsed microseconds; mismatch
	## on load warns but does not block loading.
	const CALENDAR_IDENTITY = "calendar_identity"

	## Legacy key, auto-migrated to GAME_MICROSECONDS (MIGRATION.md §5).
	const GAME_TICKS = "game_ticks"
	## Game-seconds value is serialized under this key.
	const GAME_SECONDS = "game_seconds"

	## Epoch key (v3+), written only for non-default epochs.
	const EPOCH = "epoch"

	## Legacy v1/v2 key, auto-migrated to SERIALIZATION_ID (MIGRATION.md §5).
	const LEGACY_ID = "id"

	## Keys this snapshot serializes.
	static func get_keys() -> Array[String]:
		return [SERIALIZATION_ID, DATE_TIME, GAME_MICROSECONDS]
