## Screen-space clock card for one planet. It shows the planet's local time,
## phase and day progress. Layout and styling live in planet_clock_card.tscn
## and the theme; this script only keeps the numbers current.
class_name PlanetClockCard
extends PanelContainer

## The planet this card reads, authored per instance in the scene.
@export var body_path : NodePath

var body : SolarPlanetBody

@onready var _name_label : Label = $Row/Column/Header/Name
@onready var _phase_label : Label = $Row/Column/Header/Chip/Phase
@onready var _time_label : Label = $Row/Column/Time
@onready var _bar : ProgressBar = $Row/Column/Progress


func _ready() -> void:
	var node := get_node_or_null(body_path)
	if node is SolarPlanetBody:
		body = node as SolarPlanetBody
		_name_label.text = body.display_name.to_upper()
		_apply_world_identity()


## A light echo of each world's atmosphere associates card and planet without
## replacing its visible name or using color to encode the clock phase.
func _apply_world_identity() -> void:
	var ink := body.atmosphere_color.lerp(Color(0.94, 0.96, 1.0), 0.32)
	_name_label.add_theme_color_override("font_color", ink)
	var panel := (get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	panel.border_color = ink.darkened(0.22)
	panel.border_width_left = 3
	add_theme_stylebox_override("panel", panel)
	var progress := (_bar.get_theme_stylebox("fill") as StyleBoxFlat).duplicate() as StyleBoxFlat
	progress.bg_color = ink
	_bar.add_theme_stylebox_override("fill", progress)


func _process(_delta : float) -> void:
	if body == null:
		return
	var telemetry := body.get_telemetry()
	if telemetry == null:
		return
	_time_label.text = "%02d:%02d" % [telemetry.local_time.hours, telemetry.local_time.minutes]
	_phase_label.text = telemetry.phase_name().to_upper()
	_bar.value = telemetry.day_progress


func get_time_text() -> String:
	return _time_label.text


func get_phase_text() -> String:
	return _phase_label.text