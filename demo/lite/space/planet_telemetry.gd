## Typed snapshot of one planet clock. The surface shader and the clock card
## both read this object, so the demo has one place that turns clock state into
## display values.
class_name PlanetTelemetry
extends RefCounted

const DayNightCycleServiceLogic := preload("res://addons/calendar_time/day_night_cycle/service/logic/day_night_cycle_service_logic.gd")

## Planet this snapshot belongs to.
var planet_name : String
## Clock this snapshot reads; advanced by TimeHost, never here.
var clock : GameClock
var local_date : GameDate
var local_time : HoursTime
var phase : TimeOfDay
## Fraction of the local day elapsed, 0.0 at midnight through 1.0.
var day_progress : float

var _logic : DayNightCycleServiceLogic
var _seconds_per_day : float


func _init(p_planet_name : String, p_clock : GameClock) -> void:
	assert(p_clock != null and p_clock.calendar != null, "PlanetTelemetry needs a GameClock with a calendar.")
	planet_name = p_planet_name
	clock = p_clock
	_logic = DayNightCycleServiceLogic.new(clock.calendar.times_of_day, clock.calendar)
	_seconds_per_day = clock.calendar.get_scale().seconds_per_day
	sample()


## Re-read the clock into the typed fields; call once per frame.
func sample() -> void:
	var date_time : DateTime = clock.date_time()
	local_date = date_time.date
	local_time = date_time.time
	phase = _logic.calculate_time_of_day_with_hours_time(local_time)
	day_progress = _seconds_into_day() / _seconds_per_day


## 0.0 at midnight, 1.0 at midday: the surface shader's day/night terminator.
func daylight() -> float:
	return 0.5 - 0.5 * cos(TAU * day_progress)


func tint() -> Color:
	return Color.WHITE if phase == null else phase.tint_color


func phase_name() -> String:
	return "Time" if phase == null else String(phase.display_name)


func _seconds_into_day() -> float:
	return local_time.hours * 3600.0 + local_time.minutes * 60.0 + local_time.seconds