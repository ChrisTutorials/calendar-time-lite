class_name TimeSignalBus
extends Resource

## Emitted after a saved state is loaded onto the active state of this clock.
## Pairs with `clock_speed_changed` for per-clock scoping (renamed from the
## 1.x `state_loaded` so the bus signal and its owner share the same prefix).
signal clock_state_loaded()

## Emitted whenever the clock's game-time microsecond count advances. The
## `amount` is the just-advanced delta in game-seconds; `total` is the new
## canonical `game_seconds()` value. Renamed from the 1.x `time_elapsed` to
## make the unit (game seconds, not engine seconds) explicit at the call site.
signal game_seconds_advanced(amount : float, total : float)

## Emitted when this clock's runtime speed multiplier changes.
## Scoped to the owning `GameClock`: each clock has its own bus.
## Crossing zero means pause for consumers gating on `speed_multiplier > 0.0`.
## Fires only on actual change from the `GameClock.speed_multiplier` setter.
signal clock_speed_changed(speed_multiplier : float)

## Emitted when a new event day starts.
signal event_day_started(event_day : EventDay)

## Emitted at the end of a game day.
signal day_finished(finished_date : GameDate)

## Emitted when the date time is set to a new value.
signal date_time_changed(new : DateTime, old : DateTime)

## Emitted when the date changes.
signal date_changed(event : DateChangeEvent)

## Emitted when the current TimeOfDay changes.
signal time_of_day_changed(time_of_day : TimeOfDay, last_time_of_day : TimeOfDay)

## Emitted when a new day/night transition progress is set.
## Renamed from the 1.x `transition_progress_changed` to scope it explicitly:
## only `DayNightCycleService` emits this. If a future enhancement needs a
## separate transition channel, give that service its own bus so each
## channel carries one clear meaning.
signal day_night_transition_progress_changed(progress : GameTimeProgress)
