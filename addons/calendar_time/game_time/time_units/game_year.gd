class_name GameYear
extends Resource
## Defines the layout for a year of game time

## Ordered list of months that make up this year.
@export var months : Array[GameMonth]

func _init(p_months : Array[GameMonth] = []) -> void:
	months = p_months

## Calculates and returns the number of days in a year by
## adding the days in each month
func get_days_count():
	if not validate_months(months):
		return
	var total : int = 0
	for month in months:
		total += month.days
	return total

## Uses the day to find the associated month in the year
## The day passed must be between 0 and the days in the year
func get_month_index_from_day(p_day_of_year : int):
	if not validate_day_of_year(p_day_of_year):
		return
	var day_remainder = p_day_of_year
	for month_idx in months.size():
		var month = months[month_idx]
		if day_remainder <= month.days:
			return month_idx
		day_remainder -= month.days
	CalendarTimeLogger.error("GameYear", "Correct month index not found for day of year " + str(p_day_of_year))

## Counts the number of days in all of the months that come before the specific month's index
func get_days_before_start_of_month(p_month_index : int) -> int:
	var days_before_month = 0
	for month_idx in p_month_index: # Do not count current month
		days_before_month += months[month_idx].days
	return days_before_month

## Days into the game year for a month and day index.
## Day 1 of a month counts as 0 days into that month.
## Returns the day offset from year start.
func get_days_into_year(p_day_of_month : int, p_month_index : int) -> int:
	return get_days_before_start_of_month(p_month_index) + p_day_of_month - 1

## Returns true when this year's month list is valid (non-empty, well-formed months).
func validate() -> bool:
	return validate_months(months)
## Returns true when every month in `p_months` is non-null with a positive day count.
func validate_months(p_months : Array[GameMonth]) -> bool:
	var no_problems = not p_months.is_empty()
	if not no_problems:
		CalendarTimeLogger.error("GameYear", "Months must be defined in game year. " + resource_path)
	for month_idx in p_months.size():
		if p_months[month_idx] == null:
			CalendarTimeLogger.error("GameYear", "Null month at index %d" % month_idx)
			no_problems = false
		elif not (p_months[month_idx].days is int) or p_months[month_idx].days <= 0:
			CalendarTimeLogger.error("GameYear", "Month at index %d has non-positive day count (%s)." % [month_idx, p_months[month_idx].days])
			no_problems = false
	return no_problems

## Makes sure the day of the year actually exists in the year.
## [br][br]
## Returns true if it does or false if it doesn't.
## Returns true when `p_day_of_year` is a 1-based index within this year's day count.
func validate_day_of_year(p_day_of_year : int) -> bool:
	if p_day_of_year <= 0:
		return false
	var days_count = get_days_count()
	return days_count != null and p_day_of_year <= days_count
