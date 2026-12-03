class_name TimeFormat
extends Resource

@export var seconds = "%02d"
@export var minutes = "%02d"
@export var hours = "%02d"
@export var day = "%01d"
@export var month = "%01d"
@export var year = "%01d"
## Separator placed between rendered time components.
@export var time_separator = " : "

## GameDate format. Options: {day} {month} {month_name} {year}
@export var date_format = "{day} / {month} / {year}"

## HoursTime format. Options: {hours} {minutes} {seconds}
## `{time_separator}` is replaced with `time_separator` at format time.
@export var hours_time = "{hours}{time_separator}{minutes}{time_separator}{seconds}"

## DateTime format. Options: {day} {month} {month_name} {year} {hours} {minutes} {seconds}
## `{time_separator}` is replaced with `time_separator` at format time.
@export var date_time_format = "{day} / {month} / {year} {hours}{time_separator}{minutes}{time_separator}{seconds}"

## Formats a GameDate with digit-padding and optional month_name. Canonical
## date formatter; prefer over GameDate.as_formatted(), which does not pad.
func get_formatted_date(p_date : GameDate, p_calendar : GameCalendar = null) -> String:
	var month_name : StringName = &""
	if p_calendar != null:
		month_name = p_calendar.get_game_month(p_date).display_name
	return date_format.format({
		"day": day % p_date.day,
		"month": month % p_date.month,
		"year": year % p_date.year,
		"month_name": month_name,
	})

## Formats an HoursTime with digit-padding. Canonical time formatter; prefer
## over manual concatenation or HoursTime._to_string().
func get_formatted_time(p_time : HoursTime, p_include_seconds : bool = true) -> String:
	var template : String = hours_time
	if not p_include_seconds:
		# Strip from the template, not the rendered result: result truncation
		# breaks custom templates whose separator text appears elsewhere.
		template = _strip_seconds_token(hours_time)
	var result : String = template.format({
		"hours": hours % p_time.hours,
		"minutes": minutes % p_time.minutes,
		"seconds": seconds % int(p_time.seconds),
		"time_separator": time_separator,
	})
	return result

## Removes the {seconds} token and one adjacent time_separator. Handles both
## trailing and leading placements; a template without the token is unchanged.
func _strip_seconds_token(p_template : String) -> String:
	var sep_placeholder := "{time_separator}"
	# Trailing form: "{minutes}{time_separator}{seconds}"
	var trailing := p_template.replace(sep_placeholder + "{seconds}", "")
	if trailing != p_template:
		return trailing
	# Leading form: "{seconds}{time_separator}{minutes}"
	var leading := p_template.replace("{seconds}" + sep_placeholder, "")
	if leading != p_template:
		return leading
	# Bare token or no token at all.
	return p_template.replace("{seconds}", "")

## Formats a DateTime with digit-padding and optional month_name. Canonical
## date+time formatter; prefer over DateTime.as_formatted(), which does not pad.
func get_formatted_date_time(p_date_time : DateTime, p_calendar : GameCalendar = null, p_include_seconds : bool = true) -> String:
	var month_name : StringName = &""
	if p_calendar != null:
		month_name = p_calendar.get_game_month(p_date_time.date).display_name
	var template : String = date_time_format
	if not p_include_seconds:
		template = _strip_seconds_token(date_time_format)
	var result : String = template.format({
		"day": day % p_date_time.date.day,
		"month": month % p_date_time.date.month,
		"year": year % p_date_time.date.year,
		"month_name": month_name,
		"hours": hours % p_date_time.time.hours,
		"minutes": minutes % p_date_time.time.minutes,
		"seconds": seconds % int(p_date_time.time.seconds),
		"time_separator": time_separator,
	})
	return result
