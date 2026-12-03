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