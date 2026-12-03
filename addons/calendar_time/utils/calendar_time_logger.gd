## CalendarTimeLogger: static-singleton facade routing plugin logs through `error`/`warn`.
## Games inject their own `LogSink` via `set_logger(...)`; by default it routes
## through Godot's `push_error` / `push_warning` / `print`.
class_name CalendarTimeLogger
extends RefCounted

# Pattern: static singleton, not per-instance injection. Plugins call this facade
# instead of Godot logging directly, so a game can redirect, filter, or suppress
# plugin output. Usage:
#   # In your game's bootstrap:
#   CalendarTimeLogger.set_logger(MyGameLogger.new())
#   # Anywhere in the addon:
#   CalendarTimeLogger.error("GameClock", "calendar is null")
#   CalendarTimeLogger.warn("AgeService", "REAL_TIME_ELAPSED not supported on Resource")

## The plugin-wide logger held as a weak reference. The game creates and
## owns the logger; the plugin borrows it. When the game drops its
## reference, the WeakRef goes null and logging falls back to Godot's
## default push_error/push_warning. No cleanup call required.
static var _logger_ref : WeakRef = null

## Inject a game-provided logger. Idempotent: call again to swap.
## The plugin holds a weak reference so the game controls the lifetime.
static func set_logger(p_logger : LogSink) -> void:
	if p_logger == null:
		_logger_ref = null
		return
	_logger_ref = weakref(p_logger)

## Clears the weak reference manually. Only needed for test isolation
## or to explicitly disable logging; normal shutdown does NOT require
## this call since the weak reference is collected automatically.
static func clear_logger() -> void:
	_logger_ref = null

## Resolves the current logger from the weak reference, or creates
## a default fallback if none is set or the game has released it.
static func get_logger() -> LogSink:
	if _logger_ref != null:
		var resolved : LogSink = _logger_ref.get_ref()
		if resolved != null:
			return resolved
	# Fallback: create a default logger that routes to push_error/push_warning.
	# Not cached: created fresh each time so we don't reintroduce a static
	# strong reference. Only happens when no game logger is injected.
	return _DefaultLogger.new()

## Route a plugin error through the current logger.
static func error(p_source : String, p_message : String) -> void:
	get_logger().error(p_source, p_message)

## Route a plugin warning through the current logger.
static func warn(p_source : String, p_message : String) -> void:
	get_logger().warn(p_source, p_message)

## Route a plugin info through the current logger.
static func info(p_source : String, p_message : String) -> void:
	get_logger().info(p_source, p_message)


## Default logger: routes to Godot's push_error / push_warning / print
## so existing editor + stderr output is preserved when no game logger is
## injected. Replace by calling `CalendarTimeLogger.set_logger(MyLogger.new())`.
class _DefaultLogger extends LogSink:
	## Emits an error-level log entry from the given source.
	func error(p_source : String, p_message : String) -> void:
		push_error("[%s] %s" % [p_source, p_message])

	## Emits a warning-level log entry from the given source.
	func warn(p_source : String, p_message : String) -> void:
		push_warning("[%s] %s" % [p_source, p_message])

	## Emits an info-level log entry from the given source.
	func info(p_source : String, p_message : String) -> void:
		# Godot 4 has no push_info; route through print (already what the
		# messenger's `log_to_console` does for in-game messages).
		print("[%s] %s" % [p_source, p_message])
