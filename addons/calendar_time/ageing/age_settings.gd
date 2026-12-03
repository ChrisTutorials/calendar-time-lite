class_name AgeSettings
extends Resource
## Settings regarding ageing within the game world

enum UpdateTime { GAME_TIME_ELAPSED, REAL_TIME_ELAPSED, DATE_CHANGED }
enum TIME_UNIT { SECOND, MINUTE, HOUR, DAY }

## Controls how often the age system re-evaluates stages, per date change or per frame.
@export var update_timing : UpdateTime = UpdateTime.DATE_CHANGED

## The unit of time for measuring ageing in
@export var interval_unit : TIME_UNIT = TIME_UNIT.DAY

## The amount of times the time unit must elapse for the age to increase 1 time.
## Must be finite and strictly positive (zero/negative are rejected at progress).
@export_range(0.0, 1e9, 0.001, "or_greater") var intervals_per_age = 1.0

## Whether to allow ageing backwards if game time or game dates go in reverse / negative time directions
@export var allow_negative_age_changes = false
