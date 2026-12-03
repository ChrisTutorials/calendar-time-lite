class_name CalendarTimePersistentIdAction
## Selection-independent logic for the Persistent ID editor actions.
# See issue #441.
##
## Extracted so it can be unit-tested without a live editor instance. The
## editor plugin supplies the selected FileSystem-dock paths. This class
## resolves, validates, mutates, and saves GameClock resources. It reports
## what happened. It deliberately does not depend on the editor API; the
## plugin owns all editor-facing calls.
##
## ## Result shape
## Each entry reports one selected path:
## { path, kind, clock_id, before, after, error }.
##
## The `kind` field takes one of these values: "game_clock", "folder",
## "non_clock", "load_failed", "in_memory", "save_failed".

const INFO := &"CalendarTimePersistentIdAction"
const KIND_GAME_CLOCK := "game_clock"
const KIND_FOLDER := "folder"
const KIND_NON_CLOCK := "non_clock"
const KIND_LOAD_FAILED := "load_failed"
const KIND_IN_MEMORY := "in_memory"
const KIND_SAVE_FAILED := "save_failed"

## Library-level entry point: apply `action` to every selected path.
## `paths` are raw FileSystem-dock paths (res://…).
## `action` is a Callable accepting the resolved GameClock; it returns nothing.
## Returns an Array of per-path report dictionaries.
static func apply_to_paths(paths: PackedStringArray, action: Callable) -> Array[Dictionary]:
	var reports : Array[Dictionary] = []
	for path in paths:
		reports.append(apply_to_path(path, action))
	return reports

## Apply `action` to a single path. Returns one report dictionary.
## Selection-independent and safe to unit-test.
static func apply_to_path(path: String, action: Callable) -> Dictionary:
	var report : Dictionary = {
		"path": path,
		"kind": KIND_LOAD_FAILED,
		"clock_id": "",
		"before": "",
		"after": "",
		"error": "",
	}

	# Folders can be selected in the FileSystem dock; skip them.
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path)):
		report["kind"] = KIND_FOLDER
		return report

	var resource : Resource = ResourceLoader.load(path)
	if resource == null:
		report["error"] = "Could not load resource at path."
		return report
	if not (resource is GameClock):
		report["kind"] = KIND_NON_CLOCK
		return report

	var clock : GameClock = resource
	report["clock_id"] = String(clock.clock_id)
	var before : String = clock.persistent_id
	report["before"] = before
	report["kind"] = KIND_GAME_CLOCK

	# Only file-backed clocks can be persisted. In-memory clocks (empty or
	# @GDScript-generated paths) cannot be saved to a .tres this action may edit.
	if clock.resource_path == "" or clock.resource_path.begins_with("@"):
		report["kind"] = KIND_IN_MEMORY
		return report

	action.call(clock)

	var after : String = clock.persistent_id
	report["after"] = after

	var err := ResourceSaver.save(clock, clock.resource_path)
	if err != OK:
		clock.persistent_id = before  # Roll back the in-memory mutation.
		report["kind"] = KIND_SAVE_FAILED
		report["error"] = error_string(err)
		report["after"] = before
		return report

	return report
