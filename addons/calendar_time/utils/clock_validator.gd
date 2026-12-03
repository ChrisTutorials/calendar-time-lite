## ClockValidator: runtime validator for nodes that bind a `GameClock`.
##
## An unbound `clock` on a consumer is an authoring error: the scene wires the
## node but not the shared clock. That includes UI displays, lighting,
## day/night services, and messengers. Logging it in `_ready` surfaces the
## error in the editor's Errors panel and runtime stderr.
##
## Usage: `ClockValidator.validate_clock(clock, "X had no GameClock")` from a
## consumer's `_ready`; returns false when `clock` is null (after logging).

## Returns true when `p_clock` is assigned; otherwise logs an error and
## returns false. `p_owner_label` is a short consumer identifier (e.g.
## "DateTimeDisplay 'path/to/node'").
static func validate_clock(p_clock : GameClock, p_owner_label : String) -> bool:
	if p_clock != null:
		return true
	CalendarTimeLogger.error(
		"ClockValidator",
		(
			"%s has no GameClock assigned. Assign `clock` on this node "
			+ "(see MIGRATION §8.5 — every consumer binds the shared GameClock.tres). "
			+ "Silence here is a project error, not a recoverable runtime condition."
		) % p_owner_label
	)
	return false

## GameClock signal-binding lifecycle contract. Every mutable `clock` consumer
## MUST bind `signal_bus` with this lifecycle:
##   1. Guarded disconnect: check `is_connected(cb)` before `disconnect`.
##   2. Atomic swap: detach old clock, set new, attach without duplicating.
##   3. Idempotent same-clock assignment leaves exactly one connection.
##   4. Null assignment detaches and leaves no dangling connection.
##   5. A later rebind recovers connections dropped out-of-band.
##   6. Teardown: Nodes disconnect in `_exit_tree`; RefCounted owners expose
##      an explicit reset.
##
## Signal selection and refresh behavior are owned by each consumer; no shared
## provider wraps GameClock. Initial-state refresh is deliberately not unified.
## Only DayNightCycleService recomputes derived state on bind. Displays and
## lights wait for the clock's startup emission, which the host publishes on
## `_ready`. Characterized by `test_clock_signal_binding.gd`.
