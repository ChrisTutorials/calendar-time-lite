@tool
## Editor plugin entry point for Calendar Time. Registered in `project.godot`
## as the active plugin; Godot instantiates this on project load to bring the
## addon's autoloads and editor tooling online. No inspector configuration.
class_name CalendarTimePlugin
extends EditorPlugin

## Editor actions for authored GameClock identity.
## Assign preserves an existing UUID; Regenerate replaces it.
##
## The selection-independent logic lives in `CalendarTimePersistentIdAction`
## so it can be unit-tested without a live editor. This plugin is a thin
## adapter: it resolves the selected FileSystem-dock paths through the
## supported `EditorInterface.get_selected_paths()` API and reports results.
# Traceability: issues #424 / #441.
func _enter_tree():
	add_tool_menu_item("Calendar Time: Assign Persistent ID", self._on_assign_persistent_id)
	add_tool_menu_item("Calendar Time: Regenerate Persistent ID", self._on_regenerate_persistent_id)

func _exit_tree():
	remove_tool_menu_item("Calendar Time: Assign Persistent ID")
	remove_tool_menu_item("Calendar Time: Regenerate Persistent ID")

func _on_assign_persistent_id(_ignored: Variant = null) -> void:
	_run_action(func(clock: GameClock) -> void:
		clock.assign_persistent_id()
	)

func _on_regenerate_persistent_id(_ignored: Variant = null) -> void:
	_run_action(func(clock: GameClock) -> void:
		clock.regenerate_persistent_id()
	)

func _run_action(action: Callable) -> void:
	# Issue #441: EditorInterface.get_selected_paths() is the supported API for
	# the paths currently selected in the FileSystem dock. Calling it on the
	# dock object (get_file_system_dock().get_selected_paths()) does not exist
	# in the supported Godot version and made both menu commands fail before
	# resolving any selected resource.
	var paths : PackedStringArray = EditorInterface.get_selected_paths()
	if paths.is_empty():
		CalendarTimeLogger.warn(
			"CalendarTimePlugin",
			"No resource selected in the FileSystem dock. Select a GameClock .tres first."
			)
		return

	var reports : Array[Dictionary] = CalendarTimePersistentIdAction.apply_to_paths(paths, action)
	var changed : bool = false
	for report in reports:
		match String(report["kind"]):
			CalendarTimePersistentIdAction.KIND_GAME_CLOCK:
				changed = true
				if String(report["before"]) != String(report["after"]):
					CalendarTimeLogger.info(
						"CalendarTimePlugin",
						"GameClock '%s': persistent ID %s -> %s"
							% [report["path"], report["before"], report["after"]]
						)
			CalendarTimePersistentIdAction.KIND_FOLDER:
				CalendarTimeLogger.warn("CalendarTimePlugin", "Skipping folder '%s'. Select a GameClock .tres file." % report["path"])
			CalendarTimePersistentIdAction.KIND_NON_CLOCK:
				CalendarTimeLogger.warn("CalendarTimePlugin", "Skipping non-GameClock resource '%s'." % report["path"])
			CalendarTimePersistentIdAction.KIND_IN_MEMORY:
				CalendarTimeLogger.warn("CalendarTimePlugin", "Skipped in-memory GameClock '%s'; only file-backed clocks can be saved." % report["path"])
			CalendarTimePersistentIdAction.KIND_LOAD_FAILED:
				CalendarTimeLogger.warn("CalendarTimePlugin", "Could not load resource at '%s'." % report["path"])
			CalendarTimePersistentIdAction.KIND_SAVE_FAILED:
				CalendarTimeLogger.error(
					"CalendarTimePlugin",
					"Failed to save GameClock '%s': %s" % [report["path"], report["error"]]
					)

	# Refresh the inspector so a new ID is visible immediately, and rescan the
	# FileSystem so the saved .tres reflects the change.
	EditorInterface.get_inspector().refresh()
	if changed:
		EditorInterface.get_file_system_dock().scan()
