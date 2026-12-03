class_name CalendarConfiguration
extends RefCounted
## Canonical compatibility description for a [GameCalendar].
##
## Hosts may persist [method fingerprint] beside a saved clock instant.
## Compare it before restore. Runtime pacing (`TimeScale.delta_multiplier`) and
## visual-only fields are deliberately excluded. This describes authored
## calendar semantics that determine how an instant maps to dates and events.
##
## Event-day identity (`EventDay.display_name`) is included because supported
## consumers may use it as gameplay state. Event descriptions, icons, and colors
## remain presentation-only and are excluded. Time-of-day enter/transition timing
## is included, while time-of-day display names are excluded.

const SCHEMA_VERSION := 2


static func descriptor(calendar) -> Dictionary:
	if calendar == null:
		return {"schema_version": SCHEMA_VERSION, "calendar": null}

	var years: Array = []
	for year in calendar.years:
		if year == null:
			years.append(null)
			continue
		var months: Array = []
		for month in year.months:
			months.append(_month_descriptor(month))
		years.append({"months": months})

	var times_of_day: Array = []
	for phase in calendar.times_of_day:
		times_of_day.append(_time_of_day_descriptor(phase))

	return {
		"schema_version": SCHEMA_VERSION,
		"start_date": calendar.start_date.to_dict() if calendar.start_date != null else null,
		"days_per_week": calendar.days_per_week,
		"start_day_of_week_index": calendar.start_day_of_week_index,
		"calendar_units": _calendar_units_descriptor(calendar.time_scale),
		"years": years,
		"times_of_day": times_of_day,
	}


static func fingerprint(calendar) -> String:
	return _canonical_json(descriptor(calendar)).sha256_text()


static func matches(calendar, saved_configuration: Variant) -> bool:
	if saved_configuration is String:
		return saved_configuration == fingerprint(calendar)
	if saved_configuration is Dictionary:
		return _canonical_json(saved_configuration) == _canonical_json(descriptor(calendar))
	return false


## Encode a descriptor with sorted object keys and normalized JSON numbers.
## JSON.parse_string() represents integer-looking numbers as floats, so this
## keeps a descriptor stable when a host persists it as JSON and reads it back.
static func _canonical_json(value: Variant) -> String:
	return JSON.stringify(_canonicalize(value))


static func _canonicalize(value: Variant) -> Variant:
	if value is Dictionary:
		var canonical: Dictionary = {}
		var keys: Array = value.keys()
		keys.sort()
		for key in keys:
			canonical[String(key)] = _canonicalize(value[key])
		return canonical
	if value is Array:
		var canonical_array: Array = []
		for item in value:
			canonical_array.append(_canonicalize(item))
		return canonical_array
	if value is float:
		if not is_finite(value):
			return null
		if is_equal_approx(value, round(value)):
			return int(value)
	return value


static func _calendar_units_descriptor(scale) -> Variant:
	if scale == null:
		return null
	return {
		"seconds_per_minute": scale.seconds_per_minute,
		"minutes_per_hour": scale.minutes_per_hour,
		"hours_per_day": scale.hours_per_day,
	}


static func _month_descriptor(month) -> Variant:
	if month == null:
		return null
	var event_days: Array = []
	var day_keys: Array = month.event_days.keys()
	day_keys.sort()
	for day_key in day_keys:
		var event_day = month.event_days[day_key]
		event_days.append({
			"day": int(day_key),
			"event": _event_day_descriptor(event_day),
		})
	return {
		"days": month.days,
		"event_days": event_days,
	}


static func _event_day_descriptor(event_day) -> Variant:
	if event_day == null:
		return null
	return {
		"display_name": String(event_day.display_name),
	}


static func _time_of_day_descriptor(phase) -> Variant:
	if phase == null:
		return null
	return {
		"enter_time": phase.enter_time.to_dict() if phase.enter_time != null else null,
		"transition_duration": _duration_descriptor(phase.transition_duration),
	}


static func _duration_descriptor(duration) -> Variant:
	if duration == null:
		return null
	return {
		"days": duration.days,
		"hours": duration.hours,
		"minutes": duration.minutes,
		"seconds": duration.seconds,
	}
