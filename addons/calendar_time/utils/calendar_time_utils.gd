## Utility for Calendar Time services (UUIDs, time-unit conversions).
class_name CalendarTimeUtils

## Canonical sub-second resolution: time is stored internally as an integer
## count of game-microseconds.
const MICROSECONDS_PER_SECOND := 1_000_000

## Converts float game-seconds to an exact integer game-microsecond count.
##
## This is a LOSSY seam: arbitrary floats are rounded to the nearest microsecond
## (half away from zero). It is the single conversion point from the float
## interchange format into the integer canonical store. Note the day-boundary-drift
## pitfall: do NOT round-trip a per-frame delta through microseconds for date math.
static func round_to_microseconds(seconds: float) -> int:
	return roundi(seconds * MICROSECONDS_PER_SECOND)

## Converts an integer game-microsecond count back to float game-seconds.
## Exact at normal magnitudes; a 64-bit float loses sub-microsecond exactness
## only at very large elapsed times.
static func microseconds_to_seconds(microseconds: int) -> float:
	return microseconds / float(MICROSECONDS_PER_SECOND)

## Index of the entry in `values` closest to `target`.
## Used by GameClockSpeedSlider and EngineTimeScaleSlider tick snapping.
## Returns 0 when the array is empty.
static func closest_index(values: Array[float], target: float) -> int:
	if values.is_empty():
		return 0
	var closest_idx : int = 0
	var min_diff : float = INF
	for i in range(values.size()):
		if is_nan(values[i]):
			continue
		var diff : float = abs(values[i] - target)
		if diff < min_diff:
			min_diff = diff
			closest_idx = i
	return closest_idx

## Human-readable label for a slider tick multiplier.
## `0.0` and non-positive values render as "Paused".
## Integers render as `Nx`; other values use native float string form.
static func format_speed_multiplier(multiplier: float) -> String:
	if multiplier <= 0.0:
		return "Paused"
	if is_equal_approx(multiplier, roundf(multiplier)):
		return "%dx" % int(roundf(multiplier))
	return "%sx" % str(multiplier)

## Save auto-migration: re-keys a legacy id field to its 2.0 name.
## Lossless rename so 1.x saves load transparently (MIGRATION.md §5).
##
## Returns `data` unchanged unless `legacy_key` is present and `new_key` is absent.
## Then returns a duplicate with `new_key` set and `legacy_key` erased.
static func migrate_legacy_id(data: Dictionary, new_key: String, legacy_key: String) -> Dictionary:
	if data.has(legacy_key) and not data.has(new_key):
		var migrated := data.duplicate()
		migrated[new_key] = migrated[legacy_key]
		migrated.erase(legacy_key)
		return migrated
	return data

## Generates a UUID v4-like string (36 characters). Uniqueness validated by registries (e.g., AgeRegistry).
static func generate_uuid() -> String:
	var chars = "0123456789abcdef"
	var uuid = ""
	for i in 36:
		if i == 8 or i == 13 or i == 18 or i == 23:
			uuid += "-"
		elif i == 14:
			uuid += "4"  # UUID v4 marker
		else:
			uuid += chars[randi() % 16]
	return uuid
