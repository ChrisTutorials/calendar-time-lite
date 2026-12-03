## One planet in the solar-system demo. Its own GameClock, advanced by the
## scene's single TimeHost, shapes its local time; this node reads that clock
## into the authored surface material. The HUD owns the clock card.
class_name SolarPlanetBody
extends Node3D

## Name shown on the planet's clock card.
@export var display_name : String = "Planet"
## This planet's time authority. Advanced by TimeHost, never here.
@export var clock : GameClock
@export var radius : float = 0.6
## Lowland colour of the surface.
@export var body_color : Color = Color(0.6, 0.6, 0.7)
## Highland colour of the surface.
@export var accent_color : Color = Color(0.85, 0.75, 0.55)
@export var atmosphere_color : Color = Color(0.42, 0.66, 1.0)
@export var orbit_radius : float = 4.0
## Real seconds for one full orbit; orbit speed is presentation only.
@export var orbit_seconds : float = 60.0
@export var start_angle_degrees : float = 0.0
@export var has_ring : bool = false
## Gas-giant latitude bands; 0.0 keeps the rocky continent look.
@export var banding : float = 0.0
## How much polar cap the surface carries.
@export var polar_strength : float = 1.0

@onready var _body : MeshInstance3D = $Body
@onready var _ring : MeshInstance3D = $Ring

var _telemetry : PlanetTelemetry
var _surface : ShaderMaterial
var _angle : float = 0.0


func _ready() -> void:
	if clock == null or clock.calendar == null:
		push_error("Solar planet '%s' needs a GameClock with a calendar." % display_name)
		return
	# The authored mesh is unit-sized; the planet's size is one authored number.
	scale = Vector3.ONE * radius
	_ring.visible = has_ring
	_angle = deg_to_rad(start_angle_degrees)
	position = Vector3(cos(_angle), 0.0, sin(_angle)) * orbit_radius
	_telemetry = PlanetTelemetry.new(display_name, clock)
	_surface = (_body.mesh.surface_get_material(0) as ShaderMaterial).duplicate() as ShaderMaterial
	_body.set_surface_override_material(0, _surface)
	_surface.set_shader_parameter("base_color", body_color)
	_surface.set_shader_parameter("accent_color", accent_color)
	_surface.set_shader_parameter("atmosphere_color", atmosphere_color)
	_surface.set_shader_parameter("seed", float(name.hash() & 0xffff) * 0.01)
	_surface.set_shader_parameter("banding", banding)
	_surface.set_shader_parameter("polar_strength", polar_strength)
	_refresh()


func _process(delta : float) -> void:
	if _telemetry == null:
		return
	_angle = fmod(_angle + TAU * delta / orbit_seconds, TAU)
	position = Vector3(cos(_angle), 0.0, sin(_angle)) * orbit_radius
	_telemetry.sample()
	_refresh()


## This planet's typed clock snapshot, for the clock card and tests.
func get_telemetry() -> PlanetTelemetry:
	return _telemetry


## Hand the clock's day fraction and phase tint to the surface shader.
func _refresh() -> void:
	if _telemetry == null:
		return
	_surface.set_shader_parameter("day_mix", _telemetry.daylight())
	_surface.set_shader_parameter("phase_tint", _telemetry.tint())