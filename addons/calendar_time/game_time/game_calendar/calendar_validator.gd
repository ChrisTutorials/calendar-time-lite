extends RefCounted
## Validates dates, times, and calendar structure.
##
## Null-safe with eager nested structural validation.
## Deduplicates diagnostics so a broken calendar cannot flood the log.
## Can resolve a deterministic safe fallback when the supplied
## structure or time scale is unusable.

const CalendarStructure := preload("res://addons/calendar_time/game_time/game_calendar/calendar_structure.gd")

var time_scale: TimeScale
var calendar_structure: CalendarStructure

# Deduplicated diagnostics: issue signatures already emitted. Cleared on
# recovery (reset_diagnostics) so a fixed calendar re-publishes cleanly.
var _emitted_issues: Dictionary = {}


func _init(p_time_scale: TimeScale, p_calendar_structure: CalendarStructure):
	time_scale = p_time_scale
	calendar_structure = p_calendar_structure


## Validates a single HoursTime against the configured time scale. A missing
## time scale makes the value invalid, so callers should check the return
## before applying it to a clock.
func validate_hours_time(p_time: HoursTime) -> bool:
	if time_scale == null or p_time == null:
		return false
	var hours_per_day = time_scale.hours_per_day
	var minutes_per_hour = time_scale.minutes_per_hour
	var seconds_per_minute = time_scale.seconds_per_minute
	var no_validation_errors = true

	if p_time.hours < 0 || p_time.hours >= hours_per_day:
		no_validation_errors = false
	if p_time.minutes < 0 || p_time.minutes >= minutes_per_hour:
		no_validation_errors = false
	if p_time.seconds < 0 || p_time.seconds >= seconds_per_minute:
		no_validation_errors = false
	return no_validation_errors


## Eager structural validation of the whole calendar. Returns true only when
## every year/month/day is well-formed. Emits de-duplicated diagnostics.
func validate() -> bool:
	var issues := _collect_structural_issues(calendar_structure)
	for issue in issues:
		_emit_dedup("CalendarValidator", issue)
	return issues.is_empty()


## True when the current calendar_structure is structurally valid (null-safe).
func has_valid_structure() -> bool:
	return _collect_structural_issues(calendar_structure).is_empty()


## Deep nested check: null structure, null/empty years, null year entries,
## months null/empty, months with non-positive days, and out-of-range
## indices. Never asserts: a malformed calendar yields a list of issues
## instead of a startup crash.
static func _collect_structural_issues(p_structure: CalendarStructure) -> Array[String]:
	var issues: Array[String] = []
	if p_structure == null:
		issues.append("Calendar structure is null at %s — assign a valid CalendarStructure before use." % p_structure)
		return issues
	if p_structure.years == null:
		issues.append("Calendar structure has no years array at %s." % p_structure)
		return issues
	if p_structure.years.is_empty():
		issues.append("Years was constructed without any game years at %s" % p_structure)
		return issues
	var year_index := 0
	for year in p_structure.years:
		if year == null:
			issues.append("Year at index %d is null." % year_index)
			year_index += 1
			continue
		if year.months == null or year.months.is_empty():
			issues.append("Year %d has no game months defined." % year_index)
			year_index += 1
			continue
		var month_index := 0
		for month in year.months:
			if month == null:
				issues.append("Year %d month at index %d is null." % [year_index, month_index])
				month_index += 1
				continue
			if not (month.days is int) or month.days <= 0:
				issues.append("Year %d month %d has non-positive day count (%s)." % [year_index, month_index, month.days])
			month_index += 1
		year_index += 1
	return issues


## Emits an error only once per distinct issue signature. Callers may reset
## via reset_diagnostics after assigning valid data so recovery re-publishes.
func _emit_dedup(p_source: String, p_issue: String) -> void:
	if _emitted_issues.has(p_issue):
		return
	_emitted_issues[p_issue] = true
	CalendarTimeLogger.error(p_source, p_issue)


## Clears the deduplication cache. Call after valid data is assigned so a
## previously-broken calendar stops being suppressed and re-validates fresh.
func reset_diagnostics() -> void:
	_emitted_issues.clear()


## Resolves a guaranteed-valid calendar structure + time scale. Prefers the
## supplied values when they validate; otherwise falls back to a deterministic
## minimal safe calendar so startup never proceeds on unusable data.
static func resolve_safe(p_structure: CalendarStructure, p_scale: TimeScale) -> Dictionary:
	var out: Dictionary = {
		"structure": p_structure,
		"scale": p_scale,
		"fallback_used": false,
	}
	if p_structure == null or not _collect_structural_issues(p_structure).is_empty():
		out["structure"] = default_safe_calendar()
		out["fallback_used"] = true
	if p_scale == null or not _is_valid_scale(p_scale):
		out["scale"] = default_safe_time_scale()
		# Any replacement (null or invalid non-null) means the caller is
		# receiving fallback data instead of the supplied value.
		out["fallback_used"] = true
	return out


static func _is_valid_scale(p_scale: TimeScale) -> bool:
	if p_scale == null:
		return false
	# Validate the primitive fields that drive all derived values. A
	# non-positive primitive makes the scale unusable and risks division by
	# zero / nil indexing downstream. Derived values (seconds_per_hour,
	# seconds_per_day) are computed from these primitives, so validating the
	# primitives is sufficient.
	if p_scale.hours_per_day <= 0:
		return false
	if p_scale.minutes_per_hour <= 0:
		return false
	if p_scale.seconds_per_minute <= 0:
		return false
	return true


## Deterministic minimal safe calendar: one 30-day month in one year. Used as
## the startup fallback so date math never divides by zero or indexes nil.
static func default_safe_calendar() -> CalendarStructure:
	var month := GameMonth.new()
	month.days = 30
	var year := GameYear.new()
	year.months = [month]
	return CalendarStructure.new([year])


## Deterministic safe time scale (24h day, 60min/h, 60s/min).
static func default_safe_time_scale() -> TimeScale:
	var scale := TimeScale.new()
	scale.seconds_per_minute = 60
	scale.minutes_per_hour = 60
	scale.hours_per_day = 24
	return scale


func validate_date(p_game_date: GameDate) -> bool:
	if calendar_structure == null or p_game_date == null:
		return false
	var game_year = calendar_structure.get_game_year(p_game_date.year)
	if game_year == null:
		return false
	return p_game_date.is_valid_date(game_year)


func validate_date_time(p_date_time: DateTime) -> bool:
	if p_date_time == null:
		return false
	var valid_date = validate_date(p_date_time.date)
	var valid_time = validate_hours_time(p_date_time.time)
	return valid_date && valid_time
