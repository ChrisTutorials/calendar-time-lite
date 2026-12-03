class_name GameDate
extends Resource
## Represents day, month, and year for gameplay needs.
##
## **Serialization contract (Calendar Time 2.0):** save/load uses property names
## [member day], [member month], [member year] via [method to_dict] / [method from_dict].
## Payloads never store [code]class_name[/code] strings.
## Renaming properties requires a migration (see MIGRATION.md § serialization keys).

## The one-based day of the month.
@export_range(1, 30, 1, "or_greater") var day : int = 1

## The one-based month of the year.
@export_range(1, 12, 1, "or_greater") var month : int = 1

## The year number for the given date
@export_range(0, 10000, 1, "or_greater") var year : int = 1

func _init(p_day = 1, p_month = 1, p_year = 1):
	day = p_day
	month = p_month
	year = p_year

## Checks day, month, year on both GameDates to see if they have the same values
##
## Returns true if the same in all cases
func is_same_date(p_date : GameDate) -> bool:
	var same_day = day == p_date.day
	var same_month = month == p_date.month
	var same_year = year == p_date.year
	return same_day && same_month && same_year

## Count the total number of days that the date represents from the epoch
## (year 1, month 1, day 1 = 0). This assumes every year has the same length as
## `game_year`; year and month are one-based. Multi-year calendars whose years
## differ in length need the calendar structure's date math instead. One
## GameYear cannot describe the other years in the cycle.
func get_days_count(game_year : GameYear) -> int:
	var days_in_year : int = game_year.get_days_count()
	return (year - 1) * days_in_year + game_year.get_days_into_year(day, month - 1)

## Determine whether the one-based game date is valid for a given game year.
## Returns true when this date falls within `p_game_year`'s valid month/day range.
func is_valid_date(p_game_year : GameYear) -> bool:
	if p_game_year == null:
		CalendarTimeLogger.error("GameDate", "Cannot validate a date without a GameYear.")
		return false

	if month < 1 or month > p_game_year.months.size():
		CalendarTimeLogger.error(
			"GameDate",
			"Month %d is outside the valid one-based range 1..%d for game year %s." % [
				month,
				p_game_year.months.size(),
				p_game_year.resource_name,
			]
		)
		return false

	var game_month : GameMonth = p_game_year.months[month - 1]
	if game_month == null:
		CalendarTimeLogger.error(
			"GameDate",
			"Month %d is null in game year %s." % [month, p_game_year.resource_name]
		)
		return false

	if day < 1 or day > game_month.days:
		CalendarTimeLogger.error(
			"GameDate",
			"Day %d is outside the valid one-based range 1..%d for month %d." % [
				day,
				game_month.days,
				month,
			]
		)
		return false

	return true

## Converts the date to a dictionary for saving.
## Keys are stable property names only, never [code]class_name[/code].
func to_dict() -> Dictionary:
	return {
		"day" : day,
		"month" : month,
		"year" : year
	} as Dictionary[String, int]

## Loads a dictionary state into the date object.
## Accepts int or JSON float for day/month/year so typed JSON reloads
## after 2.0 validation changes without depending on class_name strings.
func from_dict(p_state : Dictionary) -> void:
	if p_state.has("day"):
		day = int(p_state["day"])
	else:
		CalendarTimeLogger.error("GameDate", "Day state is null on " + str(get_path))
	if p_state.has("month"):
		month = int(p_state["month"])
	else:
		CalendarTimeLogger.error("GameDate", "Month state is null on " + str(get_path))
	if p_state.has("year"):
		year = int(p_state["year"])
	else:
		CalendarTimeLogger.error("GameDate", "Year state is null on " + str(get_path))

## Returns the date as a formatted string based on p_format settings.
## Delegates to TimeFormat.get_formatted_date() for consistent digit-padding.
## Pass p_calendar to resolve month_name; pass null to skip month_name.
func as_formatted(p_format : TimeFormat, p_calendar : GameCalendar = null) -> String:
	return p_format.get_formatted_date(self, p_calendar)
