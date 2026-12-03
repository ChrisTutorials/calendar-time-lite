## LogSink: plugin log routing convention.
##
## GDScript has no formal interfaces.
## Subclass this Resource or duck-type its methods.
## Inject via `CalendarTimeLogger.set_logger(...)`.
## Redirect errors, warnings, and info to your log file, UI, or telemetry.
##
## All methods take a `p_source` string (e.g. `"GameClock"`, `"AgeService"`)
## so a game-side sink can filter by category.
class_name LogSink
extends RefCounted

## Forwards an error-level message from the given source to the active sink.
func error(p_source : String, p_message : String) -> void:
	pass

## Forwards a warning-level message from the given source to the active sink.
func warn(p_source : String, p_message : String) -> void:
	pass

## Forwards an info-level message from the given source to the active sink.
func info(p_source : String, p_message : String) -> void:
	pass
